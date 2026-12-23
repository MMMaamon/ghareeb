import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../cloud/moderation/report_dialog.dart';
import '../community/actions.dart';
import '../community/author.dart';
import '../community/encounter_reader.dart';
import '../community/encounters.dart';
import '../community/state.dart';
import '../data/models.dart';
import '../identity/avatar.dart';
import '../impact/impact.dart';
import '../impact/impact_picker.dart';
import '../l10n/messages.dart';
import '../sharing/challenge.dart';
import '../translation/translate_button.dart';
import 'scenario.dart';

class ScenarioResults extends StatefulWidget {
  const ScenarioResults({super.key, required this.day});
  final ScenarioDay day;

  @override
  State<ScenarioResults> createState() => _ScenarioResultsState();
}

class _ScenarioResultsState extends State<ScenarioResults> {
  bool expanded = true;

  @override
  Widget build(BuildContext context) {
    final day = widget.day;
    final mine = day.mine;
    if (mine == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AnswerSummary(
          choice: day.scenario.options[mine.optionId],
          note: mine.note,
          submitted: true,
        ),
        if (day.others.isEmpty)
          Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text(context.tr('مفيش ردود متاحة للموقف ده حاليًا.')),
          )
        else ...[
          const SizedBox(height: 6),
          Semantics(
            expanded: expanded,
            child: TextButton(
              key: const ValueKey('scenario-toggle-results'),
              onPressed: () => setState(() => expanded = !expanded),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                minimumSize: const Size(48, 48),
              ),
              child: Row(
                children: [
                  const Icon(Icons.forum_outlined, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      expanded
                          ? context.tr('إخفاء وجهات النظر')
                          : context.tr('عرض وجهات النظر'),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  Icon(expanded ? Icons.expand_less : Icons.expand_more),
                ],
              ),
            ),
          ),
          if (expanded)
            for (final answer in day.others)
              _SampleRow(
                key: ValueKey(answer.id),
                answer: answer,
                choice: day.scenario.options[answer.optionId]!,
              ),
        ],
        ChallengeButton(
          dayId: day.dayId,
          scenario: day.scenario,
          optionId: mine.optionId,
        ),
      ],
    );
  }
}

/// Keeps the reviewed answer visually distinct from other people's choices.
class AnswerSummary extends StatelessWidget {
  const AnswerSummary({
    super.key,
    required this.choice,
    required this.note,
    required this.submitted,
  });

