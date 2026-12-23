import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/models.dart';
import '../services/auth_service.dart';
import '../services/drive_service.dart';
import '../theme/app_theme.dart';
import '../widgets/widgets.dart';
import 'folder_screen.dart';
import 'search_screen.dart';
import 'login_screen.dart';
import 'about_us_screen.dart';
import 'trash_screen.dart';
import '../main.dart';
import '../widgets/app_drawer.dart';

class HomeScreen extends StatefulWidget {
  final AppUser user;
  const HomeScreen({super.key, required this.user});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String? _rootFolderId;
  bool _initialising = true;
  String _statusMsg  = 'Connecting to Google Drive…';
  int _usedBytes     = 0;
  int _totalBytes    = 0;

  List<AicteFolder> get _structure => widget.user.mode == AppMode.official
      ? officialStructure
      : personalStructure;

  String get _rootFolderName => widget.user.workspaceName ??(widget.user.mode == AppMode.official
        ? 'AICTE DocSky'
        : 'Personal DocSky');


  @override
  void initState() {
    super.initState();
    _init();
  }

  // ── Init ───────────────────────────────────────────────────────────────────
  Future<void> _init() async {
    setState(() {
      _initialising = true;
      _statusMsg    = 'Connecting to Google Drive…';
    });
    try {
      await DriveService.init();
      setState(() => _statusMsg = 'Setting up folder structure…');
      if (widget.user.rootFolderId != null) {_rootFolderId = widget.user.rootFolderId!;
      } else {
      _rootFolderId = await DriveService.getOrCreateRootFolder(
      _rootFolderName,
      _structure,
      );
     }
      final (used, total) = await DriveService.getStorageQuota();
      setState(() {
        _usedBytes    = used;
        _totalBytes   = total;
        _statusMsg    = '● Connected  •  ${widget.user.email}';
        _initialising = false;
      });
    } catch (e) {
      setState(() {
        _statusMsg    = '✕ ${e.toString().split('\n').first}';
        _initialising = false;
      });
    }
  }

