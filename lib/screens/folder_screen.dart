import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/models.dart';
import '../services/drive_service.dart';
import '../theme/app_theme.dart';
import '../widgets/widgets.dart';
import 'file_viewer_screen.dart';

enum _SortMode { name, newest, largest }

enum _FilterMode { all, folders, pdf, images, docs }

class FolderScreen extends StatefulWidget {
  final String folderId;
  final String folderName;
  final Color color;
  final bool openUploadOnLoad;
  final bool isOrgMode;
  final bool isAdmin;

  const FolderScreen({
    super.key,
    required this.folderId,
    required this.folderName,
    required this.color,
    this.openUploadOnLoad = false,
    this.isOrgMode = false,
    this.isAdmin = false,
  });

  @override
  State<FolderScreen> createState() => _FolderScreenState();
}

class _FolderScreenState extends State<FolderScreen> {
  List<DriveItem> _items = [];
  bool _loading = true;
  bool _uploading = false;
  String _uploadStatus = 'Uploading…';
  _SortMode _sortMode = _SortMode.name;
  _FilterMode _filterMode = _FilterMode.all;

  // ── Multi-select state ─────────────────────────────────────────────────────
  bool _selectMode = false;
  final Set<String> _selected = {};

  @override
  void initState() {
    super.initState();
    _loadFiles();
    if (widget.openUploadOnLoad) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _showFabMenu());
    }
  }

  // ── Load files ─────────────────────────────────────────────────────────────
  Future<void> _loadFiles() async {
    setState(() => _loading = true);
    try {
      final files = await DriveService.listFiles(widget.folderId);
      setState(() {
        _items = files;
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
      _toast('Error loading files: $e');
    }
  }

  // ── Selection helpers ──────────────────────────────────────────────────────
  void _enterSelectMode(DriveItem item) {
    HapticFeedback.mediumImpact();
    setState(() {
      _selectMode = true;
      _selected.add(item.id);
    });
  }

  void _toggleSelect(DriveItem item) {
    setState(() {
      if (_selected.contains(item.id)) {
        _selected.remove(item.id);
        if (_selected.isEmpty) _exitSelectMode();
      } else {
        _selected.add(item.id);
      }
    });
  }

  void _exitSelectMode() {
    setState(() {
      _selectMode = false;
      _selected.clear();
    });
  }

  void _selectAll() {
    setState(() => _selected.addAll(_items.map((i) => i.id)));
  }

  List<DriveItem> get _selectedItems =>
      _items.where((i) => _selected.contains(i.id)).toList();

  List<DriveItem> get _visibleItems {
    Iterable<DriveItem> filtered = _items;
    switch (_filterMode) {
      case _FilterMode.all:
        break;
      case _FilterMode.folders:
        filtered = filtered.where((i) => i.isFolder);
      case _FilterMode.pdf:
        filtered = filtered
            .where((i) => !i.isFolder && i.mimeType.toLowerCase().contains('pdf'));
      case _FilterMode.images:
        filtered = filtered
            .where((i) => !i.isFolder && i.mimeType.toLowerCase().startsWith('image/'));
      case _FilterMode.docs:
        filtered = filtered.where((i) {
          if (i.isFolder) return false;
          final m = i.mimeType.toLowerCase();
          return m.contains('word') ||
              m.contains('document') ||
              m.contains('sheet') ||
              m.contains('excel') ||
              m.contains('presentation') ||
              m.startsWith('text/');
        });
    }

    final list = filtered.toList();
    list.sort((a, b) {
      if (a.isFolder != b.isFolder) return a.isFolder ? -1 : 1;
      switch (_sortMode) {
        case _SortMode.name:
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        case _SortMode.newest:
          final ad = a.modifiedTime ?? '';
          final bd = b.modifiedTime ?? '';
          return bd.compareTo(ad);
        case _SortMode.largest:
          return (b.size ?? 0).compareTo(a.size ?? 0);
      }
    });
    return list;
  }

  // ── FAB menu ───────────────────────────────────────────────────────────────
  void _showFabMenu() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _FabMenuSheet(
        onUpload: () {
          Navigator.pop(context);
          _pickAndUpload();
        },
        onCreateFolder: () {
          Navigator.pop(context);
          _newFolderDialog();
        },
        onNotepad: () {
          Navigator.pop(context);
          _openNotepad();
        },
      ),
    );
  }

  // ── Multi-select actions menu ──────────────────────────────────────────────
  void _showMultiSelectMenu() {
    final items = _selectedItems;
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _MultiSelectSheet(
        count: items.length,
        isOrgMode: widget.isOrgMode,
        isAdmin: widget.isAdmin,
        onShare: () {
          Navigator.pop(context);
          _multiShare(items);
        },
        onDownload: () {
          Navigator.pop(context);
          _multiDownload(items);
        },
        onZipDownload: () {
          Navigator.pop(context);
          _multiZipDownload(items);
        },
        onDelete: () {
          Navigator.pop(context);
          _multiDelete(items);
        },
        onSelectAll: () {
          Navigator.pop(context);
          _selectAll();
        },
        onClearSelect: () {
          Navigator.pop(context);
          _exitSelectMode();
        },
      ),
    );
  }

  // ── Multi share ────────────────────────────────────────────────────────────
  Future<void> _multiShare(List<DriveItem> items) async {
    _toast('Generating links for ${items.length} items…');
    try {
      final links = <String>[];
      for (final item in items) {
        final link = await DriveService.makePublic(item.id);
        links.add('• ${item.name}\n  $link');
      }
      await SharePlus.instance.share(ShareParams(
        text: 'DocSky — Shared ${items.length} items:\n\n${links.join('\n\n')}',
        subject: 'DocSky: ${items.length} shared items',
      ));
    } catch (e) {
      _toast('Error sharing: $e');
    }
  }

  // ── Multi download ─────────────────────────────────────────────────────────
  Future<void> _multiDownload(List<DriveItem> items) async {
    _toast('Downloading ${items.length} items…');
    int success = 0;
    for (final item in items) {
      try {
        if (item.isFolder) {
          await DriveService.downloadFolderAsZip(item);
        } else {
          await DriveService.downloadFile(item);
        }
        success++;
      } catch (_) {
        continue;
      }
    }
    _toast('✅ $success/${items.length} items downloaded!');
    _exitSelectMode();
  }

  // ── Multi zip download ─────────────────────────────────────────────────────
  Future<void> _multiZipDownload(List<DriveItem> items) async {
    _toast('Creating zip for ${items.length} items…');
    try {
      final zipPath = await DriveService.downloadItemsAsZip(
        items,
        zipName: '${widget.folderName}_bundle',
      );
      _toastWithShare('✅ Zip saved: $zipPath', zipPath);
      _exitSelectMode();
    } catch (e) {
      _toast('Zip error: $e');
    }
  }

  // ── Multi delete ───────────────────────────────────────────────────────────
  Future<void> _multiDelete(List<DriveItem> items) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Delete ${items.length} items?'),
        content: const Text('All selected items will be moved to Drive trash.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    _toast('Deleting ${items.length} items…');
    int success = 0;
    for (final item in items) {
      try {
        await DriveService.trashItem(item.id);
        success++;
      } catch (_) {
        continue;
      }
    }
    _toast('✅ $success items deleted!');
    _exitSelectMode();
    _loadFiles();
  }

  // ── Multi-file upload ──────────────────────────────────────────────────────
  Future<void> _pickAndUpload() async {
    final result = await FilePicker.platform
        .pickFiles(allowMultiple: true, type: FileType.any);
    if (result == null || result.files.isEmpty) return;

    final validFiles = result.files.where((f) => f.path != null).toList();
    if (validFiles.isEmpty) {
      _toast('Cannot read selected file(s).');
      return;
    }

    setState(() {
      _uploading = true;
      _uploadStatus = 'Preparing upload…';
    });

    int uploaded = 0;
    try {
      for (int i = 0; i < validFiles.length; i++) {
        final file = validFiles[i];
        if (mounted) {
          setState(() {
            _uploadStatus =
                'Uploading ${i + 1}/${validFiles.length}: ${file.name}';
          });
        }
        await DriveService.uploadFile(
          filePath: file.path!,
          fileName: file.name,
          mimeType: _guessMime(file.name),
          parentFolderId: widget.folderId,
        );
        uploaded++;
      }
      _toast(validFiles.length == 1
          ? '✅ ${validFiles.first.name} uploaded!'
          : '✅ $uploaded/${validFiles.length} files uploaded!');
      await _loadFiles();
    } catch (e) {
      _toast('Upload failed after $uploaded file(s): $e');
      if (uploaded > 0) await _loadFiles();
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  String _guessMime(String name) {
    final ext = name.split('.').last.toLowerCase();
    const map = {
      'pdf': 'application/pdf',
      'doc': 'application/msword',
      'docx':
          'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      'xls': 'application/vnd.ms-excel',
      'xlsx':
          'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      'ppt': 'application/vnd.ms-powerpoint',
      'pptx':
          'application/vnd.openxmlformats-officedocument.presentationml.presentation',
      'jpg': 'image/jpeg',
      'jpeg': 'image/jpeg',
      'png': 'image/png',
      'mp4': 'video/mp4',
      'txt': 'text/plain',
    };
    return map[ext] ?? 'application/octet-stream';
  }

  // ── Notepad ────────────────────────────────────────────────────────────────
  Future<void> _openNotepad() async {
    final saved = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
            builder: (_) => NotepadScreen(parentFolderId: widget.folderId)));
    if (saved == true) _loadFiles();
  }

  // ── New folder ─────────────────────────────────────────────────────────────
  void _newFolderDialog() {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('New Folder'),
        content: TextField(
            controller: ctrl,
            autofocus: true,
            decoration: const InputDecoration(hintText: 'Folder name')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              final name = ctrl.text.trim();
              if (name.isEmpty) return;
              try {
                await DriveService.createFolder(name, widget.folderId);
                _toast('Folder "$name" created!');
                _loadFiles();
              } catch (e) {
                _toast('Error: $e');
              }
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
  }

  // ── Tap ────────────────────────────────────────────────────────────────────
  void _onTap(DriveItem item) {
    if (_selectMode) {
      _toggleSelect(item);
      return;
    }
    if (item.isFolder) {
      Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => FolderScreen(
              folderId: item.id,
              folderName: item.name,
              color: widget.color,
              isOrgMode: widget.isOrgMode,
              isAdmin: widget.isAdmin,
            ),
          )).then((_) => _loadFiles());
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => FileViewerScreen(
            item: item,
            canEdit: !widget.isOrgMode || widget.isAdmin,
          ),
        ),
      ).then((_) => _loadFiles());
    }
  }

  Future<void> _openInBrowser(DriveItem item) async {
    final url =
        item.webViewLink ?? 'https://drive.google.com/file/d/${item.id}/view';
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  // ── Single item download ───────────────────────────────────────────────────
  void _showDownloadDialog(DriveItem item) {
    showDialog(
      context: context,
      builder: (_) => DownloadDialog(
        item: item,
        onDownload: () => _downloadItem(item),
        onZipDownload: () => _zipAndDownload(item),
      ),
    );
  }

  Future<void> _downloadItem(DriveItem item) async {
    _toast('Downloading ${item.name}…');
    try {
      final path = item.isFolder
          ? await DriveService.downloadFolderAsZip(item)
          : await DriveService.downloadFile(item);
      _toastWithShare('✅ Saved: $path', path);
    } catch (e) {
      _toast('Error: $e');
    }
  }

  Future<void> _zipAndDownload(DriveItem item) async {
    _toast('Creating zip…');
    try {
      final path = await DriveService.downloadFolderAsZip(item);
      _toastWithShare('✅ Zip saved: $path', path);
    } catch (e) {
      _toast('Error: $e');
    }
  }

  // ── Single share ───────────────────────────────────────────────────────────
  void _showShareSheet(DriveItem item) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => _ShareSheet(item: item),
    );
  }

  // ── Single 3-dot ──────────────────────────────────────────────────────────
  void _showOptions(DriveItem item) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => _OptionsSheet(
        item: item,
        isOrgMode: widget.isOrgMode,
        isAdmin: widget.isAdmin,
        onOpen: () {
          Navigator.pop(context);
          _openInBrowser(item);
        },
        onShare: () {
          Navigator.pop(context);
          _showShareSheet(item);
        },
        onDownload: () {
          Navigator.pop(context);
          _showDownloadDialog(item);
        },
        onRename: () {
          Navigator.pop(context);
          _renameDialog(item);
        },
        onMove: () {
          Navigator.pop(context);
          _moveDialog(item);
        },
        onNewFolder: () {
          Navigator.pop(context);
          _newFolderDialog();
        },
        onDelete: () {
          Navigator.pop(context);
          _confirmDelete(item);
        },
      ),
    );
  }

  // ── Rename ─────────────────────────────────────────────────────────────────
  void _renameDialog(DriveItem item) {
    final ctrl = TextEditingController(text: item.name);
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Rename'),
        content: TextField(controller: ctrl, autofocus: true),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              final newName = ctrl.text.trim();
              if (newName.isEmpty || newName == item.name) return;
              try {
                await DriveService.renameItem(item.id, newName);
                _toast('Renamed!');
                _loadFiles();
              } catch (e) {
                _toast('Error: $e');
              }
            },
            child: const Text('Rename'),
          ),
        ],
      ),
    );
  }

  // ── Delete ─────────────────────────────────────────────────────────────────
  void _confirmDelete(DriveItem item) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Delete "${item.name}"?'),
        content: const Text('Moves to Drive trash.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            onPressed: () async {
              Navigator.pop(context);
              try {
                await DriveService.trashItem(item.id);
                _toast('Deleted!');
                _loadFiles();
              } catch (e) {
                _toast('Error: $e');
              }
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  // ── Move to folder ─────────────────────────────────────────────────────────
  Future<void> _moveDialog(DriveItem item) async {
    final subfolders = _items
        .where((i) => i.isFolder && i.id != item.id)
        .toList();

    if (subfolders.isEmpty) {
      _toast('Create a subfolder here first to move "${item.name}" into it.');
      return;
    }

    final target = await showDialog<DriveItem>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Move "${item.name}" to…',
            maxLines: 1, overflow: TextOverflow.ellipsis),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: subfolders.length,
            itemBuilder: (_, i) {
              final f = subfolders[i];
              return ListTile(
                leading: const Icon(Icons.folder_rounded,
                    color: Color(0xFFF59E0B)),
                title: Text(f.name),
                onTap: () => Navigator.pop(context, f),
              );
            },
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
        ],
      ),
    );

    if (target == null) return;
    try {
      await DriveService.moveItem(fileId: item.id, newParentId: target.id);
      _toast('✅ Moved to "${target.name}"');
      _loadFiles();
    } catch (e) {
      _toast('Move failed: $e');
    }
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ));
  }

  void _toastWithShare(String msg, String filePath) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg, maxLines: 2, overflow: TextOverflow.ellipsis),
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      action: SnackBarAction(
        label: 'Open / Share',
        onPressed: () {
          SharePlus.instance.share(ShareParams(files: [XFile(filePath)]));
        },
      ),
    ));
  }

  // ── Build ──────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          if (_selectMode) {
            _exitSelectMode();
          } else {
            Navigator.of(context).pop();
          }
        }
      },
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: _selectMode ? _buildSelectAppBar() : _buildNormalAppBar(),
        body: _uploading
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const CircularProgressIndicator(),
                        const SizedBox(height: 16),
                        Text(_uploadStatus,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: AppColors.textMid)),
                      ]),
                ))
            : Column(
                children: [
                  if (!_loading && _items.isNotEmpty) _buildFilterBar(),
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: _loadFiles,
                      child: _loading
                          ? _buildShimmer()
                          : _visibleItems.isEmpty
                              ? _buildEmpty()
                              : _buildList(),
                    ),
                  ),
                ],
              ),
        floatingActionButton: _selectMode
            ? null
            : FloatingActionButton(
                onPressed: _showFabMenu,
                backgroundColor: AppColors.navy,
                child: const Icon(Icons.add_rounded,
                    color: Colors.white, size: 28),
              ),
      ),
    );
  }

  // ── Normal AppBar ──────────────────────────────────────────────────────────
  AppBar _buildNormalAppBar() {
    final visible = _visibleItems;
    return AppBar(
      backgroundColor: AppColors.navy,
      leading: const BackButton(color: Colors.white),
      title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(widget.folderName,
            style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Colors.white)),
        Text('${visible.length} item${visible.length != 1 ? "s" : ""}',
            style: const TextStyle(fontSize: 11, color: Colors.white60)),
      ]),
      actions: [
        PopupMenuButton<_SortMode>(
          icon: const Icon(Icons.sort_rounded, color: Colors.white),
          tooltip: 'Sort',
          onSelected: (m) => setState(() => _sortMode = m),
          itemBuilder: (_) => [
            CheckedPopupMenuItem(
              value: _SortMode.name,
              checked: _sortMode == _SortMode.name,
              child: const Text('Name (A–Z)'),
            ),
            CheckedPopupMenuItem(
              value: _SortMode.newest,
              checked: _sortMode == _SortMode.newest,
              child: const Text('Newest First'),
            ),
            CheckedPopupMenuItem(
              value: _SortMode.largest,
              checked: _sortMode == _SortMode.largest,
              child: const Text('Largest First'),
            ),
          ],
        ),
        IconButton(
          icon: const Icon(Icons.refresh_rounded, color: Colors.white),
          onPressed: _loadFiles,
        ),
      ],
    );
  }

  Widget _buildFilterBar() {
    const chips = [
      (_FilterMode.all, 'All'),
      (_FilterMode.folders, 'Folders'),
      (_FilterMode.pdf, 'PDF'),
      (_FilterMode.images, 'Images'),
      (_FilterMode.docs, 'Docs'),
    ];
    return SizedBox(
      height: 46,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        itemCount: chips.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final mode = chips[i].$1;
          final label = chips[i].$2;
          final selected = _filterMode == mode;
          return ChoiceChip(
            label: Text(label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: selected ? Colors.white : context.textSecond,
                )),
            selected: selected,
            selectedColor: AppColors.blue,
            backgroundColor: context.cardBg,
            side: BorderSide(
                color: selected ? AppColors.blue : context.divider),
            onSelected: (_) => setState(() => _filterMode = mode),
          );
        },
      ),
    );
  }

  // ── Select mode AppBar ─────────────────────────────────────────────────────
  AppBar _buildSelectAppBar() {
    return AppBar(
      backgroundColor: AppColors.navy,
      leading: IconButton(
        icon: const Icon(Icons.close_rounded, color: Colors.white),
        onPressed: _exitSelectMode,
      ),
      title: Text(
        '${_selected.length} selected',
        style: const TextStyle(
            color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700),
      ),
      actions: [
        // Select all
        TextButton(
          onPressed: _selectAll,
          child: Text(
            'All',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.8),
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        // 3-dot menu for selected items
        IconButton(
          icon: const Icon(Icons.more_vert_rounded, color: Colors.white),
          onPressed: _selected.isEmpty ? null : _showMultiSelectMenu,
        ),
      ],
    );
  }

  // ── List ───────────────────────────────────────────────────────────────────
  Widget _buildList() {
    final visible = _visibleItems;
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: visible.length,
      itemBuilder: (_, i) {
        final item = visible[i];
        final selected = _selected.contains(item.id);
        return _selectMode
            ? _SelectableTile(
                item: item,
                selected: selected,
                onTap: () => _toggleSelect(item),
                onLongPress: () => _enterSelectMode(item),
              )
            : FileTile(
                item: item,
                onTap: () => _onTap(item),
                onShare: () => _showShareSheet(item),
                onMore: () => _showOptions(item),
                onDownload: () => _showDownloadDialog(item),
                onLongPress: () => _enterSelectMode(item),
              );
      },
    );
  }

  Widget _buildShimmer() {
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: List.generate(6, (_) => const ShimmerTile()),
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(Icons.folder_open_rounded,
            size: 72,
            color: Theme.of(context).brightness == Brightness.dark
                ? AppColors.bgDividerDark
                : AppColors.bgDivider),
        const SizedBox(height: 16),
        const Text('No files here yet',
            style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.textMid)),
        const SizedBox(height: 6),
        const Text('Tap + to upload or create',
            style: TextStyle(fontSize: 13, color: AppColors.textLight)),
      ]),
    );
  }
}

