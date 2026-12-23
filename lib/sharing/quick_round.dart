import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../community/state.dart';
import '../data/repository.dart';
import '../l10n/messages.dart';
import '../navigation/page_actions.dart';
import '../scenarios/catalog.dart';
import '../scenarios/scenario.dart';
import '../styles/brand.dart';
import '../styles/evening.dart';
import 'pass_and_play.dart';

part 'quick_cards.dart';

const quickRoundEnabled = bool.fromEnvironment(
  'GHAREEB_QUICK',
  defaultValue: true,
);

class QuickRoundButton extends ConsumerWidget {
  const QuickRoundButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!quickRoundEnabled ||
        !ref.watch(repositoryProvider).demo ||
        ref.watch(communityProvider).asData == null) {
      return const SizedBox.shrink();
    }
    return OutlinedButton.icon(
      key: const ValueKey('quick-open'),
      onPressed: () =>
          pushPage<void>(context, (_) => const _QuickRound(), private: true),
      icon: const Icon(Icons.style_outlined, size: 21),
      label: Text(context.tr('جولة سريعة')),
    );
  }
}

// This route holds a new answer in memory. It never reads daily answers,
// writes a persona or mutates the journal, even for an existing member.
class _QuickRound extends ConsumerStatefulWidget {
  const _QuickRound();
  @override
  ConsumerState<_QuickRound> createState() => _QuickRoundState();
}

class _QuickRoundState extends ConsumerState<_QuickRound>
    with WidgetsBindingObserver {
  late final CommunityRepository _repo;
  late final String? _member;
  Scenario? card;
  String? option;
  bool agreed = false, confirmed = false, closed = false;
  Timer? _expiry;
  DateTime? _until;
  int? _prior;

  @override
  void initState() {
    super.initState();
    _repo = ref.read(repositoryProvider);
    _member = ref.read(communityProvider).asData?.value.me?.id;
    WidgetsBinding.instance.addObserver(this);
  }

  void _clear() {
    _expiry?.cancel();
    _until = null;
    card = null;
    option = null;
    agreed = false;
    confirmed = false;
  }

  void _finish() {
    if (!mounted || closed) return;
    setState(() {
      _clear();
      closed = true;
    });
  }

  bool _valid() {
    if (!mounted || closed) return false;
    final board = ref.read(communityProvider).asData?.value;
    if (!_repo.demo ||
        !identical(_repo, ref.read(repositoryProvider)) ||
        board == null ||
        board.me?.id != _member ||
        (_until != null && !DateTime.now().isBefore(_until!))) {
      _finish();
    }
    return !closed;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _finish();
    } else if (state == AppLifecycleState.resumed) {
      _valid();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clear();
    super.dispose();
  }

  void _choose(int index) {
    if (!_valid() || confirmed) return;
    setState(() {
      _clear();
      _prior = index;
      card = scenarios[index];
      const limit = Duration(minutes: 5);
      _until = DateTime.now().add(limit);
      _expiry = Timer(limit, _finish);
    });
  }

  void _random() {
    final prior = _prior;
    final exclude = prior != null && scenarios.length > 1;
    var index = Random().nextInt(scenarios.length - (exclude ? 1 : 0));
    if (exclude && index >= prior) index++;
    _choose(index);
  }

  void _confirm() {
    if (!_valid() ||
        confirmed ||
        !agreed ||
        option == null ||
        option == 'other' ||
        card?.options.containsKey(option) != true) {
      return;
    }
    setState(() => confirmed = true);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(communityProvider, (_, _) => _valid());
    ref.listen(repositoryProvider, (_, _) => _valid());
    final prompt = card;
    if (confirmed && prompt != null) {
      return PassAndPlay(
        scenario: prompt,
        optionId: option!,
        connected: true,
        quick: true,
      );
    }
    final choosing = prompt != null;
    return PopScope<void>(
      canPop: !choosing,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && choosing) setState(_clear);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(context.tr('جولة سريعة')),
          automaticallyImplyLeading: false,
          leading: choosing
              ? IconButton(
                  key: const ValueKey('quick-back'),
                  onPressed: () => setState(_clear),
                  tooltip: context.tr('اختار موقف تاني'),
                  icon: const BackButtonIcon(),
                )
              : null,
          actions: [
            IconButton(
              key: const ValueKey('quick-exit'),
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
              constraints: BoxConstraints(maxWidth: choosing ? 548 : 834),
              child: SingleChildScrollView(
                key: ValueKey(prompt?.id ?? 'catalog'),
                padding: const EdgeInsets.all(16),
                child: closed
                    ? Center(child: Text(context.tr('انتهت الجولة')))
                    : prompt == null
                    ? _QuickCards(select: _choose, shuffle: _random)
                    : _Answer(
                        prompt: prompt,
                        option: option,
                        agreed: agreed,
                        choose: (id) => setState(() {
                          if (id != option) agreed = false;
                          option = id;
                        }),
                        consent: (v) => setState(() => agreed = v),
                        confirm: _confirm,
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
