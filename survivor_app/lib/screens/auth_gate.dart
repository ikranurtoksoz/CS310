import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import 'main_shell.dart';
import 'welcome_screen.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    if (auth.isInitializing || auth.isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (!auth.isLoggedIn) {
      return const WelcomeScreen();
    }

    if (auth.profileError != null || auth.appUser == null) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Could not load your profile.'),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () async {
                  await auth.signOut();
                },
                child: const Text('Log out'),
              ),
            ],
          ),
        ),
      );
    }

    return const MainShell();
  }
}