// ─────────────────────────────────────────────
//  SELECTABLE TILE  — shown in select mode
// ─────────────────────────────────────────────
class _SelectableTile extends StatelessWidget {
  final DriveItem item;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _SelectableTile({
    required this.item,
    required this.selected,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.blue.withValues(alpha: 0.08)
              : context.cardBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppColors.blue : context.divider,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(children: [
          // Checkbox
          AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 22,
            height: 22,
            margin: const EdgeInsets.only(right: 12),
            decoration: BoxDecoration(
              color: selected ? AppColors.blue : Colors.transparent,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: selected ? AppColors.blue : AppColors.textLight,
                width: 2,
              ),
            ),
            child: selected
                ? const Icon(Icons.check_rounded, color: Colors.white, size: 14)
                : null,
          ),

          // File icon
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: item.typeColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(item.typeIcon, color: item.typeColor, size: 20),
          ),
          const SizedBox(width: 12),

          // Name + meta
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.name,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: selected ? AppColors.blue : context.textPrimary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                const SizedBox(height: 3),
                Row(children: [
                  if (!item.isFolder) ...[
                    _ExtBadge(ext: item.extension, color: item.typeColor),
                    const SizedBox(width: 6),
                  ],
                  if (item.formattedDate.isNotEmpty)
                    Text(item.formattedDate,
                        style: const TextStyle(
                            fontSize: 11, color: AppColors.textLight)),
                  if (item.formattedSize.isNotEmpty) ...[
                    const Text(' · ',
                        style: TextStyle(
                            fontSize: 11, color: AppColors.textLight)),
                    Text(item.formattedSize,
                        style: const TextStyle(
                            fontSize: 11, color: AppColors.textLight)),
                  ],
                ]),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}

class _ExtBadge extends StatelessWidget {
  final String ext;
  final Color color;
  const _ExtBadge({required this.ext, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration:
          BoxDecoration(color: color, borderRadius: BorderRadius.circular(4)),
      child: Text(ext,
          style: const TextStyle(
              fontSize: 9, color: Colors.white, fontWeight: FontWeight.w700)),
    );
  }
}

// ─────────────────────────────────────────────
//  MULTI SELECT SHEET
// ─────────────────────────────────────────────
class _MultiSelectSheet extends StatelessWidget {
  final int count;
  final VoidCallback onShare;
  final VoidCallback onDownload;
  final VoidCallback onZipDownload;
  final VoidCallback onDelete;
  final VoidCallback onSelectAll;
  final VoidCallback onClearSelect;
  final bool isOrgMode;
  final bool isAdmin;

