import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/models.dart';
import '../services/drive_service.dart';
import '../theme/app_theme.dart';
import '../widgets/widgets.dart';
import 'file_viewer_screen.dart';
import 'folder_screen.dart';

class SearchScreen extends StatefulWidget {
  final String? rootFolderId;
  const SearchScreen({super.key, this.rootFolderId});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _ctrl  = TextEditingController();
  final _focus = FocusNode();
  List<DriveItem> _results = [];
  bool _searching          = false;
  bool _hasSearched        = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
        (_) => _focus.requestFocus());
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _search(String query) async {
    final q = query.trim();
    if (q.isEmpty) {
      setState(() { _results = []; _hasSearched = false; });
      return;
    }
    setState(() { _searching = true; _hasSearched = true; });
    try {
      final results = await DriveService.searchFiles(
          q, parentId: widget.rootFolderId);
      setState(() { _results = results; _searching = false; });
    } catch (e) {
      setState(() => _searching = false);
      _toast('Search error: $e');
    }
  }

  // ── Open folder or in-app file viewer ──────────────────────────────────────
  void _openItem(DriveItem item) {
    if (item.isFolder) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => FolderScreen(
            folderId: item.id,
            folderName: item.name,
            color: AppColors.blue,
          ),
        ),
      );
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => FileViewerScreen(item: item),
        ),
      );
    }
  }

  Future<void> _openInBrowser(DriveItem item) async {
    final url = item.webViewLink ??
        'https://drive.google.com/file/d/${item.id}/view';
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  // ── Share sheet ────────────────────────────────────────────────────────────
  void _shareItem(DriveItem item) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _SearchShareSheet(item: item),
    );
  }

  // ── Download popup ─────────────────────────────────────────────────────────
  void _downloadItem(DriveItem item) {
    showDialog(
      context: context,
      builder: (_) => DownloadDialog(
        item:          item,
        onDownload:    () => _doDownload(item),
        onZipDownload: () => _doZipDownload(item),
      ),
    );
  }

  Future<void> _doDownload(DriveItem item) async {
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

  Future<void> _doZipDownload(DriveItem item) async {
    _toast('Creating zip…');
    try {
      final path = await DriveService.downloadFolderAsZip(item);
      _toastWithShare('✅ Zip saved: $path', path);
    } catch (e) {
      _toast('Error: $e');
    }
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

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: AppColors.navy,
        leading: const BackButton(color: Colors.white),
        title: TextField(
          controller:  _ctrl,
          focusNode:   _focus,
          style:       const TextStyle(color: Colors.white, fontSize: 15),
          cursorColor: Colors.white,
          decoration: InputDecoration(
            hintText:  'Search documents, folders…',
            hintStyle: const TextStyle(color: Colors.white54),
            border:    InputBorder.none,
            filled:    false,
            suffixIcon: _ctrl.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear_rounded,
                        color: Colors.white54, size: 18),
                    onPressed: () {
                      _ctrl.clear();
                      setState(() {
                        _results    = [];
                        _hasSearched = false;
                      });
                    },
                  )
                : null,
          ),
          onChanged: (v) {
            setState(() {});
            if (v.trim().length >= 2) _search(v);
          },
          onSubmitted: _search,
        ),
      ),

      body: Column(children: [
        // Result count bar
        if (_hasSearched && !_searching)
          Container(
            color: Theme.of(context).colorScheme.surface,
            padding: const EdgeInsets.symmetric(
                horizontal: 16, vertical: 10),
            child: Row(children: [
              const Icon(Icons.search_rounded,
                  size: 14, color: AppColors.textLight),
              const SizedBox(width: 6),
              Text(
                '${_results.length} result${_results.length != 1 ? "s" : ""}'
                ' for "${_ctrl.text.trim()}"',
                style: const TextStyle(
                    fontSize: 12, color: AppColors.textMid),
              ),
            ]),
          ),

        // Body
        Expanded(
          child: _searching
              ? const Center(child: CircularProgressIndicator())
              : !_hasSearched
                  ? _buildHint()
                  : _results.isEmpty
                      ? _buildNoResults()
                      : ListView.builder(
                          padding:
                              const EdgeInsets.symmetric(vertical: 8),
                          itemCount: _results.length,
                          itemBuilder: (_, i) => FileTile(
                            item:       _results[i],
                            onTap:      () => _openItem(_results[i]),
                            onShare:    () => _shareItem(_results[i]),
                            onDownload: () => _downloadItem(_results[i]),
                            onMore:     () => _showOptions(_results[i]),
                          ),
                        ),
        ),
      ]),
    );
  }

  // ── Options 3-dot ──────────────────────────────────────────────────────────
  void _showOptions(DriveItem item) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 40, height: 4,
            decoration: BoxDecoration(
              color: AppColors.bgDivider,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 16),
          Text(item.name,
              style: const TextStyle(
                  fontSize: 14, fontWeight: FontWeight.w600),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
          const SizedBox(height: 12),
          if (!item.isFolder)
            _OptionTile(
              icon:  Icons.open_in_new_rounded,
              label: 'Open in browser',
              color: AppColors.blue,
              onTap: () { Navigator.pop(context); _openInBrowser(item); },
            ),
          _OptionTile(
            icon:  Icons.share_rounded,
            label: 'Share',
            color: AppColors.teal,
            onTap: () { Navigator.pop(context); _shareItem(item); },
          ),
          _OptionTile(
            icon:  Icons.download_rounded,
            label: 'Download',
            color: AppColors.indigo,
            onTap: () { Navigator.pop(context); _downloadItem(item); },
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  Widget _buildHint() {
    return Center(
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(Icons.manage_search_rounded,
            size: 72, color: AppColors.bgDivider),
        const SizedBox(height: 16),
        const Text('Search your documents',
            style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.textMid)),
        const SizedBox(height: 6),
        const Text('Type at least 2 characters',
            style: TextStyle(fontSize: 13, color: AppColors.textLight)),
      ]),
    );
  }

  Widget _buildNoResults() {
    return Center(
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(Icons.search_off_rounded,
            size: 72, color: AppColors.bgDivider),
        const SizedBox(height: 16),
        const Text('No results found',
            style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.textMid)),
        const SizedBox(height: 6),
        const Text('Try a different search term',
            style: TextStyle(fontSize: 13, color: AppColors.textLight)),
      ]),
    );
  }
}

