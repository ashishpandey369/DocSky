import 'dart:io';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:path_provider/path_provider.dart';
import '../models/models.dart';
import 'auth_service.dart';

class _CachedApi {
  final drive.DriveApi api;
  final DateTime createdAt;
  const _CachedApi(this.api, this.createdAt);

  bool get isFresh =>
      DateTime.now().difference(createdAt) < const Duration(minutes: 45);
}

class DriveService {
  static final Map<String, _CachedApi> _apiCache = {};
  static String? _currentEmail;

  static bool isCachedFor(String email) {
    final key = email.toLowerCase();
    return _apiCache.containsKey(key) && _apiCache[key]!.isFresh;
  }

  static bool get isReady =>
      _currentEmail != null &&
      _apiCache.containsKey(_currentEmail!) &&
      _apiCache[_currentEmail!]!.isFresh;

  static Future<void> switchTo(String email) async {
    final key = email.toLowerCase();
    if (_apiCache.containsKey(key) && _apiCache[key]!.isFresh) {
      _currentEmail = key;
      return;
    }
    await init(email: email);
  }

  // ── Init — creates fresh API client for target Google session ──────────────
  static Future<void> init({String? email}) async {
    final targetEmail = (email ?? _currentEmail)?.toLowerCase();

    if (targetEmail != null &&
        _apiCache.containsKey(targetEmail) &&
        _apiCache[targetEmail]!.isFresh &&
        AuthService.currentAccount?.email.toLowerCase() == targetEmail) {
      _currentEmail = targetEmail;
      return;
    }

    if (targetEmail != null &&
        AuthService.currentAccount?.email.toLowerCase() != targetEmail) {
      await AuthService.signInSilentlyForEmail(targetEmail);
    }

    final client = await AuthService.instance.authenticatedClient();
    if (client == null) {
      throw Exception('Could not authenticate with Google Drive.');
    }

    final currentUser = AuthService.currentAccount;
    final resolvedEmail = (currentUser?.email ?? targetEmail)?.toLowerCase();
    if (resolvedEmail == null) {
      throw Exception('Could not determine account email.');
    }
    if (targetEmail != null && resolvedEmail != targetEmail) {
      throw Exception(
        'Signed in as $resolvedEmail, expected $targetEmail. Please sign in with the matching Google account.',
      );
    }

    _apiCache[resolvedEmail] = _CachedApi(drive.DriveApi(client), DateTime.now());
    _currentEmail = resolvedEmail;
  }

  static void clearCache(String email) {
    final key = email.toLowerCase();
    _apiCache.remove(key);
    if (_currentEmail == key) _currentEmail = null;
  }

