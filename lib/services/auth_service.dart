import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import '../models/models.dart';
import 'drive_service.dart';

class AuthService {
  static final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: <String>[
      'email',
      'profile',
      'https://www.googleapis.com/auth/drive',
    ],
  );

  static GoogleSignIn get instance => _googleSignIn;

  static GoogleSignInAccount? _currentAccount;

  static const _keyOfficialEmail = 'official_email';
  static const _keyOfficialName = 'official_name';
  static const _keyOfficialPhoto = 'official_photo';
  static const _keyPersonalEmail = 'personal_email';
  static const _keyPersonalName = 'personal_name';
  static const _keyPersonalPhoto = 'personal_photo';

  static String _describeAuthError(Object error) {
    if (error is PlatformException) {
      final details = '${error.code} ${error.message ?? ''} ${error.details ?? ''}';
      if (details.contains('ApiException: 10') ||
          details.contains('DEVELOPER_ERROR')) {
        return 'Google Sign-In configuration mismatch (ApiException 10). '
            'Add this build\'s SHA-1 fingerprint in Firebase Console and update google-services.json.';
      }
      if (details.contains('network_error') || details.contains('ApiException: 7')) {
        return 'Network error during Google Sign-In. Check your internet connection.';
      }
      if (error.message != null && error.message!.trim().isNotEmpty) {
        return 'Google Sign-In failed: ${error.message}';
      }
    }
    return 'Google Sign-In failed: ${error.toString().replaceAll('Exception: ', '')}';
  }

  static bool _isCancellation(Object error) {
    if (error is PlatformException) {
      final code = error.code.toLowerCase();
      final msg = (error.message ?? '').toLowerCase();
      return code.contains('cancel') ||
          msg.contains('sign_in_canceled') ||
          msg.contains('12501');
    }
    return false;
  }

  // ── Get or pick a Google account without mutating Personal/Official prefs ──
  static Future<GoogleSignInAccount?> ensureGoogleAccount({
    bool forceAccountPicker = false,
  }) async {
    try {
      if (!forceAccountPicker) {
        final existing = _currentAccount ?? _googleSignIn.currentUser;
        if (existing != null) {
          _currentAccount = existing;
          return existing;
        }
        final silent = await _googleSignIn.signInSilently();
        if (silent != null) {
          _currentAccount = silent;
          return silent;
        }
      } else {
        await _googleSignIn.signOut();
      }

      final account = await _googleSignIn.signIn();
      if (account == null) return null;
      _currentAccount = account;
      return account;
    } catch (e) {
      if (_isCancellation(e)) return null;
      throw Exception(_describeAuthError(e));
    }
  }

  // ── Sign in — shows Google account picker ──────────────────────────────────
  static Future<AppUser?> signIn(
    AppMode mode, {
    bool forceAccountPicker = true,
  }) async {
    final account =
        await ensureGoogleAccount(forceAccountPicker: forceAccountPicker);
    if (account == null) return null;

    final user = AppUser(
      name: account.displayName ?? 'User',
      email: account.email,
      photoUrl: account.photoUrl,
      mode: mode,
    );
    await _saveUser(user);
    return user;
  }

  // ── Silent sign-in for a specific email ────────────────────────────────────
  static Future<bool> signInSilentlyForEmail(String email) async {
    try {
      final target = email.toLowerCase();
      final existing = _currentAccount ?? _googleSignIn.currentUser;
      if (existing != null && existing.email.toLowerCase() == target) {
        _currentAccount = existing;
        return true;
      }

      final account = await _googleSignIn.signInSilently();
      if (account != null && account.email.toLowerCase() == target) {
        _currentAccount = account;
        return true;
      }

      return false;
    } catch (_) {
      return false;
    }
  }

  // ── Force sign-in with picker ──────────────────────────────────────────────
  static Future<AppUser?> forceSignIn(String email, AppMode mode) async {
    return signIn(mode, forceAccountPicker: true);
  }

  // ── Get authenticated HTTP client for Drive API ─────────────────────────────
  static Future<dynamic> authenticatedClient() async {
    _currentAccount ??= _googleSignIn.currentUser;

    if (_currentAccount == null) {
      final silent = await _googleSignIn.signInSilently();
      _currentAccount = silent;
    }

    if (_currentAccount == null) {
      throw Exception('No Google account signed in');
    }

    return await _googleSignIn.authenticatedClient();
  }

  // ── Get saved user from SharedPreferences ─────────────────────────────────
  static Future<AppUser?> getSavedUser(AppMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    final email = mode == AppMode.official
        ? prefs.getString(_keyOfficialEmail)
        : prefs.getString(_keyPersonalEmail);
    final name = mode == AppMode.official
        ? prefs.getString(_keyOfficialName)
        : prefs.getString(_keyPersonalName);
    final photo = mode == AppMode.official
        ? prefs.getString(_keyOfficialPhoto)
        : prefs.getString(_keyPersonalPhoto);
    if (email == null || name == null) return null;
    return AppUser(
      name: name,
      email: email,
      photoUrl: photo,
      mode: mode,
    );
  }

  // ── Save user to SharedPreferences ────────────────────────────────────────
  static Future<void> _saveUser(AppUser user) async {
    final prefs = await SharedPreferences.getInstance();
    if (user.mode == AppMode.official) {
      await prefs.setString(_keyOfficialEmail, user.email);
      await prefs.setString(_keyOfficialName, user.name);
      if (user.photoUrl != null) {
        await prefs.setString(_keyOfficialPhoto, user.photoUrl!);
      }
    } else {
      await prefs.setString(_keyPersonalEmail, user.email);
      await prefs.setString(_keyPersonalName, user.name);
      if (user.photoUrl != null) {
        await prefs.setString(_keyPersonalPhoto, user.photoUrl!);
      }
    }
  }

  // ── Sign out — only clears this mode, not the other ───────────────────────
  static Future<void> signOut(AppMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    final email = mode == AppMode.official
        ? prefs.getString(_keyOfficialEmail)
        : prefs.getString(_keyPersonalEmail);

    if (mode == AppMode.official) {
      await prefs.remove(_keyOfficialEmail);
      await prefs.remove(_keyOfficialName);
      await prefs.remove(_keyOfficialPhoto);
    } else {
      await prefs.remove(_keyPersonalEmail);
      await prefs.remove(_keyPersonalName);
      await prefs.remove(_keyPersonalPhoto);
    }

    if (email != null) {
      DriveService.clearCache(email);
    }
  }

  static GoogleSignInAccount? get currentAccount =>
      _currentAccount ?? _googleSignIn.currentUser;
}
