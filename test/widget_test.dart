import 'package:flutter_test/flutter_test.dart';
import 'package:tarcare/main.dart';

void main() {
  testWidgets('shows TARCare reporter dashboard', (tester) async {
    await tester.pumpWidget(const TarCareApp());
    expect(find.text('TARCare'), findsOneWidget);
    expect(find.text('Create report'), findsOneWidget);
  });
}
