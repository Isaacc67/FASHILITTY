import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tarcare/main.dart';

void main() {
  testWidgets('shows TARCare role selection screen', (tester) async {
    await tester.pumpWidget(const TarCareApp());

    expect(find.text('TARCare'), findsWidgets);
    expect(find.text('Reporter'), findsOneWidget);
    expect(find.text('Administrator'), findsOneWidget);
  });

  testWidgets('opens reporter dashboard', (tester) async {
    await tester.pumpWidget(const TarCareApp());

    await tester.tap(find.text('Reporter'));
    await tester.pumpAndSettle();

    expect(find.text('Reporter Dashboard'), findsOneWidget);
    expect(find.text('My Reports'), findsOneWidget);
  });

  testWidgets('administrator can view and add technicians', (tester) async {
    await tester.pumpWidget(const TarCareApp());

    await tester.tap(find.text('Administrator'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Manage Technicians'));
    await tester.pumpAndSettle();

    expect(find.text('Aiman'), findsOneWidget);
    expect(find.text('Farah'), findsOneWidget);
    expect(find.text('Kumar'), findsOneWidget);

    await tester.tap(find.text('Add Technician'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'Lina');
    await tester.enterText(find.byType(TextField).at(1), 'IT Support');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pumpAndSettle();

    expect(find.text('Lina'), findsOneWidget);
    expect(find.text('Specialty: IT Support'), findsOneWidget);
  });

  testWidgets('validates an empty maintenance report', (tester) async {
    await tester.pumpWidget(const TarCareApp());
    await tester.tap(find.text('Reporter'));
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
    await tester.tap(find.text('Reporter'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New Report'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).at(0), reportTitle);
    await tester.tap(find.byType(DropdownButtonFormField<String>).at(0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('K105').last);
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
    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Administrator'));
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

    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reporter'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(reportTitle));
    await tester.pumpAndSettle();

    expect(find.text('Status: In Progress'), findsOneWidget);
    expect(find.text('Maintenance work started'), findsOneWidget);
  });
}
