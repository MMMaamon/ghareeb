part of 'network.dart';

/// An explicit question and its first direct return from the person addressed.
/// Replies elsewhere in the same thread and answers by a bystander don't count.
typedef _Follow71 = ({Entry source, Entry? question, Entry? answer});

final _turnCache71 = Expando<_QuestionIndex71>();

class _QuestionIndex71 {
  final byQuestion = <String, _Follow71>{};
  final bySource = <String, _Follow71>{};
  _QuestionIndex71(Community board) {
    final turns = _recentIndex(board);
    final answers = <String, Entry>{};
    final index = _circleIndex(board);
    for (final row in turns.values) {
      final first = turns[row.prompt.id];
      if (first == null ||
          row.prompt.replyStyle != ReplyStyle.ask ||
          row.response.replyTo != row.prompt.id ||
          row.response.authorId != first.prompt.authorId ||
          !_circleAnchorMatches(board, row.response)) {
        continue;
      }
      // Rows are newest first.
      answers[row.prompt.id] = row.response;
    }
    for (final row in turns.values) {
      final q = row.response;
      if (q.replyStyle != ReplyStyle.ask ||
          row.root.intent == PostIntent.listen ||
          !index.visible(q.id) ||
          !index.visible(row.prompt.id) ||
          q.quoteUnavailable ||
          row.prompt.quoteUnavailable) {
        continue;
      }
      final turn = (source: row.prompt, question: q, answer: answers[q.id]);
      byQuestion[q.id] = turn;
      if (q.authorId == board.me?.id) {
        bySource.putIfAbsent(row.prompt.id, () => turn);
      }
    }
  }
}

_Follow71? _follow71(Community board, Entry target) {
  final root = board.entries[target.parent ?? target.id];
  final viewer = board.me?.id;
  if (viewer == null ||
      root == null ||
      root.intent == PostIntent.listen ||
      !_circleAnchorMatches(board, target) ||
      !_circleAnchorMatches(board, root)) {
    return null;
  }
  final turns = _turnCache71[board] ??= _QuestionIndex71(board);
  final direct = turns.byQuestion[target.id];
  if (direct != null &&
      (direct.source.authorId == viewer || target.authorId == viewer)) {
    return direct;
  }
  if (!_canPassage(board, target)) return null;
  return turns.bySource[target.id] ??
      (source: target, question: null, answer: null);
}

extension on _Follow71 {
  bool get asking => question == null;
  bool answering(String viewer) =>
      question != null && answer == null && source.authorId == viewer;
  bool current(Community board, Entry target, String viewer) {
    if (board.me?.id != viewer ||
        !_circleAnchorMatches(board, source) ||
        !_circleAnchorMatches(board, target) ||
        question != null && !_circleAnchorMatches(board, question!) ||
        answer != null && !_circleAnchorMatches(board, answer!)) {
      return false;
    }
    final latest = _follow71(board, target);
    return latest != null &&
        latest.source.id == source.id &&
        latest.question?.id == question?.id &&
        latest.answer?.id == answer?.id;
  }
}

void _jump71(BuildContext context, Entry turn, bool hidden, String viewer) {
  if (!canOpenPage(context)) return;
  final board = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(liveProvider).board;
  if (board == null ||
      board.me?.id != viewer ||
      !_circleAnchorMatches(board, turn)) {
    return;
  }
  final reader = context.findAncestorStateOfType<_LiveThreadState>();
  if (reader != null) {
    reader._move(turn.id);
  } else {
    _thread(context, turn.id, hidden: hidden);
  }
}

enum _Lens71 {
  reason,
  choice,
  next;

