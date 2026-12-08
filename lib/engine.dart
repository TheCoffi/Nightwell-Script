import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:characters/characters.dart';

typedef Stroke = List<Offset>;
typedef Glyph = List<Stroke>;
typedef Profile = Map<String, List<Glyph>>;

const alphabet = 'абвгдеёжзийклмнопрстуфхцчшщъыьэюяАБВГДЕЁЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯabcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.,!?;:—-()«»';
const paperWidth = 165.0;
const paperHeight = 205.0;

class Paper {
  final double cell, letterHeight, lineHeight, variation;
  final bool grid, margin, connect;
  final Color ink;
  const Paper({this.cell=5, this.letterHeight=4.5, this.lineHeight=10,
    this.variation=.35, this.grid=true, this.margin=true, this.connect=true,
    this.ink=const Color(0xff263d80)});
}

class Mark {
  final String char;
  final Glyph? glyph;
  final double x,y,w,h,angle,weight;
  final bool joinPrevious;
  final double warp, phase;
  const Mark(this.char,this.glyph,this.x,this.y,this.w,this.h,this.angle,this.weight,
    {this.joinPrevious=false,this.warp=0,this.phase=0});
}

class ScriptEngine {
  final Profile profile;
  final Paper paper;
  final int seed;
  ScriptEngine(this.profile,this.paper,this.seed);
  final Map<String,List<int>> _bags={};
  final Map<String,int> _last={};

  Glyph? choose(String c,math.Random random) {
    final variants=profile[c];
    if(variants==null || variants.isEmpty) return null;
    final bag=_bags.putIfAbsent(c,()=>[]);
    if(bag.isEmpty){
      bag.addAll(List.generate(variants.length,(i)=>i)..shuffle(random));
      if(bag.length>1 && bag.last==_last[c]){
        final x=bag.removeLast(); bag.insert(0,x);
      }
    }
    final i=bag.removeLast(); _last[c]=i;
    return variants[i];
  }

  double width(String c) {
    if(c==' ') return paper.letterHeight*.55;
    final variants=profile[c];
    if(variants!=null && variants.isNotEmpty){
      final points=variants.first.expand((s)=>s);
      if(points.isNotEmpty){
        final xs=points.map((p)=>p.dx);
        return (xs.reduce(math.max)-xs.reduce(math.min)).clamp(.24,.95).toDouble()*paper.letterHeight+0.65;
      }
    }
    final tp=TextPainter(text:TextSpan(text:c,style:TextStyle(fontSize:paper.letterHeight,fontStyle:FontStyle.italic)),textDirection:TextDirection.ltr)..layout();
    return math.max(1.0,tp.width)+.4;
  }

  List<List<Mark>> layout(String input){
    _bags.clear(); _last.clear();
    final random=math.Random(seed);
    final pages=<List<Mark>>[[]];
    final left=paper.margin?20.0:10.0;
    const right=paperWidth-10;
    double x=left,y=paper.lineHeight;
    bool insideWord=false;
    void nextLine(){
      x=left; y+=paper.lineHeight; insideWord=false;
      if(y+paper.letterHeight>paperHeight-8){pages.add([]);y=paper.lineHeight;}
    }
    double noise()=>random.nextDouble()*2-1;
    for(final token in RegExp(r'\n|[^\S\n]+|[^\s]+').allMatches(input.replaceAll('\r\n','\n').replaceAll('\r','\n'))){
      final word=token.group(0)!;
      if(word=='\n'){nextLine();continue;}
      if(word.trim().isEmpty){
        if(x>left) x+=width(' ');
        continue;
      }
      final chars=word.characters;
      final total=chars.fold<double>(0,(sum,c)=>sum+width(c)*(1+.12*paper.variation));
      if(x>left && x+total>right)nextLine();
      insideWord=false;
      for(final c in chars){
        final v=paper.variation;
        final w=width(c)*(1+noise()*.10*v);
        if(x+w>right && x>left)nextLine();
        final h=paper.letterHeight*(1+noise()*.10*v);
        pages.last.add(Mark(c,choose(c,random),x,y+noise()*.6*v,w,h,noise()*.09*v,.24+noise()*.05*v,
          joinPrevious:insideWord,warp:noise()*.09*v,phase:random.nextDouble()*2*math.pi));
        insideWord=true;
        x+=w;
      }
    }
    return pages;
  }
}

