import 'package:flutter_test/flutter_test.dart';
import 'package:loan_flow/main.dart';

void main() {
  testWidgets('LoanFlow inicia correctamente', (WidgetTester tester) async {
    await tester.pumpWidget(const LoanFlowApp());
    expect(find.text('LoanFlow'), findsOneWidget);
  });
}