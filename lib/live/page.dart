import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../community/state.dart';
import '../data/repository.dart';
import '../l10n/messages.dart';
import '../navigation/page_actions.dart';
import '../relay/after_round.dart';
import '../styles/brand.dart';
import 'address.dart';
import 'session.dart';

part 'content.dart';

/// A new page owns exactly one short-lived player and one network client.
class LivePage extends ConsumerStatefulWidget {
  const LivePage({super.key, required this.session});
  final LiveSession session;
  @override
  ConsumerState<LivePage> createState() => _LivePageState();
}

class _LivePageState extends ConsumerState<LivePage>
    with WidgetsBindingObserver {
  LiveSession get game => widget.session;
  final input = TextEditingController();
  late final CommunityRepository repository;
  late final String? owner;
  late final Timer _ticks;
  LiveStep _last = LiveStep.setup;
  String? choice;
  bool consent = false;
  int left = 300;
  DateTime? _deadline;

  @override
  void initState() {
    super.initState();
    repository = ref.read(repositoryProvider);
    owner = ref.read(communityProvider).asData?.value.me?.id;
    WidgetsBinding.instance.addObserver(this);
    game.addListener(_changed);
    _ticks = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  bool _same() {
    final board = ref.read(communityProvider).asData?.value;
    return repository.demo &&
        identical(repository, ref.read(repositoryProvider)) &&
        board != null &&
        board.me?.id == owner;
  }

  bool _check() {
    if (!mounted || !game.active) return false;
    if (!_same()) unawaited(game.end(tr('اتغيّرت الجلسة.')));
    if (_deadline != null && !DateTime.now().isBefore(_deadline!)) {
      unawaited(game.end(tr('انتهى وقت الجولة.')));
    }
    return game.active;
  }

  void _tick() {
    if (!_check() || game.step == LiveStep.setup) return;
    if (left <= 1) {
      unawaited(game.end(tr('انتهى وقت الجولة.')));
      return;
    }
    setState(() => left--);
    unawaited(game.poll());
  }

  void _changed() {
    if (!mounted) return;
    if (_last != game.step) {
      _last = game.step;
      consent = false;
      choice = null;
      input.clear();
      FocusScope.of(context).unfocus();
    }
    if (game.step != LiveStep.setup && game.active) {
      final deadline = DateTime.now().add(Duration(seconds: game.seconds));
      if (_deadline == null || deadline.isBefore(_deadline!)) {
        _deadline = deadline;
      }
      if (game.seconds < left) left = game.seconds;
    }
    if (!game.active) _ticks.cancel();
    setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.paused) {
      unawaited(game.end(tr('اتقفلت الجولة لما خرجت من الصفحة.')));
    } else if (state == AppLifecycleState.resumed) {
      _check();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticks.cancel();
    game.removeListener(_changed);
    game.dispose();
    input.dispose();
    super.dispose();
  }

  void _agree(bool? value) => setState(() => consent = value == true);
  void _pick(String value) => setState(() => choice = value);
  void _leave() {
    unawaited(game.end());
    closePage(context);
  }

  void _send(LiveStep expected) {
    if (!_check() || game.step != expected || game.busy) return;
    FocusScope.of(context).unfocus();
    switch (expected) {
      case LiveStep.setup:
        unawaited(game.start(consent: consent, pin: input.text));
      case LiveStep.choose:
        final pick = game.guess ?? choice;
        if (pick != null) unawaited(game.submitGuess(pick));
      case LiveStep.review:
        unawaited(game.share(consent: consent));
      default:
        return;
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(communityProvider, (_, _) => _check());
    ref.listen(repositoryProvider, (_, _) => _check());
    final step = game.step;
    final c = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(
          context.tr('جولة مباشرة'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (step != LiveStep.setup && game.active)
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                '${left ~/ 60}:${(left % 60).toString().padLeft(2, "0")}',
                style: TextStyle(
                  color: left < 31 ? c.error : c.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          IconButton(
            key: const ValueKey('live-exit'),
            onPressed: _leave,
            icon: const Icon(Icons.close_rounded),
            tooltip: context.tr('إنهاء الجولة'),
          ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 550),
            child: SingleChildScrollView(
              key: ValueKey(step),
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 16,
                children: _content(context, step),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
