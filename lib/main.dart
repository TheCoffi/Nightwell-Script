import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:characters/characters.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'engine.dart';
import 'nightwell_ui.dart';

void main()=>runApp(const ScriptApp());

class ScriptApp extends StatelessWidget{
  const ScriptApp({super.key});
  @override Widget build(BuildContext context)=>MaterialApp(
    debugShowCheckedModeBanner:false,title:'Nightwell Script',
    theme:nightwellTheme(),
    home:const Studio());
}

class Studio extends StatefulWidget{
  const Studio({super.key});
  @override State<Studio> createState()=>_StudioState();
}
class _StudioState extends State<Studio>{
  final text=TextEditingController(text:'Мой рукописный текст');
  final editorFocus=FocusNode();
  Profile profile={};
  int seed=42,tab=0,page=0;
  bool grid=true,margin=true,connect=true,busy=false,loaded=false;
  double height=4.5,line=10,variation=.35;
  Color ink=const Color(0xff263d80);
  List<List<Mark>> pages=[[]];
  Paper get paper=>Paper(grid:grid,margin:margin,connect:connect,letterHeight:height,lineHeight:line,variation:variation,ink:ink);
  @override void initState(){super.initState();restore();text.addListener(refresh);}
  @override void dispose(){editorFocus.dispose();text.dispose();super.dispose();}
  void hideKeyboard(){FocusManager.instance.primaryFocus?.unfocus();SystemChannels.textInput.invokeMethod<void>('TextInput.hide');}
  Future<void> restore() async{
    try{
      final prefs=await SharedPreferences.getInstance();
      final raw=prefs.getString('profile_v1');
      if(!mounted)return;
      if(raw!=null)profile=decodeProfile(jsonDecode(raw));
      text.text=prefs.getString('draft_v1')??text.text;
      connect=prefs.getBool('connect_v2')??true;
    }catch(e){if(mounted)notice('Не удалось загрузить профиль: $e');}
    if(mounted){loaded=true;refresh();}
  }
  Future<void> save() async{
    final prefs=await SharedPreferences.getInstance();
    await prefs.setString('profile_v1',jsonEncode(encodeProfile(profile)));
    await prefs.setString('draft_v1',text.text);
    await prefs.setBool('connect_v2',connect);
  }
  void refresh(){
    if(!mounted)return;
    setState((){
      pages=ScriptEngine(profile,paper,seed).layout(text.text);
      page=page.clamp(0,pages.length-1).toInt();
    });
  }
  void notice(String s){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(s)));}
  Set<String> get missing=>text.text.characters.where((c)=>c.trim().isNotEmpty&&(profile[c]?.isNotEmpty!=true)).toSet();
  Future<void> capture(String c)async{
    final result=await showDialog<Glyph>(context:context,builder:(_)=>CaptureDialog(char:c));
    if(result==null||!mounted)return;
    final list=profile.putIfAbsent(c,()=>[]);
    if(list.length>=100){notice('Максимум 100 образцов на символ');return;}
    list.add(result);
    refresh();
    try{await save();}catch(e){if(mounted)notice('Ошибка сохранения: $e');}
  }
  Future<void> transfer(bool importing)async{
    try{
      if(importing){
        final raw=(await Clipboard.getData(Clipboard.kTextPlain))?.text;
        if(raw==null||raw.length>20000000)throw const FormatException('Нет подходящего профиля');
        final incoming=decodeProfile(jsonDecode(raw));
        if(!mounted)return;
        final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Заменить профиль?'),content:Text('Импортировано символов: ${incoming.length}'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Отмена')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Заменить'))]));
        if(ok!=true||!mounted)return;
        profile=incoming;refresh();await save();
      }else{
        await Clipboard.setData(ClipboardData(text:jsonEncode(encodeProfile(profile))));
        if(mounted)notice('Профиль скопирован. Перенеси его на другое устройство.');
      }
    }catch(e){if(mounted)notice('Ошибка профиля: $e');}
  }
  Future<Uint8List> makePdf(List<List<Mark>> snapshot,Paper config)async{
    final doc=pw.Document();
    final format=PdfPageFormat(paperWidth*PdfPageFormat.mm,paperHeight*PdfPageFormat.mm,marginAll:0);
    for(final marks in snapshot){
      final image=await rasterPage(marks,config);
      try{
        final bytes=await image.toByteData(format:ui.ImageByteFormat.png);
        if(bytes==null)throw StateError('Не удалось создать страницу');
        final data=bytes.buffer.asUint8List(bytes.offsetInBytes,bytes.lengthInBytes);
        doc.addPage(pw.Page(pageFormat:format,margin:pw.EdgeInsets.zero,build:(_)=>pw.Image(pw.MemoryImage(data),width:format.width,height:format.height,fit:pw.BoxFit.fill)));
      }finally{image.dispose();}
    }
    return doc.save();
  }
  Future<void> output(bool print)async{
    if(busy||!loaded)return;
    if(text.text.trim().isEmpty){notice('Введи текст');return;}
    if(pages.length>60){notice('За один экспорт не более 60 страниц');return;}
    final snapshot=pages,config=paper;
    setState(()=>busy=true);
    try{
      await save();
      final data=await makePdf(snapshot,config);
      if(print){
        await Printing.layoutPdf(onLayout:(_)=>data,name:'Nightwell Script',format:PdfPageFormat(paperWidth*PdfPageFormat.mm,paperHeight*PdfPageFormat.mm),dynamicLayout:false);
      }else{
        await Printing.sharePdf(bytes:data,filename:'nightwell-script.pdf');
      }
    }catch(e){if(mounted)notice('Ошибка экспорта: $e');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Widget section(String title,Widget child)=>Padding(padding:const EdgeInsets.only(bottom:16),child:NightwellPanel(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[Text(title,style:Theme.of(context).textTheme.titleMedium),const SizedBox(height:12),child])));
  Widget editor()=>ListView(key:const PageStorageKey('editor'),keyboardDismissBehavior:ScrollViewKeyboardDismissBehavior.manual,padding:const EdgeInsets.fromLTRB(18,10,18,24),children:[
    const NightwellHeading(title:'Редактор',subtitle:'Текст, бумага и оформление'),
    section('Текст',TextField(controller:text,focusNode:editorFocus,keyboardType:TextInputType.multiline,textInputAction:TextInputAction.newline,minLines:7,maxLines:14,maxLength:30000,decoration:const InputDecoration(hintText:'Вставь текст...'),onEditingComplete:(){save();hideKeyboard();})),
    if(missing.isNotEmpty)Card(child:Padding(padding:const EdgeInsets.all(12),child:Text('Для ${missing.length} символов нет образцов. Они показаны обычным курсивом: ${missing.take(30).join(" ")}'))),
    section('Бумага · 165 × 205 мм',Column(children:[
      SwitchListTile(title:const Text('Клетка 5 мм'),value:grid,onChanged:(v){grid=v;refresh();}),
      SwitchListTile(title:const Text('Отступ для поля'),value:margin,onChanged:(v){margin=v;refresh();}),
      control('Высота букв',height,3,7,(v)=>height=v),
      control('Расстояние между строками',line,8,15,(v)=>line=v),
      control('Вариативность',variation,0,1,(v)=>variation=v),
      SwitchListTile(title:const Text('Связный почерк'),subtitle:const Text('Соединять подходящие штрихи внутри слова'),value:connect,onChanged:(v){connect=v;refresh();}),
      Wrap(spacing:8,children:[const Color(0xff263d80),const Color(0xff15151b),const Color(0xff52378b)].map((c)=>ChoiceChip(label:Icon(Icons.circle,color:c),selected:ink==c,onSelected:(_){ink=c;refresh();})).toList())
    ])),
    OutlinedButton.icon(onPressed:(){seed=math.Random().nextInt(1<<31);refresh();},icon:const Icon(Icons.shuffle_rounded),label:const Text('Новый вариант')),
    const SizedBox(height:8),
    FilledButton.icon(onPressed:busy?null:()=>output(false),icon:const Icon(Icons.picture_as_pdf),label:const Text('Экспорт PDF')),
    OutlinedButton.icon(onPressed:busy?null:()=>output(true),icon:const Icon(Icons.print),label:const Text('Печать')),
    if(busy)const Padding(padding:EdgeInsets.symmetric(vertical:10),child:LinearProgressIndicator()),
    const Text('Для печати на готовой клетчатой бумаге отключи клетку. Выбери размер бумаги и масштаб 100% в настройках принтера.',style:TextStyle(color:Colors.white54))
  ]);
  Widget control(String name,double value,double min,double max,void Function(double) change)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Row(children:[Expanded(child:Text(name)),Text(value.toStringAsFixed(1),style:const TextStyle(color:Colors.white54,fontFeatures:[ui.FontFeature.tabularFigures()]))]),
    Slider(value:value,min:min,max:max,onChanged:(v){change(v);refresh();})]);
  Widget preview()=>Column(children:[
    Padding(padding:const EdgeInsets.all(12),child:Row(mainAxisAlignment:MainAxisAlignment.center,children:[
      IconButton(onPressed:page>0?()=>setState(()=>page--):null,icon:const Icon(Icons.chevron_left)),
      Text('Страница ${page+1} / ${pages.length}'),
      IconButton(onPressed:page+1<pages.length?()=>setState(()=>page++):null,icon:const Icon(Icons.chevron_right))])),
    Expanded(child:Padding(padding:const EdgeInsets.fromLTRB(18,0,18,20),child:Center(child:AspectRatio(aspectRatio:paperWidth/paperHeight,child:DecoratedBox(decoration:BoxDecoration(borderRadius:BorderRadius.circular(9),boxShadow:const [BoxShadow(color:Colors.black54,blurRadius:32,offset:Offset(0,12))]),child:ClipRRect(borderRadius:BorderRadius.circular(9),child:InteractiveViewer(minScale:1,maxScale:4,child:CustomPaint(painter:PagePainter(pages[page],paper),size:const Size(paperWidth,paperHeight)))))))))
  ]);
  Widget profiles()=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const NightwellHeading(title:'Твой почерк',subtitle:'Персональный профиль'),
      Text('Символов: ${profile.values.where((v)=>v.isNotEmpty).length}. Образцов: ${profile.values.fold<int>(0,(a,v)=>a+v.length)}'),
      const SizedBox(height:8),
      const Text('Напиши каждый символ пальцем, стилусом или мышью. Сохраняй естественные входные и выходные штрихи. Желательно 10–20 образцов.',style:TextStyle(color:Colors.white60)),
      Wrap(spacing:8,children:[TextButton.icon(onPressed:()=>transfer(false),icon:const Icon(Icons.copy),label:const Text('Копировать профиль')),TextButton.icon(onPressed:()=>transfer(true),icon:const Icon(Icons.paste),label:const Text('Импорт'))])
    ])),
    Expanded(child:GridView.extent(maxCrossAxisExtent:86,padding:const EdgeInsets.all(12),mainAxisSpacing:8,crossAxisSpacing:8,children:alphabet.characters.map((c)=>OutlinedButton(style:OutlinedButton.styleFrom(padding:const EdgeInsets.all(2)),onPressed:()=>capture(c),child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[Text(c,style:const TextStyle(fontSize:24)),Text('${profile[c]?.length??0}',style:const TextStyle(fontSize:11))]))).toList()))
  ]);
  @override Widget build(BuildContext context){
    final platform=Theme.of(context).platform;
    final mobile=platform==TargetPlatform.android||platform==TargetPlatform.iOS;
    final keyboard=mobile&&MediaQuery.viewInsetsOf(context).bottom>0;
    return Scaffold(
      resizeToAvoidBottomInset:true,
      appBar:AppBar(
        title:const Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[
          Text('NIGHTWELL STUDIO',style:TextStyle(fontSize:9,fontWeight:FontWeight.w600,letterSpacing:2,color:Colors.white54)),
          Text('Nightwell Script',style:TextStyle(fontSize:21,fontWeight:FontWeight.w700,letterSpacing:-.8))
        ]),
        actions:[Padding(padding:const EdgeInsets.only(right:12),child:IconButton.filledTonal(tooltip:'Сохранить',onPressed:!loaded?null:()async{try{await save();if(mounted)notice('Сохранено');}catch(e){if(mounted)notice('$e');}},icon:const Icon(Icons.save_outlined)))],
      ),
      body:NightwellBackground(child:SafeArea(top:false,bottom:false,child:Column(children:[
        Expanded(child:!loaded?const Center(child:CircularProgressIndicator()):LayoutBuilder(builder:(context,box){
          if(!mobile&&box.maxWidth>=850)return Row(children:[SizedBox(width:380,child:tab==2?profiles():editor()),Expanded(child:preview())]);
          return switch(tab){0=>editor(),1=>preview(),_=>profiles()};
        })),
        if(keyboard)KeyboardShelf(onDismiss:hideKeyboard),
        if(!keyboard)SafeArea(top:false,minimum:const EdgeInsets.fromLTRB(16,6,16,12),child:NightwellNavigation(index:tab,onChanged:(i){hideKeyboard();setState(()=>tab=i);})),
      ]))),
    );
  }
}

