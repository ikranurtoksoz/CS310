import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:survivor_app/main.dart';
import 'package:survivor_app/providers/auth_provider.dart';

class TestAuthProvider extends ChangeNotifier implements AuthProvider {
  @override
  bool get isInitializing => false;

  @override
  bool get isLoading => false;

  @override
  bool get isLoggedIn => false;

  @override
  String get defaultDestination => 'Kadıköy';

  @override
  bool get notifications => true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('SUrvivor app starts successfully', (tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>(
        create: (_) => TestAuthProvider(),
        child: const SurvivorApp(),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.byType(MaterialApp), findsOneWidget);
    expect(find.text('Welcome to SUrvivor'), findsOneWidget);
  });
}
