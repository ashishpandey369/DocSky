import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/models.dart';
import '../services/org_service.dart';
import '../services/drive_service.dart';
import '../theme/app_theme.dart';
import '../widgets/widgets.dart';
import 'folder_screen.dart';
import 'search_screen.dart';
import 'about_us_screen.dart';
import '../models/organisation.dart';
import '../main.dart';

class OrgHomeScreen extends StatefulWidget {
  final String orgId;
  final String orgName;
  final String orgType;
  final String memberEmail;
  final String memberName;
  final String memberRole;
  final String driveFolderId;

  const OrgHomeScreen({
    super.key,
    required this.orgId,
    required this.orgName,
    required this.orgType,
    required this.memberEmail,
    required this.memberName,
    required this.memberRole,
    required this.driveFolderId,
  });

  @override
  State<OrgHomeScreen> createState() => _OrgHomeScreenState();
}

class _OrgHomeScreenState extends State<OrgHomeScreen> {
  String? _orgPassword;
  List<OrgMember> _members = [];
  int _storageUsed = 0;
  int _storageTotal = 0;
  bool _initialising = true;
  String _statusMsg = 'Connecting to Google Drive…';
  bool _showPassword = false;

  bool get _isAdmin => widget.memberRole == 'admin';

  List<AicteFolder> get _structure => officialStructure;

  @override
  void initState() {
    super.initState();
    _loadOrgPassword();
    _loadMembers();
    _init();
  }

  Future<void> _init() async {
    setState(() {
      _initialising = true;
      _statusMsg = 'Connecting to Google Drive…';
    });
    try {
      await DriveService.init(email: widget.memberEmail);
      setState(() => _statusMsg = 'Setting up folder structure…');
      final (used, total) = await DriveService.getStorageQuota();
      if (mounted) {
        setState(() {
          _storageUsed = used;
          _storageTotal = total;
          _statusMsg = '● Connected  • ${widget.memberEmail}';
          _initialising = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _statusMsg = '✕ ${e.toString().split('\n').first}';
          _initialising = false;
        });
      }
    }
  }

  Future<void> _loadOrgPassword() async {
    try {
      final org = await OrgService.getOrg(widget.orgId);
      if (org != null && mounted) {
        setState(() => _orgPassword = org.passwordVisible);
      }
    } catch (_) {}
  }

  Future<void> _loadMembers() async {
    try {
      final org = await OrgService.getOrg(widget.orgId);
      if (org != null && mounted) {
        setState(() {
          _members = org.members;
        });
      }
    } catch (_) {}
  }

