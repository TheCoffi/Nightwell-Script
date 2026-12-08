import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:nightwell_script/engine.dart';
void main(){
  TestWidgetsFlutterBinding.ensureInitialized();
  final a=<Stroke>[[const Offset(.1,.8),const Offset(.5,.2),const Offset(.8,.8)]];
  final b=<Stroke>[[const Offset(.2,.8),const Offset(.7,.1),const Offset(.9,.8)]];
  test('sample cycle avoids repeats and seed is reproducible',(){
    final p=<String,List<Glyph>>{'а':[a,b]};
    final engine=ScriptEngine(p,const Paper(),42);
    final marks=engine.layout('аааааа').first;
    expect(marks.length,6);
    for(var i=1;i<marks.length;i++)expect(identical(marks[i].glyph,marks[i-1].glyph),false);
    expect(engine.layout('аааааа').first.map((m)=>m.angle),marks.map((m)=>m.angle));
  });
  test('profile roundtrip',(){
    final p=<String,List<Glyph>>{'а':[a,b]};
    expect(encodeProfile(decodeProfile(encodeProfile(p))),encodeProfile(p));
    expect(()=>decodeProfile({'а':[[[[2,0]]]]}),throwsFormatException);
  });
  test('pagination and bounds',(){
    final pages=ScriptEngine({},const Paper(),42).layout(List.filled(100,'Пример текста').join('\n'));
    expect(pages.length,greaterThan(1));
    expect(pages.expand((p)=>p).every((m)=>m.x+m.w<=paperWidth-10 && m.y<paperHeight),true);
  });
}