/// Shared geometry for rendering both glyphs and their connecting strokes.
class GlyphGeometry {
  final Mark mark;
  final double minX, range;
  GlyphGeometry._(this.mark,this.minX,this.range);
  static GlyphGeometry? of(Mark mark){
    final points=mark.glyph?.expand((s)=>s).toList();
    if(points==null||points.isEmpty)return null;
    final min=points.map((p)=>p.dx).reduce(math.min);
    final max=points.map((p)=>p.dx).reduce(math.max);
    return GlyphGeometry._(mark,min,math.max(.15,max-min));
  }
  Offset local(Offset p){
    final t=(p.dx-minX)/range;
    final m=mark;
    return Offset(t*(m.w-.4)+math.sin(p.dy*math.pi*2+m.phase)*m.w*m.warp*.5,
      (p.dy-.8)*m.h*1.35+math.sin(t*math.pi*2+m.phase)*m.h*m.warp*.35);
  }
  Offset global(Offset p){
    final q=local(p),m=mark;
    return Offset(m.x+q.dx*math.cos(m.angle)-q.dy*math.sin(m.angle),
      m.y+q.dx*math.sin(m.angle)+q.dy*math.cos(m.angle));
  }
  List<PenAnchor> anchors({required bool entry}){
    final result=<PenAnchor>[];
    final glyph=mark.glyph!;
    for(int i=0;i<glyph.length;i++){
      final stroke=glyph[i];
      if(stroke.length<2)continue;
      final length=List.generate(stroke.length-1,(j)=>(stroke[j+1]-stroke[j]).distance).fold<double>(0,(a,b)=>a+b);
      if(length<.08)continue; // Ignore dots and very short accent strokes.
      final p=entry?stroke.first:stroke.last;
      final t=(p.dx-minX)/range;
      if(entry?t>.65:t<.35)continue;
      if(p.dy<.30||p.dy>.97)continue;
      final endpoint=global(p);
      Offset? tangent;
      final maxSteps=math.min(stroke.length-1,12);
      for(int k=1;k<=maxSteps;k++){
        final other=global(entry?stroke[k]:stroke[stroke.length-1-k]);
        final d=entry?other-endpoint:endpoint-other;
        if(d.distance>=.12){tangent=d/d.distance;break;}
      }
      if(tangent==null)continue;
      // Prefer the actual first/last long stroke, an exposed side, and a baseline endpoint.
      final side=entry?t:1-t;
      final order=entry?i:glyph.length-1-i;
      final score=side*.85+(p.dy-.72).abs()*.5+order*.035+math.max(0,-tangent.dx)*.4;
      result.add(PenAnchor(endpoint,tangent,score));
    }
    result.sort((a,b)=>a.score.compareTo(b.score));
    return result.take(5).toList();
  }
}
class PenAnchor {
  final Offset point,tangent;
  final double score;
  const PenAnchor(this.point,this.tangent,this.score);
}
class LetterJoin {
  final Offset start,control1,control2,end;
  final double weight;
  const LetterJoin(this.start,this.control1,this.control2,this.end,this.weight);
  Path get path=>Path()..moveTo(start.dx,start.dy)..cubicTo(control1.dx,control1.dy,control2.dx,control2.dy,end.dx,end.dy);
}

