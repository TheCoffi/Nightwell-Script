import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nightwell_script/main.dart';

void main() {
  testWidgets('opens the editor with a local profile', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const ScriptApp());
    await tester.pumpAndSettle();
    expect(find.text('Nightwell Script'), findsOneWidget);
    expect(find.text('Экспорт PDF'), findsOneWidget);
    expect(find.text('Почерк'), findsOneWidget);
  });
}
