import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/data/models.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/identity/display_alias.dart';
import 'package:ghareeb/l10n/catalog.dart';

void main() {
  tearDown(() => activateMessages(Messages.arabic));

  Member person(String id, int avatar, String name) => Member.fromJson({
    'id': id,
    'avatar': avatar,
    'name': name,
    'points': 0,
    'created_at': '2026-01-01T00:00:00Z',
  });

  test('each generated identity keeps its index and unique numeric suffix', () {
    expect(neutralAliases.toSet(), {
      'مدار',
      'ورق',
      'أفق',
      'موج',
      'قمر',
      'نهر',
      'وتر',
      'سحاب',
    });
    expect(neutralAliases.length, aliases.length);
    for (final (index, alias) in aliases.indexed) {
      final expected = neutralAliases[index];
      expect(displayAlias(index), expected);
      for (final id in [
        'me',
        'm$index',
        '905aa026-9d97-4dfb-a78b-c30aec06f163',
      ]) {
        for (final tag in ['1234', '117234']) {
          final original = '$alias $tag';
          expect(person(id, index, original).name, '$expected $tag');
        }
      }
    }
  });

  test('only generated labels localize, unknown values stay intact', () {
    final source = aliases.first;
    final demo = person('m0', 0, '$source 1572');
    expect(demo.name, 'مدار 1572');
    activateMessages(const Messages('en', {'مدار': 'Orbit'}));
    expect(demo.name, 'Orbit 1572');
    expect(aliases.first, source);
    for (final raw in [source, '$source 000', '$source 1234 x', 'Echo 1234']) {
      expect(person('me', 0, raw).name, raw);
    }
    expect(person('other', 0, '$source 1234').name, '$source 1234');
    expect(displayAlias(-1, stored: 'unknown'), 'unknown');
    expect(displayAlias(8, stored: 'unknown'), 'unknown');
  });
}
