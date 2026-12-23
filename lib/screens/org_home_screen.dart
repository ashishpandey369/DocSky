import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/models.dart';
import '../models/organisation.dart';
import '../services/org_service.dart';
import '../services/drive_service.dart';
import '../theme/app_theme.dart';
import '../widgets/widgets.dart';
import 'folder_screen.dart';
import 'search_screen.dart';
import 'about_us_screen.dart';
import 'trash_screen.dart';
import 'login_screen.dart';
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
  List<OrgJoinRequest> _pendingRequests = [];
  List<DriveItem> _customFolders = [];
  int _storageUsed = 0;
  int _storageTotal = 0;
  bool _initialising = true;
  String _statusMsg = 'Connecting to Google Drive…';
  StreamSubscription<Organisation?>? _orgSub;
  bool _kickedOut = false;

  bool get _isAdmin => widget.memberRole == 'admin';
  bool get _isCustomOrg => widget.orgType == 'custom';

  List<AicteFolder> get _structure =>
      getAicteStructureByOrgType(widget.orgType);

  @override
  void initState() {
    super.initState();
    _listenOrg();
    _init();
  }

  @override
  void dispose() {
    _orgSub?.cancel();
    super.dispose();
  }

  void _listenOrg() {
    _orgSub = OrgService.orgStream(widget.orgId).listen((org) async {
      if (!mounted) return;
      if (org == null) {
        _handleRevokedAccess('Organisation no longer exists.');
        return;
      }
      final member = org.memberByEmail(widget.memberEmail);
      if (member == null) {
        _handleRevokedAccess(
            'Your access to "${widget.orgName}" has not been approved or was removed.');
        return;
      }
      setState(() {
        _pendingRequests = org.pendingRequests;
      });
    });
  }

  Future<void> _handleRevokedAccess(String msg) async {
    if (_kickedOut) return;
    _kickedOut = true;
    await OrgService.clearOrgSession();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: AppColors.error,
    ));
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
      );
    }
  }

  Future<void> _init() async {
    setState(() {
      _initialising = true;
      _statusMsg = 'Connecting to Google Drive…';
    });
    try {
      await DriveService.init(email: widget.memberEmail);
      if (_isCustomOrg) {
        final items = await DriveService.listFiles(widget.driveFolderId);
        if (mounted) {
          _customFolders = items.where((i) => i.isFolder).toList();
        }
      }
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

  Future<void> _openFolder(AicteFolder folder) async {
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
    } catch (e) {
      _toast('Unable to open folder: $e');
    }
  }

  void _openCustomDriveFolder(DriveItem item) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FolderScreen(
          folderId: item.id,
          folderName: item.name,
          color: AppColors.purple,
          isOrgMode: true,
          isAdmin: _isAdmin,
        ),
      ),
    ).then((_) {
      if (_isCustomOrg) _init();
    });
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
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              final name = ctrl.text.trim();
              if (name.isEmpty) return;
              try {
                await DriveService.createFolder(name, widget.driveFolderId);
                _toast('Folder "$name" created!');
                if (_isCustomOrg) await _init();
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
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _OrgDetailsSheet(
        orgId: widget.orgId,
        orgName: widget.orgName,
        orgType: widget.orgType,
        adminEmail: widget.memberEmail,
        isAdmin: _isAdmin,
        onApproveRequest: _approveRequest,
        onRejectRequest: _rejectRequest,
        onRemoveMember: _removeMember,
      ),
    );
  }

  Future<void> _approveRequest(OrgJoinRequest request) async {
    if (!_isAdmin) return;
    try {
      await DriveService.init(email: widget.memberEmail);
      await OrgService.approveJoinRequest(
        orgId: widget.orgId,
        request: request,
      );
      _toast('✅ ${request.name} approved and granted Drive access!');
    } catch (e) {
      _toast('Approval failed: $e');
    }
  }

  Future<void> _rejectRequest(OrgJoinRequest request) async {
    if (!_isAdmin) return;
    try {
      await OrgService.removeJoinRequest(
        orgId: widget.orgId,
        email: request.email,
      );
      _toast('Request from ${request.name} declined.');
    } catch (e) {
      _toast('Error: $e');
    }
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
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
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
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Leave', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirm == true && mounted) {
      _kickedOut = true;
      await OrgService.removeMember(
        orgId: widget.orgId,
        memberEmail: widget.memberEmail,
      );
      await OrgService.clearOrgSession();
      if (!mounted) return;
      _goBackToWorkspaces();
    }
  }

  void _goBackToWorkspaces() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
      );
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

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? AppColors.bgPageDark : AppColors.bgPage;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goBackToWorkspaces();
      },
      child: Scaffold(
        backgroundColor: bgColor,
        body: CustomScrollView(
          slivers: [
            _buildAppBar(),
            SliverToBoxAdapter(child: _buildUserHeader()),
            if (_isAdmin && _pendingRequests.isNotEmpty)
              SliverToBoxAdapter(child: _buildPendingBanner()),
            SliverToBoxAdapter(child: _buildStatusCard()),
            if (_storageTotal > 0)
              SliverToBoxAdapter(child: _buildStorageRow()),
            SliverToBoxAdapter(
              child: SectionHeader(
                title: _isCustomOrg
                    ? 'Organisation Folders'
                    : 'Document Categories',
              ),
            ),
            _isCustomOrg ? _buildCustomFolderGrid() : _buildFolderGrid(),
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

  SliverAppBar _buildAppBar() {
    final typeLabel = widget.orgType.isNotEmpty
        ? '${widget.orgType[0].toUpperCase()}${widget.orgType.substring(1)} Organisation'
        : 'Organisation';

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
          child:
              const Icon(Icons.business_rounded, color: Colors.white, size: 16),
        ),
        const SizedBox(width: 10),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              widget.orgName,
              style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Colors.white),
              overflow: TextOverflow.ellipsis,
            ),
            Text(typeLabel,
                style: const TextStyle(fontSize: 10, color: Colors.white60)),
          ]),
        ),
      ]),
      actions: [
        // Members & Approval Requests button with badge
        IconButton(
          icon: Stack(
            clipBehavior: Clip.none,
            children: [
              const Icon(Icons.people_rounded, color: Colors.white),
              if (_isAdmin && _pendingRequests.isNotEmpty)
                Positioned(
                  right: -4,
                  top: -4,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: AppColors.warning,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '${_pendingRequests.length}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
            ],
          ),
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
            if (v == 'trash') {
              Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const TrashScreen()));
            } else if (v == 'reset_password') {
              _showResetPasswordDialog();
            } else if (v == 'about') {
              Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const AboutUsScreen()));
            } else if (v == 'leave') {
              _leaveOrg();
            }
          },
          itemBuilder: (_) => [
            PopupMenuItem(
              enabled: false,
              padding: EdgeInsets.zero,
              child: StatefulBuilder(
                builder: (ctx, setInnerState) {
                  final dark = themeNotifier.value == ThemeMode.dark;
                  return SwitchListTile(
                    dense: true,
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
                    secondary: Icon(
                      dark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
                      size: 18,
                      color: dark ? Colors.amber : AppColors.blue,
                    ),
                    title: Text(
                      dark ? 'Dark Mode' : 'Light Mode',
                      style: const TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w500),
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
            const PopupMenuItem(
              value: 'trash',
              child: Row(children: [
                Icon(Icons.delete_outline_rounded,
                    size: 18, color: AppColors.orange),
                SizedBox(width: 8),
                Text('Trash'),
              ]),
            ),
            if (_isAdmin)
              const PopupMenuItem(
                value: 'reset_password',
                child: Row(children: [
                  Icon(Icons.lock_reset_rounded,
                      size: 18, color: AppColors.blue),
                  SizedBox(width: 8),
                  Text('Reset Org Password'),
                ]),
              ),
            const PopupMenuItem(
              value: 'about',
              child: Row(children: [
                Icon(Icons.info_outline_rounded,
                    size: 18, color: AppColors.blue),
                SizedBox(width: 8),
                Text('About Us'),
              ]),
            ),
            const PopupMenuItem(
              value: 'leave',
              child: Row(children: [
                Icon(Icons.logout_rounded, size: 18, color: AppColors.error),
                SizedBox(width: 8),
                Text('Leave Organisation',
                    style: TextStyle(color: AppColors.error)),
              ]),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _showResetPasswordDialog() async {
    if (!_isAdmin) return;
    final newPassCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool obscure = true;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: const Text('Reset Org Password'),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: newPassCtrl,
                  obscureText: obscure,
                  decoration: InputDecoration(
                    labelText: 'New Password',
                    suffixIcon: IconButton(
                      icon: Icon(obscure
                          ? Icons.visibility_rounded
                          : Icons.visibility_off_rounded),
                      onPressed: () =>
                          setDialogState(() => obscure = !obscure),
                    ),
                  ),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Enter a new password';
                    if (v.length < 6) return 'Minimum 6 characters';
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: confirmCtrl,
                  obscureText: obscure,
                  decoration:
                      const InputDecoration(labelText: 'Confirm Password'),
                  validator: (v) =>
                      v != newPassCtrl.text ? 'Passwords do not match' : null,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;
                try {
                  await OrgService.resetOrgPassword(
                    orgId: widget.orgId,
                    adminEmail: widget.memberEmail,
                    newPassword: newPassCtrl.text,
                  );
                  if (ctx.mounted) Navigator.pop(ctx, true);
                } catch (e) {
                  if (ctx.mounted) {
                    ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
                      content: Text(e.toString().replaceAll('Exception: ', '')),
                      backgroundColor: AppColors.error,
                    ));
                  }
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Organisation password updated.'),
        backgroundColor: AppColors.success,
      ));
    }
    newPassCtrl.dispose();
    confirmCtrl.dispose();
  }

  Widget _buildPendingBanner() {
    return GestureDetector(
      onTap: _showOrgDetails,
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.warning.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.warning.withValues(alpha: 0.45)),
        ),
        child: Row(children: [
          const Icon(Icons.notifications_active_rounded,
              color: AppColors.warning, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_pendingRequests.length} Pending Join Request${_pendingRequests.length == 1 ? '' : 's'}',
                  style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.warning),
                ),
                const Text(
                  'Tap to approve or decline document access',
                  style: TextStyle(fontSize: 11, color: AppColors.textMid),
                ),
              ],
            ),
          ),
          const Icon(Icons.arrow_forward_ios_rounded,
              size: 14, color: AppColors.warning),
        ]),
      ),
    );
  }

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
              child: const Icon(Icons.person_rounded,
                  color: Colors.white, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.memberName,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(widget.memberEmail,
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
                        _isAdmin ? 'Admin' : 'Member',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w600),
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
              'Organisation Share ID',
              style: TextStyle(
                  color: Colors.white70,
                  fontSize: 11,
                  fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.tag_rounded,
                      color: Colors.white70, size: 16),
                  const SizedBox(width: 8),
                  const Text('Org ID:  ',
                      style: TextStyle(color: Colors.white70, fontSize: 12)),
                  Expanded(
                    child: Text(widget.orgId,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w700)),
                  ),
                  GestureDetector(
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: widget.orgId));
                      _toast('Org ID copied!');
                    },
                    child: const Icon(Icons.copy_rounded,
                        color: Colors.white70, size: 16),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatusCard() {
    final isError = _statusMsg.startsWith('✕');
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
              color: isError ? AppColors.error : AppColors.success),
        const SizedBox(width: 10),
        Expanded(
          child: Text(_statusMsg,
              style: TextStyle(
                  fontSize: 12,
                  color: isError ? AppColors.error : AppColors.success,
                  fontWeight: FontWeight.w500)),
        ),
        if (!_initialising)
          GestureDetector(
            onTap: _init,
            child: const Icon(Icons.refresh_rounded,
                size: 16, color: AppColors.textLight),
          ),
      ]),
    );
  }

  Widget _buildStorageRow() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: StorageBar(usedBytes: _storageUsed, totalBytes: _storageTotal),
    );
  }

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

  Widget _buildCustomFolderGrid() {
    if (_customFolders.isEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Center(
            child: Text(
              'No custom folders yet.\nTap + to create a folder or upload files.',
              textAlign: TextAlign.center,
              style: TextStyle(color: context.textHint, fontSize: 13),
            ),
          ),
        ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverList.separated(
        itemCount: _customFolders.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (ctx, i) {
          final item = _customFolders[i];
          return ListTile(
            onTap: () => _openCustomDriveFolder(item),
            tileColor: context.cardBg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: context.divider),
            ),
            leading: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.purple.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.folder_rounded, color: AppColors.purple),
            ),
            title: Text(item.name,
                style: TextStyle(
                    fontWeight: FontWeight.w600, color: context.textPrimary)),
            trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14),
          );
        },
      ),
    );
  }
}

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
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label,
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: context.textPrimary)),
              Text(description,
                  style: TextStyle(fontSize: 11, color: context.textHint)),
            ]),
          ),
          Icon(Icons.arrow_forward_ios_rounded, size: 14, color: color),
        ]),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  ORG DETAILS & LIVE APPROVAL REQUESTS SHEET
