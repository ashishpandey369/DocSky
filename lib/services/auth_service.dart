import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import '../models/models.dart';
import 'drive_service.dart';

class AuthService {
  // Old 6.x API - use constructor with scopes
  static final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: <String>[
      'email',
      'profile',
      'https://www.googleapis.com/auth/drive.file',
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

  // ── Sign in — shows Google account picker ──────────────────────────────────
  static Future<AppUser?> signIn(AppMode mode) async {
    try {
      await _googleSignIn.signOut();

      final account = await _googleSignIn.signIn();
      if (account == null) return null;

      _currentAccount = account;

      final user = AppUser(
        name: account.displayName ?? 'User',
        email: account.email,
        photoUrl: account.photoUrl,
        mode: mode,
      );
      await _saveUser(user);
      return user;
    } catch (e) {
      return null;
    }
  }

  // ── Silent sign-in for a specific email ────────────────────────────────────
  static Future<bool> signInSilentlyForEmail(String email) async {
    try {
      final account = await _googleSignIn.signInSilently();
      if (account != null && account.email == email) {
        _currentAccount = account;
        return true;
      }

      await _googleSignIn.signOut();
      final retry = await _googleSignIn.signInSilently();
      if (retry != null && retry.email == email) {
        _currentAccount = retry;
        return true;
      }

      return false;
    } catch (e) {
      return false;
    }
  }

  // ── Force sign-in with picker ──────────────────────────────────────────────
  static Future<AppUser?> forceSignIn(String email, AppMode mode) async {
    try {
      await _googleSignIn.signOut();

      final account = await _googleSignIn.signIn();
      if (account == null) return null;

      _currentAccount = account;

      final user = AppUser(
        name: account.displayName ?? 'User',
        email: account.email,
        photoUrl: account.photoUrl,
        mode: mode,
      );
      await _saveUser(user);
      return user;
    } catch (e) {
      return null;
    }
  }

// ── Get authenticated HTTP client for Drive API ─────────────────────────────
  static Future<dynamic> authenticatedClient() async {
    if (_currentAccount == null) {
      _currentAccount = _googleSignIn.currentUser;
    }

    if (_currentAccount == null) {
      throw Exception('No Google account signed in');
    }

    // Use extension method from extension_google_sign_in_as_googleapis_auth
    final client = await _googleSignIn.authenticatedClient();
    return client;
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