final _letter=RegExp(r'^[а-яёА-ЯЁa-zA-Z]
  canvas.save();
  canvas.scale(size.width/paperWidth,size.height/paperHeight);
  canvas.clipRect(const Rect.fromLTWH(0,0,paperWidth,paperHeight));
  canvas.drawColor(Colors.white,BlendMode.src);
  if(paper.grid){
    final pen=Paint()..color=const Color(0xffbad1e8)..strokeWidth=.13;
    for(double x=0;x<=paperWidth;x+=paper.cell)canvas.drawLine(Offset(x,0),Offset(x,paperHeight),pen);
    for(double y=0;y<=paperHeight;y+=paper.cell)canvas.drawLine(Offset(0,y),Offset(paperWidth,y),pen);
  }
  if(paper.grid && paper.margin)canvas.drawLine(const Offset(15,0),const Offset(15,paperHeight),Paint()..color=const Color(0xffd68c92)..strokeWidth=.22);
  // Paint bridges first so the letter strokes cover both endpoints.
  for(int i=1;i<marks.length;i++){
    final join=letterJoin(marks[i-1],marks[i],paper);
    if(join==null)continue;
    canvas.drawPath(join.path,Paint()..color=paper.ink..style=PaintingStyle.stroke..strokeWidth=join.weight..strokeCap=StrokeCap.round..strokeJoin=StrokeJoin.round);
  }
  for(final m in marks){
    canvas.save();canvas.translate(m.x,m.y);canvas.rotate(m.angle);
    if(m.glyph!=null){
      final geometry=GlyphGeometry.of(m)!;
      final pen=Paint()..color=paper.ink..style=PaintingStyle.stroke..strokeWidth=m.weight..strokeCap=StrokeCap.round..strokeJoin=StrokeJoin.round;
      Offset transform(Offset p)=>geometry.local(p);
      for(final stroke in m.glyph!){
        if(stroke.isEmpty)continue;
        final p=Path()..moveTo(transform(stroke.first).dx,transform(stroke.first).dy);
        for(int i=1;i<stroke.length;i++){
          final a=transform(stroke[i-1]),b=transform(stroke[i]);
          final mid=(a+b)/2;
          p.quadraticBezierTo(a.dx,a.dy,mid.dx,mid.dy);
        }
        final end=transform(stroke.last);p.lineTo(end.dx,end.dy);
        if(stroke.length==1){canvas.drawCircle(end,m.weight/2,Paint()..color=paper.ink);}
        else{canvas.drawPath(p,pen);}
      }
    }else{
      final tp=TextPainter(text:TextSpan(text:m.char,style:TextStyle(color:paper.ink,fontSize:m.h,fontStyle:FontStyle.italic)),textDirection:TextDirection.ltr)..layout();
      tp.paint(canvas,Offset(0,-tp.height*.8));
    }
    canvas.restore();
  }
  canvas.restore();
}

class PagePainter extends CustomPainter {
  final List<Mark> marks;
  final Paper paper;
  PagePainter(this.marks,this.paper);
  @override void paint(Canvas canvas,Size size)=>paintPaper(canvas,size,marks,paper);
  @override bool shouldRepaint(covariant PagePainter oldDelegate)=>true;
}

Future<ui.Image> rasterPage(List<Mark> marks,Paper paper,{int dpi=300}) async {
  final w=(paperWidth/25.4*dpi).round(),h=(paperHeight/25.4*dpi).round();
  final recorder=ui.PictureRecorder();
  paintPaper(Canvas(recorder),Size(w.toDouble(),h.toDouble()),marks,paper);
  final picture=recorder.endRecording();
  try{return await picture.toImage(w,h);}finally{picture.dispose();}
}

Map<String,dynamic> encodeProfile(Profile profile)=>profile.map((c,variants)=>MapEntry(c,variants.map((g)=>g.map((s)=>s.map((p)=>[p.dx,p.dy]).toList()).toList()).toList()));