  void _openFolder(AicteFolder folder) async {
    try {
      final items = await DriveService.listFiles(widget.driveFolderId);
      final target = items.firstWhere(
        (i) => i.name == folder.folderName && i.isFolder,
        orElse: () => DriveItem(
          id: widget.driveFolderId,
          name: folder.folderName,
          mimeType: 'application/vnd.google-apps.folder',
        ),
      );
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => FolderScreen(
            folderId: target.id,
            folderName: folder.displayName,
            color: folder.color,
            isOrgMode: true,
            isAdmin: _isAdmin,
          ),
        ),
      );
    } catch (_) {}
  }

  void _showFabMenu() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? AppColors.bgCardDark
          : Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _FabMenuSheet(
        onUpload: () {
          Navigator.pop(context);
          _uploadFile();
        },
        onCreateFolder: () {
          Navigator.pop(context);
          _createFolderDialog();
        },
        onNotepad: () {
          Navigator.pop(context);
          _openNotepad();
        },
      ),
    );
  }

  Future<void> _uploadFile() async {
    Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => FolderScreen(
            folderId: widget.driveFolderId,
            folderName: widget.orgName,
            color: AppColors.navy,
            openUploadOnLoad: true,
            isOrgMode: true,
            isAdmin: _isAdmin,
          ),
        ));
  }

  void _createFolderDialog() {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('New Folder'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Folder name'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              final name = ctrl.text.trim();
              if (name.isEmpty) return;
              try {
                await DriveService.createFolder(name, widget.driveFolderId);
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
    Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => NotepadScreen(parentFolderId: widget.driveFolderId),
        ));
  }

  void _showOrgDetails() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _OrgDetailsSheet(
        orgId: widget.orgId,
        orgName: widget.orgName,
        orgType: widget.orgType,
        password: _orgPassword ?? '',
        members: _members,
        isAdmin: _isAdmin,
        onRefresh: _loadMembers,
        onRemoveMember: _removeMember,
        onLeaveOrg: _leaveOrg,
      ),
    );
  }

  Future<void> _removeMember(String memberEmail) async {
    if (!_isAdmin) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Remove Member?'),
        content: Text('Remove $memberEmail from organisation?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirm == true) {
      try {
        await OrgService.removeMember(
          orgId: widget.orgId,
          memberEmail: memberEmail,
        );
        _toast('Member removed');
        _loadMembers();
      } catch (e) {
        _toast('Error: $e');
      }
    }
  }

  Future<void> _leaveOrg() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Leave Organisation?'),
        content: const Text('You will lose access to all organisation files.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Leave', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirm == true && mounted) {
      await OrgService.clearOrgSession();
      _goBackToWorkspaces();
    }
  }

  void _goBackToWorkspaces() {
    Navigator.pop(context);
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? AppColors.bgPageDark : AppColors.bgPage;

    return PopScope(
      canPop: true,
      child: Scaffold(
        backgroundColor: bgColor,
        body: CustomScrollView(
          slivers: [
            _buildAppBar(),
            SliverToBoxAdapter(child: _buildUserHeader()),
            SliverToBoxAdapter(child: _buildStatusCard()),
            if (_storageTotal > 0) SliverToBoxAdapter(child: _buildStorageRow()),
            const SliverToBoxAdapter(child: SectionHeader(title: 'Document Categories')),
            _buildFolderGrid(),
            const SliverToBoxAdapter(child: SizedBox(height: 100)),
          ],
        ),
        floatingActionButton: FloatingActionButton(
          onPressed: _showFabMenu,
          backgroundColor: AppColors.navy,
          child: const Icon(Icons.add_rounded, color: Colors.white, size: 28),
        ),
      ),
    );
  }

  // ── AppBar ─────────────────────────────────────────────────────────────────
  SliverAppBar _buildAppBar() {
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
          child: const Icon(Icons.business_rounded, color: Colors.white, size: 16),
        ),
        const SizedBox(width: 10),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.orgName,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white)),
          Text('Organisation', style: const TextStyle(fontSize: 10, color: Colors.white60)),
        ]),
      ]),
      actions: [
        // Members
        IconButton(
          icon: const Icon(Icons.people_rounded, color: Colors.white),
          onPressed: _showOrgDetails,
        ),
        // Search
        IconButton(
          icon: const Icon(Icons.search_rounded, color: Colors.white),
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => SearchScreen(rootFolderId: widget.driveFolderId),
            ),
          ),
        ),
        // 3-dot menu
        PopupMenuButton<String>(
          icon: const Icon(Icons.more_vert_rounded, color: Colors.white),
          onSelected: (v) {
            if (v == 'leave') _leaveOrg();
          },
          itemBuilder: (_) => [
            // ── Dark mode toggle ─────────────────────────────────────────
            PopupMenuItem(
              enabled: false,
              padding: EdgeInsets.zero,
              child: StatefulBuilder(
                builder: (ctx, setInnerState) {
                  final dark = themeNotifier.value == ThemeMode.dark;
                  return SwitchListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
                    secondary: Icon(
                      dark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
                      size: 18,
                      color: dark ? Colors.amber : AppColors.blue,
                    ),
                    title: Text(
                      dark ? 'Dark Mode' : 'Light Mode',
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                    ),
                    value: dark,
                    activeColor: AppColors.blue,
                    onChanged: (val) async {
                      themeNotifier.value = val ? ThemeMode.dark : ThemeMode.light;
                      await saveTheme(val);
                      setInnerState(() {});
                    },
                  );
                },
              ),
            ),
            const PopupMenuDivider(),
            // ── About Us ─────────────────────────────────────────────────
            PopupMenuItem(
              value: 'about',
              child: Row(children: [
                Icon(Icons.info_outline_rounded, size: 18, color: AppColors.blue),
                const SizedBox(width: 8),
                Text('About Us'),
              ]),
              onTap: () {
                Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const AboutUsScreen()));
              },
            ),
            // ── Leave Organisation ─────────────────────────────────────────
            const PopupMenuItem(
              value: 'leave',
              child: Row(children: [
                Icon(Icons.logout_rounded, size: 18, color: AppColors.error),
                SizedBox(width: 8),
                Text('Leave Organisation', style: TextStyle(color: AppColors.error)),
              ]),
            ),
          ],
        ),
      ],
    );
  }

  // ── User header ────────────────────────────────────────────────────────────
  Widget _buildUserHeader() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.navy, AppColors.blue],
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: Colors.white.withValues(alpha: 0.2),
              child: const Icon(Icons.person_rounded, color: Colors.white, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.memberName,
                        style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(widget.memberEmail,
                        style: const TextStyle(color: Colors.white70, fontSize: 12), overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        _isAdmin ? 'Admin' : 'Member',
                        style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ]),
            ),
          ]),
          if (_isAdmin) ...[
            const SizedBox(height: 16),
            const Divider(color: Colors.white30, height: 1),
            const SizedBox(height: 12),
            const Text(
              'Organisation Credentials',
              style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Icon(Icons.tag_rounded, color: Colors.white70, size: 16),
                      const SizedBox(width: 8),
                      const Text('Org ID:  ', style: TextStyle(color: Colors.white70, fontSize: 12)),
                      Expanded(
                        child: Text(widget.orgId,
                            style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
                      ),
                      GestureDetector(
                        onTap: () {
                          Clipboard.setData(ClipboardData(text: widget.orgId));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Org ID copied!'),
                              backgroundColor: AppColors.success,
                            ),
                          );
                        },
                        child: const Icon(Icons.copy_rounded, color: Colors.white70, size: 16),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.lock_rounded, color: Colors.white70, size: 16),
                      const SizedBox(width: 8),
                      const Text('Password:  ', style: TextStyle(color: Colors.white70, fontSize: 12)),
                      Expanded(
                        child: Text(
                            _showPassword ? (_orgPassword ?? '••••••••') : '••••••••',
                            style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
                      ),
                      GestureDetector(
                        onTap: () => setState(() => _showPassword = !_showPassword),
                        child: Icon(
                          _showPassword ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                          color: Colors.white70,
                          size: 16,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ── Status card ────────────────────────────────────────────────────────────
  Widget _buildStatusCard() {
    final isError = _statusMsg.startsWith('✕');
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isError ? AppColors.error.withValues(alpha: 0.06) : AppColors.success.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isError ? AppColors.error.withValues(alpha: 0.2) : AppColors.success.withValues(alpha: 0.2)),
      ),
      child: Row(children: [
        if (_initialising)
          const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.blue))
        else
          Icon(isError ? Icons.error_outline_rounded : Icons.cloud_done_rounded,
              size: 16, color: isError ? AppColors.error : AppColors.success),
        const SizedBox(width: 10),
        Expanded(
          child: Text(_statusMsg,
              style: TextStyle(fontSize: 12, color: isError ? AppColors.error : AppColors.success, fontWeight: FontWeight.w500)),
        ),
        if (!_initialising && !isError)
          GestureDetector(
            onTap: _init,
            child: const Icon(Icons.refresh_rounded, size: 16, color: AppColors.textLight),
          ),
      ]),
    );
  }

  // ── Storage bar ────────────────────────────────────────────────────────────
  Widget _buildStorageRow() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: StorageBar(usedBytes: _storageUsed, totalBytes: _storageTotal),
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
            onTap: () => _openFolder(_structure[i]),
          ),
          childCount: _structure.length,
        ),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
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
        const Text('How would you like to contribute?',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        const SizedBox(height: 20),
        _FabOption(
          icon: Icons.upload_file_rounded,
          label: 'Upload File',
          description: 'Upload from your phone storage',
          color: AppColors.blue,
          onTap: onUpload,
        ),
        const SizedBox(height: 12),
        _FabOption(
          icon: Icons.create_new_folder_rounded,
          label: 'Create Folder',
          description: 'Create a new folder here',
          color: AppColors.orange,
          onTap: onCreateFolder,
        ),
        const SizedBox(height: 12),
        _FabOption(
          icon: Icons.note_add_rounded,
          label: 'New Note',
          description: 'Write a note and save to Drive',
          color: AppColors.teal,
          onTap: onNotepad,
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
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.2)),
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
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              Text(description, style: TextStyle(fontSize: 11, color: AppColors.textLight)),
            ]),
          ),
          Icon(Icons.arrow_forward_ios_rounded, size: 14, color: color),
        ]),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  ORG DETAILS SHEET
