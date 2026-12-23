import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/relay/codes.dart';
import 'package:ghareeb/scenarios/catalog.dart';
import 'package:ghareeb/scenarios/scenario.dart';

void main() {
  test('Catalog slots and option order match the initial release', () {
    final invite = CardCode.parse('100 234 563')!;
    expect(invite.scenario.id, 'outing');
    expect(invite.optionId, isNull);
    expect(invite.kind, CardKind.invite);
    final guess = invite.guess('change');
    expect(guess.digits, '101234564');
    expect(guess.reveal('change').formatted, '104 234 569');
    expect(guess.reveal('pair').digits, '106234560');
    expect(invite.guess('ask').digits, '102234561');
    final last = CardCode.parse('269999994')!;
    expect(last.scenario.id, 'garden');
    expect(last.guess('shade').reveal('shade').digits, '281999994');
    expect(CardCode.parse('100000006')!.digits, '100000006');
  });

  test(
    'Every known question round trips across independently parsed codes',
    () {
      for (final prompt in scenarios.take(14)) {
        final scenario = Scenario.fromJson(prompt.toJson());
        final invite = CardCode.invite(scenario);
        expect(invite.scenario, same(prompt));
        expect(invite.digits, matches(RegExp(r'^[0-9]{9}$')));
        expect(invite.formatted, matches(RegExp(r'^\d{3} \d{3} \d{3}$')));
        final received = CardCode.parse(invite.formatted)!;
        expect(received.scenario, same(prompt));
        expect(received.optionId, isNull);
        final options = prompt.options.keys.where((id) => id != 'other');
        final all = {invite.digits};
        for (final choice in options) {
          final guestGuess = received.guess(choice);
          all.add(guestGuess.digits);
          final authorCopy = CardCode.parse(guestGuess.digits)!;
          expect(invite.accepts(authorCopy), isTrue);
          expect(authorCopy.kind, CardKind.guess);
          expect(authorCopy.optionId, choice);
          for (final actual in options) {
            final reveal = authorCopy.reveal(actual);
            all.add(reveal.digits);
            final returned = CardCode.parse(reveal.formatted)!;
            expect(returned.kind, CardKind.reveal);
            expect(returned.optionId, actual);
            expect(guestGuess.accepts(returned), isTrue);
            expect(invite.accepts(returned), isFalse);
            for (final other in options.where((id) => id != choice)) {
              expect(received.guess(other).accepts(returned), isFalse);
            }
          }
        }
        expect(all, hasLength(13));
      }
    },
  );

  test('Round tags and stages reject unrelated or out-of-order codes', () {
    final first = CardCode.parse('100234563')!;
    final second = CardCode.parse('100123452')!;
    final guess = first.guess('change');
    final result = guess.reveal('ask');
    expect(second.accepts(guess), isFalse);
    expect(second.guess('change').accepts(result), isFalse);
    expect(first.accepts(first), isFalse);
    expect(guess.accepts(first), isFalse);
    expect(guess.accepts(guess), isFalse);
    expect(result.accepts(result), isFalse);
    expect(result.accepts(guess), isFalse);
    expect(() => first.reveal('ask'), throwsStateError);
    expect(() => guess.guess('pair'), throwsStateError);
    expect(() => result.reveal('ask'), throwsStateError);
  });

  test('An invitation only accepts catalog prompts and concrete choices', () {
    final original = scenarios.first;
    for (final patch in [
      {'id': 'unknown'},
      {'title': 'ملاحظة'},
      {'question': 'سؤال خاص'},
      {
        'options': {...original.options, 'change': 'اختيار مختلف'},
      },
      {'comparable': false},
    ]) {
      final altered = Scenario.fromJson({...original.toJson(), ...patch});
      expect(() => CardCode.invite(altered), throwsArgumentError);
    }
    final invite = CardCode.invite(original);
    for (final unknown in ['other', '', 'shade', 'اسمي']) {
      expect(() => invite.guess(unknown), throwsArgumentError);
      expect(() => invite.guess('ask').reveal(unknown), throwsArgumentError);
    }
  });

  test('Arabic, Persian, Latin and grouped codes normalize to ASCII', () {
    for (final raw in [
      '١٠٠ ٢٣٤ ٥٦٣',
      '۱۰۰-۲۳۴-۵۶۳',
      '100 ٢٣٤-۵۶۳',
      ' 100 - 234 - 563 ',
      '100234563',
    ]) {
      expect(CardCode.parse(raw)?.digits, '100234563', reason: raw);
    }
  });

  test('Malformed inputs and unassigned slots have no meaning', () {
    for (final input in [
      '',
      '000000000',
      '099234561',
      '282234565',
      '1' * 10000,
      '10023456',
      '1002345630',
      '100234563-',
      '100++234563',
      '100\u200f234563',
      '100\n234563',
      '100x234563',
      '1002--34563',
      '100234563\u0000',
      '100234563 إجابة',
      '100\udfff234563',
    ]) {
      expect(CardCode.parse(input), isNull);
    }
  });

  test('Reject every single substitution and adjacent transposition', () {
    const raw = '104234569';
    for (var i = 0; i < raw.length; i++) {
      for (var d = 0; d < 10; d++) {
        final altered = raw.replaceRange(i, i + 1, d.toString());
        if (altered != raw) expect(CardCode.parse(altered), isNull);
      }
      if (i == 0) continue;
      final swapped = raw.replaceRange(i - 1, i + 1, raw[i] + raw[i - 1]);
      if (swapped != raw) expect(CardCode.parse(swapped), isNull);
    }
  });
}
