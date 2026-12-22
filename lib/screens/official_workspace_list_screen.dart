import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../models/models.dart';
import '../models/organisation.dart';
import '../services/org_service.dart';
import '../services/auth_service.dart';
import '../services/drive_service.dart';
import '../theme/app_theme.dart';
import 'org_home_screen.dart';
import 'org_pending_screen.dart';
import 'create_org_screen.dart';
import 'org_login_screen.dart';
import 'login_screen.dart';
import '../widgets/app_drawer.dart';

class OfficialWorkspaceListScreen extends StatefulWidget {
  final AppUser user;

  const OfficialWorkspaceListScreen({
    super.key,
    required this.user,
  });

  @override
  State<OfficialWorkspaceListScreen> createState() =>
      _OfficialWorkspaceListScreenState();
}

class _OfficialWorkspaceListScreenState
    extends State<OfficialWorkspaceListScreen> {
  List<Organisation> _organisations = [];
  List<Organisation> _pendingOrganisations = [];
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
      await _loadOrganisations();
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

  Future<void> _loadOrganisations() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        OrgService.getUserOrganisations(widget.user.email),
        OrgService.getUserPendingOrganisations(widget.user.email),
      ]);
      if (mounted) {
        setState(() {
          _organisations = results[0];
          _pendingOrganisations = results[1];
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Error loading organisations: $e'),
          backgroundColor: AppColors.error,
        ));
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _openOrganisation(Organisation org) async {
    final member = org.memberByEmail(widget.user.email);
    if (member == null) return;

    await OrgService.saveOrgSession(
      orgId: org.orgId,
      orgName: org.orgName,
      orgType: org.orgType,
      memberEmail: member.email,
      memberName: member.name,
      memberRole: member.role,
      driveFolderId: org.driveFolderId,
    );

    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => OrgHomeScreen(
          orgId: org.orgId,
          orgName: org.orgName,
          orgType: org.orgType,
          memberEmail: member.email,
          memberName: member.name,
          memberRole: member.role,
          driveFolderId: org.driveFolderId,
        ),
      ),
    ).then((_) => _loadOrganisations());
  }

  void _openPendingOrganisation(Organisation org) {
    final req = org.pendingRequestByEmail(widget.user.email);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => OrgPendingScreen(
          orgId: org.orgId,
          orgName: org.orgName,
          orgType: org.orgType,
          memberEmail: widget.user.email,
          memberName: req?.name ?? widget.user.name,
        ),
      ),
    ).then((_) => _loadOrganisations());
  }

  Future<void> _signOut() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Logout Official Workspace?'),
        content: const Text(
            'Are you sure you want to log out from official workspace?'),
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
      final navigator = Navigator.of(context);
      await AuthService.signOut(widget.user.mode);
      if (mounted) {
        navigator.pushAndRemoveUntil(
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
        title: const Text('Official Workspaces',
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
      body: _initializing
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.blue))
          : RefreshIndicator(
              onRefresh: _loadOrganisations,
              child: CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: _buildUserHeader(),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildSectionLabel('Quick Actions'),
                          const SizedBox(height: 12),
                          _buildQuickAction(
                            icon: Icons.group_add_rounded,
                            title: 'Join Organisation',
                            subtitle: 'Use Org ID and password',
                            color: AppColors.purple,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) => const OrgLoginScreen()),
                              ).then((_) => _loadOrganisations());
                            },
                          ),
                          const SizedBox(height: 12),
                          _buildQuickAction(
                            icon: Icons.add_business_rounded,
                            title: 'Create Organisation',
                            subtitle: 'Start a new workspace',
                            color: AppColors.orange,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) => const CreateOrgScreen()),
                              ).then((_) => _loadOrganisations());
                            },
                          ),
                          if (_pendingOrganisations.isNotEmpty) ...[
                            const SizedBox(height: 24),
                            _buildSectionLabel('Pending Approval'),
                            const SizedBox(height: 10),
                            for (final pendingOrg in _pendingOrganisations) ...[
                              _buildPendingOrgCard(pendingOrg),
                              const SizedBox(height: 10),
                            ],
                          ],
                          const SizedBox(height: 24),
                          _buildSectionLabel('Your Organisations'),
                          const SizedBox(height: 10),
                        ],
                      ),
                    ),
                  ),
                  _loading
                      ? const SliverToBoxAdapter(
                          child: Center(
                              child: Padding(
                            padding: EdgeInsets.all(32),
                            child: CircularProgressIndicator(
                                color: AppColors.blue),
                          )),
                        )
                      : _organisations.isEmpty
                          ? const SliverToBoxAdapter(
                              child: Padding(
                                padding: EdgeInsets.all(32),
                                child: Center(
                                  child: Text(
                                    'No organisations yet\nCreate or join one to get started!',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                        color: AppColors.textLight,
                                        fontSize: 14),
                                  ),
                                ),
                              ),
                            )
                          : SliverPadding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 16),
                              sliver: SliverList.separated(
                                itemCount: _organisations.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 12),
                                itemBuilder: (context, index) {
                                  final org = _organisations[index];
                                  return _buildOrgCard(org);
                                },
                              ),
                            ),
                  const SliverToBoxAdapter(child: SizedBox(height: 32)),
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

  Widget _buildSectionLabel(String label) {
    return Text(
      label.toUpperCase(),
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: Theme.of(context).brightness == Brightness.dark
            ? Colors.white54
            : AppColors.textLight,
        letterSpacing: 1.5,
      ),
    );
  }

  Widget _buildQuickAction({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Row(children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(subtitle,
                    style: const TextStyle(
                        fontSize: 12, color: AppColors.textLight)),
              ],
            ),
          ),
          const Icon(Icons.arrow_forward_ios_rounded,
              color: AppColors.textLight, size: 16),
        ]),
      ),
    );
  }

  Widget _buildPendingOrgCard(Organisation org) {
    return GestureDetector(
      onTap: () => _openPendingOrganisation(org),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.warning.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.warning.withValues(alpha: 0.35)),
        ),
        child: Row(children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.warning.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.hourglass_top_rounded,
                color: AppColors.warning, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  org.orgName,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 14),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                const Text(
                  'Waiting for admin approval',
                  style: TextStyle(fontSize: 11, color: AppColors.warning),
                ),
              ],
            ),
          ),
          const Icon(Icons.arrow_forward_ios_rounded,
              color: AppColors.warning, size: 14),
        ]),
      ),
    );
  }

  Future<void> _shareOrganisationLink(Organisation org) async {
    try {
      final link = await DriveService.getShareableLink(org.driveFolderId);
      if (mounted) {
        await SharePlus.instance.share(ShareParams(
          text:
              'Check out the "${org.orgName}" organisation on DocSky: $link',
          subject: 'DocSky: ${org.orgName}',
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Error sharing: $e'),
          backgroundColor: AppColors.error,
        ));
      }
    }
  }

  Future<void> _showOrganisationMenu(Organisation org) async {
    await showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.open_in_new, color: AppColors.navy),
              title: const Text('Open Organisation'),
              onTap: () {
                Navigator.pop(context);
                _openOrganisation(org);
              },
            ),
            ListTile(
              leading: const Icon(Icons.share, color: AppColors.teal),
              title: const Text('Share Link'),
              onTap: () {
                Navigator.pop(context);
                _shareOrganisationLink(org);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOrgCard(Organisation org) {
    final member = org.memberByEmail(widget.user.email);
    final isAdmin = member?.role == 'admin';
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final typeName = org.orgType.isNotEmpty
        ? org.orgType[0].toUpperCase() + org.orgType.substring(1)
        : 'Custom';

    IconData getIconForType(String type) {
      switch (type) {
        case 'college':
          return Icons.school_rounded;
        case 'software':
          return Icons.computer_rounded;
        case 'hardware':
          return Icons.precision_manufacturing_rounded;
        default:
          return Icons.tune_rounded;
      }
    }

    return GestureDetector(
      onTap: () => _openOrganisation(org),
      onLongPress: () => _showOrganisationMenu(org),
      child: Container(
        decoration: BoxDecoration(
          color: isDark ? AppColors.bgCardDark : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
              color: isDark ? AppColors.bgDividerDark : AppColors.bgDivider),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 4,
              decoration: BoxDecoration(
                color: org.orgType.orgTypeColor,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(14)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Row(children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: org.orgType.orgTypeColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(getIconForType(org.orgType),
                      color: org.orgType.orgTypeColor, size: 22),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        org.orgName,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 14),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: isAdmin
                                  ? AppColors.success.withValues(alpha: 0.12)
                                  : org.orgType.orgTypeColor
                                      .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              isAdmin ? 'Admin' : 'Member',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: isAdmin
                                    ? AppColors.success
                                    : org.orgType.orgTypeColor,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              typeName,
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.textLight,
                              ),
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                            ),
                          ),
                          if (isAdmin && org.pendingRequests.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color:
                                    AppColors.warning.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '${org.pendingRequests.length} pending',
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.warning,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.arrow_forward_ios_rounded,
                    color: AppColors.textLight, size: 14),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}
