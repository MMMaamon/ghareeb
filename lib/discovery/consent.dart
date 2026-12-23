import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../community/actions.dart';
import '../community/author.dart';
import '../community/state.dart';
import '../conversations/invitations.dart';
import '../data/repository.dart';
import '../l10n/messages.dart';
import '../styles/brand.dart';
import '../widgets/common/inline_status.dart';
import 'demo_walkthrough.dart';
import 'suggestion_card.dart';

class DiscoveryPanel extends ConsumerStatefulWidget {
  const DiscoveryPanel({super.key});

  @override
  ConsumerState<DiscoveryPanel> createState() => _DiscoveryPanelState();
}

class _DiscoveryPanelState extends ConsumerState<DiscoveryPanel> {
  bool _saving = false;
  String? _failure;

  Future<void> _change(bool value) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _failure = null;
    });
    try {
      await ref.read(communityProvider.notifier).setDiscovery(value);
    } catch (error) {
      if (mounted) setState(() => _failure = errorText(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final board = ref.watch(communityProvider).value;
    final demo = ref.watch(repositoryProvider).demo;
    if (board == null ||
        board.me == null ||
        (!demo && board.scenario == null)) {
      return const SizedBox.shrink();
    }
    final c = Theme.of(context).colorScheme;
    final count = board.journal?.comparableCount;
    final hint = switch (count) {
      0 => context.tr(
        'اختار تصرّف في ٣ مواقف مختلفة عشان نقدر نقارن اختياراتك.',
      ),
      1 => context.tr('عندك موقف واحد ينفع للمقارنة. فاضل موقفين مختلفين.'),
      2 => context.tr('عندك موقفين ينفعوا للمقارنة. فاضل موقف مختلف.'),
      _ => context.tr(
        'لازم تتفقوا في موقفين على الأقل من ٣ مواقف مشتركة مختلفة.',
      ),
    };
    final people = [
      if (board.discoverable)
        for (final suggestion in board.suggestions)
          if (suggestion.memberId != board.me!.id &&
              board.members.containsKey(suggestion.memberId))
            (board.members[suggestion.memberId]!, suggestion),
    ];
    return Paper(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.diversity_1_outlined, color: c.primary, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        context.tr('شبهك'),
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                      ),
                    ),
                    Text(
                      board.discoverable
                          ? context.tr('الظهور مفعّل')
                          : context.tr('الظهور مقفول'),
                      style: TextStyle(
                        color: board.discoverable
                            ? c.primary
                            : c.onSurfaceVariant,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
              if (_saving)
                SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    semanticsLabel: context.tr('جارٍ الحفظ'),
                  ),
                ),
              Semantics(
                label: context.tr('الظهور في شبهك'),
                child: Switch(
                  key: const ValueKey('discovery-toggle'),
                  value: board.discoverable,
                  onChanged: _saving ? null : _change,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            context.tr(
              'لو فعّلت الظهور، هنقارن اختيارات آخر ٣٠ يوم بين اللي وافقوا. كل طرف هيشوف لقب التاني والرسمة اللي اختارها، واختيار مشترك، وعنوان موقف تاني اتفقتوا فيه، وموقف اختلفتوا فيه لو موجود.',
            ),
            style: TextStyle(height: 1.65, fontSize: 16),
          ),
          const SizedBox(height: 8),
          Text(
            context.tr(
              'شرحك وتقديراتك و«تصرّف تاني» خارج المقارنة. الظهور مش إذن بالمراسلة.',
            ),
            style: TextStyle(
              color: c.onSurfaceVariant,
              height: 1.65,
              fontSize: 15,
            ),
          ),
          if (_failure != null) ...[
            const SizedBox(height: 10),
            InlineStatus(_failure!, error: true),
          ],
          const SizedBox(height: 12),
          if (people.isEmpty)
            DecoratedBox(
              decoration: BoxDecoration(
                color: c.surfaceContainerLow,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 10,
                  horizontal: 14,
                ),
                child: Text(
                  board.discoverable
                      ? context.tr('لسه مفيش ترشيح. {0}', [hint])
                      : demo
                      ? context.tr(
                          'تقدر تشارك من غير ظهور. التجربة على جهازك مع شخصيات وهمية فقط.',
                        )
                      : context.tr(
                          'تقدر تشارك من غير ظهور. الإيقاف بيشيل الترشيحات للطرفين.',
                        ),
                  style: const TextStyle(height: 1.65, fontSize: 15),
                ),
              ),
            ),
          if (people.isNotEmpty) ...[
            Semantics(
              header: true,
              child: Text(
                context.tr('مواقف جمعتكم'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              context.tr('ممكن تختاروا نفس التصرّف لأسباب مختلفة.'),
              style: TextStyle(height: 1.6, color: c.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
          ],
          for (final (member, suggestion) in people)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SuggestionCard(
                name: member.name,
                demo: demo,
                avatar: member.avatar,
                suggestion: suggestion,
                onBlock: () => changeBlock(context, ref, member),
                onAuthor:
                    demo &&
                        board.entries.values.any(
                          (entry) => entry.authorId == member.id,
                        )
                    ? () => showAuthor(context, member.id, fromDiscovery: true)
                    : null,
              ),
            ),
          if (demo || board.pilot) const SizedBox(height: 8),
          if (!demo && board.pilot) const ConversationButton(),
          if (demo)
            const Align(
              alignment: AlignmentDirectional.centerStart,
              child: WalkthroughButton(),
            ),
        ],
      ),
    );
  }
}
