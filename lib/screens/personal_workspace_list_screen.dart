import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../models/models.dart';
import '../services/workspace_service.dart';
import '../services/auth_service.dart';
import '../services/drive_service.dart';
import '../theme/app_theme.dart';
import 'home_screen.dart';
import 'login_screen.dart';
import '../widgets/app_drawer.dart';
import 'create_personal_workspace_screen.dart';

class PersonalWorkspaceListScreen extends StatefulWidget {
  final AppUser user;

  const PersonalWorkspaceListScreen({
    super.key,
    required this.user,
  });

  @override
  State<PersonalWorkspaceListScreen> createState() => _PersonalWorkspaceListScreenState();
}

class _PersonalWorkspaceListScreenState extends State<PersonalWorkspaceListScreen> {
  List<PersonalWorkspace> _workspaces = [];
  bool _loading = true;
  bool _initializing = true;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      await DriveService.init(email: widget.user.email);
      await _loadWorkspaces();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Error initializing: $e'),
          backgroundColor: AppColors.error,
        ));
      }
    } finally {
      if (mounted) {
        setState(() {
          _initializing = false;
          _loading = false;
        });
      }
    }
  }

  Future<void> _loadWorkspaces() async {
    setState(() => _loading = true);
    try {
      var workspaces = await WorkspaceService.getWorkspaces(widget.user.email);
      try {
        final driveWorkspaces =
            await DriveService.listPersonalWorkspacesFromDrive();
        workspaces = await WorkspaceService.mergeFromDrive(
          widget.user.email,
          driveWorkspaces,
        );
      } catch (_) {}
      if (mounted) {
        setState(() => _workspaces = workspaces);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Error loading workspaces: $e'),
          backgroundColor: AppColors.error,
        ));
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _createWorkspace() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CreatePersonalWorkspaceScreen(user: widget.user),
      ),
    );
    if (mounted) {
      await _loadWorkspaces();
    }
  }

  Future<void> _deleteWorkspace(PersonalWorkspace workspace) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Workspace?'),
        content: Text('Delete "${workspace.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await WorkspaceService.removeWorkspace(widget.user.email, workspace.id);
    await _loadWorkspaces();
  }

  void _openWorkspace(PersonalWorkspace workspace) {
    final updatedUser = widget.user.copyWith(
      workspaceName: workspace.name,
      rootFolderId: workspace.driveFolderId,
    );
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => HomeScreen(user: updatedUser)),
    );
  }

  Future<void> _signOut() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Logout Personal Workspace?'),
        content: const Text('Are you sure you want to log out from personal workspace?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Logout'),
          ),
        ],
      ),
    );
    if (confirm == true && mounted) {
      await AuthService.signOut(widget.user.mode);
      if (mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const LoginScreen()),
          (route) => false,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? AppColors.bgPageDark : AppColors.bgPage,
      appBar: AppBar(
        backgroundColor: AppColors.navy,
        title: const Text('Personal Workspaces',
            style: TextStyle(color: Colors.white)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          Builder(
            builder: (context) => IconButton(
              icon: const Icon(Icons.menu, color: Colors.white),
              onPressed: () => Scaffold.of(context).openDrawer(),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.white),
            onPressed: _signOut,
          ),
        ],
      ),
      drawer: const AppDrawer(),
      floatingActionButton: FloatingActionButton(
        onPressed: _createWorkspace,
        backgroundColor: AppColors.navy,
        child: const Icon(Icons.add, color: Colors.white),
      ),
      body: _initializing
          ? const Center(child: CircularProgressIndicator(color: AppColors.blue))
          : RefreshIndicator(
              onRefresh: _loadWorkspaces,
              child: CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: _buildUserHeader(),
                    ),
                  ),
                  _loading
                      ? const SliverToBoxAdapter(
                          child: Center(child: Padding(
                            padding: EdgeInsets.all(32),
                            child: CircularProgressIndicator(color: AppColors.blue),
                          )),
                        )
                      : _workspaces.isEmpty
                          ? const SliverToBoxAdapter(
                              child: Padding(
                                padding: EdgeInsets.all(32),
                                child: Center(
                                  child: Text(
                                    'No personal workspaces yet\nTap + to create one!',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(color: AppColors.textLight, fontSize: 14),
                                  ),
                                ),
                              ),
                            )
                          : SliverPadding(
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              sliver: SliverList.separated(
                                itemCount: _workspaces.length,
                                separatorBuilder: (_, __) => const SizedBox(height: 12),
                                itemBuilder: (context, index) {
                                  final workspace = _workspaces[index];
                                  return _buildWorkspaceCard(workspace);
                                },
                              ),
                            ),
                  const SliverToBoxAdapter(child: SizedBox(height: 80)),
                ],
              ),
            ),
    );
  }

  Widget _buildUserHeader() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.teal, Color(0xFF0F766E)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppColors.teal.withValues(alpha: 0.2),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(children: [
        CircleAvatar(
          radius: 24,
          backgroundColor: Colors.white.withValues(alpha: 0.2),
          backgroundImage: widget.user.photoUrl != null
              ? NetworkImage(widget.user.photoUrl!)
              : null,
          child: widget.user.photoUrl == null
              ? const Icon(Icons.person_rounded, color: Colors.white, size: 24)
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
              Text(widget.user.email,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                  overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
      ]),
    );
  }

  Future<void> _shareWorkspaceLink(PersonalWorkspace workspace) async {
    try {
      final link = await DriveService.getShareableLink(workspace.driveFolderId);
      if (mounted) {
        await SharePlus.instance.share(ShareParams(
          text: 'Check out my workspace "${workspace.name}" on DocSky: $link',
          subject: 'DocSky: ${workspace.name}',
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Error sharing: ${e.toString()}'),
          backgroundColor: AppColors.error,
        ));
      }
    }
  }

  Future<void> _deleteWorkspaceAndFolder(PersonalWorkspace workspace) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Workspace & Folder?'),
        content: Text(
          'This will delete "${workspace.name}" from your Google Drive. This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await DriveService.deletePermanently(workspace.driveFolderId);
      await WorkspaceService.removeWorkspace(widget.user.email, workspace.id);
      await _loadWorkspaces();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Workspace "${workspace.name}" deleted'),
            backgroundColor: AppColors.teal,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Error deleting workspace: $e'),
          backgroundColor: AppColors.error,
        ));
      }
    }
  }

  Future<void> _showWorkspaceMenu(PersonalWorkspace workspace) async {
    await showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.open_in_new, color: AppColors.navy),
              title: const Text('Open Workspace'),
              onTap: () {
                Navigator.pop(context);
                _openWorkspace(workspace);
              },
            ),
            ListTile(
              leading: const Icon(Icons.share, color: AppColors.teal),
              title: const Text('Share Link'),
              onTap: () {
                Navigator.pop(context);
                _shareWorkspaceLink(workspace);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_forever, color: AppColors.error),
              title: const Text('Delete Workspace & Folder'),
              onTap: () {
                Navigator.pop(context);
                _deleteWorkspaceAndFolder(workspace);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWorkspaceCard(PersonalWorkspace workspace) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Dismissible(
      key: Key(workspace.id),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) async {
        return await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('Remove Workspace?'),
                content: Text(
                    'Remove "${workspace.name}" from your workspace list? (Files remain in Google Drive.)'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Cancel'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Remove'),
                  ),
                ],
              ),
            ) ??
            false;
      },
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: AppColors.error,
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Icon(Icons.delete_forever, color: Colors.white, size: 26),
      ),
      onDismissed: (direction) => _deleteWorkspace(workspace),
      child: GestureDetector(
        onTap: () => _openWorkspace(workspace),
        onLongPress: () => _showWorkspaceMenu(workspace),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isDark ? AppColors.bgCardDark : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: isDark ? AppColors.bgDividerDark : AppColors.bgDivider),
          ),
          child: Row(children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.teal.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.folder_special_rounded, color: AppColors.teal, size: 22),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    workspace.name,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Created: ${workspace.createdAt.day}/${workspace.createdAt.month}/${workspace.createdAt.year}',
                    style: TextStyle(fontSize: 11, color: AppColors.textLight),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.arrow_forward_ios_rounded, color: AppColors.textLight, size: 14),
          ]),
        ),
      ),
    );
  }
}