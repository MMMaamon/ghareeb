import 'dart:convert';
import 'dart:math' as math;

import '../data/repository.dart';
import '../identity/look.dart' show Look;
import '../data/check_in.dart';
import '../data/ground.dart';
import '../data/heard.dart';
import '../data/highlight.dart';
import '../data/passage.dart';
import '../data/topic_ids.dart';
import '../data/text_policy.dart';
import '../data/first_move.dart';
import '../data/effect_story.dart';
import '../data/post_intent.dart';
import '../data/practice.dart';
import '../data/outcome.dart';
import '../data/understanding.dart';
import '../data/voice.dart';
import '../data/reply_style.dart';
import '../impact/impact.dart';

part 'posts.dart';
part 'safety67.dart';
part 'ties67.dart';
part 'daily67.dart';
part 'round75.dart';
part 'place69.dart';
part 'watch71.dart';
part 'place71.dart';
part 'return70.dart';
part 'post69.dart';
part 'picks.dart';
part 'invitations.dart';
part 'actions.dart';
part 'direct.dart';
part 'feed.dart';
part 'examples.dart';
part 'accounts.dart';

/// Entirely separate from live credentials, storage, moderation and requests.
/// Exposed fictional profiles can be switched within one local playground.
class LocalWorld {
  LocalWorld() : _records = _LocalRecords69();
  LocalWorld._side(this._records);
  final _LocalRecords69 _records;
  LocalWorld? _otherSide;

  /// Two different local sessions, isolated from any stored community.
  /// Only the records are common. Neither session inherits a signed-in viewer.
  static (LocalWorld, LocalWorld) pair69() {
    final a = LocalWorld.seeded();
    final b = LocalWorld._side(a._records);
    a._otherSide = b;
    b._otherSide = a;
    a.useExample(a.examples.first);
    b.useExample(a.examples[1]);
    return (a, b);
  }

  Json get safety67 => _records.safety67;
  Json get ties67 => _records.ties67;
  Json get daily67 => _records.daily67;
  Json get place69 => _records.place69;
  Json get watch71 => _records.watch71;
  Json get post69 => _records.post69;
  Map<String, Json> get members => _records.members;
  Map<String, Json> get posts => _records.posts;
  Map<String, Json> get retiredPosts => _records.retiredPosts;
  Map<String, Json> get _accounts => _records.accounts;
  Map<String, String> get publicKeys => _records.publicKeys;
  Map<String, String> get seen => _records.seen;
  Map<String, String> get exampleSessions => _records.exampleSessions;
  List<Json> get follows => _records.follows;
  List<Json> get blocks => _records.blocks;
  List<Json> get impacts => _records.impacts;
  List<Json> get picks => _records.picks;
  List<Json> get saves => _records.saves;
  List<Json> get later => _records.later;
  List<Json> get watches => _records.watches;
  List<Json> get reports => _records.reports;
  List<Json> get messages => _records.messages;
  List<String> get examples => _records.examples;
  Map<(String, String, String), Json> get _opinionInvites =>
      _records.opinionInvites;

