import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/user_profile.dart';
import '../providers/user_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';
import 'admin_update_screen.dart';

/// Shows the current user and edits their saved preferences. State lives in
/// [UserProvider]; this widget never touches storage directly.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  void _snack(BuildContext context, String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  Future<void> _report(BuildContext context, Future<bool> save) async {
    final ok = await save;
    if (context.mounted) {
      _snack(context, ok ? 'Preference saved' : 'Could not save, try again');
    }
  }

  Future<void> _pickDestination(BuildContext context, String current) async {
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Default destination'),
        children: [
          for (final d in UserProfile.destinations)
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
    if (choice == null || !context.mounted) return;
    await _report(context, context.read<UserProvider>().setDestination(choice));
  }

  void _confirmClearCache(BuildContext context) {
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
              _snack(context, 'Cached data cleared');
            },
            child: const Text('Clear'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final users = context.watch<UserProvider>();
    final profile = users.profile;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Profile'),
        automaticallyImplyLeading: false,
      ),
      body: users.loading
          ? const Center(child: CircularProgressIndicator())
          : profile == null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(users.error ?? 'No profile found'),
                  TextButton(onPressed: users.load, child: const Text('Retry')),
                ],
              ),
            )
          : _content(context, profile),
    );
  }

  Widget _content(BuildContext context, UserProfile profile) {
    final isAdmin = profile.isAdmin;
    final name = profile.name;
    final email = profile.email;

    return Column(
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
                      onTap: () =>
                          context.read<UserProvider>().toggleDemoRole(),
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
                value: profile.defaultDestination,
                onTap: () =>
                    _pickDestination(context, profile.defaultDestination),
              ),
              SettingRow(
                label: 'Notifications',
                value: profile.notifications ? '[on]' : '[off]',
                chevron: false,
                onTap: () => _report(
                  context,
                  context.read<UserProvider>().setNotifications(
                    !profile.notifications,
                  ),
                ),
              ),
              if (isAdmin) ...[
                SettingRow(
                  label: 'Clear cached data',
                  onTap: () => _confirmClearCache(context),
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
            onPressed: () => Navigator.pushNamedAndRemoveUntil(
              context,
              '/welcome',
              (route) => false,
            ),
          ),
        ),
      ],
    );
  }
}
