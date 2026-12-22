import 'dart:io';
import 'dart:typed_data';
import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:path_provider/path_provider.dart';
import '../models/models.dart';
import 'auth_service.dart';

class DriveService {
  // Cache API per email — survives profile switches within same session
  static final Map<String, drive.DriveApi> _apiCache = {};
  static String? _currentEmail;

  // ── Check if email has cached API ─────────────────────────────────────────
  static bool isCachedFor(String email) => _apiCache.containsKey(email);

  static bool get isReady =>
      _currentEmail != null && _apiCache.containsKey(_currentEmail);

  // ── Switch to a cached email ───────────────────────────────────────────────
  static Future<void> switchTo(String email) async {
    if (_apiCache.containsKey(email)) {
      _currentEmail = email;
      return;
    }
    // Not cached — need to init
    await init(email: email);
  }

  // ── Init — creates API client for current Google session ───────────────────
  static Future<void> init({String? email}) async {
    final targetEmail = email ?? _currentEmail;

    // Already cached for this email — just switch
    if (targetEmail != null && _apiCache.containsKey(targetEmail)) {
      _currentEmail = targetEmail;
      return;
    }

    // Create fresh API client
    try {
      final client = await AuthService.instance.authenticatedClient();
      if (client != null) {
        final api = drive.DriveApi(client);
        final currentUser = AuthService.currentAccount;
        final resolvedEmail = currentUser?.email ?? targetEmail;
        if (resolvedEmail != null) {
          _apiCache[resolvedEmail] = api;
          _currentEmail = resolvedEmail;
        } else {
          throw Exception('Could not determine account email.');
        }
      } else {
        throw Exception('Could not authenticate with Google Drive.');
      }
    } catch (e) {
      rethrow;
    }
  }

  // ── Clear cache for a specific email (on sign out) ────────────────────────
  static void clearCache(String email) {
    _apiCache.remove(email);
    if (_currentEmail == email) _currentEmail = null;
  }

  // ── Get current API ────────────────────────────────────────────────────────
  static drive.DriveApi get api {
    if (_currentEmail == null || !_apiCache.containsKey(_currentEmail)) {
      throw Exception('DriveService not initialised. Call init() first.');
    }
    return _apiCache[_currentEmail]!;
  }

  // ── Create full folder structure ───────────────────────────────────────────
  static Future<String> getOrCreateRootFolder(
    String rootName,
    List<AicteFolder> structure,
  ) async {
    final existing = await _findFolder(rootName, 'root');
    if (existing != null) return existing;
    return await _buildStructure(rootName, structure);
  }

  static Future<String> _buildStructure(
    String rootName,
    List<AicteFolder> structure,
  ) async {
    final rootId = await _createFolder(rootName, 'root');
    for (final cat in structure) {
      final catId = await _createFolder(cat.folderName, rootId);
      for (final sub in cat.subFolders) {
        await _createFolder(sub, catId);
      }
    }
    return rootId;
  }

  // ── Folder operations ──────────────────────────────────────────────────────
  static Future<String> createFolder(String name, String parentId) async {
    return await _createFolder(name, parentId);
  }

  static Future<String> _createFolder(String name, String parentId) async {
    final existing = await _findFolder(name, parentId);
    if (existing != null) return existing;
    final meta = drive.File()
      ..name = name
      ..mimeType = 'application/vnd.google-apps.folder'
      ..parents = [parentId];
    final created = await api.files.create(meta, $fields: 'id');
    return created.id!;
  }

  static Future<String?> _findFolder(String name, String parentId) async {
    final safeName = name.replaceAll("'", "\\'");
    final q = "name='$safeName' and '$parentId' in parents "
        "and mimeType='application/vnd.google-apps.folder' "
        "and trashed=false";
    final res = await api.files.list(q: q, $fields: 'files(id)');
    return res.files?.firstOrNull?.id;
  }

