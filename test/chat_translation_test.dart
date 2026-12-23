import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/conversations/practice/controller.dart';
import 'package:ghareeb/conversations/practice/round.dart';
import 'package:ghareeb/translation/phrases.dart';

import 'widget_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await loadFonts();
    await PhraseBook.load();
  });

  final input = key('practice-text');
  final draft = key('translate-draft-practice');
  final undo = key('translation-undo-practice');
  final apply = key('translation-apply');
  final translation = key('translation-text');

  Future<ProviderContainer> open(WidgetTester t) async {
    await launch(t, 320, scale: 1.35);
    for (final id in [
      'start-walkthrough',
      'training-0-a',
      'training-1-b',
      'training-2-c',
      'practice-open',
      'practice-invite',
      'practice-recipient',
      'practice-accept',
    ]) {
      await press(t, key(id));
    }
    return ProviderScope.containerOf(t.element(input), listen: false);
  }

  String output(WidgetTester t) => t.widget<SelectableText>(translation).data!;
  String text(WidgetTester t) => t.widget<TextField>(input).controller!.text;

  testWidgets('Read in chronological order and drop the reader on block', (
    t,
  ) async {
    final scope = await open(t);
    final control = scope.read(practiceProvider.notifier);
    control.write('مرحبا');
    control.switchSides();
    control.write('بحب القراءة');
    await t.pumpAndSettle();
    await press(t, key('translate-practice-0'));
    await press(t, key('translate-target'));
    await press(t, key('translate-language-en'));
    expect(output(t), 'Hello');
    expect(key('translate-external'), findsNothing);
    await press(t, key('translation-next'));
    expect(output(t), contains('I love reading'));
    await press(t, key('translation-previous'));
    expect(output(t), 'Hello');
    control.act(PracticeAction.block);
    await t.pumpAndSettle();
    expect(translation, findsNothing);
    expect(key('translation-next'), findsNothing);
    expect(find.text('مرحبا'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('Private translation never sends and cannot survive a handoff', (
    t,
  ) async {
    final scope = await open(t);
    await t.enterText(input, 'مرحبا');
    await t.pumpAndSettle();
    await press(t, draft);
    expect(key('translate-external'), findsNothing);
    await press(t, apply);
    expect(text(t), 'Hello');
    expect(scope.read(practiceProvider).lines, isEmpty);
    await press(t, undo);
    expect(text(t), 'مرحبا');
    await press(t, draft);
    expect(apply, findsOneWidget);
    scope.read(practiceProvider.notifier).switchSides();
    await t.pumpAndSettle();
    expect(apply, findsNothing);
    expect(translation, findsNothing);
    expect(undo, findsNothing);
    expect(text(t), isEmpty);
    expect(scope.read(practiceProvider).lines, isEmpty);
    expect(t.takeException(), isNull);
  });
}
