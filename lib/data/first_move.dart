import '../l10n/catalog.dart';

/// The writer chooses a hypothetical first action. A real outcome and an
/// acknowledgement are separate concepts, even when they concern this reply.
enum FirstMove {
  moveHear('هسمع الأول', 'هتسأل إيه عشان تفهم من غير ما تفترض؟'),
  moveTalk('هتكلم معاه', 'هتبدأ الكلام بإيه؟ وليه اخترت الوقت ده؟'),
  moveHelp('هعرض مساعدة', 'هتعرض تساعد إزاي وتسيب له حرية الاختيار؟'),
  moveBoundary('هحطّ حدود', 'إيه اللي مش هتقبله؟ وهتوضح ده إزاي؟'),
  moveWait('هاخد وقت', 'إيه اللي محتاج تعرفه أو تستناه قبل ما تتصرّف؟'),
  moveOther('تصرّف تاني', 'إيه أول حاجة هتعملها؟ وإيه السبب؟');

  const FirstMove(this._label, this._hint);
  final String _label, _hint;

  String get label => tr(_label);
  String get hint => tr(_hint);

  static FirstMove? parse(Object? code) =>
      values.where((item) => item.name == code).firstOrNull;
}