  // ── List files ─────────────────────────────────────────────────────────────
  static Future<List<DriveItem>> listFiles(String folderId) async {
    final q = "'$folderId' in parents and trashed=false";
    final res = await api.files.list(
      q: q,
      orderBy: 'folder,name',
      $fields: 'files(id,name,mimeType,modifiedTime,size,webViewLink)',
    );
    return (res.files ?? [])
        .map((f) => DriveItem(
              id: f.id!,
              name: f.name!,
              mimeType: f.mimeType ?? '',
              modifiedTime: f.modifiedTime?.toIso8601String(),
              size: f.size != null
                  ? int.tryParse(f.size.toString())
                  : null,
              webViewLink: f.webViewLink,
            ))
        .toList();
  }

  // ── Search ─────────────────────────────────────────────────────────────────
  static Future<List<DriveItem>> searchFiles(
    String query, {
    String? parentId,
  }) async {
    final safeQuery = query.replaceAll("'", "\\'");
    var q = "name contains '$safeQuery' and trashed=false";
    if (parentId != null) q += " and '$parentId' in parents";
    final res = await api.files.list(
      q: q,
      $fields: 'files(id,name,mimeType,modifiedTime,size,webViewLink)',
    );
    return (res.files ?? [])
        .map((f) => DriveItem(
              id: f.id!,
              name: f.name!,
              mimeType: f.mimeType ?? '',
              modifiedTime: f.modifiedTime?.toIso8601String(),
              size: f.size != null
                  ? int.tryParse(f.size.toString())
                  : null,
              webViewLink: f.webViewLink,
            ))
        .toList();
  }

  // ── Upload file from path ──────────────────────────────────────────────────
  static Future<DriveItem> uploadFile({
    required String filePath,
    required String fileName,
    required String mimeType,
    required String parentFolderId,
  }) async {
    final meta = drive.File()
      ..name = fileName
      ..parents = [parentFolderId];
    final fileObj = File(filePath);
    final media = drive.Media(
      fileObj.openRead(),
      fileObj.lengthSync(),
      contentType: mimeType,
    );
    final created = await api.files.create(
      meta,
      uploadMedia: media,
      $fields: 'id,name,mimeType,modifiedTime,size,webViewLink',
    );
    return DriveItem(
      id: created.id!,
      name: created.name!,
      mimeType: created.mimeType ?? mimeType,
      modifiedTime: created.modifiedTime?.toIso8601String(),
      size: created.size != null
          ? int.tryParse(created.size.toString())
          : null,
      webViewLink: created.webViewLink,
    );
  }

  // ── Upload from bytes (notepad) ────────────────────────────────────────────
  static Future<DriveItem> uploadBytes({
    required String fileName,
    required String mimeType,
    required List<int> bytes,
    required String parentFolderId,
  }) async {
    final meta = drive.File()
      ..name = fileName
      ..parents = [parentFolderId];
    final stream = Stream.fromIterable([Uint8List.fromList(bytes)]);
    final media = drive.Media(stream, bytes.length, contentType: mimeType);
    final created = await api.files.create(
      meta,
      uploadMedia: media,
      $fields: 'id,name,mimeType,modifiedTime,size,webViewLink',
    );
    return DriveItem(
      id: created.id!,
      name: created.name!,
      mimeType: created.mimeType ?? mimeType,
      modifiedTime: created.modifiedTime?.toIso8601String(),
      size: created.size != null
          ? int.tryParse(created.size.toString())
          : null,
      webViewLink: created.webViewLink,
    );
  }

  // ── Download file ──────────────────────────────────────────────────────────
  static Future<String> downloadFile(DriveItem item) async {
    final response = await api.files.get(
      item.id,
      downloadOptions: drive.DownloadOptions.fullMedia,
    ) as drive.Media;
    final dir = await getApplicationDocumentsDirectory();
    final filePath = '${dir.path}/${item.name}';
    final file = File(filePath);
    final List<int> dataStore = [];
    await for (final data in response.stream) {
      dataStore.addAll(data);
    }
    await file.writeAsBytes(dataStore);
    return filePath;
  }

