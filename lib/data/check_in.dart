import '../l10n/catalog.dart';

/// Both turns are public, authored replies in the local community. A private
/// reminder, an emoji or an ordinary reply is never treated as either turn.
enum CheckIn {
  ask(
    'careAsk',
    'طمنّي عليك',
    'إيه التفصيلة اللي فاكرها؟ اسأل عنها من غير ما تضغط على صاحبها.',
  ),
  update(
    'careUpdate',
    'أحكي اللي حصل',
    'إيه اللي حصل من وقتها؟ احكي بس اللي مرتاح تشاركه.',
  );

  const CheckIn(this.wire, this._label, this._hint);
  final String wire, _label, _hint;
  String get label => tr(_label);
  String get hint => tr(_hint);
  static CheckIn? parse(Object? value) => switch (value) {
    'careAsk' => ask,
    'careUpdate' => update,
    _ => null,
  };
}
