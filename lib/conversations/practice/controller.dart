import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'round.dart';

final practiceProvider =
    NotifierProvider.autoDispose<PracticeController, PracticeRound>(
      PracticeController.new,
    );

class PracticeController extends Notifier<PracticeRound> {
  @override
  PracticeRound build() => const PracticeRound();

  void switchSides() => state = state.switchSides();
  void act(PracticeAction action) => state = state.act(action);
  void write(String raw) => state = state.write(raw);
  void report(int index, PracticeReason reason) =>
      state = state.report(index, reason);
}
