import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'login_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  static const _menuItems = [
    (Icons.person_outline_rounded, 'Edit profile', 'Update your personal info'),
    (Icons.notifications_outlined, 'Notifications', 'Manage alert preferences'),
    (Icons.language_rounded, 'Language', 'English (Default)'),
    (Icons.security_rounded, 'Privacy & security', 'Manage your data'),
    (Icons.help_outline_rounded, 'Help & support', 'FAQs and contact us'),
  ];

  static const _metrics = [
    ('Age', '24 yrs'),
    ('Weight', '70 kg'),
    ('Height', '175 cm'),
    ('Blood type', 'O+'),
  ];

  @override
  Widget build(BuildContext context) {
    final palette = AppTheme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text('Profile', style: AppTheme.display(context, size: 29)),
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppTheme.contentWidth,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: palette.panel(color: palette.bgSecondary),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              backgroundColor: palette.primaryColor,
                              foregroundColor: palette.onPrimary,
                              child: const Text('G'),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Geetesh Kumar',
                                    style: AppTheme.display(context, size: 26),
                                  ),
                                  Text(
                                    'geetesh@example.com',
                                    style: TextStyle(
                                      color: palette.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Sample patient profile',
                          style: TextStyle(color: palette.textSecondary),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final (label, value) in _metrics)
                              DecoratedBox(
                                decoration: palette.panel(),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  child: Text('$label · $value'),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    decoration: palette.panel(),
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Example monthly analysis allowance',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 8),
                        const LinearProgressIndicator(
                          value: 38 / 50,
                          minHeight: 5,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '38 of 50 analyses remaining',
                          style: TextStyle(color: palette.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text('Settings', style: AppTheme.display(context, size: 27)),
                  const SizedBox(height: 8),
                  Container(
                    decoration: palette.panel(),
                    child: Column(
                      children: [
                        for (final (icon, label, detail) in _menuItems) ...[
                          ListTile(
                            leading: Icon(icon, color: palette.primaryColor),
                            title: Text(label),
                            subtitle: Text(detail),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: () =>
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      '$label is unavailable in this version.',
                                    ),
                                  ),
                                ),
                          ),
                          const Divider(height: 1, indent: 16, endIndent: 16),
                        ],
                        ListTile(
                          leading: Icon(
                            Icons.info_outline_rounded,
                            color: palette.primaryColor,
                          ),
                          title: const Text('About MedTranslate'),
                          subtitle: const Text('Version 1.0.0'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: palette.errorColor,
                    ),
                    onPressed: () => Navigator.of(context).pushAndRemoveUntil(
                      MaterialPageRoute<void>(
                        builder: (_) => const LoginScreen(),
                      ),
                      (route) => false,
                    ),
                    icon: const Icon(Icons.logout_rounded),
                    label: const Text('Sign out'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
