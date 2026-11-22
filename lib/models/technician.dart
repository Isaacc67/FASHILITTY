class Technician {
  Technician({
    required this.name,
    required this.specialty,
    this.isAvailable = true,
  });

  String name;
  String specialty;
  bool isAvailable;

  String get assignmentLabel => '$name ($specialty)';

  Technician copy() {
    return Technician(
      name: name,
      specialty: specialty,
      isAvailable: isAvailable,
    );
  }
}
