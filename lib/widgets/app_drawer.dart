import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:share_plus/share_plus.dart';
import '../theme/app_theme.dart';
import '../main.dart';
import '../screens/login_screen.dart';
import '../screens/about_us_screen.dart';

// Define related apps in a list for easy editing later
const List<Map<String, String>> relatedApps = [
  {
    'name': 'Scheduler App',
    'icon': '📅',
    'url': 'https://play.google.com/store/apps/details?id=com.ashish.schedule',
  },
  // Add more related apps here
  // {
  //   'name': 'Another App',
  //   'icon': '📱',
  //   'url': 'https://play.google.com/store/apps/details?id=com.another.app',
  // },
];

class AppDrawer extends StatelessWidget {
  const AppDrawer({super.key});

  Future<void> _launchUrl(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  void _shareApp() {
    SharePlus.instance.share(ShareParams(
      text: 'Check out DocVault - Document Management App!\n'
          'https://play.google.com/store/apps/details?id=com.your.package',
      subject: 'DocVault App',
    ));
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Drawer(
      backgroundColor: isDark ? AppColors.bgPageDark : AppColors.bgPage,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          DrawerHeader(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isDark
                    ? [const Color(0xFF0D2137), AppColors.navy]
                    : [AppColors.blue, AppColors.navy],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Icon(
                    Icons.folder_special_rounded,
                    color: Colors.white,
                    size: 32,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'DocVault',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Your documents. Organised.',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.7),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          ListTile(
            leading: const Icon(Icons.home_rounded, color: AppColors.blue),
            title: const Text('Home'),
            onTap: () {
              Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(builder: (_) => const LoginScreen()),
                (route) => false,
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.info_outline_rounded, color: AppColors.blue),
            title: const Text('About'),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AboutUsScreen()),
              );
            },
          ),
          ListTile(
            leading: ValueListenableBuilder<ThemeMode>(
              valueListenable: themeNotifier,
              builder: (context, theme, child) {
                return Icon(
                  theme == ThemeMode.dark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
                  color: AppColors.blue,
                );
              },
            ),
            title: ValueListenableBuilder<ThemeMode>(
              valueListenable: themeNotifier,
              builder: (context, theme, child) {
                return Text(theme == ThemeMode.dark ? 'Dark Mode' : 'Light Mode');
              },
            ),
            onTap: () async {
              final isDark = themeNotifier.value == ThemeMode.dark;
              themeNotifier.value = isDark ? ThemeMode.light : ThemeMode.dark;
              await saveTheme(!isDark);
            },
          ),
          const Divider(),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Text(
              'Related Apps',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textLight),
            ),
          ),
          for (final app in relatedApps)
            ListTile(
              leading: Text(app['icon']!, style: const TextStyle(fontSize: 24)),
              title: Text(app['name']!),
              onTap: () => _launchUrl(app['url']!),
            ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.share_rounded, color: AppColors.purple),
            title: const Text('Share App'),
            onTap: _shareApp,
          ),
          const Divider(),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Text(
              'App Version: 1.0.0',
              style: TextStyle(fontSize: 12, color: AppColors.textLight),
            ),
          ),
        ],
      ),
    );
  }
}
