import '../discovery/matcher.dart';
import '../identity/display_alias.dart';
import '../impact/impact.dart';
import '../l10n/catalog.dart';
import '../scenarios/personal_history.dart';
import '../scenarios/scenario.dart';
import 'effect_story.dart';
import 'check_in.dart';
import 'ground.dart';
import 'heard.dart';
import 'first_move.dart';
import 'outcome.dart';
import 'post_intent.dart';
import 'practice.dart';
import 'reply_style.dart';
import 'repository.dart';
import 'understanding.dart';
import 'voice.dart';
import 'topic_ids.dart';

List<T> _read<T>(Object? value, T Function(Json) parse) =>
    (value as List? ?? const <Object?>[])
        .cast<Json>()
        .map(parse)
        .toList(growable: false);

class Member {
  Member.fromJson(Json json)
    : id = json['id'] as String,
      _name = json['name'] as String,
      avatar = json['avatar'] as int,
      _aliasAvatar = json['alias_avatar'] as int?,
      points = json['points'] as int,
      since = DateTime.parse(json['created_at'] as String);
  final String id, _name;
  final int avatar, points;
  final int? _aliasAvatar;
  final DateTime since;

  // Only the built-in fixtures and generated member records carry
  // server aliases. Other data sources may supply ordinary display names.
  static final _memberId = RegExp(
    r'^[0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$',
  );
  String get name => id == 'me' || id == 'm$avatar' || _memberId.hasMatch(id)
      ? displayAlias(_aliasAvatar ?? avatar, stored: _name)
      : _name;
}

class Entry {
  Entry.fromJson(Json json, {bool allowIntent = false})
    : id = json['id'] as String,
      authorId = json['author_id'] as String,
      topic = json['topic'] as String,
      kind = json['kind'] as String,
      _body = json['body'] as String,
      _example =
          json['demo_example'] == true &&
          _demoAuthor.hasMatch(json['author_id'] as String) &&
          _demoPost.hasMatch(json['id'] as String),
      parent = json['parent_id'] as String?,
      replyTo = json['reply_to'] as String?,
      quoteId =
          json['parent_id'] == null &&
              json['kind'] == 'story' &&
              json['quote_unavailable'] != true
          ? json['quote_id'] as String?
          : null,
      quoteUnavailable =
          json['parent_id'] == null &&
          json['kind'] == 'story' &&
          json['quote_unavailable'] == true,
      passage =
          json['kind'] == 'reply' &&
              json['parent_id'] != null &&
              json['reply_target_unavailable'] != true &&
              json['passage'] is int &&
              (json['passage'] as int) >= 0
          ? json['passage'] as int
          : null,
      replyTargetUnavailable = json['reply_target_unavailable'] == true,
      visibleReplyCount = json['reply_count'] as int?,
      hasPeerReply =
          json['parent_id'] == null && json['has_peer_reply'] == true,
      illustrated = json['parent_id'] == null && json['illustrated'] == true,
      intent = allowIntent && json['parent_id'] == null
          ? PostIntent.parse(json['intent'])
          : null,
      replyStyle = json['parent_id'] != null && json['kind'] == 'reply'
          ? (json['intent'] == Ground.split.wire
                ? ReplyStyle.disagree
                : ReplyStyle.parse(json['intent']))
          : null,
      understanding = json['parent_id'] != null && json['kind'] == 'reply'
          ? Understanding.parse(json['intent'])
          : null,
      ground = json['parent_id'] != null && json['kind'] == 'reply'
          ? Ground.parse(json['intent'])
          : null,
      checkIn = json['parent_id'] != null && json['kind'] == 'reply'
          ? CheckIn.parse(json['intent'])
          : null,
      publicEffect = json['parent_id'] != null && json['kind'] == 'reply'
          ? PublicEffect.parse(json['intent'])
          : null,
      heard = Heard.read(json),
      _voice = VoiceLine.parse(json),
      practice = Practice.parse(json),
      invitesMoves =
          json['parent_id'] == null &&
          (json['kind'] == 'story' || json['kind'] == 'ask') &&
          json['intent'] == 'invite' &&
          json['quote_id'] == null &&
          json['quote_unavailable'] != true,
      move = json['parent_id'] != null && json['kind'] == 'reply'
          ? FirstMove.parse(json['intent'])
          : null,
      outcome = json['parent_id'] != null && json['kind'] == 'reply'
          ? Outcome.parse(json['intent'])
          : null,
      created = DateTime.parse(json['created_at'] as String),
      helpful = json['helpful'] as int,
      voted = json['voted'] as bool;
  final String id, authorId, topic, kind, _body;
  static final _demoAuthor = RegExp(r'^m[0-7]$');
  static final _demoPost = RegExp(r'^t[0-9]+(?:-r[0-9]+)?$');
  final bool _example;
  String get body => _example ? tr(_body) : _body;

  /// A catalogue key exists only for fictional posts. Real text never
  /// becomes a lookup into internal UI messages, even on an exact match.
  String? get translationSource => _example ? _body : null;
  final String? parent;

  /// A link to public words in a different discussion. The original content
  /// and author are resolved from the current viewer's snapshot only.
  final String? quoteId;
  final bool quoteUnavailable;

  /// A visible sibling in the same thread. The source text is never copied.
  final String? replyTo;

  /// Zero-based sentence in the directly addressed post or reply.
  /// Only the current, visible source may resolve it.
  final int? passage;

