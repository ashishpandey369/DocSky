import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';

class WorkspaceService {
  static const String _prefix = 'personal_workspaces_';

  static Future<List<PersonalWorkspace>> getWorkspaces(String userEmail) async {
    final prefs = await SharedPreferences.getInstance();
    final key = _prefix + userEmail;
    final List<String>? data = prefs.getStringList(key);
    if (data == null) return [];
    return data.map((jsonStr) {
      final map = _decode(jsonStr);
      return PersonalWorkspace.fromMap(map);
    }).toList();
  }

  static Future<void> addWorkspace(String userEmail, PersonalWorkspace workspace) async {
    final prefs = await SharedPreferences.getInstance();
    final key = _prefix + userEmail;
    final List<PersonalWorkspace> workspaces = await getWorkspaces(userEmail);
    workspaces.add(workspace);
    final List<String> data = workspaces.map((w) => _encode(w.toMap())).toList();
    await prefs.setStringList(key, data);
  }

  static Future<void> removeWorkspace(String userEmail, String workspaceId) async {
    final prefs = await SharedPreferences.getInstance();
    final key = _prefix + userEmail;
    final List<PersonalWorkspace> workspaces = await getWorkspaces(userEmail);
    workspaces.removeWhere((w) => w.id == workspaceId);
    final List<String> data = workspaces.map((w) => _encode(w.toMap())).toList();
    await prefs.setStringList(key, data);
  }

  static String _encode(Map<String, dynamic> map) {
    return map.entries.map((e) => '${e.key}=${Uri.encodeComponent(e.value.toString())}').join('&');
  }

  static Map<String, dynamic> _decode(String str) {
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
