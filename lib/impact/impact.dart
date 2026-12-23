import '../data/repository.dart';
import '../l10n/catalog.dart';

/// IDs may overlap between discussions, replies and daily answers.
enum ContentType { post, reply, scenario }

final class ContentRef {
  const ContentRef.post(this.id) : type = ContentType.post;
  const ContentRef.reply(this.id) : type = ContentType.reply;
  const ContentRef.scenario(this.id) : type = ContentType.scenario;

  factory ContentRef.parse(Object? key) {
    if (key is! String) throw const CommunityError('gh_invalid');
    // An answer ID itself may contain a colon.
    final split = key.indexOf(':');
    final id = key.substring(split + 1);
    if (split < 1 || id.isEmpty || id.trim() != id) {
      throw const CommunityError('gh_invalid');
    }
    return switch (key.substring(0, split)) {
      'post' => ContentRef.post(id),
      'reply' => ContentRef.reply(id),
      'scenario' => ContentRef.scenario(id),
      _ => throw const CommunityError('gh_invalid'),
    };
  }

  final ContentType type;
  final String id;
  String get key => '${type.name}:$id';

  @override
  bool operator ==(Object other) =>
      other is ContentRef && type == other.type && id == other.id;

  @override
  int get hashCode => Object.hash(type, id);
}

/// The names are persistent values, and order breaks ties in a private summary.
enum ImpactKind {
  understood('حسّيت إنك فاهمني', 'ناس حسّوا إنك فهمتهم'),
  perspective('غيّرت تفكيري', 'كلامك خلّى ناس تشوف الموضوع بشكل مختلف'),
  laughter('ضحّكتني', 'كلامك ضحّك ناس'),
  support('وقفت جنبي', 'ناس حسّوا إنك وقفت جنبهم'),
  relief('ريّحتني', 'كلامك ريّح ناس');

  const ImpactKind(this._label, this._summary);
  final String _label, _summary;
  String get label => tr(_label);
  String get summary => tr(_summary);

  static ImpactKind parse(Object? value) => values.firstWhere(
    (kind) => kind.name == value,
    orElse: () => throw const CommunityError('gh_invalid'),
  );
}

/// Stored only in the repository. Projections never include other senders' IDs.
final class ImpactRecord {
  const ImpactRecord({
    required this.senderId,
    required this.target,
    required this.kind,
    required this.createdAt,
  });

  factory ImpactRecord.fromJson(Json data) {
    final sender = data['sender_id'];
    final time = data['created_at'];
    final created = time is String ? DateTime.tryParse(time) : null;
    if (sender is! String || sender.trim().isEmpty || created == null) {
      throw const CommunityError('gh_invalid');
    }
    return ImpactRecord(
      senderId: sender,
      target: ContentRef.parse(data['target']),
      kind: ImpactKind.parse(data['kind']),
      createdAt: created.toUtc(),
    );
  }

  final String senderId;
  final ContentRef target;
  final ImpactKind kind;
  final DateTime createdAt;

  Json toJson() => {
    'sender_id': senderId,
    'target': target.key,
    'kind': kind.name,
    'created_at': createdAt.toUtc().toIso8601String(),
  };
}

/// Resolve author IDs against the same snapshot as the feed, including the
/// visibility of each reply's parent and the daily answer lock.
void setImpactRecord(
  List<ImpactRecord> records, {
  required String senderId,
  required ContentRef target,
  required ImpactKind? kind,
  required DateTime now,
  required Map<String, String> visibleAuthors,
  required Set<String> excludedMembers,
}) {
  final owner = visibleAuthors[target.key];
  if (senderId.isEmpty ||
      senderId == owner ||
      excludedMembers.contains(senderId)) {
    throw const CommunityError('gh_forbidden');
  }
  if (owner == null || excludedMembers.contains(owner)) {
    throw const CommunityError('gh_missing');
  }
  final index = records.indexWhere(
    (record) => record.senderId == senderId && record.target == target,
  );
  if (kind == null) {
    if (index >= 0) records.removeAt(index);
    return;
  }
  // Retrying the same choice must not reset the 30-day clock.
  if (index >= 0 && records[index].kind == kind) return;
  final next = ImpactRecord(
    senderId: senderId,
    target: target,
    kind: kind,
    createdAt: now.toUtc(),
  );
  if (index < 0) {
    records.add(next);
  } else {
    records[index] = next;
  }
}

Map<String, String> ownImpactNames(
  Iterable<ImpactRecord> records, {
  required String senderId,
  required Map<String, String> visibleAuthors,
  required Set<String> excludedMembers,
}) {
  if (excludedMembers.contains(senderId)) return {};
  final choices = <String, String>{};
  for (final record in records) {
    if (record.senderId != senderId) continue;
    final key = record.target.key;
    final owner = visibleAuthors[key];
    if (owner == null || owner == senderId || excludedMembers.contains(owner)) {
      continue;
    }
    choices[key] = record.kind.name;
  }
  return choices;
}
