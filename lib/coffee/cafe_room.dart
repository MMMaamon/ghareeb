import 'package:flutter/material.dart';

import '../data/models.dart';
import '../l10n/messages.dart';
import 'cafe_art.dart';
import 'cafe_lobby.dart';
import 'cafe_menu.dart';
import 'cafe_posts.dart';
import 'cafe_session.dart';
import 'cafe_translation.dart';

class CafeRoom extends StatelessWidget {
  const CafeRoom({
    super.key,
    required this.session,
    required this.translation,
    required this.me,
    required this.members,
    required this.scroll,
    required this.chooseQuestion,
    required this.selectTable,
    required this.more,
    required this.like,
    required this.reply,
    required this.delete,
    required this.composer,
    required this.anchor,
  });
  final CafeState session;
  final CafeTranslation translation;
  final Member me;
  final Map<String, Member> members;
  final ScrollController scroll;
  final ValueChanged<int> chooseQuestion, selectTable;
  final void Function(CafeKey, Member) more;
  final ValueChanged<CafeKey> like, reply, delete;
  final Widget composer;
  final GlobalKey Function(String) anchor;

  Widget _message(String to) {
    final key = session.key(to);
    final text = session.messages[key];
    if (text == null) return const SizedBox.shrink();
    return CafeMessage(
      key: anchor(to),
      author: me,
      translation: translation,
      id: to,
      text: text,
      edit: () => reply(key),
      delete: () => delete(key),
    );
  }

  Widget _stream(BuildContext context, bool wide) {
    final c = Theme.of(context).colorScheme;
    final people = [
      for (final id in session.topic.replies.keys)
        if (members[id] case final Member m) m,
    ];
    return SingleChildScrollView(
      controller: scroll,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(
        wide ? 4 : 10,
        wide ? 22 : 10,
        wide ? 4 : 10,
        24,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Question(
            translation: translation,
            session: session,
            onChanged: chooseQuestion,
            rail: wide,
          ),
          const SizedBox(height: 12),
          Material(
            color: c.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: c.outlineVariant),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        tr('كلام الترابيزة'),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        tr('شخصيات خيالية'),
                        style: TextStyle(
                          fontSize: 13,
                          color: c.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                _message(ownAnswer),
                if (people.isEmpty)
                  Padding(
                    padding: EdgeInsets.all(18),
                    child: Text(tr('مفيش مشاركات متاحة هنا دلوقتي.')),
                  ),
                for (final m in people) ...[
                  const Divider(indent: 16, endIndent: 16),
                  KeyedSubtree(
                    key: anchor('post-${m.id}'),
                    child: CafePost(
                      key: ValueKey('coffee-${m.id}'),
                      author: m,
                      translation: translation,
                      session: session,
                      onLike: () => like(session.key(m.id)),
                      onReply: () => reply(session.key(m.id)),
                      onMore: () => more(session.key(m.id), m),
                    ),
                  ),
                  _message(m.id),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
            child: Text(
              tr('كل الكلام هنا مؤقت. شارك من غير أسماء أو بيانات تواصل.'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: c.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, box) {
        final wide =
            box.maxWidth >= 960 &&
            MediaQuery.textScalerOf(context).scale(15) <= 19;
        final conversation = Column(
          children: [
            Expanded(child: _stream(context, wide)),
            Material(
              color: c.surface,
              shape: Border(top: BorderSide(color: c.outlineVariant)),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: box.maxHeight * .65),
                child: SingleChildScrollView(
                  primary: false,
                  child: SizedBox(width: double.infinity, child: composer),
                ),
              ),
            ),
          ],
        );
        return Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: wide ? 1080 : 700),
            child: wide
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: conversation),
                      const SizedBox(width: 22),
                      SizedBox(
                        width: 312,
                        child: SingleChildScrollView(
                          primary: false,
                          padding: const EdgeInsets.fromLTRB(4, 22, 4, 24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const CafeBanner(compact: true),
                              const SizedBox(height: 20),
                              Text(
                                context.tr('ترابيزات القهوة'),
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 10),
                              CafeTableChoices(
                                selected: session.tableIndex,
                                select: selectTable,
                                rail: true,
                                progress: session.answered,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  )
                : conversation,
          ),
        );
      },
    );
  }
}

class _Question extends StatelessWidget {
  const _Question({
    required this.session,
    required this.translation,
    required this.onChanged,
    required this.rail,
  });
  final bool rail;
  final CafeState session;
  final CafeTranslation translation;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final color = Color.lerp(
      session.table.color,
      const Color(0xff472664),
      .58,
    )!;
    return ClipRRect(
      borderRadius: BorderRadius.circular(21),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [color, const Color(0xff241332)],
          ),
        ),
        child: LayoutBuilder(
          builder: (context, box) {
            final spacious = box.maxWidth >= 500;
            final scale = MediaQuery.textScalerOf(context).scale(15);
            final room = rail
                ? 108.0
                : spacious
                ? 176.0
                : box.maxWidth * .26;
            final showTitle = scale <= 17 && box.maxWidth > 392;
            return Stack(
              children: [
                Positioned(
                  top: 0,
                  left: 0,
                  width: room,
                  height: rail
                      ? 112
                      : spacious
                      ? 146
                      : 78,
                  child: rail
                      ? Icon(
                          session.table.icon,
                          size: 64,
                          color: const Color(0x38ffdbaf),
                        )
                      : const CafeArt(),
                ),
                Padding(
                  padding: const EdgeInsets.all(15),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: EdgeInsets.only(left: room - 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.tr('نور · ميسّرة خيالية'),
                              style: TextStyle(
                                color: Color(0xffffd4b0),
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              session.topic.title,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: spacious ? 24 : 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 13),
                      Padding(
                        padding: EdgeInsets.only(
                          left: spacious ? room - 14 : 0,
                        ),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            session.topic.question,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: spacious ? 19 : 16,
                              height: 1.63,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          for (final (i, topic)
                              in session.table.topics.indexed) ...[
                            if (i > 0) const SizedBox(width: 6),
                            Expanded(
                              child: Semantics(
                                selected: i == session.index,
                                label: context.tr('السؤال {0}، {1}', [
                                  cafeNumber(i + 1),
                                  topic.title,
                                ]),
                                child: TextButton(
                                  key: ValueKey('coffee-topic-$i'),
                                  style: TextButton.styleFrom(
                                    minimumSize: const Size(48, 48),
                                    backgroundColor: i == session.index
                                        ? const Color(0xffffd7b2)
                                        : Colors.white.withValues(alpha: .12),
                                    foregroundColor: i == session.index
                                        ? const Color(0xff31193a)
                                        : Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 6,
                                    ),
                                  ),
                                  onPressed: () => onChanged(i),
                                  child: Text(
                                    showTitle ? topic.title : cafeNumber(i + 1),
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(width: 6),
                          translation.reader(
                            context,
                            'question-${session.topic.id}',
                            color: Colors.white,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