  LocalWorld.seeded() : _records = _LocalRecords69() {
    seedExamples();
    examples.addAll(members.keys);
  }
  final random = math.Random.secure();
  String uuid() {
    final b = List<int>.generate(16, (_) => random.nextInt(256));
    b[6] = (b[6] & 15) | 64;
    b[8] = (b[8] & 63) | 128;
    final hex = b.map((e) => e.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  String viewer = '';
  String? account;
  DateTime? clock;
  int get _last => _records.last;
  set _last(int value) => _records.last = value;
  String now() {
    _last = math.max(
      _last + 1,
      (clock ?? DateTime.now()).millisecondsSinceEpoch,
    );
    return DateTime.fromMillisecondsSinceEpoch(
      _last,
      isUtc: true,
    ).toIso8601String();
  }

  String addMember(int avatar, {String? id, String? createdAt}) {
    final key = id ?? uuid();
    if (avatar < 0 || avatar >= 8 || members.containsKey(key)) {
      throw const CommunityError('gh_invalid');
    }
    var suffix = 3001 + members.length;
    while (members.values.any(
      (m) => m['name'] == '${aliases[avatar]} $suffix',
    )) {
      suffix++;
    }
    members[key] = {
      'id': key,
      'name': '${aliases[avatar]} $suffix',
      'avatar': avatar,
      'points': 0,
      'created_at': createdAt ?? now(),
    };
    return key;
  }

  bool followsMember(String a, String b) =>
      follows.any((e) => e['actor'] == a && e['member'] == b);
  bool mutual(String a, String b) =>
      a != b && !blocked(a, b) && followsMember(a, b) && followsMember(b, a);
  bool blocked(String a, String b) => blocks.any(
    (e) =>
        (e['actor'] == a && e['member'] == b) ||
        (e['actor'] == b && e['member'] == a),
  );
  bool visible(String viewer, String postId) {
    bool canRead(Json? p) =>
        p != null &&
        members.containsKey(p['author_id']) &&
        !hiddenSafety67(p['id']) &&
        !blocked(viewer, p['author_id'] as String) &&
        !reports.any((r) => r['actor'] == viewer && r['post'] == p['id']);
    final post = posts[postId];
    if (!canRead(post)) return false;
    final parent = post!['parent_id'];
    return parent == null || canRead(posts[parent]);
  }

  void mutate(Json input) {
    if (!members.containsKey(viewer) ||
        (input.containsKey('viewer') && input['viewer'] != viewer)) {
      throw const CommunityError('gh_session');
    }
    if (input['op'] != 'publish') {
      guardSafety67(input['op'] is String ? input['op'] as String : '', input);
    }
    switch (input['op']) {
      case 'publish':
      case 'withdraw':
      case 'unlink':
        postAction(input);
        if (input['op'] != 'publish') _revokeLostOpinions();
      default:
        socialAction(input);
    }
    prunePost69();
    pruneWatch71();
  }

  void useExample(String id) {
    if (!examples.contains(id) || !members.containsKey(id)) {
      throw const CommunityError('gh_session');
    }
    account = null;
    viewer = id;
  }

  Json snapshot() {
    if (viewer.isEmpty) return {'signedIn': account != null};
    return feed();
  }

  String encode() {
    _expireNotes();
    return jsonEncode({
      'version': 1,
      'ties67': ties67,
      'safety67': safety67,
      'daily67': daily67,
      'place69': place69,
      'post69': post69,
      'watch71': watch71,
      'last': _last,
      'selected': examples.contains(viewer) ? viewer : null,
      'members': members,
      'posts': posts,
      'retired': retiredPosts,
      'keys': publicKeys,
      'examples': examples,
      'sessions': exampleSessions,
      'accounts': _accounts,
      'seen': seen,
      'follows': follows,
      'blocks': blocks,
      'impacts': impacts,
      'picks': picks,
      'opinionInvites': _opinionInvites.values.toList(),
      'saves': saves,
      'later': later,
      'watches': watches,
      'reports': reports,
      'messages': messages,
    });
  }

  factory LocalWorld.decode(String value) {
    final d = jsonDecode(value) as Json;
    if (d['version'] != 1) throw const FormatException();
    final w = LocalWorld();
    w._last = d['last'] as int;
    for (final (key, map) in [
      ('members', w.members),
      ('posts', w.posts),
      ('retired', w.retiredPosts),
      ('accounts', w._accounts),
    ]) {
      map.addAll((d[key] as Json).cast<String, Json>());
    }
    for (final (key, map) in [
      ('keys', w.publicKeys),
      ('sessions', w.exampleSessions),
      ('seen', w.seen),
    ]) {
      map.addAll((d[key] as Json).cast<String, String>());
    }
    for (final (key, list) in [
      ('follows', w.follows),
      ('blocks', w.blocks),
      ('impacts', w.impacts),
      ('saves', w.saves),
      ('watches', w.watches),
      ('reports', w.reports),
      ('messages', w.messages),
    ]) {
      list.addAll((d[key] as List).cast<Json>());
    }
    // Tabs created before personal check-ins have no reminders.
    w.later.addAll((d['later'] as List? ?? const []).cast<Json>());
    // A tab from before stories keeps its conversations and starts uncurated.
    if (d['picks'] case final List<dynamic> rows) {
      w.picks.addAll(rows.whereType<Json>());
    }

    w.examples.addAll((d['examples'] as List).cast<String>());
    if (w.examples.length != 4 || !w.examples.every(w.members.containsKey)) {
      throw const FormatException();
    }
    if (d['ties67'] case final Json saved) w.ties67.addAll(saved);
    if (d['safety67'] case final Json saved) w.safety67.addAll(saved);
    if (d['daily67'] case final Json saved) w.daily67.addAll(saved);
    if (d['place69'] case final Json saved) w.place69.addAll(saved);
    if (d['post69'] case final Json saved) w.post69.addAll(saved);
    if (d['watch71'] case final Json saved) w.watch71.addAll(saved);
    w.prunePost69();
    w.pruneWatch71();
    w.pruneTies67();
    w._restoreOpinions(d['opinionInvites']);
    if (d['selected'] != null) w.useExample(d['selected'] as String);
    return w;
  }
}

/// In a regular tab one session owns all of these records. A two-sided
/// rehearsal is disposable and starts with a separate, empty set of records.
final class _LocalRecords69 {
  int last = 0;
  final Json safety67 = {},
      ties67 = {},
      daily67 = {},
      place69 = {},
      watch71 = {},
      post69 = {};
  final members = <String, Json>{},
      posts = <String, Json>{},
      retiredPosts = <String, Json>{};
  final publicKeys = <String, String>{}, seen = <String, String>{};
  final follows = <Json>[],
      blocks = <Json>[],
      impacts = <Json>[],
      picks = <Json>[],
      saves = <Json>[],
      later = <Json>[],
      watches = <Json>[],
      reports = <Json>[],
      messages = <Json>[];
  final opinionInvites = <(String, String, String), Json>{};
  final examples = <String>[];
  final accounts = <String, Json>{};
  // Only imaginary profiles have switchable credentials. A registered local
  // account must unlock its own vault by password on every new page load.
  final exampleSessions = <String, String>{};
}
