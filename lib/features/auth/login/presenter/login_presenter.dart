import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../view/login_view.dart';

class LoginPresenter {
  final LoginViewContract _view;
  final SupabaseClient _supabase = Supabase.instance.client;

  LoginPresenter(this._view);

  // Versi uji coba: cukup username. Kalau belum ada, otomatis didaftarkan.
  Future<void> performLogin({
    required String role,
    required String identifier,
  }) async {
    if (identifier.isEmpty) {
      _view.onLoginError("Username tidak boleh kosong!");
      return;
    }

    _view.showLoading();
    try {
      final table = role == 'Staff' ? 'staff' : 'clients';
      final username = identifier.toLowerCase();
      final displayName =
          identifier[0].toUpperCase() + identifier.substring(1);

      // Klien dicari dari nama yang dibuat Staff, Staff dari username.
      final found = await _supabase
          .from(table)
          .select('id, name')
          .ilike(role == 'Klien' ? 'name' : 'username', identifier)
          .limit(1);

      // Akun klien hanya boleh dibuat oleh Staff
      if (role == 'Klien' && found.isEmpty) {
        _view.hideLoading();
        _view.onLoginError("Klien belum terdaftar. Minta Staff menambahkan dulu.");
        return;
      }

      final user = found.isNotEmpty
          ? found.first
          : await _supabase
              .from(table)
              .insert({
                'name': displayName,
                'username': username,
                'password': '-', // hanya pengisi kolom, tidak dipakai
              })
              .select('id, name')
              .single();

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user_id', user['id'].toString());
      await prefs.setString('user_name', user['name'] ?? displayName);
      await prefs.setString('user_role', role);

      _view.hideLoading();
      _view.onLoginSuccess(role);
    } catch (e) {
      _view.hideLoading();
      _view.onLoginError(e.toString());
    }
  }
}