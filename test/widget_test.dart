import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tarcare/main.dart';

void main() {
  testWidgets('shows TARCare role selection screen', (tester) async {
    await tester.pumpWidget(const TarCareApp());

    expect(find.text('TARCare'), findsOneWidget);
    expect(find.text('Continue as Reporter'), findsOneWidget);
    expect(find.text('Continue as Administrator'), findsOneWidget);
  });

  testWidgets('opens reporter dashboard', (tester) async {
    await tester.pumpWidget(const TarCareApp());

    await tester.tap(find.text('Continue as Reporter'));
    await tester.pumpAndSettle();

    expect(find.text('Reporter Dashboard'), findsOneWidget);
    expect(find.text('My Reports'), findsOneWidget);
  });

  testWidgets('validates an empty maintenance report', (tester) async {
    await tester.pumpWidget(const TarCareApp());
    await tester.tap(find.text('Continue as Reporter'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New Report'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Submit Report'));
    await tester.tap(find.text('Submit Report'));
    await tester.pump();

    expect(find.text('Please enter a problem title.'), findsOneWidget);
    expect(find.text('Please select a location.'), findsOneWidget);
    expect(find.text('Please select a category.'), findsOneWidget);
    expect(find.text('Please describe the problem.'), findsOneWidget);
  });

  testWidgets('shares a report update between reporter and administrator', (
    tester,
  ) async {
    const reportTitle = 'Library ceiling light';

    await tester.pumpWidget(const TarCareApp());
    await tester.tap(find.text('Continue as Reporter'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New Report'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).at(0), reportTitle);
    await tester.tap(find.byType(DropdownButtonFormField<String>).at(0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Library - Level 2').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>).at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Electrical').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'The ceiling light is flickering continuously.',
    );
    await tester.ensureVisible(find.text('Submit Report'));
    await tester.tap(find.text('Submit Report'));
    await tester.pumpAndSettle();

    expect(find.text(reportTitle), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue as Administrator'));
    await tester.pumpAndSettle();

    expect(find.text(reportTitle), findsOneWidget);
    await tester.tap(find.text(reportTitle));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>).at(2));
    await tester.pumpAndSettle();
    await tester.tap(find.text('In Progress').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue as Reporter'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(reportTitle));
    await tester.pumpAndSettle();

    expect(find.text('Status: In Progress'), findsOneWidget);
    expect(find.text('Maintenance work started'), findsOneWidget);
  });
}
