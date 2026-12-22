import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../services/auth_service.dart';
import '../services/drive_service.dart';
import '../services/org_service.dart';
import '../theme/app_theme.dart';
import 'org_home_screen.dart';

class OrgLoginScreen extends StatefulWidget {
  const OrgLoginScreen({super.key});

  @override
  State<OrgLoginScreen> createState() => _OrgLoginScreenState();
}

class _OrgLoginScreenState extends State<OrgLoginScreen> {
  final _formKey      = GlobalKey<FormState>();
  final _orgIdCtrl    = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _nameCtrl     = TextEditingController();

  bool _showPassword       = false;
  bool _loading            = false;
  GoogleSignInAccount? _googleAccount;

  @override
  void dispose() {
    _orgIdCtrl.dispose();
    _passwordCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  // ── Step 1: Google Sign-In (silent or picker) ──────────────────────────────
  Future<void> _signInWithGoogle() async {
    setState(() => _loading = true);
    try {
      await AuthService.instance.signOut();
      final account = await AuthService.instance.signIn();
      if (account == null) {
        setState(() => _loading = false);
        return;
      }
      // Pre-fill name if available
      if (_nameCtrl.text.trim().isEmpty &&
          account.displayName != null) {
        _nameCtrl.text = account.displayName!;
      }
      setState(() {
        _googleAccount = account;
        _loading       = false;
      });
    } catch (e) {
      setState(() => _loading = false);
      _showError('Sign-in failed. Try again.');
    }
  }

  // ── Join org ───────────────────────────────────────────────────────────────
  Future<void> _joinOrg() async {
    if (!_formKey.currentState!.validate()) return;
    if (_googleAccount == null) {
      _showError('Please sign in with Google first.');
      return;
    }

    setState(() => _loading = true);

    try {
      // Join / re-verify via Firestore
      final org = await OrgService.joinOrganisation(
        orgId:       _orgIdCtrl.text.trim(),
        password:    _passwordCtrl.text,
        memberEmail: _googleAccount!.email,
        memberName:  _nameCtrl.text.trim(),
      );

      // Init Drive for this account
      await DriveService.init(email: _googleAccount!.email);

      // Get member role
      final member = org.memberByEmail(_googleAccount!.email);
      final role   = member?.role ?? 'member';
      final name   = member?.name ?? _nameCtrl.text.trim();

      // Save session locally
      await OrgService.saveOrgSession(
        orgId:         org.orgId,
        orgName:       org.orgName,
        orgType:       org.orgType,
        memberEmail:   _googleAccount!.email,
        memberName:    name,
        memberRole:    role,
        driveFolderId: org.driveFolderId,
      );

      if (!mounted) return;

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => OrgHomeScreen(
            orgId:         org.orgId,
            orgName:       org.orgName,
            orgType:       org.orgType,
            memberEmail:   _googleAccount!.email,
            memberName:    name,
            memberRole:    role,
            driveFolderId: org.driveFolderId,
          ),
        ),
        (route) => false,
      );
    } catch (e) {
      setState(() => _loading = false);
      _showError(e.toString().replaceAll('Exception: ', ''));
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content:         Text(msg),
      backgroundColor: AppColors.error,
      behavior:        SnackBarBehavior.floating,
      margin:          const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12)),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final isDark    = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? AppColors.bgCardDark : AppColors.bgCard;
    final divColor  = isDark ? AppColors.bgDividerDark : AppColors.bgDivider;

    return Scaffold(
      backgroundColor: isDark ? AppColors.bgPageDark : AppColors.bgPage,
      appBar: AppBar(
        backgroundColor: AppColors.navy,
        leading: const BackButton(color: Colors.white),
        title: const Text('Join Organisation',
            style: TextStyle(
                color:      Colors.white,
                fontSize:   17,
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
                              color: Colors.white
                                  .withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                                Icons.group_add_rounded,
                                color: Colors.white,
                                size: 24),
                          ),
                          const SizedBox(height: 14),
                          const Text('Join Organisation',
                              style: TextStyle(
                                  color:      Colors.white,
                                  fontSize:   20,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.5)),
                          const SizedBox(height: 6),
                          Text(
                            'Get the Org ID and password from your admin.',
                            style: TextStyle(
                              color:    Colors.white
                                  .withValues(alpha: 0.7),
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 28),

                    // ── Google Sign-In ────────────────────────────────────
                    _SectionLabel(label: 'Your Google Account'),
                    const SizedBox(height: 10),

                    if (_googleAccount != null) ...[
                      // Signed-in chip
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: AppColors.success
                              .withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                              color: AppColors.success
                                  .withValues(alpha: 0.3)),
                        ),
                        child: Row(children: [
                          const Icon(Icons.check_circle_rounded,
                              color: AppColors.success, size: 18),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _googleAccount!.displayName ??
                                      'Google User',
                                  style: const TextStyle(
                                      fontSize:   13,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.success),
                                ),
                                Text(
                                  _googleAccount!.email,
                                  style: const TextStyle(
                                      fontSize: 11,
                                      color: AppColors.success),
                                ),
                              ],
                            ),
                          ),
                          GestureDetector(
                            onTap: () => setState(
                                () => _googleAccount = null),
                            child: const Icon(
                                Icons.swap_horiz_rounded,
                                color: AppColors.success,
                                size: 18),
                          ),
                        ]),
                      ),
                    ] else ...[
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _signInWithGoogle,
                          icon: Container(
                            width: 22, height: 22,
                            decoration: const BoxDecoration(
                                color: Color(0xFF4285F4),
                                shape: BoxShape.circle),
                            child: const Center(
                              child: Text('G',
                                  style: TextStyle(
                                      color:      Colors.white,
                                      fontSize:   13,
                                      fontWeight: FontWeight.w700)),
                            ),
                          ),
                          label: const Text('Continue with Google',
                              style: TextStyle(
                                  fontSize:   15,
                                  fontWeight: FontWeight.w600)),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                                vertical: 16),
                            side: BorderSide(
                                color: divColor, width: 1.5),
                            shape: RoundedRectangleBorder(
                                borderRadius:
                                    BorderRadius.circular(14)),
                            foregroundColor: AppColors.textDark,
                          ),
                        ),
                      ),
                    ],

                    const SizedBox(height: 24),

                    // ── Your name ─────────────────────────────────────────
                    _SectionLabel(label: 'Your Name'),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _nameCtrl,
                      decoration: const InputDecoration(
                        hintText:   'e.g. Rahul Sharma',
                        prefixIcon: Icon(Icons.person_rounded,
                            color: AppColors.textLight, size: 20),
                      ),
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'Enter your name'
                          : null,
                    ),

                    const SizedBox(height: 20),

                    // ── Org ID ────────────────────────────────────────────
                    _SectionLabel(label: 'Organisation ID'),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller:  _orgIdCtrl,
                      decoration: const InputDecoration(
                        hintText:   'e.g. MIT_Engineering_College',
                        prefixIcon: Icon(Icons.business_rounded,
                            color: AppColors.textLight, size: 20),
                      ),
                      validator: (v) =>
                          v == null || v.trim().isEmpty
                              ? 'Enter the Organisation ID'
                              : null,
                    ),

                    // Hint box
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: cardColor,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: divColor),
                      ),
                      child: Row(children: [
                        const Icon(Icons.info_outline_rounded,
                            size: 15, color: AppColors.textLight),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Ask your admin for the Org ID. '
                            'It looks like: Company_Name',
                            style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.textLight),
                          ),
                        ),
                      ]),
                    ),

                    const SizedBox(height: 20),

                    // ── Password ──────────────────────────────────────────
                    _SectionLabel(label: 'Organisation Password'),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller:  _passwordCtrl,
                      obscureText: !_showPassword,
                      decoration: InputDecoration(
                        hintText:   'Enter org password',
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
                          onPressed: () => setState(
                              () => _showPassword = !_showPassword),
                        ),
                      ),
                      validator: (v) =>
                          v == null || v.isEmpty
                              ? 'Enter the password'
                              : null,
                    ),

                    const SizedBox(height: 36),

                    // ── Join button ───────────────────────────────────────
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _joinOrg,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.navy,
                          padding: const EdgeInsets.symmetric(
                              vertical: 16),
                          shape: RoundedRectangleBorder(
                              borderRadius:
                                  BorderRadius.circular(14)),
                        ),
                        child: const Text('Join Organisation',
                            style: TextStyle(
                                fontSize:   16,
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
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(color: AppColors.blue),
          SizedBox(height: 20),
          Text('Joining organisation…',
              style: TextStyle(
                  fontSize: 14, color: AppColors.textMid)),
          SizedBox(height: 6),
          Text('Verifying credentials…',
              style: TextStyle(
                  fontSize: 12, color: AppColors.textLight)),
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
        style: const TextStyle(
            fontSize:   13,
            fontWeight: FontWeight.w700,
            color:      AppColors.textDark));
  }
}