import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../community/state.dart';
import '../data/repository.dart';
import '../l10n/messages.dart';
import '../navigation/page_actions.dart';
import '../reflections/records.dart';
import '../styles/brand.dart';
import 'journal_day.dart';
import 'personal_history.dart';
import 'scenario.dart';
import 'scenario_editor.dart';

/// The profile only shows an invitation. Don't render notes or choices there.
class JournalPanel extends ConsumerWidget {
  const JournalPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final board = ref.watch(communityProvider).value;
    if (!ref.watch(repositoryProvider).demo ||
        board?.me == null ||
        board?.journal == null) {
      return const SizedBox.shrink();
    }
    final c = Theme.of(context).colorScheme;
    return Paper(
      padding: EdgeInsets.zero,
      child: Material(
        color: Colors.transparent,
        child: Semantics(
          key: const ValueKey('journal-open'),
          container: true,
          button: true,
          excludeSemantics: true,
          label: context.tr('مواقفي، اختياراتك في آخر ٣٠ يوم'),
          onTap: () => showJournal(context),
          child: InkWell(
            onTap: () => showJournal(context),
            borderRadius: BorderRadius.circular(22),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  const _JournalIcon(),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr('مواقفي'),
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          context.tr('اختياراتك في آخر ٣٠ يوم'),
                          style: TextStyle(
                            color: c.onSurfaceVariant,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: c.primary),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _JournalIcon extends StatelessWidget {
  const _JournalIcon();

  @override
  Widget build(BuildContext context) => Container(
    width: 44,
    height: 44,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(14),
      gradient: const LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [Color(0xff6e4ac8), Color(0xff321e67)],
      ),
    ),
    child: const Icon(Icons.auto_stories_outlined, color: Color(0xffffd3ab)),
  );
}

Future<void> showJournal(BuildContext context) async {
  final scope = ProviderScope.containerOf(context, listen: false);
  final board = scope.read(communityProvider).value;
  final owner = board?.me?.id;
  if (owner == null || board?.journal == null) return;
  final repository = scope.read(repositoryProvider);
  if (!repository.demo) return;
  await showPageDialog<void>(
    context: context,
    builder: (_) => _JournalDialog(owner: owner, repository: repository),
  );
}

class _JournalDialog extends ConsumerWidget {
  const _JournalDialog({required this.owner, required this.repository});
  final String owner;
  final CommunityRepository repository;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(repositoryProvider);
    final board = ref.watch(communityProvider).value;
    // A dialog lives above the profile. Scope it to the original member even
    // when a different repository has the same local member identifier.
    final history =
        current.demo && identical(current, repository) && board?.me?.id == owner
        ? board?.journal
        : null;
    final c = Theme.of(context).colorScheme;
    final inset = MediaQuery.sizeOf(context).width < 380 ? 14.0 : 22.0;
    return Dialog(
      insetPadding: const EdgeInsets.all(12),
      constraints: const BoxConstraints(maxWidth: 540, maxHeight: 700),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(inset, 12, inset, 12),
            child: Row(
              children: [
                const _JournalIcon(),
                const SizedBox(width: 12),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      context.tr('مواقفي'),
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  key: const ValueKey('journal-close'),
                  tooltip: context.tr('إغلاق مواقفي'),
                  onPressed: () => closePage(context),
                  icon: Icon(Icons.close_rounded, color: c.onSurfaceVariant),
                ),
              ],
            ),
          ),
          const Divider(),
          Flexible(
            child: history == null
                ? Padding(
                    padding: EdgeInsets.all(inset),
                    child: Text(
                      context.tr(
                        'الحساب اتغيّر. افتح مواقفك من شخصيتك الحالية.',
                      ),
                    ),
                  )
                : _JournalBody(
                    key: ValueKey(history.todayId),
                    history: history,
                    today: board?.scenario,
                    viewer: owner,
                    active: board?.discoverable == true,
                    inset: inset,
                  ),
          ),
        ],
      ),
    );
  }
}

class _JournalBody extends ConsumerStatefulWidget {
  const _JournalBody({
    super.key,
    required this.history,
    required this.today,
    required this.viewer,
    required this.active,
    required this.inset,
  });
  final PersonalHistory history;
  final ScenarioDay? today;
  final String viewer;
  final bool active;
  final double inset;

