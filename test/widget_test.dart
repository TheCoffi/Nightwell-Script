import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nightwell_script/main.dart';

void main() {
  testWidgets('opens the editor with a local profile', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const ScriptApp());
    await tester.pumpAndSettle();
    expect(find.text('Nightwell Script'), findsOneWidget);
    expect(find.text('Редактор'), findsWidgets);
    expect(find.text('Почерк'), findsOneWidget);
  });
  for(final platform in [TargetPlatform.android,TargetPlatform.iOS]){
    testWidgets('keyboard shelf dismisses editor focus on $platform',(tester)async{
      debugDefaultTargetPlatformOverride=platform;
      addTearDown(()=>debugDefaultTargetPlatformOverride=null);
      addTearDown(tester.view.resetViewInsets);
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(const ScriptApp());
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField));
      await tester.pump();
      tester.view.viewInsets=const FakeViewPadding(bottom:250);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('hideKeyboard')),findsOneWidget);
      await tester.tap(find.byKey(const Key('hideKeyboard')));
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(find.byType(TextField)).focusNode!.hasFocus,isFalse);
      expect(find.byKey(const Key('hideKeyboard')),findsNothing);
    });
  }
}
