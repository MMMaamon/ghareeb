import '../l10n/catalog.dart';

/// Optional framing for a local discussion. The post type, text and topic
/// remain independent, including when a build turns the experiment off.
const postIntentsEnabled = bool.fromEnvironment(
  'GHAREEB_POST_INTENTS',
  defaultValue: true,
);

enum PostIntent {
  listen('ممكن تسمعني؟', 'إيه اللي فهمته من الحكاية؟ جرّب ترد من غير نصيحة.'),
  advice('إيه اقتراحكم؟', 'إيه أول خطوة صغيرة ممكن تساعد؟'),
  perspective('وجهة نظر', 'شارك وجهة نظرك من غير ما تفرضها.'),
  kindness('من غير حكم', 'اسمع الحكاية من غير لوم أو أحكام.'),
  confession('اعتراف صغير', 'ردّ بلطف من غير ما تطلب تفاصيل شخصية.'),
  today('حكاية النهارده', 'إيه أكتر حاجة لفتت نظرك في الحكاية؟');

  const PostIntent(this._label, this._replyHint);
  final String _label, _replyHint;
  String get label => tr(_label);
  String get replyHint => tr(_replyHint);

  static PostIntent? parse(Object? raw) =>
      values.where((item) => item.name == raw).firstOrNull;
}
