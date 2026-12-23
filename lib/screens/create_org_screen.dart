import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../models/organisation.dart';
import '../services/org_service.dart';
import '../services/drive_service.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import 'org_home_screen.dart';
import 'org_login_screen.dart';

class CreateOrgScreen extends StatefulWidget {
  const CreateOrgScreen({super.key});

  @override
  State<CreateOrgScreen> createState() => _CreateOrgScreenState();
}

class _CreateOrgScreenState extends State<CreateOrgScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _orgNameCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  OrgType? _selectedType;
  bool _showPassword = false;
  bool _showConfirm = false;
  bool _loading = false;
  bool _checkingId = false;
  bool? _orgIdAvailable;
  String _generatedOrgId = '';
  GoogleSignInAccount? _googleAccount;

  int _currentStep = 0;
  Timer? _checkDebounce;

  @override
  void initState() {
    super.initState();
    _restoreGoogleSession();
  }

  Future<void> _restoreGoogleSession() async {
    final existing = AuthService.currentAccount;
    if (existing != null) {
      if (_nameCtrl.text.trim().isEmpty && existing.displayName != null) {
        _nameCtrl.text = existing.displayName!;
      }
      setState(() {
        _googleAccount = existing;
        _currentStep = 1;
      });
      return;
    }
    try {
      final silent = await AuthService.instance.signInSilently();
      if (mounted && silent != null) {
        if (_nameCtrl.text.trim().isEmpty && silent.displayName != null) {
          _nameCtrl.text = silent.displayName!;
        }
        setState(() {
          _googleAccount = silent;
          _currentStep = 1;
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _checkDebounce?.cancel();
    _nameCtrl.dispose();
    _orgNameCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  // ── Step 1 — Google Sign-In ────────────────────────────────────────────────
  Future<void> _signInWithGoogle({bool forcePicker = false}) async {
    setState(() => _loading = true);
    try {
      final account = await AuthService.ensureGoogleAccount(
        forceAccountPicker: forcePicker,
      );
      if (!mounted) return;
      if (account == null) {
        setState(() => _loading = false);
        return;
      }
      if (_nameCtrl.text.trim().isEmpty && account.displayName != null) {
        _nameCtrl.text = account.displayName!;
      }
      setState(() {
        _googleAccount = account;
        _loading = false;
        _currentStep = 1;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        _showError(e.toString().replaceAll('Exception: ', ''));
      }
    }
  }

  // ── Check Org ID availability (debounced) ──────────────────────────────────
  void _scheduleOrgIdCheck(String orgName) {
    _checkDebounce?.cancel();
    final id = OrgService.generateOrgId(orgName);
    setState(() {
      _generatedOrgId = id;
      _orgIdAvailable = null;
      _checkingId = id.isNotEmpty && orgName.trim().length >= 3;
    });

    if (id.isEmpty || orgName.trim().length < 3) {
      return;
    }

    _checkDebounce = Timer(const Duration(milliseconds: 350), () {
      _checkOrgId(orgName, id);
    });
  }

  Future<void> _checkOrgId(String orgName, String expectedId) async {
    try {
      final exists = await OrgService.orgIdExists(expectedId);
      if (!mounted || _generatedOrgId != expectedId) return;
      setState(() {
        _orgIdAvailable = !exists;
        _checkingId = false;
      });
    } catch (e) {
      if (!mounted || _generatedOrgId != expectedId) return;
      setState(() {
        _checkingId = false;
        _orgIdAvailable = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Firestore Error: $e')),
      );
    }
  }

  // ── Create Organisation ────────────────────────────────────────────────────
  Future<void> _createOrg() async {
    if (!_formKey.currentState!.validate()) return;
    if (_googleAccount == null) {
      _showError('Please sign in with Google first.');
      return;
    }
    if (_selectedType == null) {
      _showError('Please select an organisation type.');
      return;
    }
    if (_orgIdAvailable != true) {
      _showError('Org ID is not available. Choose a different name.');
      return;
    }
    if (_passwordCtrl.text != _confirmCtrl.text) {
      _showError('Passwords do not match.');
      return;
    }

    setState(() => _loading = true);

    try {
      await DriveService.init(email: _googleAccount!.email);

      final orgId = OrgService.generateOrgId(_orgNameCtrl.text.trim());
      final folders = getFoldersByType(_selectedType!.value);

      final String driveFolderId;
      if (folders.isEmpty) {
        driveFolderId =
            await DriveService.createOrgRootFolder(_orgNameCtrl.text.trim());
      } else {
        driveFolderId = await DriveService.createOrgStructure(
          orgName: _orgNameCtrl.text.trim(),
          folders: folders,
        );
      }

      await OrgService.createOrganisation(
        orgName: _orgNameCtrl.text.trim(),
        orgType: _selectedType!.value,
        password: _passwordCtrl.text,
        adminEmail: _googleAccount!.email,
        adminName: _nameCtrl.text.trim(),
        driveFolderId: driveFolderId,
      );

      await OrgService.saveOrgSession(
        orgId: orgId,
        orgName: _orgNameCtrl.text.trim(),
        orgType: _selectedType!.value,
        memberEmail: _googleAccount!.email,
        memberName: _nameCtrl.text.trim(),
        memberRole: 'admin',
        driveFolderId: driveFolderId,
      );

      if (!mounted) return;

      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => OrgHomeScreen(
            orgId: orgId,
            orgName: _orgNameCtrl.text.trim(),
            orgType: _selectedType!.value,
            memberEmail: _googleAccount!.email,
            memberName: _nameCtrl.text.trim(),
            memberRole: 'admin',
            driveFolderId: driveFolderId,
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

    return Scaffold(
      backgroundColor: isDark ? AppColors.bgPageDark : AppColors.bgPage,
      appBar: AppBar(
        backgroundColor: AppColors.navy,
        leading: const BackButton(color: Colors.white),
        title: const Text('Create Organisation',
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
                    _buildProgressBar(),
                    const SizedBox(height: 24),
                    if (_currentStep == 0) _buildStep1(isDark),
                    if (_currentStep == 1) _buildStep2(isDark),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildProgressBar() {
    return Row(children: [
      _StepDot(step: 1, current: _currentStep + 1, label: 'Sign In'),
      Expanded(
          child: Container(
              height: 2,
              color: _currentStep >= 1 ? AppColors.blue : AppColors.bgDivider)),
      _StepDot(step: 2, current: _currentStep + 1, label: 'Details'),
    ]);
  }

  Widget _buildStep1(bool isDark) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Step 1 of 2',
          style: TextStyle(
              fontSize: 12,
              color: AppColors.textLight,
              fontWeight: FontWeight.w600)),
      const SizedBox(height: 6),
      Text('Sign in with Google',
          style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: isDark ? Colors.white : AppColors.navy)),
      const SizedBox(height: 6),
      Text(
          'Your Google account will be used to access Google Drive for document storage.',
          style: TextStyle(fontSize: 13, color: context.textSecond)),
      const SizedBox(height: 40),
      SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: _signInWithGoogle,
          icon: Container(
            width: 22,
            height: 22,
            decoration: const BoxDecoration(
                color: Color(0xFF4285F4), shape: BoxShape.circle),
            child: const Center(
              child: Text('G',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w700)),
            ),
          ),
          label: const Text('Continue with Google',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
            side: BorderSide(color: context.divider, width: 1.5),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            foregroundColor: context.textPrimary,
          ),
        ),
      ),
    ]);
  }

  Widget _buildStep2(bool isDark) {
    final cardColor = isDark ? AppColors.bgCardDark : AppColors.bgCard;
    final divColor = isDark ? AppColors.bgDividerDark : AppColors.bgDivider;

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Step 2 of 2',
          style: TextStyle(
              fontSize: 12,
              color: AppColors.textLight,
              fontWeight: FontWeight.w600)),
      const SizedBox(height: 6),
      Text('Organisation Details',
          style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: isDark ? Colors.white : AppColors.navy)),
      const SizedBox(height: 20),

      Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.success.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.success.withValues(alpha: 0.3)),
        ),
        child: Row(children: [
          const Icon(Icons.check_circle_rounded,
              color: AppColors.success, size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Signed in as ${_googleAccount?.email ?? ""}',
              style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.success,
                  fontWeight: FontWeight.w600),
            ),
          ),
          TextButton(
            onPressed: () => _signInWithGoogle(forcePicker: true),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.success,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(0, 32),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text('Switch', style: TextStyle(fontSize: 12)),
          ),
        ]),
      ),

      const SizedBox(height: 20),

      const _SectionLabel(label: 'Your Name'),
      const SizedBox(height: 8),
      TextFormField(
        controller: _nameCtrl,
        decoration: const InputDecoration(
          hintText: 'e.g. Ashish Pandey',
          prefixIcon:
              Icon(Icons.person_rounded, color: AppColors.textLight, size: 20),
        ),
        validator: (v) =>
            v == null || v.trim().isEmpty ? 'Enter your name' : null,
      ),

      const SizedBox(height: 20),

      const _SectionLabel(label: 'Organisation Name'),
      const SizedBox(height: 8),
      TextFormField(
        controller: _orgNameCtrl,
        decoration: const InputDecoration(
          hintText: 'e.g. MIT Engineering College',
          prefixIcon:
              Icon(Icons.business_rounded, color: AppColors.textLight, size: 20),
        ),
        onChanged: _scheduleOrgIdCheck,
        validator: (v) =>
            v == null || v.trim().isEmpty ? 'Enter organisation name' : null,
      ),

      if (_generatedOrgId.isNotEmpty) ...[
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: divColor),
          ),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Text('Org ID:  ',
                  style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textLight,
                      fontWeight: FontWeight.w600)),
              Expanded(
                child: Text(_generatedOrgId,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: context.textPrimary)),
              ),
              if (_checkingId)
                const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: AppColors.blue))
              else if (_orgIdAvailable == true)
                const Icon(Icons.check_circle_rounded,
                    color: AppColors.success, size: 18)
              else if (_orgIdAvailable == false)
                const Icon(Icons.cancel_rounded,
                    color: AppColors.error, size: 18),
            ]),
            const SizedBox(height: 4),
            if (_orgIdAvailable == true)
              const Text('✅ Available — share this ID with your members',
                  style: TextStyle(fontSize: 11, color: AppColors.success))
            else if (_orgIdAvailable == false) ...[
              const Text('❌ Already taken — try a different name',
                  style: TextStyle(fontSize: 11, color: AppColors.error)),
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () {
                    Navigator.of(context).pushReplacement(
                      MaterialPageRoute(
                        builder: (_) =>
                            OrgLoginScreen(initialOrgId: _generatedOrgId),
                      ),
                    );
                  },
                  icon: const Icon(Icons.login_rounded, size: 15),
                  label: const Text(
                    'Already exists? Open or Join this Org',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 30),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ),
            ]
            else
              const Text(
                  '💡 This will be your unique Org ID to share with members',
                  style: TextStyle(fontSize: 11, color: AppColors.textLight)),
          ]),
        ),
      ],

      const SizedBox(height: 20),

      const _SectionLabel(label: 'Organisation Type'),
      const SizedBox(height: 8),
      Container(
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: divColor),
        ),
        child: Column(
          children: OrgType.values.map((type) {
            final selected = _selectedType == type;
            return GestureDetector(
              onTap: () => setState(() => _selectedType = type),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: selected
                      ? AppColors.blue.withValues(alpha: 0.08)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  border: selected
                      ? Border.all(color: AppColors.blue.withValues(alpha: 0.4))
                      : null,
                ),
                child: Row(children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: selected
                          ? AppColors.blue.withValues(alpha: 0.15)
                          : AppColors.bgDivider.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(type.icon,
                        color: selected ? AppColors.blue : AppColors.textLight,
                        size: 18),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(type.label,
                              style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: selected
                                      ? AppColors.blue
                                      : context.textPrimary)),
                          Text(_typeDescription(type),
                              style: const TextStyle(
                                  fontSize: 11, color: AppColors.textLight)),
                        ]),
                  ),
                  if (selected)
                    const Icon(Icons.check_circle_rounded,
                        color: AppColors.blue, size: 18),
                ]),
              ),
            );
          }).toList(),
        ),
      ),

      const SizedBox(height: 20),

      const _SectionLabel(label: 'Set Password'),
      const SizedBox(height: 8),
      TextFormField(
        controller: _passwordCtrl,
        obscureText: !_showPassword,
        decoration: InputDecoration(
          hintText: 'Create a strong password',
          prefixIcon:
              const Icon(Icons.lock_rounded, color: AppColors.textLight, size: 20),
          suffixIcon: IconButton(
            icon: Icon(
              _showPassword
                  ? Icons.visibility_off_rounded
                  : Icons.visibility_rounded,
              color: AppColors.textLight,
              size: 20,
            ),
            onPressed: () => setState(() => _showPassword = !_showPassword),
          ),
        ),
        validator: (v) {
          if (v == null || v.isEmpty) return 'Enter a password';
          if (v.length < 6) return 'Minimum 6 characters';
          return null;
        },
      ),

      const SizedBox(height: 14),

      const _SectionLabel(label: 'Confirm Password'),
      const SizedBox(height: 8),
      TextFormField(
        controller: _confirmCtrl,
        obscureText: !_showConfirm,
        decoration: InputDecoration(
          hintText: 'Re-enter your password',
          prefixIcon: const Icon(Icons.lock_outline_rounded,
              color: AppColors.textLight, size: 20),
          suffixIcon: IconButton(
            icon: Icon(
              _showConfirm
                  ? Icons.visibility_off_rounded
                  : Icons.visibility_rounded,
              color: AppColors.textLight,
              size: 20,
            ),
            onPressed: () => setState(() => _showConfirm = !_showConfirm),
          ),
        ),
        validator: (v) {
          if (v == null || v.isEmpty) return 'Confirm your password';
          if (v != _passwordCtrl.text) return 'Passwords do not match';
          return null;
        },
      ),

      const SizedBox(height: 32),

      SizedBox(
        width: double.infinity,
        child: ElevatedButton(
          onPressed: _createOrg,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.navy,
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          child: const Text('Create Organisation',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Colors.white)),
        ),
      ),

      const SizedBox(height: 40),
    ]);
  }

  String _typeDescription(OrgType type) {
    switch (type) {
      case OrgType.college:
        return '8 AICTE document categories';
      case OrgType.software:
        return '8 software company document categories';
      case OrgType.hardware:
        return '8 hardware company document categories';
      case OrgType.custom:
        return 'Start blank — create your own structure';
    }
  }

  Widget _buildLoading() {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: AppColors.blue),
            SizedBox(height: 24),
            Text('Setting up your organisation…',
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textMid)),
            SizedBox(height: 12),
            Text(
                'Please wait... this may take 2-3 minutes.\nDo not close the app while we create folders.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: AppColors.textLight)),
          ],
        ),
      ),
    );
  }
}

class _StepDot extends StatelessWidget {
  final int step;
  final int current;
  final String label;

  const _StepDot({
    required this.step,
    required this.current,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final done = current > step;
    final active = current == step;
    final color = done || active ? AppColors.blue : AppColors.bgDivider;

    return Column(children: [
      Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: done || active ? AppColors.blue : Colors.transparent,
          shape: BoxShape.circle,
          border: Border.all(color: color, width: 2),
        ),
        child: Center(
          child: done
              ? const Icon(Icons.check_rounded, color: Colors.white, size: 16)
              : Text('$step',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: active ? Colors.white : AppColors.textLight)),
        ),
      ),
      const SizedBox(height: 4),
      Text(label,
          style: TextStyle(
              fontSize: 10,
              color: active ? AppColors.blue : AppColors.textLight,
              fontWeight: FontWeight.w600)),
    ]);
  }
}

class _SectionLabel extends StatelessWidget {
  final String label;
  const _SectionLabel({required this.label});

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: context.textPrimary,
      ),
    );
  }
}
