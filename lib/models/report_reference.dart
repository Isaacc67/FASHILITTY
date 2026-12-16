String formatReportReference(int number) =>
    'FASH-${number.toString().padLeft(6, '0')}';

String normalizeReportReference(String reference) {
  if (!reference.startsWith('TC-')) return reference;
  final number = int.tryParse(reference.substring(3));
  return number == null ? reference : formatReportReference(number);
}