  // ── Open category folder ───────────────────────────────────────────────────
  void _openFolder(AicteFolder aicteFolder) async {
    if (_rootFolderId == null) return;
    try {
      final items = await DriveService.listFiles(_rootFolderId!);
      final target = items.firstWhere(
        (i) => i.name == aicteFolder.folderName && i.isFolder,
        orElse: () => DriveItem(
          id:       _rootFolderId!,
          name:     aicteFolder.folderName,
          mimeType: 'application/vnd.google-apps.folder',
        ),
      );
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => FolderScreen(
            folderId:   target.id,
            folderName: aicteFolder.displayName,
            color:      aicteFolder.color,
          ),
        ),
      );
    } catch (_) {}
  }

  // ── FAB popup ──────────────────────────────────────────────────────────────
  void _showFabMenu() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? AppColors.bgCardDark
          : Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _FabMenuSheet(
        onUpload:       () { Navigator.pop(context); _uploadFile(); },
        onCreateFolder: () { Navigator.pop(context); _createFolderDialog(); },
        onNotepad:      () { Navigator.pop(context); _openNotepad(); },
      ),
    );
  }

  Future<void> _uploadFile() async {
    if (_rootFolderId == null) return;
    Navigator.push(context, MaterialPageRoute(
      builder: (_) => FolderScreen(
        folderId:         _rootFolderId!,
        folderName:       _rootFolderName,
        color:            AppColors.navy,
        openUploadOnLoad: true,
      ),
    ));
  }

  void _createFolderDialog() {
    if (_rootFolderId == null) return;
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20)),
        title: const Text('New Folder'),
        content: TextField(
          controller: ctrl,
          autofocus:  true,
          decoration: const InputDecoration(hintText: 'Folder name'),
        ),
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
                await DriveService.createFolder(name, _rootFolderId!);
                _toast('Folder "$name" created!');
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

  void _openNotepad() {
    if (_rootFolderId == null) return;
    Navigator.push(context, MaterialPageRoute(
      builder: (_) => NotepadScreen(parentFolderId: _rootFolderId!),
    ));
  }

  // ── Sign out ───────────────────────────────────────────────────────────────
  Future<void> _signOut() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20)),
        title: const Text('Sign out?'),
        content: Text(
          'Sign out of ${widget.user.mode == AppMode.official ? "Official" : "Personal"} workspace?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sign Out',
                style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (confirm == true && mounted) {
      final navigator = Navigator.of(context);
      await AuthService.signOut(widget.user.mode);
      if (!mounted) return;
      navigator.pushReplacement(
          MaterialPageRoute(builder: (_) => const LoginScreen()));
    }
  }

  void _switchWorkspace() {
    Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const LoginScreen()));
  }

  void _goBackToWorkspaces() {
    Navigator.pop(context);
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12)),
    ));
  }

  // ── Build ──────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final isDark =
        Theme.of(context).brightness == Brightness.dark;
    final bgColor =
        isDark ? AppColors.bgPageDark : AppColors.bgPage;

    return PopScope(
      canPop: true,
      child: Scaffold(
        backgroundColor: bgColor,
        drawer: const AppDrawer(),
        body: CustomScrollView(
          slivers: [
            _buildAppBar(),
            SliverToBoxAdapter(child: _buildUserHeader()),
            SliverToBoxAdapter(child: _buildStatusCard()),
            if (_totalBytes > 0)
              SliverToBoxAdapter(child: _buildStorageRow()),
            const SliverToBoxAdapter(
                child: SectionHeader(title: 'Document Categories')),
            _buildFolderGrid(),
            const SliverToBoxAdapter(child: SizedBox(height: 100)),
          ],
        ),
        floatingActionButton: FloatingActionButton(
          onPressed: _showFabMenu,
          backgroundColor: AppColors.navy,
          child: const Icon(
              Icons.add_rounded, color: Colors.white, size: 28),
        ),
      ),
    );
  }

  // ── AppBar ─────────────────────────────────────────────────────────────────
  SliverAppBar _buildAppBar() {
    final isOfficial = widget.user.mode == AppMode.official;
    return SliverAppBar(
      expandedHeight: 0,
      floating: true,
      pinned: true,
      backgroundColor: AppColors.navy,
      systemOverlayStyle: SystemUiOverlayStyle.light,
      automaticallyImplyLeading: false,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back, color: Colors.white),
        onPressed: _goBackToWorkspaces,
      ),
      title: Row(children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            isOfficial
                ? Icons.business_center_rounded
                : Icons.person_rounded,
            color: Colors.white,
            size: 16,
          ),
        ),
        const SizedBox(width: 10),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.user.workspaceName ?? 'DocSky',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Colors.white)),
          Text(
            isOfficial
                ? 'Official Workspace'
                : 'Personal Workspace',
            style: const TextStyle(
                fontSize: 10, color: Colors.white60),
          ),
        ]),
      ]),
      actions: [
        // Menu
        Builder(
          builder: (context) => IconButton(
            icon: const Icon(Icons.menu, color: Colors.white),
            onPressed: () => Scaffold.of(context).openDrawer(),
          ),
        ),
        // Search
        IconButton(
          icon: const Icon(Icons.search_rounded, color: Colors.white),
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  SearchScreen(rootFolderId: _rootFolderId),
            ),
          ),
        ),

        // 3-dot menu
        PopupMenuButton<String>(
          icon: const Icon(
              Icons.more_vert_rounded, color: Colors.white),
          onSelected: (v) {
            if (v == 'logout') _signOut();
            if (v == 'switch') _switchWorkspace();
            if (v == 'trash') {
              Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const TrashScreen()));
            }
            if (v == 'about') {
              Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const AboutUsScreen()));
            }
          },
          itemBuilder: (_) => [

            // ── Dark mode toggle ─────────────────────────────────────────
            PopupMenuItem(
              enabled: false,
              padding: EdgeInsets.zero,
              child: StatefulBuilder(
                builder: (ctx, setInnerState) {
                  final dark =
                      themeNotifier.value == ThemeMode.dark;
                  return SwitchListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 0),
                    secondary: Icon(
                      dark
                          ? Icons.dark_mode_rounded
                          : Icons.light_mode_rounded,
                      size: 18,
                      color: dark
                          ? Colors.amber
                          : AppColors.blue,
                    ),
                    title: Text(
                      dark ? 'Dark Mode' : 'Light Mode',
                      style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500),
                    ),
                    value: dark,
                    activeThumbColor: AppColors.blue,
                    onChanged: (val) async {
                      themeNotifier.value =
                          val ? ThemeMode.dark : ThemeMode.light;
                      await saveTheme(val);
                      setInnerState(() {});
                    },
                  );
                },
              ),
            ),

            const PopupMenuDivider(),

            // ── Trash ────────────────────────────────────────────────────
            const PopupMenuItem(
              value: 'trash',
              child: Row(children: [
                Icon(Icons.delete_outline_rounded,
                    size: 18, color: AppColors.orange),
                SizedBox(width: 8),
                Text('Trash'),
              ]),
            ),

            // ── About Us ─────────────────────────────────────────────────
            const PopupMenuItem(
              value: 'about',
              child: Row(children: [
                Icon(Icons.info_outline_rounded,
                    size: 18, color: AppColors.blue),
                SizedBox(width: 8),
                Text('About Us'),
              ]),
            ),

            // ── Switch workspace ─────────────────────────────────────────
            const PopupMenuItem(
              value: 'switch',
              child: Row(children: [
                Icon(Icons.swap_horiz_rounded, size: 18),
                SizedBox(width: 8),
                Text('Switch Workspace'),
              ]),
            ),

            // ── Sign out ─────────────────────────────────────────────────
            const PopupMenuItem(
              value: 'logout',
              child: Row(children: [
                Icon(Icons.logout_rounded,
                    size: 18, color: AppColors.error),
                SizedBox(width: 8),
                Text('Sign Out',
                    style: TextStyle(color: AppColors.error)),
              ]),
            ),
          ],
        ),
      ],
    );
  }

  // ── User header ────────────────────────────────────────────────────────────
  Widget _buildUserHeader() {
    final isOfficial = widget.user.mode == AppMode.official;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isOfficial
              ? [AppColors.navy, AppColors.blue]
              : [
                  const Color(0xFF1565C0),
                  const Color(0xFF42A5F5)
                ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy.withValues(alpha: 0.2),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(children: [
        CircleAvatar(
          radius: 24,
          backgroundColor:
              Colors.white.withValues(alpha: 0.2),
          backgroundImage: widget.user.photoUrl != null
              ? NetworkImage(widget.user.photoUrl!)
              : null,
          child: widget.user.photoUrl == null
              ? const Icon(Icons.person_rounded,
                  color: Colors.white, size: 24)
              : null,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.user.name,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(widget.user.email,
                    style: const TextStyle(
                        color: Colors.white70, fontSize: 12),
                    overflow: TextOverflow.ellipsis),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    isOfficial
                        ? 'Official Workspace'
                        : 'Personal Workspace',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w600),
                  ),
                ),
              ]),
        ),
      ]),
    );
  }

  // ── Status card ────────────────────────────────────────────────────────────
  Widget _buildStatusCard() {
    final isError = _statusMsg.startsWith('✕');
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.symmetric(
          horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isError
            ? AppColors.error.withValues(alpha: 0.06)
            : AppColors.success.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: isError
                ? AppColors.error.withValues(alpha: 0.2)
                : AppColors.success.withValues(alpha: 0.2)),
      ),
      child: Row(children: [
        if (_initialising)
          const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                  strokeWidth: 2, color: AppColors.blue))
        else
          Icon(
              isError
                  ? Icons.error_outline_rounded
                  : Icons.cloud_done_rounded,
              size: 16,
              color: isError
                  ? AppColors.error
                  : AppColors.success),
        const SizedBox(width: 10),
        Expanded(
          child: Text(_statusMsg,
              style: TextStyle(
                  fontSize: 12,
                  color: isError
                      ? AppColors.error
                      : AppColors.success,
                  fontWeight: FontWeight.w500)),
        ),
        if (!_initialising && !isError)
          GestureDetector(
            onTap: _init,
            child: const Icon(Icons.refresh_rounded,
                size: 16, color: AppColors.textLight),
          ),
      ]),
    );
  }

  // ── Storage bar ────────────────────────────────────────────────────────────
  Widget _buildStorageRow() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: StorageBar(
          usedBytes: _usedBytes, totalBytes: _totalBytes),
    );
  }

  // ── Folder grid ────────────────────────────────────────────────────────────
  SliverPadding _buildFolderGrid() {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverGrid(
        delegate: SliverChildBuilderDelegate(
          (ctx, i) => FolderCard(
            folder: _structure[i],
            onTap:  () => _openFolder(_structure[i]),
          ),
          childCount: _structure.length,
        ),
        gridDelegate:
            const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount:   2,
          crossAxisSpacing: 10,
          mainAxisSpacing:  10,
          childAspectRatio: 0.85,
        ),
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
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(height: 20),
        const Text('What would you like to do?',
            style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700)),
        const SizedBox(height: 20),
        _FabOption(
          icon:        Icons.upload_file_rounded,
          label:       'Upload File',
          description: 'Upload from your phone storage',
          color:       AppColors.blue,
          onTap:       onUpload,
        ),
        const SizedBox(height: 12),
        _FabOption(
          icon:        Icons.create_new_folder_rounded,
          label:       'Create Folder',
          description: 'Create a new folder here',
          color:       AppColors.orange,
          onTap:       onCreateFolder,
        ),
        const SizedBox(height: 12),
        _FabOption(
          icon:        Icons.note_add_rounded,
          label:       'New Note',
          description: 'Write a note and save to Drive',
          color:       AppColors.teal,
          onTap:       onNotepad,
        ),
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
          border:
              Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Row(children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700)),
                  Text(description,
                      style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textLight)),
                ]),
          ),
          Icon(Icons.arrow_forward_ios_rounded,
              size: 14, color: color),
        ]),
      ),
    );
  }
}