  const _MultiSelectSheet({
    required this.count,
    required this.onShare,
    required this.onDownload,
    required this.onZipDownload,
    required this.onDelete,
    required this.onSelectAll,
    required this.onClearSelect,
    this.isOrgMode = false,
    this.isAdmin = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
                color: AppColors.bgDivider,
                borderRadius: BorderRadius.circular(2))),
        const SizedBox(height: 16),

        // Header
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.blue.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.check_circle_rounded,
                  color: AppColors.blue, size: 16),
              const SizedBox(width: 6),
              Text('$count item${count != 1 ? "s" : ""} selected',
                  style: const TextStyle(
                      color: AppColors.blue,
                      fontWeight: FontWeight.w700,
                      fontSize: 13)),
            ]),
          ),
          const Spacer(),
          TextButton(
            onPressed: onSelectAll,
            child: const Text('Select All'),
          ),
        ]),

        const SizedBox(height: 16),
        const Divider(height: 1),
        const SizedBox(height: 12),

        // Actions grid
        GridView.count(
          shrinkWrap: true,
          crossAxisCount: 3,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.1,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            _GridAction(
              icon: Icons.share_rounded,
              label: 'Share All',
              color: AppColors.teal,
              onTap: onShare,
            ),
            _GridAction(
              icon: Icons.download_rounded,
              label: 'Download',
              color: AppColors.blue,
              onTap: onDownload,
            ),
            _GridAction(
              icon: Icons.folder_zip_rounded,
              label: 'Zip & Save',
              color: AppColors.orange,
              onTap: onZipDownload,
            ),
            if (!isOrgMode || isAdmin)
              _GridAction(
                icon: Icons.delete_rounded,
                label: 'Delete All',
                color: AppColors.error,
                onTap: onDelete,
              ),
            _GridAction(
              icon: Icons.select_all_rounded,
              label: 'Select All',
              color: AppColors.indigo,
              onTap: onSelectAll,
            ),
            _GridAction(
              icon: Icons.deselect_rounded,
              label: 'Clear',
              color: AppColors.textLight,
              onTap: onClearSelect,
            ),
          ],
        ),
        const SizedBox(height: 8),
      ]),
    );
  }
}

