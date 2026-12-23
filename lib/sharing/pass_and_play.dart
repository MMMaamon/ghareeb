import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/messages.dart';
import '../live/entry.dart';
import '../navigation/page_actions.dart';
import '../relay/after_round.dart';
import '../relay/relay.dart';
import '../scenarios/scenario.dart';
import '../styles/brand.dart';

enum _Step { preview, guess, result, returned }

/// A single, opaque route avoids exposing the journal behind a dialog. Back
/// during a handoff clears the game; only an explicit return exits this page.
/// This is a social handoff on a trusted device, not an authentication lock.
class PassAndPlay extends StatefulWidget {
  const PassAndPlay({
    super.key,
    required this.scenario,
    required this.optionId,
    required this.connected,
    this.quick = false,
  });

  final Scenario scenario;
  final String optionId;
  final bool connected, quick;

  @override
  State<PassAndPlay> createState() => _PassAndPlayState();
}

class _PassAndPlayState extends State<PassAndPlay> with WidgetsBindingObserver {
  static const duration = Duration(minutes: 2);
  _Step step = _Step.preview;
  bool consent = false;
  String? guess;
  String? copyStatus;
  String ending = tr('انتهت الجولة');
  Timer? timer;
  DateTime? deadline;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didUpdateWidget(PassAndPlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.connected) _clear(tr('اتغيّرت الجلسة'));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if ((state == AppLifecycleState.hidden ||
            state == AppLifecycleState.paused) &&
        (step == _Step.guess || step == _Step.result)) {
      _finish();
    } else if (state == AppLifecycleState.resumed && _expired) {
      _expire();
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _clear(String title) {
    timer?.cancel();
    deadline = null;
    guess = null;
    consent = false;
    step = _Step.returned;
    ending = title;
  }

  void _finish() => setState(() => _clear(tr('انتهت الجولة')));

  void _expire() => setState(() => _clear(tr('انتهى وقت البطاقة')));

  bool get _expired => deadline != null && !DateTime.now().isBefore(deadline!);

  Future<void> _copy() async {
    final text = tr('غريب · تفتكر عارفني؟\n{0}', [widget.scenario.question]);
    String result;
    try {
      await Clipboard.setData(ClipboardData(text: text));
      result = tr('اتنسخ السؤال بس.');
    } catch (_) {
      result = tr('تعذّر النسخ. تقدر تحدّد السؤال وتنسخه بنفسك.');
    }
    if (mounted && step == _Step.preview) setState(() => copyStatus = result);
  }

  void _start() {
    if (!consent || !widget.connected || step != _Step.preview) return;
    deadline = DateTime.now().add(duration);
    timer = Timer(duration, _expire);
    setState(() => step = _Step.guess);
  }

  void _confirm() {
    if (_expired) return _expire();
    if (!consent || !widget.connected || step != _Step.guess || guess == null) {
      return;
    }
    setState(() => step = _Step.result);
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final prompt = widget.scenario;
    final preview = step == _Step.preview;
    final returned = step == _Step.returned;
    return PopScope<void>(
      canPop: preview,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !returned) _finish();
      },
      child: ScaffoldMessenger(
        child: Scaffold(
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                key: ValueKey(step),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 20,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Paper(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 12,
                      children: [
                        const Center(child: Wordmark()),
                        Semantics(
                          header: true,
                          liveRegion: true,
                          child: Text(
                            returned ? ending : context.tr('تفتكر عارفني؟'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 23,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        if (returned) ...[
                          Icon(
                            Icons.phonelink_lock_rounded,
                            size: 48,
                            color: c.primary,
                          ),
                          Text(
                            context.tr('رجّع الجهاز لصاحبه قبل ما يفتح غريب.'),
                            textAlign: TextAlign.center,
                          ),
                          FilledButton(
                            key: const ValueKey('challenge-return'),
                            onPressed: () => closePage(context),
                            child: Text(context.tr('الجهاز رجع ليّ')),
                          ),
                        ] else ...[
                          if (preview || step == _Step.guess)
                            Paper(
                              color: c.primaryContainer,
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                spacing: 8,
                                children: [
                                  Text(
                                    preview
                                        ? context.tr('معاينة البطاقة')
                                        : context.tr(
                                            'خمّن اختياري · محاولة واحدة',
                                          ),
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: c.onPrimaryContainer,
                                    ),
                                  ),
                                  if (preview)
                                    SelectableText(
                                      prompt.question,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleMedium,
                                    )
                                  else
                                    Text(
                                      prompt.question,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleMedium,
                                    ),
                                ],
                              ),
                            ),
                          if (preview) ...[
                            if (liveEnabled && widget.connected)
                              LiveHost(
                                quick: widget.quick,
                                question: prompt,
                                option: widget.optionId,
                              ),
                            if (relayEnabled && widget.connected)
                              PlayOnTwoDevices(
                                quick: widget.quick,
                                question: prompt,
                                option: widget.optionId,
                              ),
                            OutlinedButton.icon(
                              key: const ValueKey('challenge-copy'),
                              onPressed: _copy,
                              icon: const Icon(Icons.copy_rounded, size: 20),
                              label: Text(context.tr('انسخ السؤال بس')),
                            ),
                            if (copyStatus != null)
                              Semantics(
                                liveRegion: true,
                                child: Text(copyStatus!),
                              ),
                            Text(
                              context.tr(
                                'جولة على الجهاز ده لمدة دقيقتين. جرّبها مع شخص بالغ بتثق فيه وإنت معاه. مفيش رابط ولا حفظ للتخمين.',
                              ),
                              style: TextStyle(color: c.onSurfaceVariant),
                            ),
                            CheckboxListTile(
                              key: const ValueKey('challenge-consent'),
                              contentPadding: EdgeInsets.zero,
                              controlAffinity: ListTileControlAffinity.leading,
                              value: consent,
                              onChanged: (v) =>
                                  setState(() => consent = v == true),
                              title: Text(
                                context.tr(
                                  'أسمح بإظهار اختياري بس بعد التخمين، من غير اسمي أو السبب.',
                                ),
                              ),
                            ),
                            FilledButton(
                              key: const ValueKey('challenge-start'),
                              onPressed: consent ? _start : null,
                              child: Text(context.tr('ابدأ وسلّم الجهاز')),
                            ),
                            TextButton(
                              onPressed: () => closePage(context),
                              child: Text(context.tr('إلغاء')),
                            ),
                          ] else if (step == _Step.guess) ...[
                            for (final option in prompt.options.entries)
                              if (option.key != 'other')
                                Semantics(
                                  selected: guess == option.key,
                                  child: OutlinedButton(
                                    key: ValueKey('guess-${option.key}'),
                                    style: OutlinedButton.styleFrom(
                                      alignment:
                                          AlignmentDirectional.centerStart,
                                      backgroundColor: guess == option.key
                                          ? c.primaryContainer
                                          : c.surface,
                                      side: BorderSide(
                                        color: guess == option.key
                                            ? c.primary
                                            : c.outlineVariant,
                                      ),
                                      padding: const EdgeInsets.all(12),
                                    ),
                                    onPressed: () {
                                      if (_expired) return _expire();
                                      if (step == _Step.guess) {
                                        setState(() => guess = option.key);
                                      }
                                    },
                                    child: Row(
                                      children: [
                                        Icon(
                                          guess == option.key
                                              ? Icons.radio_button_checked
                                              : Icons.radio_button_off,
                                          size: 20,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(child: Text(option.value)),
                                      ],
                                    ),
                                  ),
                                ),
                            FilledButton(
                              key: const ValueKey('challenge-confirm'),
                              onPressed: guess == null ? null : _confirm,
                              child: Text(context.tr('ثبّت تخمينك')),
                            ),
                            TextButton(
                              key: const ValueKey('challenge-cancel'),
                              onPressed: _finish,
                              child: Text(context.tr('إلغاء البطاقة')),
                            ),
                          ] else ...[
                            Text(
                              guess == widget.optionId
                                  ? context.tr('عرفت اختياري!')
                                  : context.tr('فكّرنا بطريقتين مختلفتين'),
                              style: TextStyle(
                                color: c.primary,
                                fontWeight: FontWeight.bold,
                                fontSize: 18,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            Paper(
                              color: c.primaryContainer,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    context.tr('اختياري'),
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(prompt.options[widget.optionId]!),
                                  if (guess != widget.optionId) ...[
                                    const SizedBox(height: 12),
                                    Text(
                                      context.tr('تخمينك'),
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Text(prompt.options[guess]!),
                                  ],
                                ],
                              ),
                            ),
                            AfterRound(
                              scenario: prompt,
                              matched: guess == widget.optionId,
                            ),
                            FilledButton(
                              onPressed: _finish,
                              child: Text(context.tr('إخفاء النتيجة')),
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