// ─────────────────────────────────────────────
class _OrgDetailsSheet extends StatefulWidget {
  final String orgId;
  final String orgName;
  final String orgType;
  final String adminEmail;
  final bool isAdmin;
  final Future<void> Function(OrgJoinRequest) onApproveRequest;
  final Future<void> Function(OrgJoinRequest) onRejectRequest;
  final Future<void> Function(String) onRemoveMember;

  const _OrgDetailsSheet({
    required this.orgId,
    required this.orgName,
    required this.orgType,
    required this.adminEmail,
    required this.isAdmin,
    required this.onApproveRequest,
    required this.onRejectRequest,
    required this.onRemoveMember,
  });

  @override
  State<_OrgDetailsSheet> createState() => _OrgDetailsSheetState();
}

class _OrgDetailsSheetState extends State<_OrgDetailsSheet> {
  final Set<String> _busyEmails = {};

  @override
  Widget build(BuildContext context) {
    final typeLabel = widget.orgType.isNotEmpty
        ? widget.orgType[0].toUpperCase() + widget.orgType.substring(1)
        : 'Custom';

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: StreamBuilder<Organisation?>(
          stream: OrgService.orgStream(widget.orgId),
          builder: (context, snapshot) {
            final org = snapshot.data;
            final members = org?.members ?? [];
            final pending = org?.pendingRequests ?? [];

            return Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.bgDivider,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              Text(widget.orgName,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w700)),
              Text(typeLabel,
                  style: const TextStyle(
                      fontSize: 12, color: AppColors.textLight)),
              const SizedBox(height: 16),
              const Divider(),
              const SizedBox(height: 12),

              if (widget.isAdmin && pending.isNotEmpty) ...[
                Row(children: [
                  const Text('Pending Approval Requests',
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.warning)),
                  const Spacer(),
                  Text('${pending.length}',
                      style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.warning)),
                ]),
                const SizedBox(height: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 180),
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: pending.length,
                    itemBuilder: (_, i) {
                      final req = pending[i];
                      final isBusy =
                          _busyEmails.contains(req.email.toLowerCase());
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          radius: 18,
                          backgroundColor:
                              AppColors.warning.withValues(alpha: 0.12),
                          child: const Icon(Icons.person_add_alt_1_rounded,
                              size: 16, color: AppColors.warning),
                        ),
                        title: Text(req.name),
                        subtitle: Text(
                            '${req.email} • ${req.formattedRequestDate}',
                            overflow: TextOverflow.ellipsis),
                        trailing: isBusy
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(
                                        Icons.check_circle_rounded,
                                        color: AppColors.success),
                                    tooltip: 'Approve',
                                    onPressed: () async {
                                      setState(() => _busyEmails
                                          .add(req.email.toLowerCase()));
                                      await widget.onApproveRequest(req);
                                      if (mounted) {
                                        setState(() => _busyEmails
                                            .remove(req.email.toLowerCase()));
                                      }
                                    },
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.cancel_rounded,
                                        color: AppColors.error),
                                    tooltip: 'Decline',
                                    onPressed: () async {
                                      setState(() => _busyEmails
                                          .add(req.email.toLowerCase()));
                                      await widget.onRejectRequest(req);
                                      if (mounted) {
                                        setState(() => _busyEmails
                                            .remove(req.email.toLowerCase()));
                                      }
                                    },
                                  ),
                                ],
                              ),
                      );
                    },
                  ),
                ),
                const Divider(),
                const SizedBox(height: 12),
              ],

              Row(children: [
                const Text('Members',
                    style:
                        TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                const Spacer(),
                Text('${members.length}',
                    style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.blue)),
              ]),
              const SizedBox(height: 8),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: members.length,
                  itemBuilder: (_, i) {
                    final m = members[i];
                    final isMemberRole = m.role == 'member';
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        radius: 18,
                        backgroundColor: m.isAdmin
                            ? AppColors.success.withValues(alpha: 0.1)
                            : AppColors.blue.withValues(alpha: 0.1),
                        child: Icon(
                            m.isAdmin
                                ? Icons.admin_panel_settings_rounded
                                : Icons.person_rounded,
                            size: 16,
                            color: m.isAdmin
                                ? AppColors.success
                                : AppColors.blue),
                      ),
                      title: Text(m.name),
                      subtitle: Text(m.email),
                      trailing: widget.isAdmin && isMemberRole
                          ? IconButton(
                              icon: const Icon(Icons.remove_circle_outline,
                                  color: AppColors.error, size: 20),
                              onPressed: () => widget.onRemoveMember(m.email),
                            )
                          : null,
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
            ]);
          },
        ),
      ),
    );
  }
}