class _GridAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _GridAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 6),
          Text(label,
              style: TextStyle(
                  fontSize: 11, color: color, fontWeight: FontWeight.w600),
              textAlign: TextAlign.center),
        ]),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  FAB MENU SHEET
// ─────────────────────────────────────────────
class _FabMenuSheet extends StatelessWidget {
  final VoidCallback onUpload;
  final VoidCallback onCreateFolder;
  final VoidCallback onNotepad;

  const _FabMenuSheet({
    required this.onUpload,
    required this.onCreateFolder,
    required this.onNotepad,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
                color: AppColors.bgDivider,
                borderRadius: BorderRadius.circular(2))),
        const SizedBox(height: 20),
        Text('What would you like to do?',
            style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: context.textPrimary)),
        const SizedBox(height: 20),
        _FabOption(
            icon: Icons.upload_file_rounded,
            label: 'Upload File',
            description: 'Upload from your phone storage',
            color: AppColors.blue,
            onTap: onUpload),
        const SizedBox(height: 12),
        _FabOption(
            icon: Icons.create_new_folder_rounded,
            label: 'Create Folder',
            description: 'Create a new folder here',
            color: AppColors.orange,
            onTap: onCreateFolder),
        const SizedBox(height: 12),
        _FabOption(
            icon: Icons.note_add_rounded,
            label: 'New Note',
            description: 'Write a note and save to Drive',
            color: AppColors.teal,
            onTap: onNotepad),
        const SizedBox(height: 8),
      ]),
    );
  }
}