// ─────────────────────────────────────────────
class _OrgDetailsSheet extends StatelessWidget {
  final String orgId;
  final String orgName;
  final String orgType;
  final String password;
  final List<OrgMember> members;
  final bool isAdmin;
  final Future<void> Function() onRefresh;
  final Future<void> Function(String) onRemoveMember;
  final Future<void> Function() onLeaveOrg;

  const _OrgDetailsSheet({
    required this.orgId,
    required this.orgName,
    required this.orgType,
    required this.password,
    required this.members,
    required this.isAdmin,
    required this.onRefresh,
    required this.onRemoveMember,
    required this.onLeaveOrg,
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
        Text(orgName, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        Text(orgType[0].toUpperCase() + orgType.substring(1),
            style: const TextStyle(fontSize: 12, color: AppColors.textLight)),
        const SizedBox(height: 20),
        const Divider(),
        const SizedBox(height: 12),
        Row(children: [
          const Text('Members', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          const Spacer(),
          Text('${members.length}',
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.blue)),
        ]),
        const SizedBox(height: 12),
        Flexible(
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: members.length,
            itemBuilder: (_, i) {
              final m = members[i];
              final role = m.role;
              final isMemberRole = role == 'member';
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  radius: 18,
                  backgroundColor: role == 'admin'
                      ? AppColors.success.withValues(alpha: 0.1)
                      : AppColors.blue.withValues(alpha: 0.1),
                  child: Icon(
                      role == 'admin' ? Icons.admin_panel_settings_rounded : Icons.person_rounded,
                      size: 16,
                      color: role == 'admin' ? AppColors.success : AppColors.blue),
                ),
                title: Text(m.name),
                subtitle: Text(m.email),
                trailing: isAdmin && isMemberRole
                    ? IconButton(
                        icon: const Icon(Icons.remove_circle_outline, color: AppColors.error, size: 20),
                        onPressed: () => onRemoveMember(m.email),
                      )
                    : null,
              );
            },
          ),
        ),
        const SizedBox(height: 20),
      ]),
    );
  }
}