  /// Distinguishes a redacted link from an ordinary reply to the whole thread.
  /// Older snapshots without the flag remain readable.
  final bool replyTargetUnavailable;
  final PostIntent? intent;
  final ReplyStyle? replyStyle;
  final bool invitesMoves;
  final Understanding? understanding;
  final ImpactKind? publicEffect;
  final CheckIn? checkIn;
  final Ground? ground;
  final Heard? heard;
  final FirstMove? move;
  final Practice? practice;
  final VoiceLine? _voice;
  bool get isVoice => _voice != null;
  String get spokenLine => _voice?.line ?? '';
  String get spokenReason => _voice?.reason ?? '';
  final Outcome? outcome;
  final DateTime created;
  final int helpful;
  final bool voted, illustrated;

  /// A visible first reply can be outside the bounded recent-reply snapshot.
  final int? visibleReplyCount;
  final bool hasPeerReply;
}

/// Keep only the fact that the context is missing. Never copy a target ID,
/// author or excerpt into the replacement field.
Json withoutReplyTarget(Json row) {
  final copy = Json.of(row)
    ..remove('reply_to')
    ..remove('passage');
  if (copy['parent_id'] != null) copy['reply_target_unavailable'] = true;
  return copy;
}

/// Redact unavailable links in the view only. Blocking a member must not
/// destroy an existing link or disclose its target through a visible sibling.
List<Json> visibleReplyLinks(Iterable<Json> rows) {
  final posts = rows.toList(growable: false);
  final parents = {for (final p in posts) p['id']: p['parent_id']};
  for (final (i, p) in posts.indexed) {
    final target = p['reply_to'];
    if (target == null) continue;
    final parent = p['parent_id'];
    if (parent == null || target == p['id'] || parents[target] != parent) {
      posts[i] = withoutReplyTarget(p);
    }
  }
  return posts;
}

class Community {
  Community.fromJson(Json map)
    : me = map['me'] == null ? null : Member.fromJson(map['me'] as Json),
      members = {
        for (final m in _read(map['members'], Member.fromJson)) m.id: m,
      },
      blocked = _read(map['blocked'], Member.fromJson),
      reports = _read(map['reports'], (row) => row),
      moderator = map['moderator'] == true,
      discoverable = map['discoverable'] == true,
      pilot = map['pilot'] == true,
      postIntents = postIntentsEnabled && map['post_intents'] == true,
      myImpacts = Map.unmodifiable({
        for (final item
            in (map['my_impacts'] as Json? ?? const <String, dynamic>{})
                .entries)
          item.key: ImpactKind.parse(item.value),
      }),
      impactSummary = List.unmodifiable(
        (map['impact_summary'] as List<dynamic>? ?? const []).map(
          ImpactKind.parse,
        ),
      ) {
    if (me case final Member self) members[self.id] = self;
    // A reply can precede its parent in the payload. Resolve visible roots
    // first so profile, search, drafts and activity share the same boundary.
    for (final member in blocked) {
      members.remove(member.id);
    }
    final daily = map['scenario'];
    if (daily is Json && me != null) {
      final day = ScenarioDay.fromJson(daily);
      if (day.mine != null && day.mine!.authorId != me!.id) {
        throw const FormatException('Invalid answer owner');
      }
      scenario = ScenarioDay(
        dayId: day.dayId,
        scenario: day.scenario,
        mine: day.mine,
        others: day.others
            .where((item) => members.containsKey(item.authorId))
            .toList(),
      );
    } else {
      scenario = null;
    }
    journal = scenario == null || me == null
        ? null
        : PersonalHistory.read(
            owner: me!.id,
            today: scenario!,
            previous: map['my_previous_days'],
          );
    suggestions = discoverable && me != null
        ? List.unmodifiable(
            _read(map['suggestions'], Suggestion.fromJson).where(
              (s) => members.containsKey(s.memberId) && s.memberId != me!.id,
            ),
          )
        : const [];
    // Filter unsupported topics before resolving links. A newer client may
    // still understand these rows, so the stored payload stays untouched.
    final visible = _read<Json>(map['posts'], (row) => row).where(
      (row) =>
          members.containsKey(row['author_id']) &&
          topicIds.contains(row['topic']),
    );
    final posts = [
      for (final row in visibleReplyLinks(visible))
        Entry.fromJson(row, allowIntent: postIntents),
    ];
    final counts = <String, int>{};
    for (final post in posts) {
      if (post.parent != null) continue;
      if (entries.containsKey(post.id)) continue;
      entries[post.id] = post;
      threads.add(post);
      counts[post.topic] = (counts[post.topic] ?? 0) + 1;
    }
    topicCounts = Map.unmodifiable(counts);
    for (final reply in posts) {
      if (reply.parent == null) continue;
      final parent = entries[reply.parent];
      if (parent == null ||
          parent.parent != null ||
          entries.containsKey(reply.id)) {
        continue;
      }
      entries[reply.id] = reply;
      replies.putIfAbsent(parent.id, () => []).add(reply);
    }
    threads.sort((a, b) => b.created.compareTo(a.created));
    for (final items in replies.values) {
      items.sort((a, b) => a.created.compareTo(b.created));
    }
  }
  final Member? me;
  final Map<String, Member> members;
  final List<Member> blocked;
  final List<Json> reports;
  final bool moderator, discoverable, pilot, postIntents;
  late final ScenarioDay? scenario;
  late final PersonalHistory? journal;
  late final List<Suggestion> suggestions;
  final Map<String, ImpactKind> myImpacts;
  final List<ImpactKind> impactSummary;
  final entries = <String, Entry>{};
  final threads = <Entry>[];
  final replies = <String, List<Entry>>{};

  /// Counts each visible root once, even when it has several replies.
  late final Map<String, int> topicCounts;
}
