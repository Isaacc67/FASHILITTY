class Technician {
  Technician({
    required this.id,
    required this.institutionalId,
    required this.name,
    required this.specialty,
    this.isAvailable = true,
  });

  final String id;
  final String institutionalId;
  final String name;
  String specialty;
  bool isAvailable;

  String get assignmentLabel => '$name ($specialty)';
}
