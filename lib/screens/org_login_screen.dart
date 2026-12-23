import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../models/organisation.dart';
import '../services/auth_service.dart';
import '../services/drive_service.dart';
import '../services/org_service.dart';
import '../theme/app_theme.dart';
import 'org_home_screen.dart';
import 'org_pending_screen.dart';

class OrgLoginScreen extends StatefulWidget {
  final String? initialOrgId;

  const OrgLoginScreen({super.key, this.initialOrgId});

  @override
  State<OrgLoginScreen> createState() => _OrgLoginScreenState();
}

class _OrgLoginScreenState extends State<OrgLoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _orgIdCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();

  bool _showPassword = false;
  bool _loading = false;
  bool _loadingExistingOrgs = false;
  String _loadingMsg = 'Verifying organisation…';
  GoogleSignInAccount? _googleAccount;
  List<Organisation> _myOrgs = [];
  List<Organisation> _myPendingOrgs = [];

  @override
  void initState() {
    super.initState();
    if (widget.initialOrgId != null && widget.initialOrgId!.isNotEmpty) {
      _orgIdCtrl.text = widget.initialOrgId!;
    }
    _restoreGoogleSession();
  }

  @override
  void dispose() {
    _orgIdCtrl.dispose();
    _passwordCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _restoreGoogleSession() async {
    final existing = AuthService.currentAccount;
    if (existing != null) {
      _onAccountReady(existing);
      return;
    }
    try {
      final silent = await AuthService.instance.signInSilently();
      if (mounted && silent != null) {
        _onAccountReady(silent);
      }
    } catch (_) {}
  }

  void _onAccountReady(GoogleSignInAccount account) {
    if (_nameCtrl.text.trim().isEmpty && account.displayName != null) {
      _nameCtrl.text = account.displayName!;
    }
    setState(() => _googleAccount = account);
    _loadExistingOrgsForEmail(account.email);
  }

  Future<void> _loadExistingOrgsForEmail(String email) async {
    setState(() => _loadingExistingOrgs = true);
    try {
      final results = await Future.wait([
        OrgService.getUserOrganisations(email),
        OrgService.getUserPendingOrganisations(email),
      ]);
      if (!mounted) return;
      setState(() {
        _myOrgs = results[0];
        _myPendingOrgs = results[1];
      });
    } catch (_) {
      // Non-fatal; user can still join by Org ID + password below
    } finally {
      if (mounted) setState(() => _loadingExistingOrgs = false);
    }
  }

  // ── Google Sign-In / Switch Account ────────────────────────────────────────
  Future<void> _signInWithGoogle({bool forcePicker = false}) async {
    setState(() {
      _loading = true;
      _loadingMsg = 'Signing in with Google…';
    });
    try {
      final account = await AuthService.ensureGoogleAccount(
        forceAccountPicker: forcePicker,
      );
      if (!mounted) return;
      setState(() => _loading = false);
      if (account == null) return;
      _onAccountReady(account);
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        _showError(e.toString().replaceAll('Exception: ', ''));
      }
    }
  }

  // ── Open already-approved organisation directly ────────────────────────────
  Future<void> _openApprovedOrg(Organisation org) async {
    if (_googleAccount == null) return;
    setState(() {
      _loading = true;
      _loadingMsg = 'Opening ${org.orgName}…';
    });

    try {
      await DriveService.init(email: _googleAccount!.email);

      final member = org.memberByEmail(_googleAccount!.email);
      final role = member?.role ?? 'member';
      final name = member?.name ??
          (_nameCtrl.text.trim().isNotEmpty
              ? _nameCtrl.text.trim()
              : (_googleAccount!.displayName ?? 'Member'));

      await OrgService.saveOrgSession(
        orgId: org.orgId,
        orgName: org.orgName,
        orgType: org.orgType,
        memberEmail: _googleAccount!.email,
        memberName: name,
        memberRole: role,
        driveFolderId: org.driveFolderId,
      );

      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => OrgHomeScreen(
            orgId: org.orgId,
            orgName: org.orgName,
            orgType: org.orgType,
            memberEmail: _googleAccount!.email,
            memberName: name,
            memberRole: role,
            driveFolderId: org.driveFolderId,
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        _showError(e.toString().replaceAll('Exception: ', ''));
      }
    }
  }

  void _openPendingOrg(Organisation org) {
    if (_googleAccount == null) return;
    final req = org.pendingRequestByEmail(_googleAccount!.email);
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => OrgPendingScreen(
          orgId: org.orgId,
          orgName: org.orgName,
          orgType: org.orgType,
          memberEmail: _googleAccount!.email,
          memberName: req?.name ?? _nameCtrl.text.trim(),
        ),
      ),
    );
  }

  // ── Join org (or submit approval request) ──────────────────────────────────
  Future<void> _joinOrg() async {
    if (!_formKey.currentState!.validate()) return;
    if (_googleAccount == null) {
      _showError('Please sign in with Google first.');
      return;
    }

    setState(() {
      _loading = true;
      _loadingMsg = 'Verifying organisation…';
    });

    try {
      final result = await OrgService.joinOrganisation(
        orgId: _orgIdCtrl.text.trim(),
        password: _passwordCtrl.text,
        memberEmail: _googleAccount!.email,
        memberName: _nameCtrl.text.trim(),
      );

      final org = result.org;

      if (result.status == JoinStatus.pending) {
        if (!mounted) return;
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => OrgPendingScreen(
              orgId: org.orgId,
              orgName: org.orgName,
              orgType: org.orgType,
              memberEmail: _googleAccount!.email,
              memberName: _nameCtrl.text.trim(),
            ),
          ),
        );
        return;
      }

      await _openApprovedOrg(org);
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        _showError(e.toString().replaceAll('Exception: ', ''));
      }
    }
  }

  // ── Forgot / Reset Organisation Password ───────────────────────────────────
  Future<void> _handleForgotPassword() async {
    if (_googleAccount == null) {
      _showError('Sign in with Google first so we can verify your account.');
      return;
    }
    final orgId = _orgIdCtrl.text.trim();
    if (orgId.isEmpty) {
      _showError('Enter your Organisation ID first.');
      return;
    }

    setState(() {
      _loading = true;
      _loadingMsg = 'Checking organisation permissions…';
    });

    try {
      final org = await OrgService.getOrg(orgId);
      if (!mounted) return;
      setState(() => _loading = false);

      if (org == null) {
        _showError('Organisation "$orgId" was not found.');
        return;
      }

      final email = _googleAccount!.email;
      final member = org.memberByEmail(email);
      final isAdmin = (member != null && member.isAdmin) ||
          org.createdBy.toLowerCase() == email.toLowerCase();

      if (isAdmin) {
        await _showAdminResetDialog(org);
        return;
      }

      if (member != null) {
        // Already an approved member — let them open directly without password!
        final openNow = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            title: const Text('Already a Member'),
            content: Text(
              'You ($email) are already an approved member of "${org.orgName}".\n\n'
              'You don\'t need the password to enter, or ask admin (${org.createdBy}) if you need a password reset.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Close'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Open Organisation'),
              ),
            ],
          ),
        );
        if (openNow == true && mounted) {
          await _openApprovedOrg(org);
        }
        return;
      }

      // Not a member yet
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: const Text('Password Reset Info'),
          content: Text(
            'Only an admin of "${org.orgName}" can reset the organisation password.\n\n'
            'Please contact your admin (${org.createdBy}) for the current password.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        _showError(e.toString().replaceAll('Exception: ', ''));
      }
    }
  }

  Future<void> _showAdminResetDialog(Organisation org) async {
    final newPassCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    final dialogFormKey = GlobalKey<FormState>();
    bool obscureNew = true;

    final updated = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text('Reset Password · ${org.orgName}'),
          content: Form(
            key: dialogFormKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Verified as admin (${_googleAccount!.email}). Enter a new password for this organisation:',
                  style: TextStyle(fontSize: 12, color: context.textSecond),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: newPassCtrl,
                  obscureText: obscureNew,
                  decoration: InputDecoration(
                    labelText: 'New Password',
                    suffixIcon: IconButton(
                      icon: Icon(
                        obscureNew
                            ? Icons.visibility_rounded
                            : Icons.visibility_off_rounded,
                      ),
                      onPressed: () =>
                          setDialogState(() => obscureNew = !obscureNew),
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
                  obscureText: obscureNew,
                  decoration:
                      const InputDecoration(labelText: 'Confirm Password'),
                  validator: (v) {
                    if (v != newPassCtrl.text) return 'Passwords do not match';
                    return null;
                  },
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
                if (!dialogFormKey.currentState!.validate()) return;
                try {
                  await OrgService.resetOrgPassword(
                    orgId: org.orgId,
                    adminEmail: _googleAccount!.email,
                    newPassword: newPassCtrl.text,
                  );
                  if (ctx.mounted) Navigator.pop(ctx, true);
                } catch (e) {
                  if (ctx.mounted) {
                    _showError(e.toString().replaceAll('Exception: ', ''));
                  }
                }
              },
              child: const Text('Update Password'),
            ),
          ],
        ),
      ),
    );

    if (updated == true && mounted) {
      _passwordCtrl.text = newPassCtrl.text;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Organisation password updated successfully.'),
          backgroundColor: AppColors.success,
        ),
      );
    }

    newPassCtrl.dispose();
    confirmCtrl.dispose();
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: AppColors.error,
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? AppColors.bgCardDark : AppColors.bgCard;
    final divColor = isDark ? AppColors.bgDividerDark : AppColors.bgDivider;

    return Scaffold(
      backgroundColor: isDark ? AppColors.bgPageDark : AppColors.bgPage,
      appBar: AppBar(
        backgroundColor: AppColors.navy,
        leading: const BackButton(color: Colors.white),
        title: const Text('Join or Open Organisation',
            style: TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w700)),
      ),
      body: _loading
          ? _buildLoading()
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── Header ────────────────────────────────────────────
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [AppColors.navy, AppColors.blue],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(Icons.group_add_rounded,
                                color: Colors.white, size: 24),
                          ),
                          const SizedBox(height: 14),
                          const Text('Organisation Access',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.5)),
                          const SizedBox(height: 6),
                          Text(
                            'Already a member? Open your organisation directly below, or join a new one using its Org ID and password.',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.8),
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 24),

                    // ── Google Sign-In ────────────────────────────────────
                    const _SectionLabel(label: 'Your Google Account'),
                    const SizedBox(height: 10),

                    if (_googleAccount != null) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: AppColors.success.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                              color: AppColors.success.withValues(alpha: 0.3)),
                        ),
                        child: Row(children: [
                          const Icon(Icons.check_circle_rounded,
                              color: AppColors.success, size: 18),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _googleAccount!.displayName ?? 'Google User',
                                  style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.success),
                                ),
                                Text(
                                  _googleAccount!.email,
                                  style: const TextStyle(
                                      fontSize: 11, color: AppColors.success),
                                ),
                              ],
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () =>
                                _signInWithGoogle(forcePicker: true),
                            icon: const Icon(Icons.swap_horiz_rounded, size: 16),
                            label: const Text('Switch',
                                style: TextStyle(fontSize: 12)),
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.success,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                            ),
                          ),
                        ]),
                      ),
                    ] else ...[
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () => _signInWithGoogle(),
                          icon: Container(
                            width: 22,
                            height: 22,
                            decoration: const BoxDecoration(
                                color: Color(0xFF4285F4),
                                shape: BoxShape.circle),
                            child: const Center(
                              child: Text('G',
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700)),
                            ),
                          ),
                          label: const Text('Continue with Google',
                              style: TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.w600)),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            side: BorderSide(color: divColor, width: 1.5),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14)),
                            foregroundColor: context.textPrimary,
                          ),
                        ),
                      ),
                    ],

                    // ── Already a Member / Pending Quick Access ───────────
                    if (_loadingExistingOrgs) ...[
                      const SizedBox(height: 16),
                      const LinearProgressIndicator(minHeight: 2),
                    ] else if (_myOrgs.isNotEmpty || _myPendingOrgs.isNotEmpty) ...[
                      const SizedBox(height: 22),
                      const _SectionLabel(label: 'Already Have Access'),
                      const SizedBox(height: 8),
                      for (final org in _myOrgs)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            tileColor: cardColor,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                              side: BorderSide(color: divColor),
                            ),
                            leading: CircleAvatar(
                              backgroundColor:
                                  AppColors.blue.withValues(alpha: 0.12),
                              child: const Icon(Icons.business_rounded,
                                  color: AppColors.blue, size: 20),
                            ),
                            title: Text(org.orgName,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700, fontSize: 14)),
                            subtitle: Text(
                              '${org.orgId} · Tap to open (no password needed)',
                              style: const TextStyle(fontSize: 11),
                            ),
                            trailing: const Icon(
                                Icons.arrow_forward_ios_rounded,
                                size: 15),
                            onTap: () => _openApprovedOrg(org),
                          ),
                        ),
                      for (final org in _myPendingOrgs)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            tileColor: cardColor,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                              side: BorderSide(
                                  color:
                                      AppColors.warning.withValues(alpha: 0.4)),
                            ),
                            leading: CircleAvatar(
                              backgroundColor:
                                  AppColors.warning.withValues(alpha: 0.14),
                              child: const Icon(Icons.hourglass_top_rounded,
                                  color: AppColors.warning, size: 20),
                            ),
                            title: Text(org.orgName,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700, fontSize: 14)),
                            subtitle: const Text(
                              'Pending admin approval · Tap to check status',
                              style: TextStyle(fontSize: 11),
                            ),
                            trailing: const Icon(
                                Icons.arrow_forward_ios_rounded,
                                size: 15),
                            onTap: () => _openPendingOrg(org),
                          ),
                        ),
                    ],

                    const SizedBox(height: 24),

                    // ── Your name ─────────────────────────────────────────
                    const _SectionLabel(label: 'Your Name'),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _nameCtrl,
                      decoration: const InputDecoration(
                        hintText: 'e.g. Rahul Sharma',
                        prefixIcon: Icon(Icons.person_rounded,
                            color: AppColors.textLight, size: 20),
                      ),
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'Enter your name'
                          : null,
                    ),

                    const SizedBox(height: 20),

                    // ── Org ID ────────────────────────────────────────────
                    const _SectionLabel(label: 'Organisation ID'),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _orgIdCtrl,
                      decoration: const InputDecoration(
                        hintText: 'e.g. MIT_Engineering_College',
                        prefixIcon: Icon(Icons.business_rounded,
                            color: AppColors.textLight, size: 20),
                      ),
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'Enter the Organisation ID'
                          : null,
                    ),

                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: cardColor,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: divColor),
                      ),
                      child: const Row(children: [
                        Icon(Icons.info_outline_rounded,
                            size: 15, color: AppColors.textLight),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Ask your admin for the Org ID. '
                            'It looks like: Company_Name',
                            style: TextStyle(
                                fontSize: 11, color: AppColors.textLight),
                          ),
                        ),
                      ]),
                    ),

                    const SizedBox(height: 20),

                    // ── Password + Reset option ───────────────────────────
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const _SectionLabel(label: 'Organisation Password'),
                        TextButton(
                          onPressed: _handleForgotPassword,
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 0),
                            minimumSize: const Size(0, 32),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text(
                            'Forgot / Reset Password?',
                            style: TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _passwordCtrl,
                      obscureText: !_showPassword,
                      decoration: InputDecoration(
                        hintText: 'Enter org password',
                        prefixIcon: const Icon(Icons.lock_rounded,
                            color: AppColors.textLight, size: 20),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _showPassword
                                ? Icons.visibility_off_rounded
                                : Icons.visibility_rounded,
                            color: AppColors.textLight,
                            size: 20,
                          ),
                          onPressed: () =>
                              setState(() => _showPassword = !_showPassword),
                        ),
                      ),
                      validator: (v) =>
                          v == null || v.isEmpty ? 'Enter the password' : null,
                    ),

                    const SizedBox(height: 32),

                    // ── Join button ───────────────────────────────────────
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _joinOrg,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.navy,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                        ),
                        child: const Text('Join / Request Access',
                            style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: Colors.white)),
                      ),
                    ),

                    const SizedBox(height: 40),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildLoading() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(color: AppColors.blue),
          const SizedBox(height: 20),
          Text(_loadingMsg,
              style: const TextStyle(fontSize: 14, color: AppColors.textMid)),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  SECTION LABEL
// ─────────────────────────────────────────────
class _SectionLabel extends StatelessWidget {
  final String label;
  const _SectionLabel({required this.label});

  @override
  Widget build(BuildContext context) {
    return Text(label,
        style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: context.textPrimary));
  }
}
