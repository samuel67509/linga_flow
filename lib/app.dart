import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:linga_flow/screens/app_shell.dart';
import 'package:linga_flow/screens/splash_screen.dart';
import 'package:linga_flow/views/all_lessons_view.dart';
import 'package:linga_flow/views/assessments_views.dart';
import 'package:linga_flow/views/practice_vault_view.dart';
import 'package:linga_flow/views/saved_words_view.dart';
import 'package:linga_flow/views/settings_view.dart';
import 'package:provider/provider.dart';

import 'screens/home_view.dart';
import 'screens/lesson_screen.dart';
import 'screens/login_screen.dart';
import 'screens/signup_screen.dart';
import 'services/auth_service.dart';

class LingaFlowApp extends StatefulWidget {
  const LingaFlowApp({super.key});

  @override
  State<LingaFlowApp> createState() => _LingaFlowAppState();
}

class _LingaFlowAppState extends State<LingaFlowApp> {
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();

    final auth = context.read<AuthService>();

    _router = GoRouter(
      initialLocation: '/splash',
      refreshListenable: auth,
      redirect: (context, state) {
        final loc = state.matchedLocation;
        if (loc == '/splash') return null;

        final loggedIn = auth.isAuthenticated;
        final goingToAuth = loc == '/login' || loc == '/signup';

        if (!loggedIn && !goingToAuth) return '/login';
        if (loggedIn && goingToAuth) return '/home';
        return null;
      },
      routes: [
        GoRoute(path: '/splash', builder: (_, __) => const SplashScreen()),
        GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
        GoRoute(path: '/signup', builder: (_, __) => const SignupScreen()),

        ShellRoute(
          builder: (context, state, child) => AppShell(child: child),
          routes: [
            GoRoute(path: '/home', builder: (_, __) => const HomeView()),
            GoRoute(
              path: '/lessons',
              builder: (_, __) => const AllLessonsView(),
            ),
            GoRoute(
              path: '/practice',
              builder: (_, __) => const PracticeVaultView(),
            ),
            GoRoute(
              path: '/assessments',
              builder: (_, __) => const AssessmentsView(),
            ),
            GoRoute(
              path: '/saved',
              builder: (_, __) => const SavedWordsView(),
            ),
            GoRoute(
              path: '/settings',
              builder: (_, __) => const SettingsView(),
            ),
          ],
        ),

        GoRoute(
          path: '/lesson/:id',
          builder: (_, state) => LessonScreen(
            key: ValueKey('lesson-${state.pathParameters['id']}'),
            lessonId: state.pathParameters['id']!,
          ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'LingaFlow',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF4F46E5)),
        useMaterial3: true,
      ),
      routerConfig: _router,
      debugShowCheckedModeBanner: false,
    );
  }
}