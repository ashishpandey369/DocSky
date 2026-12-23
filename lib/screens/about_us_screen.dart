import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../theme/app_theme.dart';

class AboutUsScreen extends StatelessWidget {
  const AboutUsScreen({super.key});

  Future<void> _openWhatsApp() async {
    const phone   = '918667298507';
    const message = 'Hey, I would like to connect!';
    final url = Uri.parse(
        'https://wa.me/$phone?text=${Uri.encodeComponent(message)}');
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _openInstagram() async {
    const username  = 'ashishpandey7';
    final appUri    = Uri.parse('instagram://user?username=$username');
    final webUri    = Uri.parse('https://instagram.com/$username');
    if (await canLaunchUrl(appUri)) {
      await launchUrl(appUri, mode: LaunchMode.externalApplication);
    } else {
      await launchUrl(webUri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _openWebsite() async {
    final uri = Uri.parse('https://ashishpandey369.github.io/My_Portfolio/');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? AppColors.bgCardDark : AppColors.bgCard;
    final divColor  = isDark ? AppColors.bgDividerDark : AppColors.bgDivider;

    return Scaffold(
      backgroundColor:
          isDark ? AppColors.bgPageDark : AppColors.bgPage,
      appBar: AppBar(
        backgroundColor: AppColors.navy,
        leading: const BackButton(color: Colors.white),
        title: const Text('About Us',
            style: TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w700)),
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [

            // ── Hero header ────────────────────────────────────────────────
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                  vertical: 36, horizontal: 24),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppColors.navy, AppColors.blue],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Column(children: [
                Container(
                  width: 70,
                  height: 70,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                        color: Colors.white.withValues(alpha: 0.3),
                        width: 1.5),
                  ),
                  child: const Icon(Icons.folder_special_rounded,
                      color: Colors.white, size: 34),
                ),
                const SizedBox(height: 16),
                const Text(
                  'DocSky',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: -1,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Document Management · Powered by Google Drive',
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.white.withValues(alpha: 0.7),
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                // Version chip
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                        color: Colors.white.withValues(alpha: 0.3)),
                  ),
                  child: const Text('Version 3.7.0',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600)),
                ),
              ]),
            ),

            const SizedBox(height: 24),

            // ── Cards ──────────────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(children: [

                _InfoCard(
                  color:    cardColor,
                  divColor: divColor,
                  icon:     Icons.groups_rounded,
                  iconColor: AppColors.blue,
                  title:    'Who We Are',
                  body:
                    'We are a group of engineering students who believe '
                    'that technology is best when it solves real problems. '
                    'DocSky was born out of our own struggles managing '
                    'AICTE documents and personal records. We tried existing '
                    'apps but they were either too basic or missing the '
                    'features we needed — so we built our own.',
                ),

                const SizedBox(height: 12),

                _InfoCard(
                  color:    cardColor,
                  divColor: divColor,
                  icon:     Icons.route_rounded,
                  iconColor: AppColors.teal,
                  title:    'Our Journey',
                  body:
                    'It began with simple discussions about managing '
                    'institution documents and quickly grew into late-night '
                    'coding, debugging, and testing. Every challenge taught '
                    'us more about teamwork, persistence, and the power of '
                    'creating something from scratch.',
                ),

                const SizedBox(height: 12),

                _InfoCard(
                  color:    cardColor,
                  divColor: divColor,
                  icon:     Icons.rocket_launch_rounded,
                  iconColor: AppColors.orange,
                  title:    'Our Mission',
                  body:
                    'Our mission is to build tools that are simple, '
                    'effective, and designed for institutions and individuals. '
                    'DocSky makes it easy to organise, upload, share, and '
                    'download documents — all backed by Google Drive.',
                ),

                const SizedBox(height: 24),

                // ── Developer card ─────────────────────────────────────────
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: divColor),
                  ),
                  child: Column(children: [
                    Container(
                      width: 70,
                      height: 70,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.3),
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: Image.asset(
                          'assets/images/profile.png',
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text('Lead Developer',
                        style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textLight,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1)),
                    const SizedBox(height: 4),
                    const Text('Ashish Pandey',
                        style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: AppColors.blue)),
                    const SizedBox(height: 10),
                    Text(
                      'Engineering student and lead developer behind DocSky. '
                      'From using existing apps to realising they didn\'t meet '
                      'our needs, I took the initiative to build something '
                      'better. This app reflects my coding journey and our '
                      'belief that students can create the solutions they need.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.6,
                        color: isDark
                            ? const Color(0xFF9CA3AF)
                            : AppColors.textMid,
                      ),
                    ),
                  ]),
                ),

                const SizedBox(height: 24),

                // ── Features used in app ───────────────────────────────────
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: divColor),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppColors.purple
                                .withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.star_rounded,
                              color: AppColors.purple, size: 18),
                        ),
                        const SizedBox(width: 10),
                        const Text('App Features',
                            style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700)),
                      ]),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          'Google Drive Sync',
                          'Official Workspace',
                          'Personal Workspace',
                          'Upload & Download',
                          'Multi-Select',
                          'Built-in Notepad',
                          'Search Files',
                          'Zip & Download',
                          'Share via Link',
                          'Dark Mode',
                        ].map((f) => Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: AppColors.blue
                                .withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: AppColors.blue
                                  .withValues(alpha: 0.2),
                            ),
                          ),
                          child: Text(f,
                              style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.blue,
                                  fontWeight: FontWeight.w500)),
                        )).toList(),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                // ── Connect with us ────────────────────────────────────────
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: divColor),
                  ),
                  child: Column(children: [
                    const Text('Connect With Us',
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700)),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _SocialButton(
                          icon:  Icons.chat_rounded,
                          label: 'WhatsApp',
                          color: const Color(0xFF25D366),
                          onTap: _openWhatsApp,
                        ),
                        const SizedBox(width: 16),
                        _SocialButton(
                          icon:  Icons.camera_alt_rounded,
                          label: 'Instagram',
                          color: const Color(0xFFE1306C),
                          onTap: _openInstagram,
                        ),
                        const SizedBox(width: 16),
                        _SocialButton(
                          icon:  Icons.language_rounded,
                          label: 'Website',
                          color: AppColors.blue,
                          onTap: _openWebsite,
                        ),
                      ],
                    ),
                  ]),
                ),

                const SizedBox(height: 24),

                // ── Footer ────────────────────────────────────────────────
                Text(
                  '© 2025 DocSky · Made with ❤️ by engineering students',
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark
                        ? const Color(0xFF6B7280)
                        : AppColors.textLight,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 32),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  INFO CARD
// ─────────────────────────────────────────────
class _InfoCard extends StatelessWidget {
  final Color color;
  final Color divColor;
  final IconData icon;
  final Color iconColor;
  final String title;
  final String body;

  const _InfoCard({
    required this.color,
    required this.divColor,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: divColor),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 18),
          ),
          const SizedBox(width: 10),
          Text(title,
              style: const TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 12),
        Text(body,
            style: TextStyle(
              fontSize: 13,
              height: 1.6,
              color: isDark
                  ? const Color(0xFF9CA3AF)
                  : AppColors.textMid,
            )),
      ]),
    );
  }
}

// ─────────────────────────────────────────────
//  SOCIAL BUTTON
// ─────────────────────────────────────────────
class _SocialButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _SocialButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color.withValues(alpha: 0.3)),
          ),
          child: Icon(icon, color: color, size: 24),
        ),
        const SizedBox(height: 6),
        Text(label,
            style: TextStyle(
                fontSize: 11,
                color: color,
                fontWeight: FontWeight.w600)),
      ]),
    );
  }
}