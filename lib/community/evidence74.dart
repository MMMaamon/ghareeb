import '../data/check_in.dart';
import '../data/models.dart';
import '../data/reply_style.dart';
import '../data/understanding.dart';
import 'circle.dart';

/// These are labels the speaker chose for a public contribution, not traits.
enum Lens74 {
  any,
  differentPeople,
  disagreement,
  question,
  support,
  reconsider,
}

Lens74 _type(Entry e) {
  if (e.replyStyle == ReplyStyle.disagree) return Lens74.disagreement;
  if (e.checkIn == CheckIn.ask ||
      e.understanding == Understanding.check ||
      e.replyStyle == ReplyStyle.ask) {
    return Lens74.question;
  }
  if (e.replyStyle == ReplyStyle.support) return Lens74.support;
  if (e.replyStyle == ReplyStyle.rethink) return Lens74.reconsider;
  return Lens74.any;
}

class Exchange74 {
  const Exchange74(
    this.source,
    this.reply,
    this.answer, {
    required this.shared,
    required this.topic,
  });
  final Entry source, reply;
  final Entry? answer;
  final bool shared, topic;
  bool distinct(Exchange74 other) =>
      reply.parent != other.reply.parent &&
      source.authorId != other.source.authorId;

  // Order the examples, never the worth or popularity of their authors.
  // Equal evidence is resolved by recency, not the volume of activity.
  int get _relevance =>
      (topic ? 4 : 0) + (shared ? 2 : 0) + (answer == null ? 0 : 1);
}

class Evidence74 {
  const Evidence74(this.first, this.second);
  final Exchange74 first;
  final Exchange74? second;
  String get person => first.reply.authorId;

  /// When the first example shares a partner with one and a discussion with
  /// the other, those latter two may still make a valid pair. Linear scan.
  static Evidence74 choose(List<Exchange74> examples) {
    final first = examples.first;
    Exchange74? samePartner, sameThread;
    for (final e in examples.skip(1)) {
      if (first.distinct(e)) return Evidence74(first, e);
      if (e.reply.parent != first.reply.parent) samePartner ??= e;
      if (e.source.authorId != first.source.authorId) sameThread ??= e;
    }
    if (samePartner != null && sameThread != null) {
      return _order(samePartner, sameThread) < 0
          ? Evidence74(samePartner, sameThread)
          : Evidence74(sameThread, samePartner);
    }
    return Evidence74(first, null);
  }
}

int _order(Exchange74 a, Exchange74 b) {
  final relevance = b._relevance.compareTo(a._relevance);
  if (relevance != 0) return relevance;
  final date = b.reply.created.compareTo(a.reply.created);
  return date == 0 ? a.reply.id.compareTo(b.reply.id) : date;
}

/// Only the current reader's visible public graph. No messages, labels from
/// other users, follower counts, profile fields or engagement instrumentation.
List<Evidence74> recommendations74(
  Community board,
  CircleIndex circle,
  Set<String> topics, {
  Lens74 lens = Lens74.any,
  Set<String> skip = const {},
}) {
  final viewer = board.me?.id;
  if (viewer == null || !board.members.containsKey(viewer)) return const [];
  final shared = <String>{};
  final answers = <String, Entry>{};
  final visible = <(Entry, Entry)>[];
  for (final e in board.entries.values) {
    if (!circle.visible(e.id) || !board.members.containsKey(e.authorId)) {
      continue;
    }
    if (e.authorId == viewer) shared.add(e.parent ?? e.id);
    final parent = circle.contextFor(e);
    if (parent == null || parent.authorId == e.authorId) continue;
    final source = circle.contextFor(parent);
    if (source?.authorId == e.authorId) {
      final old = answers[parent.id];
      if (old == null ||
          e.created.isAfter(old.created) ||
          (e.created == old.created && e.id.compareTo(old.id) < 0)) {
        answers[parent.id] = e;
      }
    }
    if (e.authorId == viewer || skip.contains(e.authorId)) continue;
    if (lens != Lens74.any &&
        lens != Lens74.differentPeople &&
        _type(e) != lens) {
      continue;
    }
    visible.add((parent, e));
  }
  final groups = <String, List<Exchange74>>{};
  for (final (source, e) in visible) {
    (groups[e.authorId] ??= []).add(
      Exchange74(
        source,
        e,
        answers[e.id],
        shared: shared.contains(e.parent),
        topic: topics.contains(e.topic),
      ),
    );
  }
  final candidates = <Evidence74>[];
  for (final group in groups.values) {
    final pair = Evidence74.choose(group..sort(_order));
    if (lens != Lens74.differentPeople || pair.second != null) {
      candidates.add(pair);
    }
  }
  candidates.sort((a, b) {
    final aRich = a.second != null;
    final bRich = b.second != null;
    if (aRich != bRich) return aRich ? -1 : 1;
    return _order(a.first, b.first);
  });
  // Interleave styles to avoid a screen full of a single kind of reply.
  final used = <Lens74>{};
  final result = <Evidence74>[], later = <Evidence74>[];
  for (final pair in candidates) {
    (used.add(_type(pair.first.reply)) ? result : later).add(pair);
  }
  return List.unmodifiable([...result, ...later]);
}
