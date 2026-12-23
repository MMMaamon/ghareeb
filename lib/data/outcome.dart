import '../l10n/catalog.dart';

/// An update is the author's own description of what happened. Prompts stay
/// in the editor. Only the stable enum name and the author's text are sent.
enum Outcome {
  tried('جرّبت اقتراح', 'جرّبت إيه؟ والطرف التاني استقبل ده إزاي؟'),
  repaired(
    'صلّحت الموقف',
    'عملت إيه عشان تصلّح اللي حصل؟ وإيه اللي اتغيّر بينكم؟',
  ),
  changed('غيّرت قراري', 'إيه اللي خلّاك تغيّر رأيك؟ واتصرّفت إزاي بعدها؟');

  const Outcome(this._label, this._prompt);
  final String _label, _prompt;

  String get label => tr(_label);
  String get prompt => tr(_prompt);

  static Outcome? parse(Object? raw) =>
      values.where((value) => value.name == raw).firstOrNull;
}
