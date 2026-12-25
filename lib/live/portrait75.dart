part of 'network.dart';

/// A short, optional follow-up for the author. The draft is still opened and
/// approved in the normal composer. No reminder, message or post is sent here.
Entry? _unanswered75(Community board, String viewer) {
  final visible = _circleIndex(board);
  final cutoff = DateTime.now().subtract(const Duration(days: 1));
  for (final root in board.threads) {
    if (root.authorId != viewer ||
        root.created.isAfter(cutoff) ||
        !visible.visible(root.id)) {
      continue;
    }
    final replies = board.replies[root.id] ?? const <Entry>[];
    if (replies.any((e) => e.authorId == viewer && e.outcome != null)) continue;
    if (replies.any((e) => e.authorId != viewer && visible.visible(e.id))) {
      return root;
    }
  }
  return null;
}

class _ProfileLinks75 extends ConsumerWidget {
  const _ProfileLinks75(this.person, {this.deep = false});
  final String person;

  /// The member's own page already leads to the character.
  final bool deep;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(liveProvider);
    final viewer = state.me?.id, board = state.board;
    if (viewer == null || board == null || !board.members.containsKey(person)) {
      return const SizedBox.shrink();
    }
    final self = viewer == person;
    final followUp = self ? _unanswered75(board, viewer) : null;
    void open(bool joint) {
      final now = ref.read(liveProvider);
      if (!canOpenPage(context) ||
          now.me?.id != viewer ||
          now.board?.members.containsKey(person) != true ||
          !_readCommunity72(ref)) {
        return;
      }
      pushPage<void>(
        context,
        (_) => _Footprint75(viewer, person, joint),
        private: true,
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (self && !deep)
            FilledButton.icon(
              key: const ValueKey('profile-design86'),
              onPressed: () => _openDesign86(context),
              icon: const Icon(Icons.brush_outlined, size: 19),
              label: Text(context.tr('صمّم شخصيتك')),
            ),
          if (self && _meetOn88(ref) && ref.watch(_meetProvider88) != null)
            FilledButton.tonal(
              key: const ValueKey('profile-card88'),
              onPressed: () => _openCard88(context),
              child: Text(
                context.tr('كارتك للغرباء'),
                textAlign: TextAlign.center,
              ),
            ),
          FilledButton.tonal(
            key: const ValueKey('portrait-proof75'),
            onPressed: () => open(false),
            child: Text(
              context.tr('بصمة الشخصية'),
              textAlign: TextAlign.center,
            ),
          ),
          if (!self)
            FilledButton.tonal(
              key: const ValueKey('portrait-common75'),
              onPressed: () => open(true),
              child: Text(
                context.tr('بينكم إيه؟'),
                textAlign: TextAlign.center,
              ),
            ),
          if (followUp != null)
            TextButton(
              key: const ValueKey('portrait-return75'),
              onPressed: state.busy || state.offline
                  ? null
                  : () {
                      final fresh = ref.read(liveProvider);
                      final b = fresh.board;
                      if (!canOpenPage(context) ||
                          b == null ||
                          fresh.me?.id != viewer ||
                          !_circleAnchorMatches(b, followUp) ||
                          _unanswered75(b, viewer)?.id != followUp.id) {
                        return;
                      }
                      _composeLive(context, parent: followUp.id, outcome: true);
                    },
              child: Text(
                context.tr('إيه اللي حصل بعد كده؟'),
                textAlign: TextAlign.center,
              ),
            ),
        ],
      ),
    );
  }
}

enum _ProofKind75 {
  all,
  support,
  difference,
  clarify,
  rethink,
  repair,
  decision,
  reply,
}

String _proofLabel75(BuildContext context, _ProofKind75 kind) => switch (kind) {
  _ProofKind75.all => context.tr('الكل'),
  _ProofKind75.support => context.tr('وقت الشدة'),
  _ProofKind75.difference => context.tr('وقت الاختلاف'),
  _ProofKind75.clarify => context.tr('فهمتك صح؟'),
  _ProofKind75.rethink => context.tr('تغيير الرأي'),
  _ProofKind75.repair => context.tr('تصليح الموقف'),
  _ProofKind75.decision => context.tr('أول خطوة'),
  _ProofKind75.reply => context.tr('ردود تانية'),
};

