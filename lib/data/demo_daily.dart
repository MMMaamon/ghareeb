part of 'demo.dart';

extension _DailyBoard on _Board {
  void answer(Json params, DateTime date) {
    final day = dayIdFor(date);
    if (params['p_day'] != day) throw const CommunityError('gh_day');
    final old = answers[day];
    final prompt = old == null ? scenarioForDay(day) : scenarioForAnswer(old);
    final option = params['p_option'];
    final raw = params['p_note'];
    if (option is! String ||
        !prompt.options.containsKey(option) ||
        raw is! String ||
        raw.runes.length > 280) {
      throw const CommunityError('gh_invalid');
    }
    final note = raw.trim().isEmpty ? '' : screenDemoText(raw);
    if (old != null) {
      if (old.optionId == option && old.note == note) return;
      throw const CommunityError('gh_answered');
    }
    answers[day] = ScenarioAnswer(
      dayId: day,
      scenarioId: prompt.id,
      authorId: _Board._meId,
      optionId: option,
      note: note,
    );
  }

  /// Every mutation resolves its target again, even after an open menu or
  /// a stale link. A reply is visible only while its root is visible.
  Map<String, String> authors(String day) {
    final answer = answers[day];
    return {
      for (final p in _visiblePosts)
        (p['parent_id'] == null
                    ? ContentRef.post(p['id'] as String)
                    : ContentRef.reply(p['id'] as String))
                .key:
            p['author_id'] as String,
      if (answer != null) ...{
        ContentRef.scenario(answer.id).key: _Board._meId,
        for (final a in visibleScenario(day, answer, blocked.toSet()).others)
          ContentRef.scenario(a.id).key: a.authorId,
      },
    };
  }

  void setImpact(Json params, DateTime date) {
    if (!params.containsKey('p_kind')) throw const CommunityError('gh_invalid');
    final kind = params['p_kind'];
    setImpactRecord(
      impacts,
      senderId: _Board._meId,
      target: ContentRef.parse(params['p_target']),
      kind: kind == null ? null : ImpactKind.parse(kind),
      now: date.toUtc(),
      visibleAuthors: authors(dayIdFor(date)),
      excludedMembers: blocked.toSet(),
    );
  }

  void reportAnswer(Json params, DateTime date) {
    final id = params['p_answer'];
    if (id is! String) throw const CommunityError('gh_invalid');
    final key = ContentRef.scenario(id).key;
    final owner = authors(dayIdFor(date))[key];
    if (owner == null) throw const CommunityError('gh_missing');
    if (owner == _Board._meId) throw const CommunityError('gh_forbidden');
    recordReport(key, params, date.toUtc());
  }

  Json dailyView(DateTime date) {
    final day = dayIdFor(date);
    final excluded = blocked.toSet();
    final visible = authors(day);
    final summary = summarizeImpacts(
      impacts,
      recipientId: _Board._meId,
      now: date.toUtc(),
      // Yesterday's contributions still count in my private summary.
      visibleAuthors: {
        ...visible,
        for (final a in answers.values)
          if (a.dayId.compareTo(day) <= 0)
            ContentRef.scenario(a.id).key: _Board._meId,
      },
      excludedMembers: excluded,
    );
    final matches = demoSuggestions(
      now: date,
      discoverable: discoverable,
      mine: answers.values,
      blocked: excluded,
    );
    return {
      'scenario': visibleScenario(day, answers[day], excluded).toJson(),
      'my_previous_days': PersonalHistory.previousDays(
        date,
        answers,
        _Board._meId,
      ),
      'my_impacts': ownImpactNames(
        impacts,
        senderId: _Board._meId,
        visibleAuthors: visible,
        excludedMembers: excluded,
      ),
      'impact_summary': summary.map((k) => k.name).toList(),
      'discoverable': discoverable,
      'suggestions': matches.map((s) => s.toJson()).toList(),
    };
  }
}