// ─────────────────────────────────────────────
//  SEARCH SHARE SHEET
// ─────────────────────────────────────────────
class _SearchShareSheet extends StatefulWidget {
  final DriveItem item;
  const _SearchShareSheet({required this.item});

  @override
  State<_SearchShareSheet> createState() => _SearchShareSheetState();
}

class _SearchShareSheetState extends State<_SearchShareSheet> {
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
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 40, height: 4,
          decoration: BoxDecoration(
            color: AppColors.bgDivider,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(height: 16),
        Text('Share: ${widget.item.name}',
            style: const TextStyle(
                fontSize: 15, fontWeight: FontWeight.w700),
            maxLines: 1,
            overflow: TextOverflow.ellipsis),
        const SizedBox(height: 20),
        if (_loading)
          const Padding(
            padding: EdgeInsets.all(16),
            child: CircularProgressIndicator(),
          )
        else ...[
          _OptionTile(
            icon:  Icons.ios_share_rounded,
            label: 'Share via apps',
            color: AppColors.teal,
            onTap: _shareViaLink,
          ),
        ],
        const SizedBox(height: 8),
      ]),
    );
  }
}

// ─────────────────────────────────────────────
//  OPTION TILE  — reusable
// ─────────────────────────────────────────────
class _OptionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _OptionTile({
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
          borderRadius: BorderRadius.circular(10),
        ),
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