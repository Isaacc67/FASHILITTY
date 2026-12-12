import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/technician.dart';
import 'technician_repository.dart';

class SupabaseTechnicianRepository implements TechnicianRepository {
  const SupabaseTechnicianRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<List<Technician>> fetchTechnicians() => _request(() async {
    final rows = await _client
        .from('technicians')
        .select(
          'id, staff_id, full_name, phone, specialty, is_available, active',
        )
        .order('full_name');

    return rows.map(_mapTechnician).toList();
  });

  @override
  Future<Technician> createTechnician({
    required String institutionalId,
    required String name,
    required String phone,
    required String specialty,
  }) => _request(() async {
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
  }, saving: true);

  @override
  Future<void> updateTechnician(Technician technician) => _request(() async {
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
  }, saving: true);

  Future<T> _request<T>(
    Future<T> Function() request, {
    bool saving = false,
  }) async {
    final connectionError = TechnicianRepositoryException(
      saving
          ? 'Could not confirm the technician change. Reopen the directory and check before trying again.'
          : 'Could not load technicians. Check your connection and try again.',
    );
    try {
      return await request().timeout(const Duration(seconds: 12));
    } on TimeoutException {
      throw connectionError;
    } on http.ClientException {
      throw connectionError;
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
