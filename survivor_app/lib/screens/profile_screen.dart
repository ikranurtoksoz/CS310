import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';

import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';
import 'admin_update_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.isAdmin,
    required this.onToggleRole,
  });

  final bool isAdmin;

  /// Demo only: tapping the avatar switches between the admin and standard
  /// Profile variants until real authentication exists.
  final VoidCallback onToggleRole;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const _destinations = ['Kadıköy', 'Sabancı'];

  void _snack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  Future<void> _save({String? destination, bool? notifications}) async {
    final saved = await context.read<AuthProvider>().updatePreferences(
      defaultDestination: destination,
      notifications: notifications,
    );
    if (!saved && mounted) _snack('Could not save your setting');
  }

  Future<void> _pickDestination() async {
    final current = context.read<AuthProvider>().defaultDestination;
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Default destination'),
        children: [
          for (final d in _destinations)
            SimpleDialogOption(
              onPressed: () => Navigator.of(ctx).pop(d),
              child: Text(
                d,
                style: TextStyle(
                  fontWeight: d == current
                      ? FontWeight.bold
                      : FontWeight.normal,
                ),
              ),
            ),
        ],
      ),
    );
    if (choice != null && mounted) await _save(destination: choice);
  }

  void _confirmClearCache() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear cached data?'),
        content: const Text('Saved schedules and menus will be re-downloaded.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _snack('Cached data cleared');
            },
            child: const Text('Clear'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = widget.isAdmin;
    final auth = context.watch<AuthProvider>();
    final name = auth.name.isEmpty ? 'User' : auth.name;
    final email = auth.email;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Profile'),
        automaticallyImplyLeading: false,
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    children: [
                      GestureDetector(
                        child: CircleAvatar(
                          radius: 28,
                          backgroundColor: AppTheme.accent,
                          foregroundColor: AppTheme.primaryColor,
                          child: Text(
                            name[0],
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              email,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                            if (isAdmin)
                              const Text(
                                'Role: admin',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.primaryColor,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                SettingRow(
                  label: 'Default destination',
                  value: auth.defaultDestination,
                  onTap: _pickDestination,
                ),
                SettingRow(
                  label: 'Notifications',
                  value: auth.notifications ? '[on]' : '[off]',
                  chevron: false,
                  onTap: () => _save(notifications: !auth.notifications),
                ),
                if (isAdmin) ...[
                  SettingRow(
                    label: 'Clear cached data',
                    onTap: _confirmClearCache,
                  ),
                  SettingRow(
                    label: 'Admin: update data',
                    highlighted: true,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const AdminUpdateScreen(),
                      ),
                    ),
                  ),
                ],
                SettingRow(
                  label: 'About SUrvivor',
                  onTap: () => showAboutDialog(
                    context: context,
                    applicationName: 'SUrvivor',
                    applicationVersion: '0.1.0',
                    children: const [
                      Text(
                        'Shuttle times & campus menus for Sabancı University. '
                        'CS310 Group 12.',
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: ActionButton(
              label: 'Log out',
              onPressed: () async {
                final auth = context.read<AuthProvider>();
                final success = await auth.signOut();
                if (!context.mounted) return;
                if (success) {
                  Navigator.pushNamedAndRemoveUntil(
                    context,
                    '/',
                    (route) => false,
                  );
                } else {
                  _snack(auth.errorMessage ?? 'Logout failed');
                }
              },
            ),
          ),
        ],
      ),
    );
  }
}
