import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/live/network.dart' show scenarioLink75;
import 'package:ghareeb/live/version86.dart';
import 'package:ghareeb/local/world.dart' show placeRounds69;

/// The Worker answers a shared question before the app loads, so it carries
/// the same words. Run with UPDATE_QUESTIONS=1 after editing a question.
void main() {
  test('The preview of a shared link shows the question in the app', () {
    final file = File('edge/questions86.js');
    final expected =
        '// Written by test/questions86_test.dart from the questions in lib/local.\n'
        'const questions86 = ${const JsonEncoder.withIndent(' ').convert({for (final e in placeRounds69.entries) e.key: e.value.prompt})};\n';
    if (Platform.environment['UPDATE_QUESTIONS'] == '1') {
      file.writeAsStringSync(expected);
    }
    expect(file.readAsStringSync(), expected);
    expect(placeRounds69.keys, everyElement(matches(r'^[a-z0-9]{2,20}$')));
    expect(scenarioLink75('friend'), endsWith('/q/friend'));
  });

  test('A fault report carries the version that is running', () {
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains('\nversion: $appVersion86+'),
    );
  });
}