  // ── Download folder ────────────────────────────────────────────────────────
  static Future<String> downloadFolderAsZip(DriveItem folder) async {
    final files = await listFiles(folder.id);
    final dir = await getApplicationDocumentsDirectory();
    final zipDir = Directory('${dir.path}/${folder.name}');
    if (!zipDir.existsSync()) zipDir.createSync(recursive: true);
    for (final file in files) {
      if (!file.isFolder) {
        try {
          final response = await api.files.get(
            file.id,
            downloadOptions: drive.DownloadOptions.fullMedia,
          ) as drive.Media;
          final filePath = '${zipDir.path}/${file.name}';
          final fileObj = File(filePath);
          final List<int> dataStore = [];
          await for (final data in response.stream) {
            dataStore.addAll(data);
          }
          await fileObj.writeAsBytes(dataStore);
        } catch (_) {
          continue;
        }
      }
    }
    return zipDir.path;
  }

  // ── Share — make public ────────────────────────────────────────────────────
  static Future<String> makePublic(String fileId) async {
    final permission = drive.Permission()
      ..type = 'anyone'
      ..role = 'reader';
    await api.permissions.create(permission, fileId);
    final file =
        await api.files.get(fileId, $fields: 'webViewLink') as drive.File;
    return file.webViewLink ??
        'https://drive.google.com/file/d/$fileId/view';
  }

  // ── Share with email ───────────────────────────────────────────────────────
  static Future<void> shareWithEmail(
    String fileId,
    String email, {
    String role = 'reader',
  }) async {
    final permission = drive.Permission()
      ..type = 'user'
      ..role = role
      ..emailAddress = email;
    await api.permissions.create(
      permission,
      fileId,
      sendNotificationEmail: true,
    );
  }

  // ── Deep link ──────────────────────────────────────────────────────────────
  static String getDeepLink(DriveItem item) {
    final type = item.isFolder ? 'folder' : 'file';
    return 'https://docvault.page.link/?type=$type'
        '&id=${item.id}'
        '&name=${Uri.encodeComponent(item.name)}';
  }

  // ── Rename ─────────────────────────────────────────────────────────────────
  static Future<void> renameItem(String fileId, String newName) async {
    final update = drive.File()..name = newName;
    await api.files.update(update, fileId, $fields: 'id');
  }

  // ── Create org root folder only (for custom type) ──────────────────────────
  static Future<String> createOrgRootFolder(String orgName) async {
    return await _createFolder(orgName, 'root');
  }

  // ── Create personal workspace folder ───────────────────────────────────────
  static Future<String> createPersonalWorkspaceFolder(String workspaceName) async {
    return await _createFolder(workspaceName, 'root');
  }

  // ── Create org folder structure from Map list ──────────────────────────────
  // Used by CreateOrgScreen — takes List<Map<String,dynamic>> from organisation.dart
  static Future<String> createOrgStructure({
    required String orgName,
    required List<Map<String, dynamic>> folders,
  }) async {
    final rootId = await _createFolder(orgName, 'root');
    for (final cat in folders) {
      final catId = await _createFolder(
          cat['name'] as String, rootId);
      final subs = cat['subs'] as List<dynamic>? ?? [];
      for (final sub in subs) {
        await _createFolder(sub as String, catId);
      }
    }
    return rootId;
  }

  // ── Trash ──────────────────────────────────────────────────────────────────
  static Future<void> trashItem(String fileId) async {
    final update = drive.File()..trashed = true;
    await api.files.update(update, fileId);
  }

  // ── Get shareable link for a file/folder ───────────────────────────────────
  static Future<String> getShareableLink(String fileId) async {
    // First, make sure the file is shared
    final permission = drive.Permission()
      ..type = 'anyone'
      ..role = 'reader';
    await api.permissions.create(permission, fileId);

    // Get the webViewLink
    final file = await api.files.get(fileId, $fields: 'webViewLink') as drive.File;
    return file.webViewLink ?? '';
  }

  // ── Delete a file/folder permanently ───────────────────────────────────────
  static Future<void> deletePermanently(String fileId) async {
    await api.files.delete(fileId);
  }

  // ── Storage quota ──────────────────────────────────────────────────────────
  static Future<(int, int)> getStorageQuota() async {
    final about = await api.about.get($fields: 'storageQuota');
    final used =
        int.tryParse(about.storageQuota?.usage?.toString() ?? '0') ?? 0;
    final total =
        int.tryParse(about.storageQuota?.limit?.toString() ?? '0') ?? 0;
    return (used, total);
  }
}