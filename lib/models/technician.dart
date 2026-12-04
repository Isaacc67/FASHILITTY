class Technician {
  Technician({
    required this.id,
    required this.institutionalId,
    required this.name,
    required this.specialty,
    this.phone = '',
    this.isAvailable = true,
    this.isActive = true,
  });

  final String id;
  String institutionalId;
  String name;
  String specialty;
  String phone;
  bool isAvailable;
  bool isActive;

  String get assignmentLabel => '$name ($specialty)';
}