  final String? choice;
  final String note;
  final bool submitted;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: submitted,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: colors.primaryContainer,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (choice != null)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(
                      submitted
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_checked,
                      color: colors.primary,
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      context.tr('اختيارك · {0}', [choice]),
                      style: TextStyle(
                        color: colors.onPrimaryContainer,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        height: 1.55,
                      ),
                    ),
                  ),
                  if (submitted && note.isNotEmpty)
                    TranslateButton(
                      key: const ValueKey('translate-scenario-mine'),
                      text: note,
                      compact: true,
                      private: true,
                      color: colors.onPrimaryContainer,
                    ),
                ],
              ),
            if (note.isNotEmpty) ...[
              if (choice != null) const SizedBox(height: 6),
              Text(
                note,
                style: TextStyle(
                  color: colors.onPrimaryContainer,
                  fontSize: 16,
                  height: 1.7,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Put the response first. The author is absent even from accessible names
/// until the reader chooses to open the author's work or reveal the alias.
class _SampleRow extends ConsumerWidget {
  const _SampleRow({super.key, required this.answer, required this.choice});
  final ScenarioAnswer answer;
  final String choice;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final board = ref.watch(communityProvider).asData?.value;
    final member = board?.members[answer.authorId];
    if (board == null || member == null || board.me == null) {
      return const SizedBox.shrink();
    }
    final repository = ref.watch(repositoryProvider);
    final canReadPrivately =
        repository.demo && encountersFor(board, member.id).isNotEmpty;
    final canReadMore =
        repository.demo &&
        board.entries.values.any((e) => e.authorId == member.id);
    final colors = Theme.of(context).colorScheme;
    final note = answer.note;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(),
        Row(
          children: [
            Expanded(
              child: Text(
                choice,
                style: TextStyle(
                  fontSize: 16,
                  height: 1.55,
                  color: colors.onSurface,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            if (note.isNotEmpty)
              TranslateButton(
                key: ValueKey('translate-scenario-${answer.id}'),
                text: note,
                original: repository.demo ? answer.translationSource : null,
                compact: true,
                private: true,
              ),
            PopupMenuButton<String>(
              key: ValueKey('scenario-menu-${answer.id}'),
              tooltip: context.tr('خيارات المشاركة'),
              icon: Icon(
                Icons.more_horiz_rounded,
                color: colors.onSurfaceVariant,
              ),
              onSelected: (action) async {
                if (action == 'report') {
                  await showScenarioReport(context, answer, member);
                } else {
                  await changeBlock(context, ref, member);
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'report',
                  child: Text(context.tr('إبلاغ')),
                ),
                PopupMenuItem(
                  value: 'block',
                  child: Text(context.tr('حظر الشخصية')),
                ),
              ],
            ),
          ],
        ),
        if (note.isNotEmpty)
          Text(
            note,
            style: TextStyle(
              color: colors.onSurface,
              fontSize: 16,
              height: 1.7,
            ),
          ),
        if (repository.demo)
          Text(
            context.tr('مثال تجريبي'),
            style: TextStyle(
              color: colors.onSurfaceVariant,
              fontSize: 13,
              height: 1.6,
            ),
          ),
        Wrap(
          spacing: 8,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ImpactPicker(target: ContentRef.scenario(answer.id)),
            if (canReadMore)
              TextButton.icon(
                key: ValueKey('scenario-author-${answer.id}'),
                onPressed: () {
                  if (!context.mounted ||
                      !identical(ref.read(repositoryProvider), repository)) {
                    return;
                  }
                  final latest = ref.read(communityProvider).asData?.value;
                  final day = latest?.scenario;
                  if (latest?.me?.id != board.me!.id ||
                      day == null ||
                      day.mine?.authorId != board.me!.id ||
                      !day.others.any(
                        (row) =>
                            row.id == answer.id && row.authorId == member.id,
                      )) {
                    return;
                  }
                  if (canReadPrivately) {
                    showEncounters(
                      context,
                      memberId: member.id,
                      sourceAnswerId: answer.id,
                    );
                  } else {
                    showAuthor(context, member.id);
                  }
                },
                iconAlignment: IconAlignment.end,
                icon: const Icon(Icons.arrow_forward_rounded, size: 17),
                label: Text(
                  canReadPrivately
                      ? context.tr('مشاركات تانية لنفس الشخص')
                      : context.tr('اعرض اللقب والمشاركات'),
                ),
              )
            else
              _RevealAlias(
                key: ValueKey((repository, board.me!.id, answer.id)),
                answerId: answer.id,
                member: member,
              ),
          ],
        ),
        const SizedBox(height: 6),
      ],
    );
  }
}

/// Restricted profiles expose only the alias supplied with the response.
/// No reveal state is stored across members, sessions or daily prompts.
class _RevealAlias extends StatefulWidget {
  const _RevealAlias({super.key, required this.answerId, required this.member});
  final String answerId;
  final Member member;

  @override
  State<_RevealAlias> createState() => _RevealAliasState();
}

class _RevealAliasState extends State<_RevealAlias> {
  bool revealed = false;

  @override
  Widget build(BuildContext context) {
    final label = revealed
        ? context.tr('إخفاء اللقب')
        : context.tr('إظهار اللقب');
    return Semantics(
      expanded: revealed,
      hint: label,
      liveRegion: revealed,
      child: TextButton.icon(
        key: ValueKey('scenario-reveal-${widget.answerId}'),
        onPressed: () => setState(() => revealed = !revealed),
        icon: revealed
            ? ExcludeSemantics(
                child: PersonaAvatar(index: widget.member.avatar, size: 30),
              )
            : const Icon(Icons.person_outline_rounded, size: 19),
        label: revealed
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(child: Text(widget.member.name)),
                  const SizedBox(width: 8),
                  const Icon(Icons.visibility_off_outlined, size: 17),
                ],
              )
            : Text(label),
      ),
    );
  }
}
