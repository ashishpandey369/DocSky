import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';

class WorkspaceService {
  static const String _prefix = 'personal_workspaces_';

  static Future<List<PersonalWorkspace>> getWorkspaces(String userEmail) async {
    final prefs = await SharedPreferences.getInstance();
    final key = _prefix + userEmail.toLowerCase();
    // Support legacy non-lowercased key if present
    final List<String>? data =
        prefs.getStringList(key) ?? prefs.getStringList(_prefix + userEmail);
    if (data == null) return [];
    return data.map((raw) {
      final map = _decode(raw);
      return PersonalWorkspace.fromMap(map);
    }).toList();
  }

  static Future<void> addWorkspace(
      String userEmail, PersonalWorkspace workspace) async {
    final prefs = await SharedPreferences.getInstance();
    final key = _prefix + userEmail.toLowerCase();
    final List<PersonalWorkspace> workspaces = await getWorkspaces(userEmail);
    workspaces.add(workspace);
    final List<String> data =
        workspaces.map((w) => jsonEncode(w.toMap())).toList();
    await prefs.setStringList(key, data);
  }

  static Future<void> removeWorkspace(
      String userEmail, String workspaceId) async {
    final prefs = await SharedPreferences.getInstance();
    final key = _prefix + userEmail.toLowerCase();
    final List<PersonalWorkspace> workspaces = await getWorkspaces(userEmail);
    workspaces.removeWhere((w) => w.id == workspaceId);
    final List<String> data =
        workspaces.map((w) => jsonEncode(w.toMap())).toList();
    await prefs.setStringList(key, data);
  }

  static Future<List<PersonalWorkspace>> mergeFromDrive(
    String userEmail,
    List<PersonalWorkspace> driveWorkspaces,
  ) async {
    final existing = await getWorkspaces(userEmail);
    final knownFolderIds = existing.map((w) => w.driveFolderId).toSet();
    bool changed = false;
    for (final dw in driveWorkspaces) {
      if (!knownFolderIds.contains(dw.driveFolderId)) {
        existing.add(dw);
        knownFolderIds.add(dw.driveFolderId);
        changed = true;
      }
    }
    if (changed) {
      final prefs = await SharedPreferences.getInstance();
      final key = _prefix + userEmail.toLowerCase();
      await prefs.setStringList(
        key,
        existing.map((w) => jsonEncode(w.toMap())).toList(),
      );
    }
    return existing;
  }

  static Map<String, dynamic> _decode(String str) {
    if (str.trimLeft().startsWith('{')) {
      return Map<String, dynamic>.from(jsonDecode(str) as Map);
    }
    // Legacy key=value&... format fallback
    final Map<String, dynamic> map = {};
    final parts = str.split('&');
    for (final part in parts) {
      final kv = part.split('=');
      if (kv.length == 2) {
        map[kv[0]] = Uri.decodeComponent(kv[1]);
      }
    }
    return map;
  }
}
