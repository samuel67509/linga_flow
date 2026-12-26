import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Minimal auth state for the login / signup flow.
///
/// Persists a signed-in flag and a display name. Replace the stub
/// `signIn` / `signUp` bodies with real calls to your backend later —
/// the rest of the app only depends on `isAuthenticated` and
/// `displayName`.
class AuthService extends ChangeNotifier {
  static const String _keySignedIn = 'auth_signed_in';
  static const String _keyName = 'auth_name';

  bool _isAuthenticated = false;
  String? _displayName;

  bool get isAuthenticated => _isAuthenticated;
  String? get displayName => _displayName;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _isAuthenticated = prefs.getBool(_keySignedIn) ?? false;
      _displayName = prefs.getString(_keyName);
    } catch (e) {
      debugPrint('AuthService load error: $e');
    }
    notifyListeners();
  }

  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    // TODO: call your real sign-in endpoint.
    await Future.delayed(const Duration(milliseconds: 400));
    _isAuthenticated = true;
    _displayName = email.split('@').first;
    await _persist();
    notifyListeners();
  }

  Future<void> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    // TODO: call your real sign-up endpoint.
    await Future.delayed(const Duration(milliseconds: 400));
    _isAuthenticated = true;
    _displayName = name;
    await _persist();
    notifyListeners();
  }

  Future<void> signOut() async {
    _isAuthenticated = false;
    _displayName = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_keySignedIn);
      await prefs.remove(_keyName);
    } catch (e) {
      debugPrint('AuthService signOut error: $e');
    }
    notifyListeners();
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keySignedIn, _isAuthenticated);
      if (_displayName != null) {
        await prefs.setString(_keyName, _displayName!);
      }
    } catch (e) {
      debugPrint('AuthService persist error: $e');
    }
  }
}