  static drive.DriveApi get api {
    if (_currentEmail == null || !_apiCache.containsKey(_currentEmail)) {
      throw Exception('DriveService not initialised. Call init() first.');
    }
    return _apiCache[_currentEmail]!.api;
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
  static Future<String> createFolder(
    String name,
    String parentId, {
    Map<String, String>? appProperties,
  }) async {
    return await _createFolder(name, parentId, appProperties: appProperties);
  }

  static Future<String> _createFolder(
    String name,
    String parentId, {
    Map<String, String>? appProperties,
  }) async {
    final existing = await _findFolder(name, parentId);
    if (existing != null) return existing;
    final meta = drive.File()
      ..name = name
      ..mimeType = 'application/vnd.google-apps.folder'
      ..parents = [parentId];
    if (appProperties != null) {
      meta.appProperties = appProperties;
    }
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

  // ── Paginated list files ───────────────────────────────────────────────────
  static Future<List<DriveItem>> listFiles(String folderId) async {
    final q = "'$folderId' in parents and trashed=false";
    final items = <DriveItem>[];
    String? pageToken;

    do {
      final res = await api.files.list(
        q: q,
        orderBy: 'folder,name',
        pageSize: 200,
        pageToken: pageToken,
        $fields:
            'nextPageToken,files(id,name,mimeType,modifiedTime,size,webViewLink,parents)',
      );
      items.addAll((res.files ?? []).map(_toDriveItem));
      pageToken = res.nextPageToken;
    } while (pageToken != null && pageToken.isNotEmpty);

    return items;
  }

  static Future<List<DriveItem>> listSubfolders(String folderId) async {
    final q = "'$folderId' in parents and "
        "mimeType='application/vnd.google-apps.folder' and trashed=false";
    final items = <DriveItem>[];
    String? pageToken;

    do {
      final res = await api.files.list(
        q: q,
        orderBy: 'name',
        pageSize: 200,
        pageToken: pageToken,
        $fields: 'nextPageToken,files(id,name,mimeType,modifiedTime,parents)',
      );
      items.addAll((res.files ?? []).map(_toDriveItem));
      pageToken = res.nextPageToken;
    } while (pageToken != null && pageToken.isNotEmpty);

    return items;
  }

  static DriveItem _toDriveItem(drive.File f) {
    return DriveItem(
      id: f.id!,
      name: f.name ?? 'Untitled',
      mimeType: f.mimeType ?? '',
      modifiedTime: f.modifiedTime?.toIso8601String(),
      size: f.size != null ? int.tryParse(f.size.toString()) : null,
      webViewLink: f.webViewLink,
      parents: f.parents?.firstOrNull,
    );
  }

  // ── Search recursively within optional rootFolderId ────────────────────────
  static Future<List<DriveItem>> searchFiles(
    String query, {
    String? parentId,
  }) async {
    final safeQuery = query.replaceAll("'", "\\'");
    final q = "name contains '$safeQuery' and trashed=false";
    final res = await api.files.list(
      q: q,
      pageSize: 100,
      $fields: 'files(id,name,mimeType,modifiedTime,size,webViewLink,parents)',
    );

    final candidates = res.files ?? [];
    if (parentId == null || candidates.isEmpty) {
      return candidates.map(_toDriveItem).toList();
    }

    final Map<String, bool> underRootCache = {parentId: true};
    final Map<String, List<String>> parentsCache = {};

    Future<bool> isDescendant(String folderId, Set<String> visited) async {
      if (underRootCache.containsKey(folderId)) {
        return underRootCache[folderId]!;
      }
      if (visited.contains(folderId)) return false;
      visited.add(folderId);

      List<String> parents;
      if (parentsCache.containsKey(folderId)) {
        parents = parentsCache[folderId]!;
      } else {
        try {
          final meta = await api.files.get(
            folderId,
            $fields: 'parents',
          ) as drive.File;
          parents = meta.parents ?? [];
          parentsCache[folderId] = parents;
        } catch (_) {
          underRootCache[folderId] = false;
          return false;
        }
      }

      for (final p in parents) {
        if (p == parentId || await isDescendant(p, visited)) {
          underRootCache[folderId] = true;
          return true;
        }
      }
      underRootCache[folderId] = false;
      return false;
    }

    final matched = <DriveItem>[];
    for (final f in candidates) {
      final directParents = f.parents ?? [];
      bool ok = false;
      for (final p in directParents) {
        if (await isDescendant(p, <String>{})) {
          ok = true;
          break;
        }
      }
      if (ok) matched.add(_toDriveItem(f));
    }
    return matched;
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
    return _toDriveItem(created);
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
    return _toDriveItem(created);
  }

  // ── Update existing file bytes (in-app note/text editor) ───────────────────
  static Future<DriveItem> updateFileBytes({
    required String fileId,
    required String mimeType,
    required List<int> bytes,
    String? newName,
  }) async {
    final meta = drive.File();
    if (newName != null) meta.name = newName;
    final stream = Stream.fromIterable([Uint8List.fromList(bytes)]);
    final media = drive.Media(stream, bytes.length, contentType: mimeType);
    final updated = await api.files.update(
      meta,
      fileId,
      uploadMedia: media,
      $fields: 'id,name,mimeType,modifiedTime,size,webViewLink',
    );
    return _toDriveItem(updated);
  }

  static Future<Directory> _downloadsBaseDir() async {
    if (Platform.isAndroid) {
      final ext = await getExternalStorageDirectory();
      if (ext != null) {
        final dir = Directory('${ext.path}/DocSky');
        if (!dir.existsSync()) dir.createSync(recursive: true);
        return dir;
      }
    }
    final appDir = await getApplicationDocumentsDirectory();
    final dir = Directory('${appDir.path}/DocSky');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    return dir;
  }

  static (String, String)? _googleExportSpec(String mimeType) {
    switch (mimeType) {
      case 'application/vnd.google-apps.document':
        return ('application/pdf', '.pdf');
      case 'application/vnd.google-apps.spreadsheet':
        return (
          'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
          '.xlsx'
        );
      case 'application/vnd.google-apps.presentation':
        return (
          'application/vnd.openxmlformats-officedocument.presentationml.presentation',
          '.pptx'
        );
      case 'application/vnd.google-apps.drawing':
        return ('image/png', '.png');
      default:
        return null;
    }
  }

  static Future<(String, List<int>)> fetchFileBytes(DriveItem item) async {
    final exportSpec = _googleExportSpec(item.mimeType);
    final drive.Media media;
    final String fileName;

    if (exportSpec != null) {
      media = await api.files.export(
        item.id,
        exportSpec.$1,
        downloadOptions: drive.DownloadOptions.fullMedia,
      ) as drive.Media;
      fileName = item.name.endsWith(exportSpec.$2)
          ? item.name
          : '${item.name}${exportSpec.$2}';
    } else {
      media = await api.files.get(
        item.id,
        downloadOptions: drive.DownloadOptions.fullMedia,
      ) as drive.Media;
      fileName = item.name;
    }

    final bytes = <int>[];
    await for (final chunk in media.stream) {
      bytes.addAll(chunk);
    }
    return (fileName, bytes);
  }

  // ── Download single file ───────────────────────────────────────────────────
  static Future<String> downloadFile(DriveItem item) async {
    final (resolvedName, bytes) = await fetchFileBytes(item);
    final dir = await _downloadsBaseDir();
    final filePath = '${dir.path}/$resolvedName';
    await File(filePath).writeAsBytes(bytes);
    return filePath;
  }

  static Future<void> _collectArchiveFiles(
    DriveItem item,
    String prefix,
    Archive archive,
  ) async {
    if (!item.isFolder) {
      final (resolvedName, bytes) = await fetchFileBytes(item);
      final entryPath = prefix.isEmpty ? resolvedName : '$prefix/$resolvedName';
      archive.addFile(ArchiveFile(entryPath, bytes.length, bytes));
      return;
    }

    final children = await listFiles(item.id);
    final nextPrefix = prefix.isEmpty ? item.name : '$prefix/${item.name}';
    for (final child in children) {
      try {
        await _collectArchiveFiles(child, nextPrefix, archive);
      } catch (_) {
        continue;
      }
    }
  }

  // ── Download single item (file or folder) as real .zip ─────────────────────
  static Future<String> downloadFolderAsZip(DriveItem item) async {
    return downloadItemsAsZip([item], zipName: item.name);
  }

  // ── Download multiple items into one real .zip archive ─────────────────────
  static Future<String> downloadItemsAsZip(
    List<DriveItem> items, {
    required String zipName,
  }) async {
    final archive = Archive();
    for (final item in items) {
      await _collectArchiveFiles(item, '', archive);
    }

    final encoded = ZipEncoder().encode(archive);

    final cleanName = zipName.replaceAll(RegExp(r'[^\w\-. ]'), '_').trim();
    final baseName = cleanName.isEmpty ? 'docsky_archive' : cleanName;
    final dir = await _downloadsBaseDir();
    final zipPath = '${dir.path}/$baseName.zip';
    await File(zipPath).writeAsBytes(encoded);
    return zipPath;
  }

  // ── Share — make public ────────────────────────────────────────────────────
  static Future<String> makePublic(String fileId) async {
    final permission = drive.Permission()
      ..type = 'anyone'
      ..role = 'reader';
    await api.permissions.create(permission, fileId);
    final file = await api.files.get(fileId, $fields: 'webViewLink,mimeType')
        as drive.File;
    if (file.webViewLink != null && file.webViewLink!.isNotEmpty) {
      return file.webViewLink!;
    }
    final isFolder = file.mimeType == 'application/vnd.google-apps.folder';
    return isFolder
        ? 'https://drive.google.com/drive/folders/$fileId'
        : 'https://drive.google.com/file/d/$fileId/view';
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

  // ── Revoke Drive access by email ───────────────────────────────────────────
  static Future<void> revokePermissionByEmail(
    String fileId,
    String email,
  ) async {
    final target = email.toLowerCase();
    final perms = await api.permissions.list(
      fileId,
      $fields: 'permissions(id,emailAddress,role)',
    );
    for (final perm in perms.permissions ?? const <drive.Permission>[]) {
      if (perm.id != null &&
          perm.emailAddress?.toLowerCase() == target &&
          perm.role != 'owner') {
        await api.permissions.delete(fileId, perm.id!);
      }
    }
  }

  // ── Rename / Move ──────────────────────────────────────────────────────────
  static Future<void> renameItem(String fileId, String newName) async {
    final update = drive.File()..name = newName;
    await api.files.update(update, fileId, $fields: 'id');
  }

  static Future<void> moveItem({
    required String fileId,
    required String newParentId,
  }) async {
    final meta = await api.files.get(fileId, $fields: 'parents') as drive.File;
    final currentParents = meta.parents ?? const <String>[];
    if (currentParents.contains(newParentId)) return;

    await api.files.update(
      drive.File(),
      fileId,
      addParents: newParentId,
      removeParents:
          currentParents.isNotEmpty ? currentParents.join(',') : null,
      $fields: 'id,parents',
    );
  }

  // ── Create org root folder only (for custom type) ──────────────────────────
  static Future<String> createOrgRootFolder(String orgName) async {
    return await _createFolder(orgName, 'root');
  }

  // ── Create personal workspace folder ───────────────────────────────────────
  static Future<String> createPersonalWorkspaceFolder(
      String workspaceName) async {
    return await _createFolder(
      workspaceName,
      'root',
      appProperties: {'docsky_type': 'personal_workspace'},
    );
  }

  // ── Create org or personal folder structure from Map list ──────────────────
  static Future<String> createOrgStructure({
    required String orgName,
    required List<Map<String, dynamic>> folders,
    Map<String, String>? rootAppProperties,
  }) async {
    final rootId = await _createFolder(
      orgName,
      'root',
      appProperties: rootAppProperties,
    );
    for (final cat in folders) {
      final catId = await _createFolder(cat['name'] as String, rootId);
      final subs = cat['subs'] as List<dynamic>? ?? [];
      for (final sub in subs) {
        await _createFolder(sub as String, catId);
      }
    }
    return rootId;
  }

  // ── Discover personal workspaces tagged in Drive for cross-device sync ─────
  static Future<List<PersonalWorkspace>> listPersonalWorkspacesFromDrive() async {
    const q =
        "mimeType='application/vnd.google-apps.folder' and trashed=false "
        "and appProperties has { key='docsky_type' and value='personal_workspace' }";
    final res = await api.files.list(
      q: q,
      pageSize: 100,
      $fields: 'files(id,name,createdTime)',
    );
    return (res.files ?? [])
        .where((f) => f.id != null)
        .map((f) => PersonalWorkspace(
              id: f.id!,
              name: f.name ?? 'Personal Workspace',
              driveFolderId: f.id!,
              createdAt: f.createdTime ?? DateTime.now(),
            ))
        .toList();
  }

  // ── Trash / Restore / Delete ───────────────────────────────────────────────
  static Future<void> trashItem(String fileId) async {
    final update = drive.File()..trashed = true;
    await api.files.update(update, fileId);
  }

  static Future<void> restoreItem(String fileId) async {
    final update = drive.File()..trashed = false;
    await api.files.update(update, fileId);
  }

  static Future<List<DriveItem>> listTrashedFiles() async {
    const q = 'trashed=true';
    final items = <DriveItem>[];
    String? pageToken;

    do {
      final res = await api.files.list(
        q: q,
        orderBy: 'modifiedTime desc',
        pageSize: 100,
        pageToken: pageToken,
        $fields:
            'nextPageToken,files(id,name,mimeType,modifiedTime,size,webViewLink,parents)',
      );
      items.addAll((res.files ?? []).map(_toDriveItem));
      pageToken = res.nextPageToken;
    } while (pageToken != null && pageToken.isNotEmpty);

    return items;
  }

  static Future<String> getShareableLink(String fileId) async {
    return makePublic(fileId);
  }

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
