import 'package:flutter_test/flutter_test.dart';
import 'package:lafzio/main.dart';

void main() {
  testWidgets('Danger module test screen renders', (WidgetTester tester) async {
    await tester.pumpWidget(const DangerModuleTestApp());
    expect(find.text('Lafzio • Surround Sound Monitor'), findsOneWidget);
  });
}