  String label(BuildContext c) => switch (this) {
    reason => c.tr('السبب'),
    choice => c.tr('الاختيار'),
    next => c.tr('اللي حصل بعدها'),
  };
  String hint(BuildContext c, bool asking) => switch (this) {
    reason =>
      asking
          ? c.tr('إيه اللي حابب تفهمه عن سبب تصرّفه؟')
          : c.tr('إيه اللي كان شاغلك وقتها وأثّر على قرارك؟'),
    choice =>
      asking
          ? c.tr('كان قدّامه اختيار تاني؟ اسأله ليه فضّل ده.')
          : c.tr('كنت محتار بين إيه وإيه؟ وإزاي قرّرت؟'),
    next =>
      asking
          ? c.tr('اسأله عن ردّ فعل الشخص التاني أو اللي اتغيّر.')
          : c.tr('إيه اللي عملته بعد كده؟ وإيه اللي اتغيّر؟'),
  };
}

class _AskButton71 extends StatelessWidget {
  const _AskButton71({
    required this.turn,
    required this.target,
    required this.viewer,
    required this.hidden,
    required this.open,
    required this.short,
    required this.iconOnly,
  });
  final _Follow71 turn;
  final Entry target;
  final String viewer;
  final bool hidden, short, iconOnly;
  final VoidCallback? open;
  @override
  Widget build(BuildContext context) {
    final answering = turn.answering(viewer);
    final label = turn.asking
        ? context.tr('اسأله عن موقفه')
        : answering
        ? context.tr('جاوب على السؤال')
        : turn.answer != null
        ? context.tr('شوف الإجابة')
        : context.tr('شوف سؤالك');
    final icon = Icon(
      turn.asking
          ? Icons.help_outline_rounded
          : answering
          ? Icons.question_answer_outlined
          : Icons.open_in_new_rounded,
      size: 19,
    );
    final c = Theme.of(context).colorScheme;
    void run() {
      final state = ProviderScope.containerOf(
        context,
        listen: false,
      ).read(liveProvider);
      if (state.board == null ||
          state.busy ||
          state.offline ||
          !turn.current(state.board!, target, viewer)) {
        return;
      }
      if (turn.asking || answering) {
        open?.call();
      } else {
        _jump71(context, turn.answer ?? turn.question!, hidden, viewer);
      }
    }

    final key = ValueKey('ask71-${target.id}');
    if (iconOnly) {
      return IconButton(
        key: key,
        tooltip: label,
        onPressed: open == null ? null : run,
        icon: icon,
        color: c.primary,
      );
    }
    return Tooltip(
      message: label,
      child: TextButton.icon(
        key: key,
        style: TextButton.styleFrom(
          backgroundColor: c.primaryContainer.withValues(alpha: .58),
          foregroundColor: c.onPrimaryContainer,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          minimumSize: const Size(48, 40),
        ),
        icon: icon,
        label: Text(
          short && (turn.asking || answering)
              ? (turn.asking ? context.tr('اسأله') : context.tr('جاوب'))
              : label,
          textAlign: TextAlign.center,
        ),
        onPressed: open == null ? null : run,
      ),
    );
  }
}

/// Source links deliberately use roles, never revealing a hidden alias.
class _Context71 extends StatelessWidget {
  const _Context71({
    required this.turn,
    required this.hidden,
    required this.viewer,
  });
  final _Follow71 turn;
  final bool hidden;
  final String viewer;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    Widget line(String label, Entry entry) => Material(
      color: c.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: ValueKey('where71-${entry.id}'),
        borderRadius: BorderRadius.circular(14),
        onTap: () => _jump71(context, entry, hidden, viewer),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: TextStyle(
                        color: c.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Icon(Icons.open_in_new_rounded, size: 18, color: c.primary),
                ],
              ),
              _EntryWords(
                entry,
                child: Text(
                  entry.body,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  textDirection: contentDirection(entry.body, null),
                  style: const TextStyle(fontSize: 15, height: 1.55),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        line(
          turn.asking
              ? (turn.source.parent == null
                    ? context.tr('الموقف')
                    : context.tr('الردّ'))
              : context.tr('كلامك وقتها'),
          turn.source,
        ),
        if (turn.question case final q?) ...[
          const SizedBox(height: 5),
          line(context.tr('السؤال ليك'), q),
        ],
      ],
    );
  }
}