class CaptureDialog extends StatefulWidget{
  final String char;
  const CaptureDialog({super.key,required this.char});
  @override State<CaptureDialog> createState()=>_CaptureDialogState();
}
class _CaptureDialogState extends State<CaptureDialog>{
  final Glyph strokes=[];
  Offset norm(Offset p,Size s)=>Offset((p.dx/s.width).clamp(0,1).toDouble(),(p.dy/s.height).clamp(0,1).toDouble());
  @override Widget build(BuildContext context)=>AlertDialog(
    title:Text('Напиши «${widget.char}»'),
    scrollable:true,
    content:SizedBox(width:320,child:Column(mainAxisSize:MainAxisSize.min,children:[
      const Text('Нижняя линия — базовая. Пиши символ целиком, не выходя за края.'),
      const SizedBox(height:12),
      AspectRatio(aspectRatio:1,child:LayoutBuilder(builder:(context,b){
        final size=Size(b.maxWidth,b.maxHeight);
        return GestureDetector(behavior:HitTestBehavior.opaque,
          onPanStart:(d)=>setState(()=>strokes.add([norm(d.localPosition,size)])),
          onPanUpdate:(d)=>setState((){if(strokes.isNotEmpty)strokes.last.add(norm(d.localPosition,size));}),
          onTapUp:(d)=>setState(()=>strokes.add([norm(d.localPosition,size)])),
          child:ClipRRect(borderRadius:BorderRadius.circular(12),child:CustomPaint(painter:CapturePainter(strokes))));
      }))
    ])),
    actions:[TextButton(onPressed:strokes.isEmpty?null:()=>setState(()=>strokes.removeLast()),child:const Text('Отменить штрих')),TextButton(onPressed:()=>setState(strokes.clear),child:const Text('Очистить')),FilledButton(onPressed:strokes.isEmpty?null:()=>Navigator.pop(context,strokes),child:const Text('Сохранить'))]);
}
class CapturePainter extends CustomPainter{
  final Glyph strokes;
  CapturePainter(this.strokes);
  @override void paint(Canvas canvas,Size size){
    canvas.drawRect(Offset.zero&size,Paint()..color=Colors.white);
    final guide=Paint()..color=const Color(0xffadc3dd)..strokeWidth=1;
    for(final y in [.2,.5,.8])canvas.drawLine(Offset(0,size.height*y),Offset(size.width,size.height*y),guide);
    final pen=Paint()..color=const Color(0xff263d80)..strokeWidth=2.5..strokeCap=StrokeCap.round..strokeJoin=StrokeJoin.round..style=PaintingStyle.stroke;
    Offset pt(Offset p)=>Offset(p.dx*size.width,p.dy*size.height);
    for(final stroke in strokes){
      if(stroke.isEmpty)continue;
      if(stroke.length==1){canvas.drawCircle(pt(stroke.first),1.25,Paint()..color=pen.color);continue;}
      final path=Path()..moveTo(pt(stroke.first).dx,pt(stroke.first).dy);
      for(final p in stroke.skip(1))path.lineTo(pt(p).dx,pt(p).dy);
      canvas.drawPath(path,pen);
    }
  }
  @override bool shouldRepaint(covariant CapturePainter oldDelegate)=>true;
}
