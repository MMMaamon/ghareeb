import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../discovery/matcher.dart';
import '../../identity/avatar.dart';
import '../../l10n/messages.dart';
import '../../navigation/page_actions.dart';
import '../../styles/brand.dart';
import '../controls.dart';
import 'controller.dart';
import 'round.dart';
import 'transcript.dart';

class PracticeRoom extends ConsumerWidget {
  const PracticeRoom({
    super.key,
    required this.name,
    required this.avatar,
    required this.suggestion,
  });
  final String name;
  final int avatar;
  final Suggestion suggestion;

  Future<void> _finish(
    BuildContext context,
    WidgetRef ref,
    PracticeAction action,
  ) async {
    final block = action == PracticeAction.block;
    final yes = await confirmConversationAction(
      context,
      block ? tr('حظر في المحاكاة؟') : tr('تنهي المحادثة التجريبية؟'),
      tr(
        'هنقفل التواصل ونمسح رسائل الجولة. ده مش هيغيّر أي حاجة في شخصيتك أو قائمة الحظر.',
      ),
      block ? tr('تأكيد الحظر') : tr('إنهاء المحادثة'),
    );
    if (yes && context.mounted) ref.read(practiceProvider.notifier).act(action);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final round = ref.watch(practiceProvider);
    final control = ref.read(practiceProvider.notifier);
    final open = round.step == StepInChat.chatting;
    final canSwitch = open || round.step == StepInChat.pending;
    final otherRole = round.side == Side.visitor
        ? name
        : context.tr('صاحب الدعوة');
    final colors = Theme.of(context).colorScheme;
    final compact =
        MediaQuery.sizeOf(context).height -
            MediaQuery.viewInsetsOf(context).bottom <
        430;
    return Dialog(
      insetPadding: const EdgeInsets.all(8),
      clipBehavior: Clip.antiAlias,
      backgroundColor: colors.surface,
      constraints: const BoxConstraints(maxWidth: 560, maxHeight: 720),
      child: Column(
        mainAxisSize: open ? MainAxisSize.max : MainAxisSize.min,
        children: [
          Row(
            children: [
              IconButton(
                key: const ValueKey('practice-exit'),
                tooltip: context.tr('خروج ومسح الجولة'),
                onPressed: () => closePage(context),
                icon: const Icon(Icons.close_rounded),
              ),
              Expanded(
                child: Text(
                  context.tr('محادثة تجريبية'),
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: colors.onSurface,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (canSwitch)
                PopupMenuButton<PracticeAction>(
                  key: const ValueKey('practice-menu'),
                  tooltip: context.tr('أمان المحادثة'),
                  icon: const Icon(Icons.more_vert_rounded),
                  onSelected: (action) => _finish(context, ref, action),
                  itemBuilder: (_) => [
                    if (open)
                      PopupMenuItem(
                        value: PracticeAction.end,
                        child: Text(context.tr('إنهاء المحادثة')),
                      ),
                    PopupMenuItem(
                      value: PracticeAction.block,
                      child: Text(context.tr('حظر في المحاكاة')),
                    ),
                  ],
                ),
            ],
          ),
          if (canSwitch)
            Container(
              constraints: BoxConstraints(minHeight: compact ? 40 : 52),
              color: colors.primaryContainer,
              child: Row(
                children: [
                  const SizedBox(width: 12),
                  if (!compact) ...[
                    if (round.side == Side.visitor)
                      const GhareebMark(width: 32)
                    else
                      PersonaAvatar(index: avatar, size: 32),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Semantics(
                      container: true,
                      header: true,
                      liveRegion: true,
                      child: Text(
                        context.tr('دورك دلوقتي · {0}', [
                          round.side == Side.visitor
                              ? context.tr('صاحب الدعوة')
                              : name,
                        ]),
                        key: const ValueKey('practice-role'),
                        style: TextStyle(
                          color: colors.onPrimaryContainer,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          height: 1.45,
                        ),
                        maxLines: compact ? 1 : 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  if (open || round.side == Side.match)
                    TextButton.icon(
                      key: const ValueKey('practice-switch'),
                      onPressed: () {
                        FocusScope.of(context).unfocus();
                        control.switchSides();
                      },
                      icon: const Icon(Icons.swap_horiz_rounded, size: 20),
                      label: Text(context.tr('بدّل الدور')),
                    )
                  else
                    const SizedBox(height: 54),
                  const SizedBox(width: 6),
                ],
              ),
            ),
          if (open)
            Expanded(
              child: PracticeTranscript(name: name, suggestion: suggestion),
            )
          else
            Flexible(
              child: SingleChildScrollView(
                key: ValueKey((round.step, round.side)),
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!round.closed) ...[
                      Center(
                        child: round.side == Side.match
                            ? const GhareebMark(width: 64)
                            : PersonaAvatar(index: avatar, size: 70),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (round.step == StepInChat.ready) ...[
                      _Heading(context.tr('تبدأ حوار مع {0}؟', [name])),
                      _Hint(
                        context.tr(
                          'في «{0}» اخترتوا نفس التصرّف. لو حابب تكمّل، جرّب تبعت دعوة من غير رسالة.',
                          [suggestion.title],
                        ),
                      ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors.primaryContainer,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            context.tr(
                              'إنت اللي بتلعب الدورين على جهازك. مفيش حد تاني متصل، ومفيش ردود تلقائية. الرسائل والبلاغات هتتمسح بالخروج.',
                            ),
                            style: TextStyle(
                              color: colors.onPrimaryContainer,
                              height: 1.65,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      FilledButton.icon(
                        key: const ValueKey('practice-invite'),
                        onPressed: () => control.act(PracticeAction.invite),
                        icon: const Icon(Icons.mail_outline_rounded),
                        label: Text(context.tr('جرّب إرسال دعوة')),
                      ),
                    ] else if (round.step == StepInChat.pending) ...[
                      if (round.side == Side.visitor) ...[
                        _Heading(context.tr('في انتظار الموافقة')),
                        _Hint(
                          context.tr(
                            'لسه مفيش رسائل. بدّل لدور {0} عشان تختار القبول أو الرفض.',
                            [name],
                          ),
                        ),
                        FilledButton.icon(
                          key: const ValueKey('practice-recipient'),
                          onPressed: control.switchSides,
                          icon: const Icon(Icons.swap_horiz_rounded),
                          label: Text(
                            context.tr('جرّب دور {0}', [otherRole]),
                            textAlign: TextAlign.center,
                          ),
                        ),
                        TextButton(
                          key: const ValueKey('practice-withdraw'),
                          onPressed: () => control.act(PracticeAction.withdraw),
                          child: Text(context.tr('سحب الدعوة')),
                        ),
                      ] else ...[
                        _Heading(context.tr('وصلتك دعوة للكلام')),
                        _Hint(
                          context.tr(
                            'اتفقتوا في «{0}» و«{1}». قبولك هيفتح الرسائل للطرفين. تقدر ترفض من غير ما تذكر السبب.',
                            [suggestion.title, suggestion.alsoAgreed],
                          ),
                        ),
                        FilledButton(
                          key: const ValueKey('practice-accept'),
                          onPressed: () => control.act(PracticeAction.accept),
                          child: Text(context.tr('قبول الدعوة')),
                        ),
                        TextButton(
                          key: const ValueKey('practice-decline'),
                          onPressed: () => control.act(PracticeAction.decline),
                          child: Text(context.tr('رفض الدعوة')),
                        ),
                      ],
                      const Divider(),
                      TextButton(
                        key: const ValueKey('practice-hide'),
                        onPressed: () => control.act(PracticeAction.hide),
                        child: Text(context.tr('إيقاف الظهور في المحاكاة')),
                      ),
                    ] else ...[
                      Icon(
                        Icons.lock_outline_rounded,
                        color: colors.primary,
                        size: 44,
                      ),
                      const SizedBox(height: 16),
                      _Heading(switch (round.step) {
                        StepInChat.declined => context.tr('اترفضت الدعوة'),
                        StepInChat.withdrawn => context.tr('اتسحبت الدعوة'),
                        StepInChat.hidden => context.tr(
                          'إيقاف الظهور ألغى الدعوة',
                        ),
                        StepInChat.blocked => context.tr(
                          'اتوقف التواصل بالحظر',
                        ),
                        _ => context.tr('انتهت المحادثة'),
                      }),
                      _Hint(
                        context.tr(
                          'التواصل انتهى ومفيش دعوة تانية في الجولة دي. إعدادات شخصيتك الحقيقية زي ما هي.',
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    OutlinedButton(
                      key: const ValueKey('practice-finish'),
                      onPressed: () => closePage(context),
                      child: Text(context.tr('خروج ومسح الجولة')),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    liveRegion: true,
    child: Text(
      title,
      textAlign: TextAlign.center,
      style: const TextStyle(
        fontWeight: FontWeight.bold,
        fontSize: 20,
        height: 1.55,
      ),
    ),
  );
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10, bottom: 22),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: TextStyle(
        height: 1.7,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    ),
  );
}
