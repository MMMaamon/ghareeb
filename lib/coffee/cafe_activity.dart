import 'dart:math';

import '../community/search.dart';
import '../data/models.dart';
import '../l10n/catalog.dart';
import 'cafe_menu.dart';
import 'cafe_session.dart';

enum CafeSection {
  all('الأسئلة', 'all'),
  drafts('مسوداتي', 'drafts'),
  sent('مشاركاتي', 'sent'),
  likes('إعجاباتي', 'likes');

  const CafeSection(this._label, this.id);
  final String _label, id;
  String get label => tr(_label);
}

/// A result passed back to the room contains only a location, never the
/// draft text. The seat and item are checked again when the sheet closes.
typedef CafeLocation = ({CafeSection section, CafeKey key});

class CafeRow {
  const CafeRow(this.table, this.topic, this.location, this.text, this.person);
  final CafeTable table;
  final CafeTopic topic;
  final CafeLocation location;
  final String text;
  final Member? person;
  CafeKey get key => location.key;
  CafeSection get section => location.section;

  String get id => switch (section) {
    CafeSection.all => 'topic-${topic.id}',
    CafeSection.sent => 'sent-${topic.id}-${key.target}',
    CafeSection.drafts => 'draft-${topic.id}-${key.target}',
    CafeSection.likes => 'like-${topic.id}-${key.target}',
  };

  String get heading => switch (section) {
    CafeSection.all => topic.title,
    CafeSection.likes => person!.name,
    _ => person == null ? tr('إجابتي') : tr('ردّ على {0}', [person!.name]),
  };

  String get searchable =>
      '${table.title} ${topic.title} ${topic.question} $heading $text';
}

/// Build only while the panel is visible. A change to a member or a block
/// regenerates the rows from the current, visible board.
class CafeActivity {
  CafeActivity(
    CafeState state,
    Map<CafeKey, String> drafts,
    Map<String, Member> members,
  ) {
    if (state.revoked) return;
    for (final table in cafeTables) {
      for (final topic in table.topics) {
        for (final id in [ownAnswer, ...topic.replies.keys]) {
          final CafeKey key = (topic: topic.id, target: id);
          final person = id == ownAnswer ? null : members[id];
          if (state.reports.containsKey(key) ||
              (id != ownAnswer && person == null)) {
            continue;
          }
          void add(CafeSection section, String text) {
            rows[section]!.add(
              CafeRow(table, topic, (section: section, key: key), text, person),
            );
          }

          if (id == ownAnswer) add(CafeSection.all, topic.question);
          if (state.messages[key] case final message?) {
            add(CafeSection.sent, message);
            answered.add(topic.id);
          }
          if (drafts[key] case final draft?) {
            add(CafeSection.drafts, draft);
            unfinished.add(topic.id);
          }
          if (person != null && state.likes.contains(key)) {
            add(CafeSection.likes, topic.replies[id]!);
          }
        }
      }
    }
  }

  final rows = {for (final kind in CafeSection.values) kind: <CafeRow>[]};
  final answered = <String>{};
  final unfinished = <String>{};
  int get total => rows[CafeSection.all]!.length;

  List<CafeRow> find(CafeSection section, String query) {
    final accepts = contributionMatcher(query);
    return rows[section]!.where((r) => accepts(r.searchable)).toList();
  }

  /// Prefer a different question with no prior message or draft.
  CafeLocation? surprise(String current, {Random? random}) {
    final others = rows[CafeSection.all]!
        .where((row) => row.topic.id != current)
        .toList();
    if (others.isEmpty) return null;
    final fresh = others
        .where(
          (row) =>
              !answered.contains(row.topic.id) &&
              !unfinished.contains(row.topic.id),
        )
        .toList();
    final pool = fresh.isEmpty ? others : fresh;
    return pool[(random ?? Random()).nextInt(pool.length)].location;
  }
}