class _FabOption extends StatelessWidget {
  final IconData icon;
  final String label;
  final String description;
  final Color color;
  final VoidCallback onTap;

  const _FabOption({
    required this.icon,
    required this.label,
    required this.description,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Row(children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(label,
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: context.textPrimary)),
                Text(description,
                    style: TextStyle(
                        fontSize: 12, color: context.textHint)),
              ])),
          Icon(Icons.arrow_forward_ios_rounded, size: 14, color: color),
        ]),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  SHARE BOTTOM SHEET
// ─────────────────────────────────────────────
class _ShareSheet extends StatefulWidget {
  final DriveItem item;
  const _ShareSheet({required this.item});

  @override
  State<_ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<_ShareSheet> {
  bool _loading = false;

  Future<void> _shareViaLink() async {
    setState(() => _loading = true);
    try {
      final link = await DriveService.makePublic(widget.item.id);
      if (!mounted) return;
      Navigator.pop(context);
      await SharePlus.instance.share(ShareParams(
        text: '${widget.item.name}\n\n$link',
        subject: 'DocSky: ${widget.item.name}',
      ));
    } catch (e) {
      setState(() => _loading = false);
      _toast('Error: $e');
    }
  }

  Future<void> _copyLink() async {
    setState(() => _loading = true);
    try {
      final link = await DriveService.makePublic(widget.item.id);
      await Clipboard.setData(ClipboardData(text: link));
      if (!mounted) return;
      Navigator.pop(context);
      _toast('Link copied!');
    } catch (e) {
      setState(() => _loading = false);
      _toast('Error: $e');
    }
  }

  Future<void> _shareEmail() async {
    Navigator.pop(context);
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Share with Email'),
        content: TextField(
            controller: ctrl,
            keyboardType: TextInputType.emailAddress,
            decoration:
                const InputDecoration(hintText: 'recipient@example.com')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              final email = ctrl.text.trim();
              if (email.isEmpty) return;
              try {
                await DriveService.shareWithEmail(widget.item.id, email);
                _toast('Shared with $email ✅');
              } catch (e) {
                _toast('Error: $e');
              }
            },
            child: const Text('Share'),
          ),
        ],
      ),
    );
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
                color: AppColors.bgDivider,
                borderRadius: BorderRadius.circular(2))),
        const SizedBox(height: 16),
        Text('Share: ${widget.item.name}',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            maxLines: 1,
            overflow: TextOverflow.ellipsis),
        const SizedBox(height: 20),
        if (_loading)
          const Padding(
              padding: EdgeInsets.all(16), child: CircularProgressIndicator())
        else ...[
          _SheetTile(
              icon: Icons.link_rounded,
              label: 'Copy shareable link',
              color: AppColors.blue,
              onTap: _copyLink),
          _SheetTile(
              icon: Icons.ios_share_rounded,
              label: 'Share via apps',
              color: AppColors.teal,
              onTap: _shareViaLink),
          _SheetTile(
              icon: Icons.email_rounded,
              label: 'Share with email',
              color: AppColors.orange,
              onTap: _shareEmail),
        ],
        const SizedBox(height: 8),
      ]),
    );
  }
}

