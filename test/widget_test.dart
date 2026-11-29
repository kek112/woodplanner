import 'package:flutter_test/flutter_test.dart';
import 'package:woodplanner/app.dart';

void main() {
  testWidgets('zeigt die Startseite Projekte', (tester) async {
    await tester.pumpWidget(const WoodplannerApp());
    expect(find.text('Projekte'), findsOneWidget);
  });
}
