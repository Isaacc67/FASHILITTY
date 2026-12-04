import '../../models/technician.dart';

abstract interface class TechnicianRepository {
  Future<List<Technician>> fetchTechnicians();

  Future<Technician> createTechnician({
    required String institutionalId,
    required String name,
    required String phone,
    required String specialty,
  });

  Future<void> updateTechnician(Technician technician);
}

class TechnicianRepositoryException implements Exception {
  const TechnicianRepositoryException(this.message);

  final String message;

  @override
  String toString() => message;
}
