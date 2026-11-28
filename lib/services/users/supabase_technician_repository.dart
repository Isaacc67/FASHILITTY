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
          .from('profiles')
          .select(
            'id, institutional_id, full_name, '
            'technician_details(specialty, is_available)',
          )
          .eq('role', 'technician')
          .order('full_name');

      return rows.map(_mapTechnician).toList();
    } on PostgrestException catch (error) {
      throw TechnicianRepositoryException(error.message);
    }
  }

  @override
  Future<void> updateTechnician(Technician technician) async {
    try {
      await _client
          .from('technician_details')
          .update({
            'specialty': technician.specialty,
            'is_available': technician.isAvailable,
          })
          .eq('user_id', technician.id);
    } on PostgrestException catch (error) {
      throw TechnicianRepositoryException(error.message);
    }
  }

  Technician _mapTechnician(Map<String, dynamic> row) {
    final rawDetails = row['technician_details'];
    final details = switch (rawDetails) {
      Map<String, dynamic>() => rawDetails,
      List() when rawDetails.isNotEmpty => Map<String, dynamic>.from(
        rawDetails.first as Map,
      ),
      _ => <String, dynamic>{},
    };

    return Technician(
      id: row['id'] as String,
      institutionalId: row['institutional_id'] as String,
      name: row['full_name'] as String,
      specialty: details['specialty'] as String? ?? 'General',
      isAvailable: details['is_available'] as bool? ?? true,
    );
  }
}
