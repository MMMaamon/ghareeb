import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show GoTrueClient;

import '../community/state.dart';
import '../data/repository.dart';
import '../ghareeb_app.dart';
import '../l10n/messages.dart';
import '../live/entry.dart';
import '../privacy/guest_session.dart';
import '../privacy/session_mode.dart';
import '../relay/relay.dart';
import '../sharing/quick_round.dart';
import '../styles/rooftops.dart';
import '../translation/translate_button.dart';
import '../widgets/common/inline_status.dart';
import 'avatar.dart';
import 'character_line.dart';
import 'display_alias.dart';
import 'intro.dart';
import 'phone.dart';

class Welcome extends ConsumerWidget {
  const Welcome({super.key, this.login});
  final GoTrueClient? login;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final demo = ref.watch(repositoryProvider).demo;
    return WelcomeFrame(
      demo: demo,
      child: login == null ? _CreatePersona(demo: demo) : PhoneLogin(login!),
    );
  }
}

class WelcomeFrame extends StatelessWidget {
  const WelcomeFrame({
    super.key,
    required this.demo,
    required this.child,
    this.question = true,
    this.taste,
  });
  final Widget child;
  final bool demo, question;

  /// What the place looks like inside, in place of the sample question.
  final Widget? taste;
  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final large =
        width >= 860 && MediaQuery.textScalerOf(context).scale(16) <= 20;
    final c = Theme.of(context).colorScheme;
    final form = Padding(
      padding: EdgeInsets.symmetric(
        horizontal: large ? (width < 1010 ? 28 : 48) : (width < 360 ? 18 : 24),
        vertical: large ? 32 : 18,
      ),
      child: child,
    );
    final intro = WelcomeIntro(
      demo: demo,
      compact: !large,
      question: question,
      taste: taste,
    );
    final framed = large || width >= 580;
    return Scaffold(
      backgroundColor: framed ? null : c.surface,
      body: SafeArea(
        child: Align(
          alignment: framed ? Alignment.center : Alignment.topCenter,
          child: SingleChildScrollView(
            padding: EdgeInsets.all(framed ? 22 : 0),
            child: Container(
              constraints: BoxConstraints(maxWidth: large ? 1112 : 538),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(framed ? 34 : 0),
                boxShadow: [
                  if (framed)
                    const BoxShadow(
                      color: Color(0x18352866),
                      blurRadius: 52,
                      offset: Offset(0, 18),
                    ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: large
                  ? Stack(
                      children: [
                        const Positioned.fill(
                          child: FractionallySizedBox(
                            alignment: AlignmentDirectional.centerStart,
                            widthFactor: .49,
                            child: ColoredBox(
                              color: Rooftops.sky,
                              child: Align(
                                alignment: Alignment.bottomCenter,
                                child: AspectRatio(
                                  aspectRatio: 3 / 2,
                                  child: Rooftops(portrait: true),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 49,
                              child: Column(
                                children: [
                                  intro,
                                  // Keep the faces clear even if the localized
                                  // example grows beyond the form's height.
                                  const AspectRatio(aspectRatio: 2.2),
                                ],
                              ),
                            ),
                            Expanded(
                              flex: 51,
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minHeight: 650,
                                ),
                                child: Center(child: form),
                              ),
                            ),
                          ],
                        ),
                      ],
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ColoredBox(color: Rooftops.sky, child: intro),
                        form,
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

String? birthValue(String input) {
  final value = latinDigits(input).replaceAll(RegExp(r'[ /.-]'), '');
  if (!RegExp(r'^\d{8}$').hasMatch(value)) return null;
  final day = int.parse(value.substring(0, 2)),
      month = int.parse(value.substring(2, 4)),
      year = int.parse(value.substring(4));
  final date = DateTime.utc(year, month, day);
  if (date.day != day ||
      date.month != month ||
      date.year != year ||
      year < 1900 ||
      date.isAfter(DateTime.now().toUtc())) {
    return null;
  }
  return date.toIso8601String().substring(0, 10);
}

class _CreatePersona extends ConsumerStatefulWidget {
  const _CreatePersona({required this.demo});
  final bool demo;
  @override
  ConsumerState<_CreatePersona> createState() => _CreatePersonaState();
}

class _CreatePersonaState extends ConsumerState<_CreatePersona> {
  final birthday = TextEditingController();
  int avatar = 0;
  bool busy = false;
  String? error;
  @override
  void dispose() {
    birthday.dispose();
    super.dispose();
  }

  Future<void> enter() async {
    if (busy) return;
    final birth = birthValue(birthday.text);
    if (birth == null) {
      setState(() => error = tr('اكتب يوم وشهر وسنة الميلاد، مثل 15/04/1995.'));
      return;
    }
    final date = DateTime.parse(birth);
    if (DateTime.utc(
      date.year + 18,
      date.month,
      date.day,
    ).isAfter(DateTime.now().toUtc())) {
      setState(() => error = errorText(const CommunityError('gh_age')));
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await ref.read(communityProvider.notifier).join(avatar, birth);
    } catch (e) {
      if (mounted) setState(() => error = errorText(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final compact = MediaQuery.sizeOf(context).width < 580;
    final session = ref.watch(sessionControlsProvider);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          children: [
            Semantics(
              header: true,
              child: Text(
                context.tr('اختار رسمة غريب'),
                style: TextStyle(
                  fontSize: compact ? 22 : 27,
                  fontWeight: FontWeight.bold,
                  height: 1.45,
                ),
              ),
            ),
            Semantics(
              liveRegion: true,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: c.primary.withValues(alpha: .09),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 3,
                  ),
                  child: Text(
                    context.tr(neutralAliases[avatar]),
                    key: const ValueKey('selected-alias'),
                    style: TextStyle(
                      color: c.primary,
                      fontSize: 16,
                      height: 1.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          context.tr('لقبك المرقّم ورسمتك ثابتين. ردودك بتحكي عنك.'),
          style: TextStyle(
            color: c.onSurfaceVariant,
            fontSize: 14,
            height: 1.6,
          ),
        ),
        SizedBox(height: compact ? 7 : 14),
        for (var row = 0; row < 2; row++)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                for (var i = row * 4; i < row * 4 + 4; i++)
                  Expanded(
                    child: Center(
                      child: _CharacterChoice(
                        index: i,
                        selected: avatar == i,
                        size: compact
                            ? (MediaQuery.sizeOf(context).width < 360 ? 62 : 70)
                            : 86,
                        onTap: busy ? null : () => setState(() => avatar = i),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 2),
        CharacterLine(
          index: avatar,
          compact: compact && MediaQuery.sizeOf(context).height < 930,
        ),
        SizedBox(height: compact ? 8 : 16),
        Row(
          children: [
            Expanded(
              child: Text(
                context.tr('تاريخ الميلاد'),
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              Icons.lock_outline_rounded,
              size: 16,
              color: c.onSurfaceVariant,
            ),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                context.tr('للبالغين فقط ١٨+'),
                style: TextStyle(fontSize: 13, color: c.onSurfaceVariant),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Semantics(
          label: context.tr('تاريخ الميلاد'),
          child: TextField(
            key: const ValueKey('birth'),
            controller: birthday,
            keyboardType: TextInputType.number,
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.center,
            enabled: !busy,
            style: const TextStyle(fontSize: 17, letterSpacing: 1.2),
            inputFormatters: [
              TextInputFormatter.withFunction((old, next) {
                if (next.text.length < old.text.length) return next;
                final digits = latinDigits(
                  next.text,
                ).replaceAll(RegExp('[^0-9]'), '');
                if (digits.length > 8) return old;
                final text = StringBuffer();
                for (var i = 0; i < digits.length; i++) {
                  if (i == 2 || i == 4) text.write('/');
                  text.write(digits[i]);
                }
                return TextEditingValue(
                  text: text.toString(),
                  selection: TextSelection.collapsed(offset: text.length),
                );
              }),
            ],
            onChanged: (_) {
              if (error != null) setState(() => error = null);
            },
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => enter(),
            decoration: const InputDecoration(
              hintText: 'DD/MM/YYYY',
              prefixIcon: Icon(Icons.calendar_today_outlined, size: 20),
              suffixIcon: SizedBox(width: 48),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          widget.demo
              ? context.tr('اكتب تاريخ افتراضي للتجربة. مش بنحفظ التاريخ.')
              : context.tr('بنراجع السن من غير ما نخزّن تاريخ ميلادك.'),
          style: TextStyle(
            color: c.onSurfaceVariant,
            height: 1.6,
            fontSize: 13,
          ),
        ),
        if (error != null) ...[
          const SizedBox(height: 12),
          InlineStatus(error!, error: true),
        ],
        SizedBox(height: compact ? 9 : 14),
        FilledButton(
          key: const ValueKey('enter'),
          onPressed: busy ? null : enter,
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
          child: Text(
            busy
                ? context.tr('لحظة من فضلك…')
                : widget.demo
                ? context.tr('جرّب غريب')
                : context.tr('تأكيد الشخصية ودخول غريب'),
            style: const TextStyle(fontSize: 17),
          ),
        ),
        const SizedBox(height: 12),
        if (widget.demo)
          Text(
            GuestSession.active(context)
                ? context.tr(
                    'جلسة ضيف بشخصيات خيالية. إخفاء الصفحة أو تحديثها أو ١٠ دقايق من غير استخدام بيمسحوا الجلسة.',
                  )
                : session?.temporary == true
                ? context.tr(
                    'جلسة مؤقتة بشخصيات خيالية. كل اختياراتك بتتمسح عند الإنهاء أو تحديث الصفحة.',
                  )
                : context.tr('التجربة على جهازك بس، وكل الشخصيات خيالية.'),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: c.onSurfaceVariant),
          )
        else
          const Center(child: LogoutButton()),
        if (widget.demo && session != null && !session.trialOnly)
          SessionButton(disabled: busy),
        if (!busy) ...[
          const SizedBox(height: 8),
          Divider(color: c.outlineVariant),
          const SizedBox(height: 4),
          if (widget.demo && liveEnabled) const LiveJoin(),
          TextButtonTheme(
            data: TextButtonThemeData(
              style: TextButton.styleFrom(
                foregroundColor: c.onSurfaceVariant,
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 10,
                ),
                minimumSize: const Size(48, 48),
              ),
            ),
            child: Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 4,
              children: [
                if (widget.demo && quickRoundEnabled)
                  OutlinedButtonTheme(
                    data: OutlinedButtonThemeData(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: c.onSurfaceVariant,
                        side: BorderSide.none,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 10,
                        ),
                        minimumSize: const Size(48, 48),
                      ),
                    ),
                    child: const QuickRoundButton(),
                  ),
                if (widget.demo && relayEnabled) const ReceiveCardButton(),
                TextButton.icon(
                  key: const ValueKey('translate-write'),
                  onPressed: () => showTranslator(context),
                  icon: const Icon(Icons.translate_rounded, size: 20),
                  label: Text(context.tr('ترجمة نص')),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _CharacterChoice extends StatelessWidget {
  const _CharacterChoice({
    required this.index,
    required this.selected,
    required this.size,
    required this.onTap,
  });
  final int index;
  final bool selected;
  final double size;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final label = context.tr(neutralAliases[index]);
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 190);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: InkWell(
          key: ValueKey('face-$index'),
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox.square(
            dimension: size,
            child: Stack(
              fit: StackFit.expand,
              children: [
                AnimatedContainer(
                  duration: duration,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: c.primary.withValues(alpha: selected ? .09 : 0),
                    border: Border.all(
                      color: selected ? c.primary : Colors.transparent,
                      width: 2,
                    ),
                  ),
                  padding: const EdgeInsets.all(4),
                  child: AnimatedScale(
                    duration: duration,
                    curve: Curves.easeOutBack,
                    scale: selected ? 1 : .91,
                    child: ExcludeSemantics(child: PersonaAvatar(index: index)),
                  ),
                ),
                if (selected)
                  PositionedDirectional(
                    end: 0,
                    bottom: 0,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: c.primary,
                        shape: BoxShape.circle,
                        border: Border.all(color: c.surface, width: 1.5),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(3),
                        child: Icon(
                          Icons.check_rounded,
                          color: c.onPrimary,
                          size: 14,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
