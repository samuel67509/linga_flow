import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:linga_flow/app.dart';
import 'package:linga_flow/services/progress_service.dart';

void main() {
  setUp(() {
    // Mock SharedPreferences so tests don't hit real storage.
    SharedPreferences.setMockInitialValues({});
  });

  Widget buildTestApp() {
    return ChangeNotifierProvider(
      create: (_) => ProgressService()..load(),
      child: const LingaFlowApp(),
    );
  }

  testWidgets('Home screen shows app title and lessons', (tester) async {
    await tester.pumpWidget(buildTestApp());
    await tester.pumpAndSettle();

    // Title
    expect(find.text('LingaFlow'), findsOneWidget);

    // First lesson from spanish_content.dart
    expect(find.text('Basic Greetings'), findsOneWidget);

    // Progress summary starts at 0 / N
    expect(find.textContaining('0 /'), findsOneWidget);
  });

  testWidgets('Tapping a lesson navigates to the lesson screen',
      (tester) async {
    await tester.pumpWidget(buildTestApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Basic Greetings'));
    await tester.pumpAndSettle();

    // Lesson screen shows the first vocab word
    expect(find.text('Hola'), findsOneWidget);
    expect(find.text('Hello'), findsOneWidget);
  });
}