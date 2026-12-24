import 'package:flutter/material.dart';

import '../l10n/language_picker.dart';
import '../l10n/messages.dart';
import '../navigation/page_actions.dart';
import '../styles/brand.dart';
import '../styles/rooftops.dart';
import 'character_scene.dart';

part 'intro_preview.dart';
part 'intro_perspective.dart';
part 'intro_portrait.dart';

class WelcomeIntro extends StatelessWidget {
  const WelcomeIntro({
    super.key,
    required this.demo,
    required this.compact,
    this.question = true,
    this.taste,
  });
  final bool compact, demo;

  /// The sample question. Left out when the page already asks one.
  final bool question;

  /// Takes the place of the sample question.
  final Widget? taste;

  @override
  Widget build(BuildContext context) {
    final small = MediaQuery.sizeOf(context).width < 370;
    final showScene =
        compact && MediaQuery.textScalerOf(context).scale(16) < 19;
    final side = compact ? (small ? 16.0 : 20.0) : 32.0;
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            const Wordmark(light: true),
            const LanguageButton(light: true),
            if (!compact) _DemoTag(demo),
          ],
        ),
        SizedBox(height: compact ? 4 : 28),
        FractionallySizedBox(
          widthFactor: showScene ? .64 : 1,
          alignment: AlignmentDirectional.centerStart,
          child: Semantics(
            header: true,
            child: Text.rich(
              TextSpan(
                text: context.tr('خلّي طبعك '),
                children: [
                  TextSpan(
                    text: context.tr('يبان.'),
                    style: const TextStyle(color: Rooftops.light),
                  ),
                ],
              ),
              style: TextStyle(
                height: 1.4,
                fontWeight: FontWeight.bold,
                color: Colors.white,
                fontSize: compact ? (small ? 22 : 26) : 40,
              ),
            ),
          ),
        ),
        if (compact) ...[
          const SizedBox(height: 4),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: _DemoTag(demo),
          ),
        ],
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Stack(
          children: [
            if (showScene)
              PositionedDirectional(
                end: 0,
                bottom: 0,
                // Leave the space above the two faces for the language menu.
                width: small ? 136 : 148,
                child: const AspectRatio(
                  aspectRatio: 1.5,
                  child: DecoratedBox(
                    position: DecorationPosition.foreground,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [.74, 1],
                        colors: [Color(0x001d075a), Rooftops.sky],
                      ),
                    ),
                    child: Rooftops(),
                  ),
                ),
              ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                side,
                compact ? 7 : 26,
                side,
                compact ? 4 : 8,
              ),
              child: heading,
            ),
          ],
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            side,
            compact ? 4 : 0,
            side,
            compact ? 0 : 18,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                context.tr(
                  'هنا بنعرف بعض من مواقفنا، من غير اسم حقيقي أو صورة أو سؤال عن النوع.',
                ),
                style: TextStyle(
                  color: const Color(0xfff1edff),
                  fontSize: compact ? 15 : 18,
                  height: 1.55,
                ),
              ),
              SizedBox(height: compact ? 8 : 22),
              if (question && taste != null)
                Padding(
                  padding: EdgeInsets.only(bottom: compact ? 16 : 0),
                  child: taste,
                )
              else if (question) ...[
                const _Example(),
                const _PortraitButton(),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Curated copy only. The preview cannot read the daily prompt, community,
/// answers, profile or session. Nothing is saved or sent.
class _Example extends StatelessWidget {
  const _Example();

  static const question = 'حد حاول يتكلّم مرتين والكل قاطعه. تعمل إيه؟';

  void _open(BuildContext context, [_Voice? voice]) {
    showPageDialog<void>(
      context: context,
      builder: (_) => _Preview(initialVoice: voice),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xdd351c75),
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              button: true,
              child: InkWell(
                key: const ValueKey('identity-preview'),
                borderRadius: BorderRadius.circular(10),
                onTap: () => _open(context),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(4, 5, 4, 7),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr(question),
                        style: const TextStyle(
                          fontSize: 16,
                          height: 1.5,
                          color: Colors.white,
                        ),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              context.tr('أنهي ردّ أقرب لك؟'),
                              style: const TextStyle(
                                color: Rooftops.light,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                height: 1.5,
                              ),
                            ),
                          ),
                          const Icon(
                            Icons.arrow_forward_rounded,
                            color: Rooftops.light,
                            size: 21,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            _FirstReplies(onPick: (voice) => _open(context, voice)),
          ],
        ),
      ),
    );
  }
}

class _FirstReplies extends StatelessWidget {
  const _FirstReplies({required this.onPick});
  final ValueChanged<_Voice> onPick;

  @override
  Widget build(BuildContext context) {
    final stack = MediaQuery.textScalerOf(context).scale(14) > 17;
    final style = TextButton.styleFrom(
      minimumSize: const Size(48, 48),
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
      foregroundColor: Colors.white,
      backgroundColor: const Color(0xff50368e),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
    );
    final replies = [
      for (final voice in _Voice.values)
        TextButton(
          key: ValueKey('first-reply-${voice.name}'),
          onPressed: () => onPick(voice),
          style: style,
          child: Text(voice.excerpt(context), textAlign: TextAlign.center),
        ),
    ];
    if (stack) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: replies,
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [for (final reply in replies) Expanded(child: reply)],
      ),
    );
  }
}

class _DemoTag extends StatelessWidget {
  const _DemoTag(this.demo);
  final bool demo;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(
        demo ? Icons.devices_rounded : Icons.shield_outlined,
        size: 16,
        color: Rooftops.light,
      ),
      const SizedBox(width: 7),
      Flexible(
        child: Text(
          demo ? context.tr('تجربة محلية') : context.tr('للبالغين ١٨+'),
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w500,
            fontSize: 13,
            height: 1.5,
          ),
        ),
      ),
    ],
  );
}
