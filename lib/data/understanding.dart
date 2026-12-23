import '../l10n/catalog.dart';

/// An explicit request for confirmation, or the original speaker's answer.
/// Regular replies, silence and reactions never imply agreement.
enum Understanding {
  check(
    'echoCheck',
    'فهمتك صح؟',
    'اكتب اللي فهمته بطريقتك واسأل لو ده المقصود.',
  ),
  confirm('echoConfirm', 'ده قصدي', 'إيه اللي عبّر عن قصدك بالضبط؟'),
  clarify('echoClarify', 'أوضّح قصدي', 'إيه اللي حابب توضّحه بكلامك؟');

  const Understanding(this.wire, this._label, this._hint);
  final String wire, _label, _hint;
  String get label => tr(_label);
  String get hint => tr(_hint);
  bool get isAnswer => this != check;
  static Understanding? parse(Object? raw) =>
      values.where((v) => v.wire == raw).firstOrNull;
}
