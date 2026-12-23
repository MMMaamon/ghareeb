import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/l10n/language.dart';
import 'package:ghareeb/translation/phrase_picker.dart';
import 'package:ghareeb/translation/phrases.dart';

import 'widget_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await loadFonts();
    await PhraseBook.load();
  });

  Future<void> openPicker(
    WidgetTester tester,
    ValueChanged<PhraseSelection?> onResult, {
    bool Function(WidgetRef)? isCurrent,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async => onResult(
                  await pickPhrase(
                    context,
                    source: AppLanguage.english,
                    target: AppLanguage.arabic,
                    isCurrent: isCurrent,
                  ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await press(tester, find.text('Open'));
  }

  testWidgets('searches both languages, swaps and returns the original text', (
    tester,
  ) async {
    PhraseSelection? result;
    await openPicker(tester, (value) => result = value);
    final search = key('phrases-search');
    await tester.enterText(search, 'zzzz-unmatched');
    await tester.pumpAndSettle();
    expect(key('phrase-result-0'), findsNothing);
    await press(tester, key('phrases-clear'));
    expect(key('phrase-result-0'), findsOneWidget);
    await tester.enterText(search, 'مرحبا');
    await tester.pumpAndSettle();
    expect(find.text('Hello'), findsOneWidget);
    await press(tester, key('translation-swap'));
    await tester.enterText(search, 'hello');
    await tester.pumpAndSettle();
    await press(tester, key('phrase-result-0'));
    expect(result, (
      text: 'مرحبًا',
      source: AppLanguage.arabic,
      target: AppLanguage.english,
    ));
  });

  testWidgets(
    'narrow display supports large text, categories and cancellation',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 720);
      tester.platformDispatcher.textScaleFactorTestValue = 1.8;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var dismissed = false;
      await openPicker(tester, (value) => dismissed = value == null);
      await press(tester, key('phrase-category-cafe'));
      final first = key('phrase-result-0');
      await tester.ensureVisible(first);
      await tester.pumpAndSettle();
      final options = (await PhraseBook.load()).options;
      final cafe = options.firstWhere((p) => p.category == PhraseCategory.cafe);
      expect(
        find.descendant(
          of: first,
          matching: find.text(cafe.text(AppLanguage.english)),
        ),
        findsOneWidget,
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(dismissed, isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('selecting the opposite language swaps the pair', (tester) async {
    PhraseSelection? result;
    await openPicker(tester, (value) => result = value);
    await press(tester, key('translate-target'));
    await press(tester, key('translate-language-en'));
    await press(tester, key('phrase-result-0'));
    expect(result?.source, AppLanguage.arabic);
    expect(result?.target, AppLanguage.english);
  });

  testWidgets('losing access closes the picker without returning text', (
    tester,
  ) async {
    var current = true;
    final access = Provider<bool>((_) => current);
    var cancelled = false;
    await openPicker(
      tester,
      (value) => cancelled = value == null,
      isCurrent: (ref) => ref.watch(access),
    );
    final container = ProviderScope.containerOf(
      tester.element(key('phrases-search')),
      listen: false,
    );
    current = false;
    container.invalidate(access);
    await tester.pumpAndSettle();
    expect(key('phrases-search'), findsNothing);
    expect(cancelled, isTrue);
  });
}
