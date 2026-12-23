import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../community/state.dart';
import '../l10n/messages.dart';
import '../navigation/page_actions.dart';
import '../reflections/records.dart';
import '../scenarios/catalog.dart';
import '../scenarios/scenario.dart';
import 'pass_and_play.dart';

/// Only a confirmed choice can open a card. Neither profile data, notes,
/// dates nor other people's answers are given to the game or clipboard.
class ChallengeButton extends ConsumerWidget {
  const ChallengeButton({
    super.key,
    required this.scenario,
    required this.dayId,
    required this.optionId,
  });

  final Scenario scenario;
  final String dayId, optionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const hidden = SizedBox.shrink();
    final repo = ref.watch(repositoryProvider);
    if (!repo.demo || optionId == 'other') return hidden;
    final current = ref.watch(communityProvider).asData?.value;
    final owner = current?.me?.id;
    final journal = current?.journal;
    if (owner == null || journal == null) return hidden;
    final source = scenarios.where((s) => s.id == scenario.id).firstOrNull;
    if (source == null ||
        !source.options.containsKey(optionId) ||
        scenario.question != source.question ||
        !mapEquals(scenario.options, source.options)) {
      return hidden;
    }
    final owned = dayId == journal.todayId
        ? current?.scenario?.mine?.optionId == optionId &&
              current?.scenario?.scenario.id == source.id
        : ref
                  .watch(myReflectionsProvider)
                  .asData
                  ?.value
                  .any(
                    (r) =>
                        r.dayId == dayId &&
                        r.scenario.id == source.id &&
                        r.optionId == optionId,
                  ) ==
              true;
    if (!owned) return hidden;
    return OutlinedButton.icon(
      key: ValueKey('challenge-$dayId'),
      icon: const Icon(Icons.style_outlined, size: 20),
      label: Text(context.tr('تفتكر عارفني؟'), textAlign: TextAlign.center),
      onPressed: () => pushPage<void>(
        context,
        (_) => Consumer(
          builder: (_, scope, _) {
            final connected =
                identical(scope.watch(repositoryProvider), repo) &&
                scope.watch(communityProvider).asData?.value.me?.id == owner;
            return PassAndPlay(
              scenario: source,
              optionId: optionId,
              connected: connected,
            );
          },
        ),
        private: true,
      ),
    );
  }
}
