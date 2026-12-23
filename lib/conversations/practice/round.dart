import '../../data/repository.dart';
import '../../data/text_policy.dart';
import '../../l10n/catalog.dart';

enum Side { visitor, match }

enum StepInChat {
  ready,
  pending,
  chatting,
  declined,
  withdrawn,
  hidden,
  blocked,
  ended,
}

enum PracticeAction { invite, accept, decline, withdraw, hide, block, end }

enum PracticeReason {
  abuse('إساءة أو تنمّر'),
  identity('كشف بيانات شخصية'),
  minor('اشتباه بوجود قاصر'),
  spam('إزعاج أو تكرار'),
  other('سبب تاني');

  const PracticeReason(this._label);
  final String _label;
  String get label => tr(_label);
}

typedef PracticeLine = ({Side author, String text});

/// A role-playing round lives entirely inside the matching walkthrough.
/// No chat service or persistent storage is available to this state machine.
/// The operator plays both roles and has to choose every transition explicitly.
class PracticeRound {
  const PracticeRound._(this.step, this.side, this.lines, this.reports);
  const PracticeRound()
    : this._(StepInChat.ready, Side.visitor, const [], const {});

  final StepInChat step;
  final Side side;
  final List<PracticeLine> lines;
  final Map<int, PracticeReason> reports;
  bool get closed => switch (step) {
    StepInChat.ready || StepInChat.pending || StepInChat.chatting => false,
    _ => true,
  };

  PracticeRound switchSides() {
    if (step != StepInChat.pending && step != StepInChat.chatting) return this;
    return PracticeRound._(
      step,
      side == Side.visitor ? Side.match : Side.visitor,
      lines,
      reports,
    );
  }

  PracticeRound act(PracticeAction action) {
    if (closed) return this;
    final next = switch ((step, side, action)) {
      (StepInChat.ready, Side.visitor, PracticeAction.invite) =>
        StepInChat.pending,
      (StepInChat.pending, Side.match, PracticeAction.accept) =>
        StepInChat.chatting,
      (StepInChat.pending, Side.match, PracticeAction.decline) =>
        StepInChat.declined,
      (StepInChat.pending, Side.visitor, PracticeAction.withdraw) =>
        StepInChat.withdrawn,
      (StepInChat.pending, _, PracticeAction.hide) => StepInChat.hidden,
      (StepInChat.chatting, _, PracticeAction.end) => StepInChat.ended,
      (_, _, PracticeAction.block) => StepInChat.blocked,
      _ => step,
    };
    // All terminal paths are final and release the entire transcript.
    return step == next
        ? this
        : PracticeRound._(next, side, const [], const {});
  }

  PracticeRound write(String raw) {
    if (step != StepInChat.chatting) throw const CommunityError('gh_forbidden');
    if (lines.length >= 60) throw const CommunityError('gh_limit');
    final line = (author: side, text: screenDemoText(raw));
    return PracticeRound._(
      step,
      side,
      List.unmodifiable([...lines, line]),
      reports,
    );
  }

  bool canReport(int index) =>
      step == StepInChat.chatting &&
      index >= 0 &&
      index < lines.length &&
      lines[index].author != side &&
      !reports.containsKey(index);

  PracticeRound report(int index, PracticeReason reason) {
    if (!canReport(index)) return this;
    return PracticeRound._(
      step,
      side,
      lines,
      Map.unmodifiable({...reports, index: reason}),
    );
  }
}
