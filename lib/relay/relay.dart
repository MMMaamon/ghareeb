import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../community/state.dart';
import '../data/repository.dart';
import '../l10n/messages.dart';
import '../live/entry.dart';
import '../navigation/page_actions.dart';
import '../scenarios/scenario.dart';
import '../styles/brand.dart';
import 'after_round.dart';
import 'round.dart';

part 'relay_content.dart';

const relayEnabled = bool.fromEnvironment('GHAREEB_RELAY', defaultValue: true);

class ReceiveCardButton extends ConsumerWidget {
  const ReceiveCardButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!relayEnabled || !ref.watch(repositoryProvider).demo) {
      return const SizedBox.shrink();
    }
    return TextButton.icon(
      key: const ValueKey('relay-open'),
      icon: const Icon(Icons.dialpad_rounded, size: 20),
      label: Text(context.tr('معاك كود موقف؟'), textAlign: TextAlign.center),
      onPressed: () => _open(context, RelayRound.guest()),
    );
  }
}

/// Requires a confirmed selection from the demo journal or a one-round answer.
class PlayOnTwoDevices extends ConsumerWidget {
  const PlayOnTwoDevices({
    super.key,
    required this.question,
    required this.option,
    this.quick = false,
  });
  final Scenario question;
  final String option;
  final bool quick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!relayEnabled ||
        !ref.watch(repositoryProvider).demo ||
        (!quick && ref.watch(communityProvider).asData?.value.me == null) ||
        option == 'other' ||
        !question.options.containsKey(option)) {
      return const SizedBox.shrink();
    }
    return FilledButton.tonalIcon(
      key: const ValueKey('relay-host'),
      onPressed: () => _open(context, RelayRound.host(question, option)),
      icon: const Icon(Icons.devices_rounded),
      label: Text(context.tr('العب على جهازين'), textAlign: TextAlign.center),
    );
  }
}

Future<void> _open(BuildContext context, RelayRound round) {
  return pushPage<void>(context, (_) => _Exchange(round), private: true);
}

class _Exchange extends ConsumerStatefulWidget {
  const _Exchange(this.round);
  final RelayRound round;
  @override
  ConsumerState<_Exchange> createState() => _ExchangeState();
}

class _ExchangeState extends ConsumerState<_Exchange>
    with WidgetsBindingObserver {
  static const _limit = Duration(minutes: 5);
  final input = TextEditingController();
  late final Timer timer;
  late final DateTime deadline;
  late final CommunityRepository repository;
  late final String? member;
  String? pick, error;
  bool agreed = false;
  String closed = tr('انتهت الجولة');
  RelayRound get round => widget.round;

  @override
  void initState() {
    super.initState();
    repository = ref.read(repositoryProvider);
    member = ref.read(communityProvider).asData?.value.me?.id;
    deadline = DateTime.now().add(_limit);
    timer = Timer(_limit, () => _stop(tr('انتهت الخمس دقايق')));
    WidgetsBinding.instance.addObserver(this);
  }

  bool _sameSession() {
    final board = ref.read(communityProvider).asData?.value;
    return repository.demo &&
        identical(repository, ref.read(repositoryProvider)) &&
        board != null &&
        board.me?.id == member;
  }

  void _stop(String why) {
    if (!mounted || round.turn == Turn.closed) return;
    timer.cancel();
    FocusManager.instance.primaryFocus?.unfocus();
    input.clear();
    setState(() {
      pick = error = null;
      agreed = false;
      closed = why;
      round.clear();
    });
  }

  bool _ready() {
    if (!mounted || round.turn == Turn.closed) return false;
    if (!_sameSession()) _stop(tr('اتغيّرت الجلسة'));
    if (!DateTime.now().isBefore(deadline)) _stop(tr('انتهت الخمس دقايق'));
    return round.turn != Turn.closed;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _stop(tr('اتقفلت الجولة لما خرجت من الصفحة'));
    } else if (state == AppLifecycleState.resumed) {
      _ready();
    }
  }

  @override
  void dispose() {
    timer.cancel();
    WidgetsBinding.instance.removeObserver(this);
    input.dispose();
    round.clear();
    super.dispose();
  }

  void _consent(bool? value) => setState(() => agreed = value == true);
  void _select(String id) => setState(() => pick = id);
  void _clearError(String value) {
    if (error != null) setState(() => error = null);
  }

  void _submit(Turn expected) {
    if (!_ready() || expected != round.turn) return;
    FocusScope.of(context).unfocus();
    final accepted = switch (expected) {
      Turn.choose => pick != null && round.commitGuess(pick!),
      Turn.permission => round.disclose(consent: agreed),
      _ => round.receive(input.text, consent: agreed),
    };
    if (!accepted) {
      setState(
        () => error = switch (expected) {
          Turn.receive => tr('راجع كود السؤال. محتاج ٩ أرقام من صاحب الموقف.'),
          Turn.waitForGuess => tr(
            'الكود مش لتخمين الجولة دي. راجع الأرقام مع صاحبك.',
          ),
          _ => tr('الكود مش نتيجة التخمين ده. راجع الأرقام مع صاحبك.'),
        },
      );
      return;
    }
    input.clear();
    setState(() {
      pick = error = null;
      agreed = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(communityProvider, (_, _) {
      if (!_sameSession()) _stop(context.tr('اتغيّرت الجلسة'));
    });
    ref.listen(repositoryProvider, (_, next) {
      if (!identical(next, repository)) _stop(context.tr('اتغيّرت الجلسة'));
    });
    final turn = round.turn;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          context.tr('تفتكر عارفني؟'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            key: const ValueKey('relay-exit'),
            tooltip: context.tr('إنهاء الجولة'),
            onPressed: () => closePage(context),
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 550),
            child: SingleChildScrollView(
              key: ValueKey(turn),
              padding: const EdgeInsets.all(16),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 14,
                children: [
                  if (turn == Turn.closed) ...[
                    const Icon(Icons.timer_off_outlined, size: 40),
                    Text(
                      closed,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    Text(
                      context.tr(
                        'اتمسحت تفاصيل الجولة من الشاشة. أي كود اتشارك قبل كده ممكن يفضل مع اللي شافه.',
                      ),
                      textAlign: TextAlign.center,
                    ),
                    FilledButton(
                      onPressed: () => closePage(context),
                      child: Text(context.tr('رجوع')),
                    ),
                  ] else ...[
                    _Header(turn),
                    if (round.question case final question?)
                      _Question(question),
                    ..._body(context, turn),
                    if (turn != Turn.result && turn != Turn.answer)
                      Text(
                        context.tr(
                          'العب مع بالغ بتثق فيه، الكود مش إثبات هوية. سيبوا الشاشتين مفتوحين. إخفاء الصفحة أو مرور ٥ دقايق بينهي الجولة على جهازك.',
                        ),
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13, height: 1.6),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
