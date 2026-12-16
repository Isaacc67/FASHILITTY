import 'package:flutter_test/flutter_test.dart';
import 'package:tarcare/models/report_reference.dart';

void main() {
  test('report references use at least six digits', () {
    expect(formatReportReference(1001), 'FASH-001001');
    expect(formatReportReference(1234567), 'FASH-1234567');
  });

  test('existing report references are converted when loaded', () {
    expect(normalizeReportReference('TC-1001'), 'FASH-001001');
    expect(normalizeReportReference('FASH-001001'), 'FASH-001001');
  });
}