  @override
  ConsumerState<_JournalBody> createState() => _JournalBodyState();
}

class _JournalBodyState extends ConsumerState<_JournalBody> {
  bool _all = false;
  bool _notes = false;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final history = widget.history;
    final day = widget.today;
    final pending =
        day != null && day.dayId == history.todayId && day.mine == null;

    // Opening the journal is the only operation that reads the longer archive.
    // The board stays authoritative for the current month, including today.
    final older = ref.watch(myReflectionsProvider);
    final archive = older.asData?.value;
    final canExtend = archive?.any((r) => r.outsideWindow) ?? false;
    final extended = _all && canExtend;
    final rows = extended
        ? archive!
        : reflectOnAnswers(
            history.answers,
            viewer: widget.viewer,
            today: history.todayId,
          );
    final canFilter =
        rows.any((r) => r.note.isNotEmpty) && rows.any((r) => r.note.isEmpty);
    // Compute comparisons before narrowing to notes. A previous response can
    // still be the correct comparison even if it does not have a note.
    final visible = _notes && canFilter
        ? rows.where((r) => r.note.isNotEmpty).toList(growable: false)
        : rows;
    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Icon(
                Icons.lock_outline_rounded,
                color: c.primary,
                size: 19,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                extended
                    ? context.tr('كل إجاباتك على الجهاز ده')
                    : context.tr('سجلّ خاص بيك لآخر ٣٠ يوم'),
                style: TextStyle(color: c.primary, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        if (canExtend || canFilter)
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              if (canExtend)
                FilterChip(
                  key: const ValueKey('history-all'),
                  selected: extended,
                  label: Text(context.tr('كل المواقف')),
                  onSelected: (value) => setState(() {
                    _all = value;
                    _notes = false;
                  }),
                ),
              if (canFilter)
                FilterChip(
                  key: const ValueKey('history-notes'),
                  selected: _notes,
                  label: Text(context.tr('كتبت له سبب')),
                  onSelected: (value) => setState(() => _notes = value),
                ),
            ],
          ),
        if (older.hasError)
          TextButton.icon(
            onPressed: () => ref.invalidate(myReflectionsProvider),
            icon: const Icon(Icons.refresh_rounded),
            label: Text(context.tr('تعذّر فتح الأرشيف. جرّب تاني')),
          ),
        if (rows.isEmpty)
          Text(
            canExtend
                ? context.tr(
                    'مفيش إجابات في آخر ٣٠ يوم. اختار «كل المواقف» عشان تشوف إجاباتك الأقدم.',
                  )
                : context.tr(
                    'لسه مفيش إجابات هنا. لما تأكّد إجابتك في «لو مكانك» هتقدر ترجع لها وتفتكر اخترتها ليه.',
                  ),
            style: const TextStyle(fontSize: 16, height: 1.7),
          ),
        if (pending) _AnswerToday(day),
      ],
    );
    return ListView.separated(
      key: const ValueKey('journal-list'),
      padding: EdgeInsets.all(widget.inset),
      shrinkWrap: true,
      itemCount: visible.length + 1,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        if (index == 0) return header;
        final row = visible[index - 1];
        return JournalDay(
          key: ValueKey(row.dayId),
          row: row,
          active: widget.active,
          today: row.dayId == history.todayId,
        );
      },
    );
  }
}

class _AnswerToday extends ConsumerWidget {
  const _AnswerToday(this.day);
  final ScenarioDay day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.watch(scenarioDraftProvider);
    final resume = draft?.day.dayId == day.dayId;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (draft != null && !resume)
          TextButton(
            onPressed: () => showScenarioEditor(context, draft.day),
            child: Text(context.tr('شوف مسوّدة الموقف السابق')),
          ),
        FilledButton(
          key: const ValueKey('journal-today'),
          onPressed: () => showScenarioEditor(context, day),
          child: Text(
            resume
                ? context.tr('كمّل إجابة النهارده')
                : context.tr('جاوب على موقف النهارده'),
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }
}