/// Explicit formats chosen by this author. Never infer intention from a
/// string, someone else's reply, a reaction or the absence of an answer.
_ProofKind75? _kind75(Entry e) {
  if (e.checkIn == CheckIn.ask || e.replyStyle == ReplyStyle.support) {
    return _ProofKind75.support;
  }
  if (e.replyStyle == ReplyStyle.disagree || e.ground == Ground.split) {
    return _ProofKind75.difference;
  }
  if (e.understanding == Understanding.check) return _ProofKind75.clarify;
  if (e.replyStyle == ReplyStyle.rethink ||
      e.outcome == Outcome.changed ||
      e.practice?.kind == PracticeKind.didRethink) {
    return _ProofKind75.rethink;
  }
  if (e.outcome == Outcome.repaired) return _ProofKind75.repair;
  if (e.move != null) return _ProofKind75.decision;
  if (e.parent != null && e.outcome == null) return _ProofKind75.reply;
  return null;
}

typedef _Proof75 = ({
  Entry own,
  Entry? source,
  Entry? answer,
  _ProofKind75 kind,
});

enum _JointKind75 { same, different, free }

typedef _Joint75 = ({String scenario, _JointKind75 kind, Json? custom});
String _jointLabel75(BuildContext context, _JointKind75 kind) => switch (kind) {
  _JointKind75.same => context.tr('نفس الخطوة'),
  _JointKind75.different => context.tr('طريق تاني'),
  _JointKind75.free => context.tr('إجابة مفتوحة'),
};

/// Fresh projection per visible snapshot. A joint discussion is counted once
/// per thread, only with a direct exchange. Matching choices are hypothetical
/// and don't mean that the participants have the same reasons or personality.
class _ProofIndex75 {
  final examples = <_Proof75>[];
  final shared = <_Joint75>[];
  final dialogues = <String, Entry>{};
  final commonTopics = <String, (Entry, Entry)>{};

  _ProofIndex75(LiveState s, String person, {required bool joint}) {
    final b = s.board!, viewer = s.me!.id, index = _circleIndex(b);
    final visible = b.entries.values.where((e) => index.visible(e.id)).toList()
      ..sort(_byNewest);
    if (joint) {
      final mineTopics = <String, Entry>{}, peerTopics = <String, Entry>{};
      for (final e in visible) {
        if (e.authorId == viewer) mineTopics.putIfAbsent(e.topic, () => e);
        if (e.authorId == person) peerTopics.putIfAbsent(e.topic, () => e);
        final target = index.contextFor(e);
        if (target == null || target.authorId == e.authorId) continue;
        if ((target.authorId == viewer && e.authorId == person) ||
            (target.authorId == person && e.authorId == viewer)) {
          dialogues.putIfAbsent(e.parent!, () => e);
        }
      }
      for (final key in mineTopics.keys) {
        final other = peerTopics[key];
        if (other != null && topics.containsKey(key)) {
          commonTopics[key] = (mineTopics[key]!, other);
        }
      }
      for (final id in _overlap71(s, person)) {
        final pair = _pair71(s, id, person);
        if (pair == null) continue;
        final mine = pair.mine['vote'], theirs = pair.theirs['vote'];
        final free =
            placeRounds69[id]?.choices.length ??
            ((pair.question?['choices'] as List?)?.length ?? 0) + 1;
        if (mine is! int ||
            theirs is! int ||
            mine < 0 ||
            theirs < 0 ||
            mine >= free ||
            theirs >= free) {
          continue;
        }
        final type = mine == free - 1 || theirs == free - 1
            ? _JointKind75.free
            : mine == theirs
            ? _JointKind75.same
            : _JointKind75.different;
        shared.add((scenario: id, kind: type, custom: pair.question));
      }
      return;
    }
    final answers = <String, Entry>{};
    for (final e in visible) {
      final own = index.contextFor(e);
      if (own == null || own.authorId != person || e.authorId == person) {
        continue;
      }
      if (index.contextFor(own)?.authorId == e.authorId) {
        answers.putIfAbsent(own.id, () => e);
      }
    }
    final moves = <String>{};
    for (final own in visible) {
      if (own.authorId != person) continue;
      final kind = _kind75(own);
      if (kind == null) continue;
      final source = index.contextFor(own) ?? b.entries[own.quoteId];
      if (source == null) continue;
      if (own.outcome != null) {
        if (b.entries[own.parent]?.authorId != person) continue;
      } else if (source.authorId == person) {
        continue;
      }
      // Multiple drafts of the same choice are one contribution.
      if (own.move != null && !moves.add(source.id)) continue;
      examples.add((
        own: own,
        source: source,
        answer: answers[own.id],
        kind: kind,
      ));
    }
  }
}

class _Footprint75 extends ConsumerStatefulWidget {
  const _Footprint75(this.viewer, this.person, this.joint);
  final String viewer, person;
  final bool joint;
  @override
  ConsumerState<_Footprint75> createState() => _FootprintState75();
}

