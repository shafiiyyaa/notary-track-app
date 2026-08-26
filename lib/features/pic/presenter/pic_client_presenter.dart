import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../model/pic_client_model.dart';
import '../view/pic_client_view.dart';

class PicClientPresenter {
  final PicClientViewContract _view;
  final SupabaseClient _supabase = Supabase.instance.client;

  PicClientPresenter(this._view);

  // ================= STAFF / PIC =================

  Future<void> fetchStaffList() async {
    _view.showLoading();
    try {
      final staffData = await _supabase
          .from('staff')
          .select('id, name, username, password')
          .order('name');
      final staffList = List<Map<String, dynamic>>.from(staffData);

      // ⚡ AMBIL DOKUMEN + RELASI TAHAPAN (document_process_details)
      final docData = await _supabase
          .from('documents')
          .select('staff_id, document_process_details(id)');
      final docs = List<Map<String, dynamic>>.from(docData);

      final jobCounts = <String, int>{};
      final processCounts = <String, int>{};

      for (final d in docs) {
        final sid = d['staff_id']?.toString();
        if (sid != null) {
          jobCounts[sid] = (jobCounts[sid] ?? 0) + 1;
          
          // Hitung jumlah tahapan
          final processList = d['document_process_details'] as List?;
          if (processList != null) {
            processCounts[sid] = (processCounts[sid] ?? 0) + processList.length;
          }
        }
      }

      final result = staffList.map((s) {
        final id = s['id'].toString();
        return StaffModel(
          id: id,
          name: s['name'] ?? '',
          username: s['username'] ?? '',
          password: s['password'] ?? '',
          jobCount: jobCounts[id] ?? 0,
          processCount: processCounts[id] ?? 0, // ⚡ KIRIM HITUNGAN TAHAPAN
        );
      }).toList();

      _view.hideLoading();
      _view.onStaffLoaded(result);
    } catch (e) {
      debugPrint('ERROR FETCH STAFF: $e');
      _view.hideLoading();
      _view.onError(e.toString());
    }
  }

  Future<void> addStaff({
    required String name,
    required String username,
    required String password,
  }) async {
    if (name.trim().isEmpty || username.trim().isEmpty) {
      _view.onError('Nama dan username tidak boleh kosong');
      return;
    }
    if (password.length < 6) {
      _view.onError('Password minimal 6 karakter');
      return;
    }
    _view.showLoading();
    try {
      await _supabase.from('staff').insert({
        'name': name.trim(),
        'username': username.trim(),
        'password': password,
      });
      _view.hideLoading();
      _view.onActionSuccess('Staff berhasil ditambahkan');
      fetchStaffList();
    } catch (e) {
      debugPrint('ERROR ADD STAFF: $e');
      _view.hideLoading();
      _view.onError('Gagal menambah Staff: ${e.toString()}');
    }
  }

  Future<void> updateStaff({
    required String id,
    required String name,
    required String username,
    required String password,
  }) async {
    if (name.trim().isEmpty || username.trim().isEmpty) {
      _view.onError('Nama dan username tidak boleh kosong');
      return;
    }
    if (password.length < 6) {
      _view.onError('Password minimal 6 karakter');
      return;
    }
    _view.showLoading();
    try {
      await _supabase.from('staff').update({
        'name': name.trim(),
        'username': username.trim(),
        'password': password,
      }).eq('id', id);
      
      _view.hideLoading();
      _view.onActionSuccess('Staff berhasil diubah');
      fetchStaffList();
    } catch (e) {
      debugPrint('ERROR UPDATE STAFF: $e');
      _view.hideLoading();
      _view.onError('Gagal mengubah Staff: ${e.toString()}');
    }
  }

  Future<void> deleteStaff(String id) async {
    _view.showLoading();
    try {
      await _supabase.from('staff').delete().eq('id', id);
      _view.hideLoading();
      _view.onActionSuccess('Staff berhasil dihapus');
      fetchStaffList();
    } catch (e) {
      debugPrint('ERROR DELETE STAFF: $e');
      _view.hideLoading();
      final msg = e.toString().contains('foreign key') ||
              e.toString().contains('violates')
          ? 'Staff ini masih dipakai di salah satu dokumen, tidak bisa dihapus.'
          : 'Gagal menghapus Staff: ${e.toString()}';
      _view.onError(msg);
    }
  }

  // ================= KLIEN =================

  Future<void> fetchClients() async {
    _view.showLoading();
    try {
      final clientData = await _supabase
          .from('clients')
          .select('id, name, username, password')
          .order('name');
      final clientList = List<Map<String, dynamic>>.from(clientData);

      // ⚡ AMBIL DOKUMEN + RELASI TAHAPAN
      final docData = await _supabase
          .from('documents')
          .select('client_id, document_process_details(id)');
      final docs = List<Map<String, dynamic>>.from(docData);

      final jobCounts = <String, int>{};
      final processCounts = <String, int>{};

      for (final d in docs) {
        final cid = d['client_id']?.toString();
        if (cid != null) {
          jobCounts[cid] = (jobCounts[cid] ?? 0) + 1;
          
          final processList = d['document_process_details'] as List?;
          if (processList != null) {
            processCounts[cid] = (processCounts[cid] ?? 0) + processList.length;
          }
        }
      }

      final result = clientList.map((c) {
        final id = c['id'].toString();
        return ClientModel(
          id: id,
          name: c['name'] ?? '',
          username: c['username'] ?? '',
          password: c['password'] ?? '',
          jobCount: jobCounts[id] ?? 0,
          processCount: processCounts[id] ?? 0, // ⚡ KIRIM HITUNGAN TAHAPAN
        );
      }).toList();

      _view.hideLoading();
      _view.onClientsLoaded(result);
    } catch (e) {
      debugPrint('ERROR FETCH CLIENTS: $e');
      _view.hideLoading();
      _view.onError(e.toString());
    }
  }

  Future<void> createClient({
    required String name,
    required String username,
    required String password,
  }) async {
    if (name.trim().isEmpty || username.trim().isEmpty) {
      _view.onError('Nama dan username tidak boleh kosong');
      return;
    }
    if (password.length < 6) {
      _view.onError('Password minimal 6 karakter');
      return;
    }
    _view.showLoading();
    try {
      await _supabase.from('clients').insert({
        'name': name.trim(),
        'username': username.trim(),
        'password': password,
      });
      _view.hideLoading();
      _view.onActionSuccess('Klien berhasil ditambahkan');
      fetchClients();
    } catch (e) {
      debugPrint('ERROR ADD CLIENT: $e');
      _view.hideLoading();
      _view.onError('Gagal menambah klien: ${e.toString()}');
    }
  }

  Future<void> deleteClient(String id) async {
    _view.showLoading();
    try {
      await _supabase.from('clients').delete().eq('id', id);
      _view.hideLoading();
      _view.onActionSuccess('Klien berhasil dihapus');
      fetchClients();
    } catch (e) {
      debugPrint('ERROR DELETE CLIENT: $e');
      _view.hideLoading();
      final msg = e.toString().contains('foreign key') ||
              e.toString().contains('violates')
          ? 'Klien ini masih dipakai di salah satu dokumen, tidak bisa dihapus.'
          : 'Gagal menghapus klien: ${e.toString()}';
      _view.onError(msg);
    }
  }
}