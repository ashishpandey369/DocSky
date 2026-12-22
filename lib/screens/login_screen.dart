import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/auth_service.dart';
import '../services/drive_service.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import 'org_login_screen.dart';
import 'official_workspace_list_screen.dart';
import 'personal_workspace_list_screen.dart';
import 'create_org_screen.dart';
import '../main.dart';
import '../widgets/app_drawer.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with TickerProviderStateMixin {
  bool _loadingOfficial = false;
  bool _loadingPersonal = false;
  AppUser? _officialUser;
  AppUser? _personalUser;
  DateTime? _lastBackPressed;

  late AnimationController _animCtrl;
  late Animation<double> _fadeAnim;
  late Animation<Offset> _slideAnim;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 700));
    _fadeAnim = CurvedAnimation(parent: _animCtrl, curve: Curves.easeOut);
    _slideAnim = Tween<Offset>(begin: const Offset(0, 0.06), end: Offset.zero)
        .animate(CurvedAnimation(parent: _animCtrl, curve: Curves.easeOut));
    _animCtrl.forward();
    _loadSavedUsers();
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSavedUsers() async {
    final official = await AuthService.getSavedUser(AppMode.official);
    final personal = await AuthService.getSavedUser(AppMode.personal);
    if (mounted) {
      setState(() {
        _officialUser = official;
        _personalUser = personal;
      });
    }
  }

  // ── Handle profile tap ─────────────────────────────────────────────────────
  Future<void> _onProfileTap(AppMode mode) async {
    final isOfficial = mode == AppMode.official;
    final savedUser = isOfficial ? _officialUser : _personalUser;

    if (isOfficial) {
      setState(() => _loadingOfficial = true);
    } else {
      setState(() => _loadingPersonal = true);
    }

    try {
      if (savedUser != null) {
        // ── User was logged in before ────────────────────────────────────────

        // Case 1: Drive cache exists — instant open, no auth needed
        if (DriveService.isCachedFor(savedUser.email)) {
          await DriveService.switchTo(savedUser.email);
          if (mounted) {
            setState(() {
              if (isOfficial) {
                _loadingOfficial = false;
              } else {
                _loadingPersonal = false;
              }
            });
            _goHome(savedUser);
          }
          return;
        }

        // Case 2: App was killed — cache gone but prefs saved
        // Try silent sign-in first (no popup shown to user)
        final silentOk =
            await AuthService.signInSilentlyForEmail(savedUser.email);

        if (silentOk) {
          // Silent worked — init Drive quietly
          await DriveService.init(email: savedUser.email);
          if (mounted) {
            setState(() {
              if (isOfficial) {
                _loadingOfficial = false;
              } else {
                _loadingPersonal = false;
              }
            });
            _goHome(savedUser);
          }
          return;
        }

        // Case 3: Silent failed — need to show Google picker once
        // But tell user why
        final fresh = await AuthService.forceSignIn(savedUser.email, mode);
        if (fresh == null) {
          if (mounted) {
            setState(() {
              if (isOfficial) {
                _loadingOfficial = false;
              } else {
                _loadingPersonal = false;
              }
            });
          }
          return;
        }
        await DriveService.init(email: fresh.email);
        if (mounted) {
          setState(() {
            if (isOfficial) {
              _loadingOfficial = false;
            } else {
              _loadingPersonal = false;
            }
          });
          _goHome(fresh);
        }
      } else {
        // ── First time login ─────────────────────────────────────────────────
        final user = await AuthService.signIn(mode);
        if (user == null) {
          if (mounted) {
            setState(() {
              if (isOfficial) {
                _loadingOfficial = false;
              } else {
                _loadingPersonal = false;
              }
            });
          }
          return;
        }
        await DriveService.init(email: user.email);
        if (mounted) {
          setState(() {
            if (isOfficial) {
              _loadingOfficial = false;
            } else {
              _loadingPersonal = false;
            }
          });
          _goHome(user);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          if (isOfficial) {
            _loadingOfficial = false;
          } else {
            _loadingPersonal = false;
          }
        });
        _showError('Connection failed: ${e.toString().split('\n').first}');
      }
    }
  }

  void _goHome(AppUser user) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => user.mode == AppMode.official
            ? OfficialWorkspaceListScreen(user: user)
            : PersonalWorkspaceListScreen(user: user),
      ),
    );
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



  Future<bool> _onWillPop() async {
    final now = DateTime.now();
    const maxDuration = Duration(seconds: 2);

    if (_lastBackPressed == null ||
        now.difference(_lastBackPressed!) > maxDuration) {
      _lastBackPressed = now;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Press again to exit'),
        duration: maxDuration,
      ));
      return false;
    } else {
      final exit = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Exit DocVault?'),
          content: const Text('Are you sure you want to exit the app?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('No'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Yes, Exit',
                  style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      );
      return exit ?? false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (!didPop) {
          final shouldExit = await _onWillPop();
          if (shouldExit) SystemNavigator.pop();
        }
      },
      child: ValueListenableBuilder<ThemeMode>(
        valueListenable: themeNotifier,
        builder: (context, theme, child) {
          final isDark = theme == ThemeMode.dark;

          return Scaffold(
            backgroundColor: isDark ? const Color(0xFF0D2137) : AppColors.bgPage,
            appBar: AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              leading: Builder(
                builder: (context) => IconButton(
                  icon: Icon(Icons.menu,
                      color: isDark ? Colors.white : AppColors.navy),
                  onPressed: () => Scaffold.of(context).openDrawer(),
                ),
              ),
            ),
            drawer: const AppDrawer(),
            body: FadeTransition(
              opacity: _fadeAnim,
              child: SlideTransition(
                position: _slideAnim,
                child: SafeArea(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 48),
                        _buildHeader(isDark),
                        const SizedBox(height: 48),
                        _buildSectionLabel(isDark, 'Choose Workspace'),
                        const SizedBox(height: 16),
                        _buildProfileCard(
                          isDark: isDark,
                          mode: AppMode.official,
                          icon: Icons.business_center_rounded,
                          label: 'Official',
                          subtitle: 'AICTE & Institution Documents',
                          description: '8 organised document categories',
                          gradient: const [
                            Color(0xFF1A56DB),
                            Color(0xFF1E40AF),
                          ],
                          accentColor: const Color(0xFF60A5FA),
                          user: _officialUser,
                          loading: _loadingOfficial,
                        ),
                        const SizedBox(height: 16),
                        _buildProfileCard(
                          isDark: isDark,
                          mode: AppMode.personal,
                          icon: Icons.person_rounded,
                          label: 'Personal',
                          subtitle: 'Personal & Family Documents',
                          description: '8 personal document categories',
                          gradient: const [
                            Color(0xFF0F766E),
                            Color(0xFF065F46),
                          ],
                          accentColor: const Color(0xFF34D399),
                          user: _personalUser,
                          loading: _loadingPersonal,
                        ),
                        const SizedBox(height: 16),
                        _buildOrgOption(
                          isDark: isDark,
                          icon: Icons.group_add_rounded,
                          label: 'Join Organisation',
                          subtitle: 'Access shared organization files',
                          color: AppColors.purple,
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const OrgLoginScreen(),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 12),
                        _buildOrgOption(
                          isDark: isDark,
                          icon: Icons.add_business_rounded,
                          label: 'Create Organisation',
                          subtitle: 'Start a new organization',
                          color: AppColors.orange,
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const CreateOrgScreen(),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 40),
                        _buildFeatureRow(isDark),
                        const SizedBox(height: 40),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildHeader(bool isDark) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'DocVault',
                style: TextStyle(
                  fontSize: 38,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white : AppColors.navy,
                  letterSpacing: -1.5,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Your documents. Organised.\nPowered by Google Drive.',
                style: TextStyle(
                  fontSize: 14,
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.6)
                      : AppColors.textLight,
                  height: 1.6,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),
        Container(
          width: 60,
          height: 60,
          decoration: BoxDecoration(
            color: isDark
                ? Colors.white.withValues(alpha: 0.1)
                : AppColors.blue.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.2)
                    : AppColors.blue.withValues(alpha: 0.3),
                width: 1),
          ),
          child: Icon(Icons.folder_special_rounded,
              color: isDark ? Colors.white : AppColors.blue, size: 30),
        ),
      ],
    );
  }

  Widget _buildSectionLabel(bool isDark, String label) {
    return Text(
      label.toUpperCase(),
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: isDark
            ? Colors.white.withValues(alpha: 0.4)
            : AppColors.textLight,
        letterSpacing: 1.5,
      ),
    );
  }

  Widget _buildProfileCard({
    required bool isDark,
    required AppMode mode,
    required IconData icon,
    required String label,
    required String subtitle,
    required String description,
    required List<Color> gradient,
    required Color accentColor,
    required AppUser? user,
    required bool loading,
  }) {
    final isLoggedIn = user != null;

    return GestureDetector(
      onTap: loading ? null : () => _onProfileTap(mode),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: gradient,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: gradient[0].withValues(alpha: 0.4),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
          border: Border.all(
              color: Colors.white.withValues(alpha: 0.1), width: 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Top row ────────────────────────────────────────────────────────
            Row(children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: Colors.white, size: 26),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        )),
                    Text(subtitle,
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 12)),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: isLoggedIn
                      ? Colors.white.withValues(alpha: 0.2)
                      : Colors.white.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(
                    isLoggedIn
                        ? Icons.check_circle_rounded
                        : Icons.login_rounded,
                    color: isLoggedIn ? accentColor : Colors.white70,
                    size: 12,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    isLoggedIn ? 'Active' : 'Sign in',
                    style: TextStyle(
                      color: isLoggedIn ? accentColor : Colors.white70,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ]),
              ),
            ]),

            const SizedBox(height: 18),
            const Divider(color: Colors.white24, height: 1),
            const SizedBox(height: 16),

            // ── Bottom row ─────────────────────────────────────────────────────
            if (isLoggedIn) ...[
              Row(children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.folder_open_rounded,
                      color: accentColor, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Tap to open',
                          style: TextStyle(
                            color: accentColor,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          )),
                      Text('Already signed in',
                          style: const TextStyle(
                              color: Colors.white54, fontSize: 11)),
                    ],
                  ),
                ),
                if (loading)
                  const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                else
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.arrow_forward_rounded,
                        color: Colors.white, size: 16),
                  ),
              ]),
            ] else ...[
              Row(children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(description,
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 12)),
                      const SizedBox(height: 6),
                      Text('Tap to sign in with Google',
                          style: TextStyle(
                            color: accentColor,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          )),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                if (loading)
                  const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                else
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color: Colors.white.withValues(alpha: 0.3)),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Container(
                        width: 16,
                        height: 16,
                        decoration: const BoxDecoration(
                          color: Color(0xFF4285F4),
                          shape: BoxShape.circle,
                        ),
                        child: const Center(
                          child: Text('G',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700)),
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Text('Google',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w600)),
                    ]),
                  ),
              ]),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildFeatureRow(bool isDark) {
    final features = [
      (Icons.cloud_done_rounded, 'Drive Sync'),
      (Icons.download_rounded, 'Download'),
      (Icons.share_rounded, 'Share'),
      (Icons.note_add_rounded, 'Notepad'),
      (Icons.search_rounded, 'Search'),
      (Icons.folder_zip_rounded, 'Zip'),
      (Icons.checklist_rounded, 'Multi Select'),
      (Icons.lock_rounded, 'Secure'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionLabel(isDark, 'Features'),
        const SizedBox(height: 14),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: features
              .map((f) => Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.07)
                          : AppColors.blue.withValues(alpha: 0.07),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.12)
                              : AppColors.blue.withValues(alpha: 0.12)),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(f.$1,
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.7)
                              : AppColors.blue,
                          size: 14),
                      const SizedBox(width: 6),
                      Text(f.$2,
                          style: TextStyle(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.7)
                                : AppColors.textLight,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          )),
                    ]),
                  ))
              .toList(),
        ),
      ],
    );
  }

  Widget _buildOrgOption({
    required bool isDark,
    required IconData icon,
    required String label,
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
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: TextStyle(
                      color: color,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    )),
                Text(subtitle,
                    style: TextStyle(
                      color: color.withValues(alpha: 0.7),
                      fontSize: 11,
                    )),
              ],
            ),
          ),
          Icon(Icons.arrow_forward_ios_rounded, color: color, size: 16),
        ]),
      ),
    );
  }
}