class _FootprintState75 extends ConsumerState<_Footprint75> {
  _ProofKind75 proof = _ProofKind75.all;
  _JointKind75? joint;
  bool gone = false;

  bool valid(LiveState s) {
    if (!s.signedIn ||
        s.me?.id != widget.viewer ||
        s.board?.members.containsKey(widget.person) != true) {
      gone = true;
    }
    return !gone;
  }

  void open(Entry e) {
    final s = ref.read(liveProvider);
    if (!canOpenPage(context) ||
        !valid(s) ||
        !_readCommunity72(ref) ||
        !_circleAnchorMatches(s.board!, e)) {
      return;
    }
    _thread(context, e.id);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(liveProvider, (_, s) => valid(s));
    final s = ref.watch(liveProvider);
    final ok = valid(s) && _community72(ref);
    final c = Theme.of(context).colorScheme;
    final fmt = MaterialLocalizations.of(context).formatDecimal;
    final person = widget.person;
    final title = widget.joint
        ? context.tr('بينكم إيه؟')
        : context.tr('بصمة الشخصية');
    if (!ok) {
      return Scaffold(
        appBar: AppBar(title: Text(title)),
        body: Center(
          child: Text(
            context.tr('المشاركات دي مبقتش متاحة.'),
            key: const ValueKey('proof75-gone'),
          ),
        ),
      );
    }
    final idx = _ProofIndex75(s, person, joint: widget.joint);
    final accent = _heardInk(context);

    Widget line(String label, Entry item, {bool featured = false}) => Padding(
      padding: const EdgeInsets.only(top: 9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            label,
            style: TextStyle(
              color: featured ? accent : c.onSurfaceVariant,
              fontWeight: FontWeight.bold,
              height: 1.6,
            ),
          ),
          if (featured)
            _CircleWords(item, compact: true)
          else
            Text(
              item.isVoice ? item.spokenLine : item.body,
              textDirection: contentDirection(item.body, null),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(height: 1.6, color: c.onSurface),
            ),
        ],
      ),
    );

    Widget example(_Proof75 row) => Paper(
      key: ValueKey('proof75-example-${row.own.id}'),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _proofLabel75(context, row.kind),
            style: TextStyle(
              color: c.primary,
              fontWeight: FontWeight.w800,
              fontSize: 17,
            ),
          ),
          if (row.source case final source?) line(context.tr('الموقف'), source),
          line(
            widget.viewer == person
                ? context.tr('كلامك')
                : context.tr('بكلامه'),
            row.own,
            featured: true,
          ),
          if (row.answer case final answer?)
            line(context.tr('ردّ الطرف التاني'), answer),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              key: ValueKey('proof75-open-${row.own.id}'),
              onPressed: () => open(row.own),
              child: Text(context.tr('افتح النقاش')),
            ),
          ),
        ],
      ),
    );

    Widget round(_Joint75 row) => Paper(
      key: ValueKey('common75-${row.scenario}'),
      padding: const EdgeInsets.all(13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _jointLabel75(context, row.kind),
            style: TextStyle(fontWeight: FontWeight.bold, color: accent),
          ),
          const SizedBox(height: 5),
          Text(
            row.custom?['prompt'] as String? ??
                context.tr(placeRounds69[row.scenario]!.prompt),
            style: TextStyle(fontSize: 16, height: 1.6, color: c.onSurface),
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              key: ValueKey('common75-compare-${row.scenario}'),
              onPressed: () {
                if (!valid(ref.read(liveProvider))) return;
                _compare71(context, scenario: row.scenario, person: person);
              },
              child: Text(context.tr('قارن الأسباب')),
            ),
          ),
        ],
      ),
    );

    final sections = <Widget>[
      Paper(
        padding: const EdgeInsets.all(15),
        child: Row(
          children: [
            const SizedBox(
              width: 62,
              height: 48,
              child: CharacterScene.listen(),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                widget.joint
                    ? context.tr(
                        'الخطوات اللي اخترتوها في نفس الموقف. قارنوا الأسباب حتى لو اخترتوا نفس التصرف.',
                      )
                    : context.tr(
                        'كل مثال من كلام صاحبه في نقاش ظاهر ليك. افتح النقاش واقرأ اللي حصل قبله وبعده.',
                      ),
                style: TextStyle(
                  fontSize: 15.5,
                  color: c.onSurface,
                  height: 1.6,
                ),
              ),
            ),
          ],
        ),
      ),
    ];
    final cards = <Widget Function()>[];
    if (widget.joint) {
      if (idx.commonTopics.isNotEmpty) {
        sections.add(
          ExpansionTile(
            key: const ValueKey('common75-topics'),
            tilePadding: const EdgeInsets.symmetric(horizontal: 6),
            title: Text(
              '${context.tr('مواضيع كتبتوا فيها')} · ${fmt(idx.commonTopics.length)}',
            ),
            children: [
              for (final item in idx.commonTopics.entries)
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      topics[item.key]!.label,
                      style: TextStyle(
                        color: c.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    TextButton(
                      key: ValueKey('common75-my-${item.key}'),
                      onPressed: () => open(item.value.$1),
                      child: Text(context.tr('كلامك')),
                    ),
                    TextButton(
                      key: ValueKey('common75-peer-${item.key}'),
                      onPressed: () => open(item.value.$2),
                      child: Text(context.tr('بكلامه')),
                    ),
                  ],
                ),
            ],
          ),
        );
      }
      final shared = idx.shared;
      if (shared.isNotEmpty) {
        sections.add(
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final item in <_JointKind75?>[null, ..._JointKind75.values])
                if (item == null ||
                    item == joint ||
                    shared.any((r) => r.kind == item))
                  ChoiceChip(
                    key: ValueKey('common75-${item?.name ?? 'all'}-filter'),
                    selected: item == joint,
                    showCheckmark: false,
                    label: Text(
                      '${item == null ? context.tr('مواقف جمعتنا') : _jointLabel75(context, item)} · ${fmt(item == null ? shared.length : shared.where((r) => r.kind == item).length)}',
                    ),
                    onSelected: (_) => setState(() => joint = item),
                  ),
            ],
          ),
        );
        for (final row in shared.where(
          (r) => joint == null || r.kind == joint,
        )) {
          cards.add(() => round(row));
        }
        if (cards.isEmpty) {
          cards.add(() => Text(context.tr('المقارنة دي مبقتش متاحة.')));
        }
      } else {
        sections.add(Text(context.tr('لسّه ما جاوبتوش على نفس الموقف.')));
        sections.add(
          FilledButton.tonal(
            key: const ValueKey('common75-start'),
            onPressed: () => _openPlace69(context),
            child: Text(context.tr('لو كنت مكاني')),
          ),
        );
      }
      if (idx.dialogues.isNotEmpty) {
        cards.add(
          () => Text(
            '${context.tr('نقاشات بينكم')} · ${fmt(idx.dialogues.length)}',
            key: const ValueKey('common75-threads'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
        );
        for (final reply in idx.dialogues.values) {
          final target = _circleIndex(s.board!).contextFor(reply)!;
          cards.add(
            () => Paper(
              key: ValueKey('common75-talk-${reply.id}'),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  line(
                    target.authorId == widget.viewer
                        ? context.tr('كلامك')
                        : context.tr('بكلامه'),
                    target,
                  ),
                  line(
                    reply.authorId == widget.viewer
                        ? context.tr('كلامك')
                        : context.tr('بكلامه'),
                    reply,
                    featured: true,
                  ),
                  TextButton(
                    onPressed: () => open(reply),
                    child: Text(context.tr('افتح النقاش')),
                  ),
                ],
              ),
            ),
          );
        }
      }
    } else {
      final visible = idx.examples;
      if (visible.isEmpty) {
        sections.add(Text(context.tr('مفيش مشاركات متاحة دلوقتي.')));
      } else {
        final counts = <_ProofKind75, int>{_ProofKind75.all: visible.length};
        for (final e in visible) {
          counts[e.kind] = (counts[e.kind] ?? 0) + 1;
        }
        sections.add(
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final item in _ProofKind75.values)
                if (counts.containsKey(item) || item == proof)
                  ChoiceChip(
                    key: ValueKey('proof75-filter-${item.name}'),
                    showCheckmark: false,
                    selected: item == proof,
                    label: Text(
                      '${_proofLabel75(context, item)} · ${fmt(counts[item] ?? 0)}',
                    ),
                    onSelected: (_) => setState(() => proof = item),
                  ),
            ],
          ),
        );
        for (final row in visible.where(
          (row) => proof == _ProofKind75.all || row.kind == proof,
        )) {
          cards.add(() => example(row));
        }
        if (cards.isEmpty) {
          cards.add(() => Text(context.tr('مفيش مشاركات متاحة دلوقتي.')));
        }
      }
    }
    return Scaffold(
      key: ValueKey(widget.joint ? 'common75' : 'proof75'),
      appBar: AppBar(
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 740),
            child: ListView.builder(
              key: ValueKey(('proof75', proof, joint)),
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 40),
              itemCount: 1 + cards.length,
              itemBuilder: (ctx, i) => i == 0
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final item in sections)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: item,
                          ),
                      ],
                    )
                  : Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: cards[i - 1](),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
