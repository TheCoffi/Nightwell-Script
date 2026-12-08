import 'dart:ui' as ui;
import 'package:flutter/material.dart';

const _background=Color(0xff09090b);
const _panel=Color(0xff18181c);
const _muted=Color(0xff99999f);

ThemeData nightwellTheme(){
  final scheme=ColorScheme.fromSeed(seedColor:Colors.white,brightness:Brightness.dark).copyWith(
    primary:Colors.white,onPrimary:Colors.black,secondary:const Color(0xffc7c7cc),
    onSecondary:Colors.black,surface:_panel,onSurface:Colors.white,
    onSurfaceVariant:_muted,outline:const Color(0xff45454b),
    surfaceTint:Colors.transparent);
  final radius=RoundedRectangleBorder(borderRadius:BorderRadius.circular(18));
  return ThemeData(
    useMaterial3:true,colorScheme:scheme,scaffoldBackgroundColor:_background,
    canvasColor:_background,splashFactory:InkRipple.splashFactory,
    appBarTheme:const AppBarTheme(backgroundColor:_background,surfaceTintColor:Colors.transparent,elevation:0,centerTitle:false,toolbarHeight:70),
    textTheme:const TextTheme(
      headlineSmall:TextStyle(fontSize:25,fontWeight:FontWeight.w700,letterSpacing:-.7),
      titleMedium:TextStyle(fontSize:16,fontWeight:FontWeight.w600,letterSpacing:-.2),
      bodyMedium:TextStyle(fontSize:14,height:1.35),
    ),
    cardTheme:CardThemeData(color:_panel,elevation:0,margin:const EdgeInsets.only(bottom:14),shape:radius),
    dialogTheme:DialogThemeData(backgroundColor:_panel,surfaceTintColor:Colors.transparent,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(28))),
    inputDecorationTheme:InputDecorationTheme(
      filled:true,fillColor:const Color(0xff0f0f12),contentPadding:const EdgeInsets.all(15),
      border:OutlineInputBorder(borderRadius:BorderRadius.circular(16),borderSide:BorderSide.none),
      enabledBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(16),borderSide:BorderSide.none),
      focusedBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(16),borderSide:const BorderSide(color:Color(0xff6a6a72))),
      hintStyle:const TextStyle(color:_muted),
    ),
    filledButtonTheme:FilledButtonThemeData(style:FilledButton.styleFrom(shape:radius,minimumSize:const Size(0,48),padding:const EdgeInsets.symmetric(horizontal:16,vertical:12))),
    outlinedButtonTheme:OutlinedButtonThemeData(style:OutlinedButton.styleFrom(foregroundColor:Colors.white,backgroundColor:_panel,side:BorderSide.none,shape:radius,minimumSize:const Size(0,48),padding:const EdgeInsets.symmetric(horizontal:16,vertical:12))),
    switchTheme:SwitchThemeData(
      thumbColor:WidgetStateProperty.resolveWith((states)=>states.contains(WidgetState.selected)?Colors.black:Colors.white60),
      trackColor:WidgetStateProperty.resolveWith((states)=>states.contains(WidgetState.selected)?Colors.white:const Color(0xff303037)),
      trackOutlineColor:const WidgetStatePropertyAll(Colors.transparent),
    ),
    sliderTheme:const SliderThemeData(activeTrackColor:Colors.white,inactiveTrackColor:Color(0xff36363b),thumbColor:Colors.white,trackHeight:3),
    snackBarTheme:SnackBarThemeData(behavior:SnackBarBehavior.floating,backgroundColor:const Color(0xff29292f),contentTextStyle:const TextStyle(color:Colors.white),shape:radius),
  );
}

class NightwellBackground extends StatelessWidget{
  final Widget child;
  const NightwellBackground({super.key,required this.child});
  @override Widget build(BuildContext context)=>DecoratedBox(
    decoration:const BoxDecoration(gradient:RadialGradient(center:Alignment(0,-1),radius:1.5,colors:[Color(0xff202027),_background],stops:[0,1])),
    child:child);
}
class NightwellHeading extends StatelessWidget{
  final String title,subtitle;
  const NightwellHeading({super.key,required this.title,required this.subtitle});
  @override Widget build(BuildContext context)=>Padding(padding:const EdgeInsets.only(bottom:12),child:Column(
    crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text(title,style:Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height:3),Text(subtitle,style:const TextStyle(color:_muted,fontSize:13)),
    ]));
}
class NightwellPanel extends StatelessWidget{
  final Widget child;
  const NightwellPanel({super.key,required this.child});
  @override Widget build(BuildContext context)=>Material(
    color:const Color(0xe619191d),
    borderRadius:BorderRadius.circular(24),
    clipBehavior:Clip.antiAlias,
    child:Padding(padding:const EdgeInsets.all(16),child:child));
}
class NightwellNavigation extends StatelessWidget{
  final int index;
  final ValueChanged<int> onChanged;
  const NightwellNavigation({super.key,required this.index,required this.onChanged});
  @override Widget build(BuildContext context)=>Center(
    heightFactor:1,
    child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:480),child:ClipRRect(
      borderRadius:BorderRadius.circular(30),child:BackdropFilter(filter:ui.ImageFilter.blur(sigmaX:18,sigmaY:18),
      child:DecoratedBox(decoration:BoxDecoration(color:const Color(0xd925252a),borderRadius:BorderRadius.circular(30),border:Border.all(color:Colors.white12,width:.7)),child:Padding(
        padding:const EdgeInsets.all(5),child:Row(children:List.generate(3,(i){
          const icons=[Icons.edit_note_rounded,Icons.description_outlined,Icons.gesture_rounded];
          const labels=['Редактор','Страницы','Почерк'];
          final selected=i==index;
          return Expanded(child:Semantics(selected:selected,button:true,child:Material(color:Colors.transparent,child:InkWell(
            borderRadius:BorderRadius.circular(24),onTap:()=>onChanged(i),
            child:AnimatedContainer(duration:const Duration(milliseconds:220),curve:Curves.easeOutCubic,
              padding:const EdgeInsets.symmetric(vertical:9),
              decoration:BoxDecoration(color:selected?Colors.white.withValues(alpha:.11):Colors.transparent,borderRadius:BorderRadius.circular(24)),
              child:Column(mainAxisSize:MainAxisSize.min,children:[
                Icon(icons[i],size:25,color:selected?Colors.white:Colors.white54),
                const SizedBox(height:3),
                Text(labels[i],style:TextStyle(fontSize:11,fontWeight:selected?FontWeight.w600:FontWeight.w400,color:selected?Colors.white:Colors.white54)),
              ]))))));
        }))))))));
}
class KeyboardShelf extends StatelessWidget{
  final VoidCallback onDismiss;
  const KeyboardShelf({super.key,required this.onDismiss});
  @override Widget build(BuildContext context)=>Material(
    color:const Color(0xff202024),
    child:Padding(padding:const EdgeInsets.fromLTRB(14,3,14,3),child:Row(children:[
      const Icon(Icons.keyboard_alt_outlined,color:Colors.white54,size:19),
      const SizedBox(width:8),
      const Expanded(child:Text('Ввод текста',style:TextStyle(color:Colors.white60,fontSize:12))),
      TextButton.icon(key:const Key('hideKeyboard'),onPressed:onDismiss,
        icon:const Icon(Icons.keyboard_hide_rounded,size:21),
        label:const Text('Свернуть'),style:TextButton.styleFrom(foregroundColor:Colors.white,minimumSize:const Size(48,44))),
    ])));
}
