import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/technician.dart';
import 'technician_repository.dart';

class SupabaseTechnicianRepository implements TechnicianRepository {
  const SupabaseTechnicianRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<List<Technician>> fetchTechnicians() async {
    try {
      final rows = await _client
          .from('technicians')
          .select(
            'id, staff_id, full_name, phone, specialty, is_available, active',
          )
          .order('full_name');

      return rows.map(_mapTechnician).toList();
    } on PostgrestException catch (error) {
      throw TechnicianRepositoryException(error.message);
    }
  }

  @override
  Future<Technician> createTechnician({
    required String institutionalId,
    required String name,
    required String phone,
    required String specialty,
  }) async {
    try {
      final row = await _client
          .from('technicians')
          .insert({
            'staff_id': institutionalId.trim().toUpperCase(),
            'full_name': name.trim().toUpperCase(),
            'phone': phone.trim(),
            'specialty': specialty.trim(),
          })
          .select(
            'id, staff_id, full_name, phone, specialty, is_available, active',
          )
          .single();
      return _mapTechnician(row);
    } on PostgrestException catch (error) {
      throw TechnicianRepositoryException(error.message);
    }
  }

  @override
  Future<void> updateTechnician(Technician technician) async {
    try {
      await _client
          .from('technicians')
          .update({
            'staff_id': technician.institutionalId.trim().toUpperCase(),
            'full_name': technician.name.trim().toUpperCase(),
            'phone': technician.phone.trim(),
            'specialty': technician.specialty,
            'is_available': technician.isAvailable,
            'active': technician.isActive,
          })
          .eq('id', technician.id);
    } on PostgrestException catch (error) {
      throw TechnicianRepositoryException(error.message);
    }
  }

  Technician _mapTechnician(Map<String, dynamic> row) {
    return Technician(
      id: row['id'] as String,
      institutionalId: row['staff_id'] as String,
      name: row['full_name'] as String,
      phone: row['phone'] as String? ?? '',
      specialty: row['specialty'] as String? ?? 'General',
      isAvailable: row['is_available'] as bool? ?? true,
      isActive: row['active'] as bool? ?? true,
    );
  }
}