Profile decodeProfile(dynamic data){
  if(data is! Map || data.length>500)throw const FormatException('Неверный профиль');
  final result=<String,List<Glyph>>{};
  for(final e in data.entries){
    if(e.key is! String || (e.key as String).characters.length!=1 || e.value is! List || (e.value as List).length>100)throw const FormatException('Неверный символ');
    final variants=<Glyph>[];
    for(final g in e.value as List){
      if(g is! List || g.isEmpty || g.length>100)throw const FormatException('Неверный образец');
      final strokes=<Stroke>[];
      for(final s in g){
        if(s is! List || s.isEmpty || s.length>5000)throw const FormatException('Неверный штрих');
        final points=<Offset>[];
        for(final p in s){
          if(p is! List || p.length!=2 || p[0] is! num || p[1] is! num)throw const FormatException('Неверная точка');
          final x=(p[0] as num).toDouble(),y=(p[1] as num).toDouble();
          if(!x.isFinite || !y.isFinite || x<0 || x>1 || y<0 || y>1)throw const FormatException('Координата вне области');
          points.add(Offset(x,y));
        }
        strokes.add(points);
      }
      variants.add(strokes);
    }
    result[e.key as String]=variants;
  }
  return result;
}
);
/// A conservative, tangent-aware cubic bridge; null means lift the pen.
LetterJoin? letterJoin(Mark left,Mark right,Paper paper){
  if(!paper.connect||!right.joinPrevious||!_letter.hasMatch(left.char)||!_letter.hasMatch(right.char))return null;
  if((right.y-left.y).abs()>1.4||right.x<=left.x)return null;
  final a=GlyphGeometry.of(left),b=GlyphGeometry.of(right);
  if(a==null||b==null)return null;
  LetterJoin? best;
  double bestScore=double.infinity;
  for(final exit in a.anchors(entry:false)){
    for(final entry in b.anchors(entry:true)){
      final delta=entry.point-exit.point;
      final h=(left.h+right.h)/2;
      if(delta.dx<.08||delta.dx>h*.64||delta.dy.abs()>h*.40||delta.distance>h*.70)continue;
      // Do not loop backwards into either letter. Preserve pen direction when safe.
      Offset direction(Offset t){
        final d=Offset(math.max(.20,t.dx),t.dy.clamp(-.85,.85).toDouble());
        return d/d.distance;
      }
      final out=direction(exit.tangent),incoming=direction(entry.tangent);
      final handle=math.min(delta.distance*.42,delta.dx*.48);
      final c1=exit.point+out*handle,c2=entry.point-incoming*handle;
      final score=exit.score+entry.score+delta.distance/h+delta.dy.abs()/h;
      if(score>=bestScore)continue;
      bestScore=score;
      best=LetterJoin(exit.point,c1,c2,entry.point,(left.weight+right.weight)*.5);
    }
  }
  return best;
}

