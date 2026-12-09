import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:splitty/main.dart';

void main() {
  testWidgets('SplittyApp renders onboarding when no profile exists',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const SplittyApp());
    await tester.pumpAndSettle();

    expect(find.text('Welcome to Splitty'), findsOneWidget);
  });
}
