import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:med_translate/main.dart';
import 'package:med_translate/screens/home_screen.dart';
import 'package:med_translate/screens/result_screen.dart';
import 'package:med_translate/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('a PDF result opens report chat and sends a question', (
    tester,
  ) async {
    const tts = MethodChannel('flutter_tts');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(tts, (_) async => 1);
    addTearDown(() => messenger.setMockMethodCallHandler(tts, null));

    await http.runWithClient(
      () async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: ResultScreen(
              sessionId: 'sample-session',
              aiResponse: jsonEncode({
                'explanation': 'Synthetic report explanation.',
                'urgency': 'soon',
                'safeNextSteps': ['Synthetic next step.'],
              }),
            ),
          ),
        );
        await tester.pump(const Duration(seconds: 2));
        await tester.pumpAndSettle();
        expect(find.text('Synthetic next step.'), findsOneWidget);
        expect(find.text('Synthetic report explanation.'), findsOneWidget);

        await tester.tap(find.byTooltip('Open report chat'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'Sample question');
        await tester.pump();
        await tester.tap(find.byTooltip('Send question'));
        await tester.pumpAndSettle();
        expect(find.text('Sample question'), findsOneWidget);
        expect(find.text('Synthetic answer.'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
      () => MockClient((request) async {
        expect(request.url.path, '/api/chat');
        expect(jsonDecode(request.body), {
          'sessionId': 'sample-session',
          'text': 'Sample question',
        });
        return http.Response(
          jsonEncode({'response': 'Synthetic answer.'}),
          200,
        );
      }),
    );
  });

  testWidgets('splash and sign-in lead to the report workspace', (
    tester,
  ) async {
    await tester.pumpWidget(const MedTranslateApp());
    expect(find.text('MedTranslate'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'patient@example.test');
    await tester.enterText(fields.at(1), 'example-password');
    await tester.ensureVisible(find.text('Sign in'));
    await tester.tap(find.text('Sign in'));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    expect(find.text('Analyze a report'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final (size, brightness) in [
    (const Size(375, 812), Brightness.light),
    (const Size(812, 375), Brightness.dark),
    (const Size(1024, 768), Brightness.light),
  ]) {
    testWidgets('report modes and navigation fit $size in $brightness', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = 1.7;
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          home: const HomeScreen(),
        ),
      );
      await tester.pumpAndSettle();
      final homeContext = tester.element(find.byType(HomeScreen));
      expect(Theme.of(homeContext).brightness, brightness);

      await tester.ensureVisible(find.text('PDF'));
      await tester.tap(find.text('PDF'));
      await tester.pumpAndSettle();
      expect(find.text('Choose PDF'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Chat'));
      await tester.pumpAndSettle();
      expect(find.text('Report chat'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('History'));
      await tester.pumpAndSettle();
      expect(find.text('Report history'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();
      expect(find.text('Sample patient profile'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('recent reports open searchable history', (tester) async {
    SharedPreferences.setMockInitialValues({
      'med_translate_history': jsonEncode([
        {
          'title': 'Text Analysis',
          'date': '2026-01-10',
          'type': 'Text',
          'explanation': 'Synthetic report example.',
          'tags': ['lungs'],
          'urgency': 'soon',
        },
      ]),
    });
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.lightTheme, home: const HomeScreen()),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('View all'));
    await tester.tap(find.text('View all'));
    await tester.pumpAndSettle();
    expect(find.text('Text Analysis'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'other');
    await tester.pumpAndSettle();
    expect(find.text('No reports match your search.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'lungs');
    await tester.pumpAndSettle();
    expect(find.text('Text Analysis'), findsOneWidget);
  });
}
