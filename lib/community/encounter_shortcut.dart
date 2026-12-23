import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../identity/character_scene.dart';
import '../l10n/messages.dart';
import '../scenarios/dilemma.dart';
import 'encounter_reader.dart';
import 'encounters.dart';
import 'highlights.dart';
import 'state.dart';

class EncounterShortcut extends StatelessWidget {
  const EncounterShortcut({super.key, required this.memberId});
  final String memberId;
  @override
  Widget build(BuildContext context) {
    void open() => showEncounters(context, memberId: memberId, browse: true);
    return Semantics(
      key: const ValueKey('encounter-open'),
      button: true,
      label: context.tr('تصفّح المواقف من غير أسماء'),
      excludeSemantics: true,
      onTap: open,
      child: HighlightPortrait(
        caption: context.tr('مواقف'),
        colors: const [Color(0xff653bce), Color(0xffffb87d)],
        illustration: const _ShortcutScene(
          background: Color(0xff3b2682),
          child: CharacterScene.listen(),
        ),
        onTap: open,
      ),
    );
  }
}

class ExploreEncounters extends ConsumerWidget {
  const ExploreEncounters({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final board = ref.watch(communityProvider).asData?.value;
    if (!ref.watch(repositoryProvider).demo || board == null) {
      return const SizedBox.shrink();
    }
    final person = encounterAuthors(board).firstOrNull;
    if (person == null) return const SizedBox.shrink();
    final c = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: c.primaryContainer,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const ValueKey('explore-encounters'),
          onTap: () => showEncounters(context, memberId: person, browse: true),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
            child: Row(
              children: [
                Icon(
                  Icons.forum_rounded,
                  color: c.onPrimaryContainer,
                  size: 25,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr('اكتشف شخص من ردوده'),
                        style: TextStyle(
                          color: c.onPrimaryContainer,
                          fontSize: 17,
                          height: 1.45,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        context.tr('تصفّح المواقف من غير أسماء'),
                        style: TextStyle(
                          color: c.onPrimaryContainer,
                          fontSize: 14,
                          height: 1.6,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.arrow_forward_rounded, color: c.onPrimaryContainer),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Clearly separate the branching fictional exercise from real exchanges.
class DilemmaShortcut extends StatelessWidget {
  const DilemmaShortcut({super.key});

  @override
  Widget build(BuildContext context) {
    void open() => showDilemma(context);
    final title = context.tr('وقت الخلاف');
    return Semantics(
      key: const ValueKey('dilemma-open'),
      button: true,
      label: title,
      excludeSemantics: true,
      onTap: open,
      child: HighlightPortrait(
        caption: title,
        colors: const [Color(0xfff29d56), Color(0xffb0345f)],
        illustration: const _ShortcutScene(
          background: Color(0xff8b3041),
          child: CharacterScene.repair(),
        ),
        onTap: open,
      ),
    );
  }
}

class ConversationShortcut extends ConsumerWidget {
  const ConversationShortcut({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(repositoryProvider);
    final board = ref.watch(communityProvider).asData?.value;
    if (!repo.demo || board == null) return const SizedBox.shrink();
    final start = featuredConversation(board);
    if (start == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: OutlinedButton.icon(
        key: const ValueKey('explore-dialogue'),
        icon: const Icon(Icons.chat_outlined, size: 20),
        label: Text(context.tr('شوف حوار من أوله')),
        style: OutlinedButton.styleFrom(minimumSize: const Size(48, 50)),
        onPressed: () {
          if (!context.mounted ||
              !identical(ref.read(repositoryProvider), repo)) {
            return;
          }
          final live = ref.read(communityProvider).asData?.value;
          if (live == null ||
              live.me?.id != board.me?.id ||
              featuredConversation(live)?.id != start.id) {
            return;
          }
          showEncounters(
            context,
            memberId: start.authorId,
            firstReplyId: start.id,
            browse: true,
          );
        },
      ),
    );
  }
}

class _ShortcutScene extends StatelessWidget {
  const _ShortcutScene({required this.child, required this.background});
  final Widget child;
  final Color background;
  @override
  Widget build(BuildContext context) => ClipOval(
    child: ColoredBox(
      color: background,
      child: Transform.scale(
        scale: 1.19,
        alignment: Alignment.topCenter,
        child: child,
      ),
    ),
  );
}