// ─────────────────────────────────────────────
//  OPTIONS SHEET  — 3-dot
// ─────────────────────────────────────────────
class _OptionsSheet extends StatelessWidget {
  final DriveItem item;
  final VoidCallback onOpen;
  final VoidCallback onShare;
  final VoidCallback onDownload;
  final VoidCallback onRename;
  final VoidCallback onMove;
  final VoidCallback onNewFolder;
  final VoidCallback onDelete;
  final bool isOrgMode;
  final bool isAdmin;

  const _OptionsSheet({
    required this.item,
    required this.onOpen,
    required this.onShare,
    required this.onDownload,
    required this.onRename,
    required this.onMove,
    required this.onNewFolder,
    required this.onDelete,
    this.isOrgMode = false,
    this.isAdmin = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
                color: AppColors.bgDivider,
                borderRadius: BorderRadius.circular(2))),
        const SizedBox(height: 16),
        Text(item.name,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            maxLines: 1,
            overflow: TextOverflow.ellipsis),
        const SizedBox(height: 12),
        if (!item.isFolder)
          _SheetTile(
              icon: Icons.open_in_new_rounded,
              label: 'Open in browser',
              color: AppColors.blue,
              onTap: onOpen),
        _SheetTile(
            icon: Icons.share_rounded,
            label: 'Share',
            color: AppColors.teal,
            onTap: onShare),
        _SheetTile(
            icon: Icons.download_rounded,
            label: item.isFolder ? 'Download folder' : 'Download file',
            color: AppColors.indigo,
            onTap: onDownload),
        if (!isOrgMode || isAdmin)
          _SheetTile(
              icon: Icons.drive_file_rename_outline_rounded,
              label: 'Rename',
              color: AppColors.orange,
              onTap: onRename),
        if (!isOrgMode || isAdmin)
          _SheetTile(
              icon: Icons.drive_file_move_rounded,
              label: 'Move to folder',
              color: AppColors.purple,
              onTap: onMove),
        if (!isOrgMode || isAdmin)
          _SheetTile(
              icon: Icons.create_new_folder_rounded,
              label: 'New sub-folder',
              color: AppColors.green,
              onTap: onNewFolder),
        if (!isOrgMode || isAdmin)
          _SheetTile(
              icon: Icons.delete_rounded,
              label: 'Move to trash',
              color: AppColors.error,
              onTap: onDelete),
        const SizedBox(height: 8),
      ]),
    );
  }
}

