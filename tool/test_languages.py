"""Validate every catalogue, including placeholders and the welcome headline."""

from collections import Counter
import json
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[1]
CODES = {'en', 'fr', 'tr', 'es', 'de', 'ru', 'zh', 'ko'}


def catalogue(pairs):
    data = dict(pairs)
    if len(data) != len(pairs):
        raise ValueError('Duplicate translation key')
    return data


class LanguageTests(unittest.TestCase):
    def test_all_catalogues_match(self):
        files = sorted((ROOT / 'assets/l10n').glob('*.json'))
        self.assertEqual({path.stem for path in files}, CODES)
        expected = None
        for path in files:
            table = json.loads(path.read_text(encoding='utf-8'), object_pairs_hook=catalogue)
            if expected is None:
                expected = set(table)
            self.assertEqual(set(table), expected)
            for source, text in table.items():
                self.assertTrue(source.strip() and text.strip(), (path.name, source))
                self.assertNotRegex(text, '[ء-ي]', (path.name, source))
                self.assertEqual(Counter(re.findall(r'\{\d+\}', source)),
                                 Counter(re.findall(r'\{\d+\}', text)), (path.name, source))
                self.assertEqual(source.count('\n'), text.count('\n'), (path.name, source))
            self.assertEqual(table['خلّي طبعك '].endswith(' '), path.stem != 'zh')

    def test_static_calls_have_keys(self):
        table = json.loads((ROOT / 'assets/l10n/en.json').read_text(encoding='utf-8'))
        for path in (ROOT / 'lib').rglob('*.dart'):
            text = path.read_text(encoding='utf-8')
            for key in re.findall(r"\btr\(\s*'([^']+)'\s*[,)]", text):
                if re.search('[ء-ي]', key):
                    self.assertIn(key.replace(r'\n', '\n'), table, str(path))


if __name__ == '__main__':
    unittest.main()
