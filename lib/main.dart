import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'data/lesson_repository.dart';
import 'services/assessment_progress_service.dart';
import 'services/auth_service.dart';
import 'services/progress_service.dart';
import 'services/saved_words_service.dart';
import 'services/settings_service.dart';

void main() {
  runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();

    try {
      await LessonRepository().loadAllLessons();
    } catch (e, st) {
      debugPrint('Lesson cache warm-up failed: $e\n$st');
    }

    final savedWordsService = SavedWordsService();
    try {
      await savedWordsService.load();
    } catch (e, st) {
      debugPrint('Saved words load failed: $e\n$st');
    }

    final assessmentProgressService = AssessmentProgressService();
    try {
      await assessmentProgressService.load();
    } catch (e, st) {
      debugPrint('Assessment progress load failed: $e\n$st');
    }

    final settingsService = SettingsService();
    try {
      await settingsService.load();
    } catch (e, st) {
      debugPrint('Settings load failed: $e\n$st');
    }

    final authService = AuthService();
    try {
      await authService.load();
    } catch (e, st) {
      debugPrint('Auth load failed: $e\n$st');
    }

    runApp(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) => ProgressService()..load(),
          ),
          ChangeNotifierProvider.value(value: savedWordsService),
          ChangeNotifierProvider.value(value: assessmentProgressService),
          ChangeNotifierProvider.value(value: settingsService),
          ChangeNotifierProvider.value(value: authService),
        ],
        child: const LingaFlowApp(),
      ),
    );
  }, (error, stack) {
    print('unknown error: $error');
    print(stack);
  });
}