class _SheetTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _SheetTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      contentPadding: EdgeInsets.zero,
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10)),
        child: Icon(icon, color: color, size: 20),
      ),
      title: Text(label,
          style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: context.textPrimary)),
    );
  }
}

// ─────────────────────────────────────────────
//  NOTEPAD SCREEN
// ─────────────────────────────────────────────
class NotepadScreen extends StatefulWidget {
  final String parentFolderId;
  const NotepadScreen({super.key, required this.parentFolderId});

  @override
  State<NotepadScreen> createState() => _NotepadScreenState();
}

class _NotepadScreenState extends State<NotepadScreen> {
  final _titleCtrl = TextEditingController();
  final _bodyCtrl = TextEditingController();
  bool _saving = false;

  Future<void> _save() async {
    final title = _titleCtrl.text.trim();
    final body = _bodyCtrl.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Please enter a title')));
      return;
    }
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      final content = '# $title\n\n$body';
      await DriveService.uploadBytes(
        fileName: '$title.txt',
        mimeType: 'text/plain',
        bytes: utf8.encode(content),
        parentFolderId: widget.parentFolderId,
      );
      if (mounted) {
        messenger.showSnackBar(
            const SnackBar(content: Text('✅ Note saved to Drive!')));
        navigator.pop(true);
      }
    } catch (e) {
      if (mounted) setState(() => _saving = false);
      messenger.showSnackBar(SnackBar(content: Text('Error saving: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: AppColors.navy,
        leading: const BackButton(color: Colors.white),
        title: const Text('New Note',
            style: TextStyle(color: Colors.white, fontSize: 16)),
        actions: [
          _saving
              ? const Padding(
                  padding: EdgeInsets.all(16),
                  child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white)))
              : TextButton(
                  onPressed: _save,
                  child: const Text('Save to Drive',
                      style: TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w700))),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(children: [
          TextField(
            controller: _titleCtrl,
            style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: context.textPrimary),
            decoration: const InputDecoration(
              hintText: 'Note title…',
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              filled: false,
            ),
          ),
          const Divider(),
          Expanded(
            child: TextField(
              controller: _bodyCtrl,
              maxLines: null,
              expands: true,
              style: TextStyle(
                  fontSize: 15, color: context.textSecond, height: 1.6),
              decoration: const InputDecoration(
                hintText: 'Start writing your note…',
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
