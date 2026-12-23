import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../community/state.dart';
import '../l10n/messages.dart';
import '../navigation/page_actions.dart';
import '../scenarios/catalog.dart';
import '../scenarios/scenario.dart';
import '../styles/brand.dart';

part 'cards.dart';

const pairEnabled = bool.fromEnvironment('GHAREEB_PAIR', defaultValue: true);

class PairButton extends ConsumerWidget {
  const PairButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!pairEnabled || !ref.watch(repositoryProvider).demo) {
      return const SizedBox.shrink();
    }
    final id = ref.watch(
      communityProvider.select((s) => s.asData?.value.me?.id),
    );
    if (id == null) return const SizedBox.shrink();
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        key: const ValueKey('pair-open'),
        onPressed: () =>
            pushPage<void>(context, (_) => _PairPage(owner: id), private: true),
        icon: const Icon(Icons.people_alt_outlined),
        label: Text(context.tr('بينّا إيه؟ · جولة لاتنين')),
      ),
    );
  }
}

enum _Stage { invite, question, handover, together, result, ended }

class _PairPage extends ConsumerStatefulWidget {
  const _PairPage({required this.owner});

  final String owner;

  @override
  ConsumerState<_PairPage> createState() => _PairPageState();
}

/// One opaque route, no browser history per step, and no shared answer store.
/// This handover requires two people who already trust each other.
class _PairPageState extends ConsumerState<_PairPage>
    with WidgetsBindingObserver {
  final _first = <String>[];
  final _second = <String>[];
  _Stage _stage = _Stage.invite;
  bool _guest = false;
  bool _consent = false;
  String? _selected;
  Timer? _timeout;

  List<String> get _answers => _guest ? _second : _first;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _end();
    }
  }

  void _clear() {
    _timeout?.cancel();
    _first.clear();
    _second.clear();
    _selected = null;
    _consent = false;
    _stage = _Stage.ended;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clear();
    super.dispose();
  }

  void _end() {
    if (mounted && _stage != _Stage.ended) setState(_clear);
  }

  void _update(VoidCallback action) {
    if (!mounted || _stage == _Stage.ended) return;
    _timeout?.cancel();
    _timeout = Timer(const Duration(minutes: 5), _end);
    setState(action);
  }

  void _start() {
    if (!_consent || _stage != _Stage.invite) return;
    _update(() {
      _consent = false;
      _stage = _Stage.question;
    });
  }

  void _next() {
    final choice = _selected;
    if (choice == null || _stage != _Stage.question) return;
    _update(() {
      _answers.add(choice);
      _selected = null;
      if (_answers.length == _cards.length) {
        _stage = _guest ? _Stage.together : _Stage.handover;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(communityProvider.select((s) => s.asData?.value.me?.id), (
      _,
      id,
    ) {
      if (id != widget.owner) _end();
    });
    ref.listen(repositoryProvider, (_, repo) {
      if (!repo.demo) _end();
    });
    final ended = _stage == _Stage.ended;
    return PopScope<void>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _end();
      },
      child: ScaffoldMessenger(
        child: Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: false,
            title: Text(context.tr('بينّا إيه؟')),
            actions: [
              if (!ended)
                TextButton.icon(
                  key: const ValueKey('pair-end'),
                  onPressed: _end,
                  icon: const Icon(Icons.close_rounded, size: 18),
                  label: Text(context.tr('إنهاء ومسح')),
                ),
            ],
          ),
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                // Remount the controls, including focus and scroll position, on
                // each turn. Never animate from a previously selected answer.
                key: ValueKey((_stage, _guest, _answers.length)),
                padding: const EdgeInsets.all(12),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 12,
                    children: _content(),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _content() {
    final turn = _guest ? tr('الدور التاني') : tr('الدور الأول');
    switch (_stage) {
      case _Stage.invite:
        return [
          _Banner(
            icon: Icons.people_alt_outlined,
            label: turn,
            title: tr('٣ مواقف، كل واحد يختار لوحده'),
            note: tr(
              'العبوا وإنتوا سوا على جهاز موثوق. كل واحد يجاوب في دوره، وبعدين تشوفوا اختياراتكم سوا من غير أسماء أو درجات.',
            ),
          ),
          Paper(
            padding: const EdgeInsets.all(12),
            child: CheckboxListTile(
              key: const ValueKey('pair-consent'),
              value: _consent,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              onChanged: (v) => _update(() => _consent = v == true),
              title: Text(
                tr(
                  'عمري ١٨ سنة أو أكتر وموافق إن اختياراتي التلاتة تظهر للشخص التاني في آخر الجولة.',
                ),
              ),
            ),
          ),
          FilledButton(
            key: const ValueKey('pair-start'),
            onPressed: _consent ? _start : null,
            child: Text(tr('ابدأ دوري')),
          ),
          Text(
            tr(
              'الجولة على الجهاز ده بس. بتتمسح عند الإنهاء أو لو خرجت من التطبيق أو بعد ٥ دقايق من غير اختيار.',
            ),
            textAlign: TextAlign.center,
          ),
        ];
      case _Stage.question:
        final index = _answers.length;
        return [
          _Prompt(
            index: index,
            turn: turn,
            selected: _selected,
            onSelect: (id) {
              if (_stage == _Stage.question && _answers.length == index) {
                _update(() => _selected = id);
              }
            },
          ),
          FilledButton(
            key: const ValueKey('pair-next'),
            onPressed: _selected == null ? null : _next,
            child: Text(
              index < _cards.length - 1
                  ? tr('الموقف التالي')
                  : tr('تأكيد وإخفاء اختياراتي'),
            ),
          ),
        ];
      case _Stage.handover:
        return [
          _Banner(
            icon: Icons.swap_horiz_rounded,
            label: tr('انتهى الدور الأول'),
            title: tr('سلّم الجهاز للشخص التاني'),
            note: tr(
              'اختياراتك اتخبّت. خلّيه يجاوب على نفس المواقف من غير مساعدة.',
            ),
          ),
          FilledButton(
            key: const ValueKey('pair-handover'),
            onPressed: () => _update(() {
              _guest = true;
              _stage = _Stage.invite;
            }),
            child: Text(tr('استلمت الجهاز')),
          ),
        ];
      case _Stage.together:
        return [
          _Banner(
            icon: Icons.visibility_outlined,
            label: tr('خلصتوا المواقف'),
            title: tr('بصّوا على الشاشة سوا'),
            note: tr(
              'هتشوفوا اختيارات كل واحد في التلات مواقف. لو حد غيّر رأيه، اختاروا «إنهاء ومسح».',
            ),
          ),
          FilledButton(
            key: const ValueKey('pair-reveal'),
            onPressed: () => _update(() => _stage = _Stage.result),
            child: Text(tr('نشوف اختياراتنا')),
          ),
        ];
      case _Stage.result:
        return [
          for (final (i, card) in _cards.indexed)
            _Comparison(card: card, first: _first[i], second: _second[i]),
          FilledButton(
            key: const ValueKey('pair-hide'),
            onPressed: _end,
            child: Text(tr('إخفاء ومسح الاختيارات')),
          ),
        ];
      case _Stage.ended:
        return [
          _Banner(
            icon: Icons.phonelink_lock_rounded,
            label: tr('انتهت الجولة'),
            title: tr('اتمسحت كل الاختيارات'),
            note: tr('رجّع الجهاز لصاحبه قبل فتح غريب.'),
          ),
          FilledButton(
            key: const ValueKey('pair-return'),
            onPressed: () => closePage(context),
            child: Text(tr('الجهاز رجع ليّ')),
          ),
        ];
    }
  }
}
