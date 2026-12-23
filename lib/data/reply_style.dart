import '../l10n/catalog.dart';

/// The writer chooses the label. Only its stable name accompanies the reply.
/// The private writing prompt is never added to the submitted words.
enum ReplyStyle {
  ask('عايز أفهم', 'إيه النقطة اللي محتاج تفهمها أكتر؟'),
  disagree('مختلف معاك', 'إيه اللي شايفه بشكل مختلف؟ وإيه السبب؟'),
  relate('حصل معايا', 'إيه اللي حصل معاك واتصرّفت إزاي؟'),
  support('معاك', 'إيه اللي حابب تطمّن الشخص عليه؟'),
  rethink('راجعت رأيي', 'كنت شايف إيه في الأول، وإيه اللي غيّر رأيك؟');

  const ReplyStyle(this._label, this._prompt);
  final String _label, _prompt;

  String get label => tr(_label);
  String get prompt => tr(_prompt);

  static ReplyStyle? parse(Object? raw) =>
      values.where((style) => style.name == raw).firstOrNull;
}
