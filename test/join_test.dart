import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:nightwell_script/engine.dart';

void main(){
  TestWidgetsFlutterBinding.ensureInitialized();
  final g=<Stroke>[[const Offset(.1,.8),const Offset(.3,.4),const Offset(.6,.4),const Offset(.7,.8),const Offset(.9,.72)]];
  Mark mark(String c,double x,{double y=10,bool join=true,Glyph? glyph})=>Mark(c,glyph??g,x,y,4,4.5,0,.24,joinPrevious:join);
  test('joins actual endpoints using a forward cubic',(){
    final left=mark('а',10),right=mark('м',14);
    final j=letterJoin(left,right,const Paper());
    expect(j,isNotNull);
    expect(j!.start,GlyphGeometry.of(left)!.global(g.last.last));
    expect(j.end,GlyphGeometry.of(right)!.global(g.first.first));
    expect(j.control1.dx,greaterThanOrEqualTo(j.start.dx));
    expect(j.control2.dx,lessThanOrEqualTo(j.end.dx));
  });
  test('does not cross spaces, punctuation, rows or disabled settings',(){
    final left=mark('а',10);
    expect(letterJoin(left,mark('м',14,join:false),const Paper()),isNull);
    expect(letterJoin(left,mark('.',14),const Paper()),isNull);
    expect(letterJoin(left,mark('м',14,y:20),const Paper()),isNull);
    expect(letterJoin(left,mark('м',14),const Paper(connect:false)),isNull);
    expect(letterJoin(left,mark('м',40),const Paper()),isNull);
  });
  test('layout flags only characters inside a word',(){
    final p=<String,List<Glyph>>{'а':[g],'м':[g]};
    final marks=ScriptEngine(p,const Paper(),42).layout('ам ам\nам').expand((p)=>p).toList();
    expect(marks.map((m)=>m.joinPrevious),[false,true,false,true,false,true]);
  });
  test('ignores a detached dot when identifying pen endpoints',(){
    final withDot=<Stroke>[...g,[const Offset(.5,.1)]];
    final left=mark('й',10,glyph:withDot),right=mark('м',14);
    final j=letterJoin(left,right,const Paper());
    expect(j,isNotNull);
    expect(j!.start,GlyphGeometry.of(left)!.global(g.last.last));
  });
}
