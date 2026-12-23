import '../data/repository.dart' show aliases;
import '../l10n/catalog.dart';

/// Position is the persisted avatar ID. The old alias table remains the
/// server contract, even when a person signs up with a translated interface.
const neutralAliases = [
  'مدار',
  'ورق',
  'أفق',
  'موج',
  'قمر',
  'نهر',
  'وتر',
  'سحاب',
];

final _generatedTag = RegExp(r'^ [0-9]{4,}$');

/// Use only for generated persona labels. Never pass message or profile text.
String displayAlias(int avatar, {String? stored}) {
  if (avatar < 0 || avatar >= neutralAliases.length) return stored ?? '';
  if (stored == null) return tr(neutralAliases[avatar]);
  final prefix = aliases[avatar];
  if (!stored.startsWith(prefix)) return stored;
  final tag = stored.substring(prefix.length);
  return _generatedTag.hasMatch(tag)
      ? '${tr(neutralAliases[avatar])}$tag'
      : stored;
}