void paintPaper(Canvas canvas, Size size, List<Mark> marks, Paper paper){
  canvas.save();
  canvas.scale(size.width/paperWidth,size.height/paperHeight);
  canvas.clipRect(const Rect.fromLTWH(0,0,paperWidth,paperHeight));
  canvas.drawColor(Colors.white,BlendMode.src);
  if(paper.grid){
    final pen=Paint()..color=const Color(0xffbad1e8)..strokeWidth=.13;
    for(double x=0;x<=paperWidth;x+=paper.cell)canvas.drawLine(Offset(x,0),Offset(x,paperHeight),pen);
    for(double y=0;y<=paperHeight;y+=paper.cell)canvas.drawLine(Offset(0,y),Offset(paperWidth,y),pen);
  }
  if(paper.grid && paper.margin)canvas.drawLine(const Offset(15,0),const Offset(15,paperHeight),Paint()..color=const Color(0xffd68c92)..strokeWidth=.22);
  for(final m in marks){
    canvas.save();canvas.translate(m.x,m.y);canvas.rotate(m.angle);
    if(m.glyph!=null){
      final all=m.glyph!.expand((s)=>s).toList();
      final minX=all.map((p)=>p.dx).reduce(math.min);
      final maxX=all.map((p)=>p.dx).reduce(math.max);
      final range=math.max(.15,maxX-minX);
      final pen=Paint()..color=paper.ink..style=PaintingStyle.stroke..strokeWidth=m.weight..strokeCap=StrokeCap.round..strokeJoin=StrokeJoin.round;
      Offset transform(Offset p)=>Offset((p.dx-minX)/range*(m.w-.4),(p.dy-.8)*m.h*1.35);
      for(final stroke in m.glyph!){
        if(stroke.isEmpty)continue;
        final p=Path()..moveTo(transform(stroke.first).dx,transform(stroke.first).dy);
        for(int i=1;i<stroke.length;i++){
          final a=transform(stroke[i-1]),b=transform(stroke[i]);
          final mid=(a+b)/2;
          p.quadraticBezierTo(a.dx,a.dy,mid.dx,mid.dy);
        }
        final end=transform(stroke.last);p.lineTo(end.dx,end.dy);
        if(stroke.length==1){canvas.drawCircle(end,m.weight/2,Paint()..color=paper.ink);}
        else{canvas.drawPath(p,pen);}
      }
    }else{
      final tp=TextPainter(text:TextSpan(text:m.char,style:TextStyle(color:paper.ink,fontSize:m.h,fontStyle:FontStyle.italic)),textDirection:TextDirection.ltr)..layout();
      tp.paint(canvas,Offset(0,-tp.height*.8));
    }
    canvas.restore();
  }
  canvas.restore();
}

class PagePainter extends CustomPainter {
  final List<Mark> marks;
  final Paper paper;
  PagePainter(this.marks,this.paper);
  @override void paint(Canvas canvas,Size size)=>paintPaper(canvas,size,marks,paper);
  @override bool shouldRepaint(covariant PagePainter oldDelegate)=>true;
}

Future<ui.Image> rasterPage(List<Mark> marks,Paper paper,{int dpi=300}) async {
  final w=(paperWidth/25.4*dpi).round(),h=(paperHeight/25.4*dpi).round();
  final recorder=ui.PictureRecorder();
  paintPaper(Canvas(recorder),Size(w.toDouble(),h.toDouble()),marks,paper);
  final picture=recorder.endRecording();
  try{return await picture.toImage(w,h);}finally{picture.dispose();}
}

Map<String,dynamic> encodeProfile(Profile profile)=>profile.map((c,variants)=>MapEntry(c,variants.map((g)=>g.map((s)=>s.map((p)=>[p.dx,p.dy]).toList()).toList()).toList()));

Profile decodeProfile(dynamic data){
  if(data is! Map || data.length>500)throw const FormatException('Неверный профиль');
  final result=<String,List<Glyph>>{};
  for(final e in data.entries){
    if(e.key is! String || (e.key as String).characters.length!=1 || e.value is! List || (e.value as List).length>100)throw const FormatException('Неверный символ');
    final variants=<Glyph>[];
    for(final g in e.value as List){
      if(g is! List || g.isEmpty || g.length>100)throw const FormatException('Неверный образец');
      final strokes=<Stroke>[];
      for(final s in g){
        if(s is! List || s.isEmpty || s.length>5000)throw const FormatException('Неверный штрих');
        final points=<Offset>[];
        for(final p in s){
          if(p is! List || p.length!=2 || p[0] is! num || p[1] is! num)throw const FormatException('Неверная точка');
          final x=(p[0] as num).toDouble(),y=(p[1] as num).toDouble();
          if(!x.isFinite || !y.isFinite || x<0 || x>1 || y<0 || y>1)throw const FormatException('Координата вне области');
          points.add(Offset(x,y));
        }
        strokes.add(points);
      }
      variants.add(strokes);
    }
    result[e.key as String]=variants;
  }
  return result;
}
