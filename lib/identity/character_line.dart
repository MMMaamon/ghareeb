import 'package:flutter/material.dart';

import '../l10n/messages.dart';
import 'avatar.dart';
import 'display_alias.dart';

/// A fictional line shown only while choosing a portrait. Never include it
/// in a public name, reply, biography, profile payload or match suggestion.
class CharacterLine extends StatelessWidget {
  const CharacterLine({
    super.key,
    required this.index,
    this.showAlias = false,
    this.compact = false,
  });

  final bool showAlias;
  // On a short guest sign-up form the selected portrait is already visible
  // immediately above this line. Keep space for the entry action.
  final bool compact;

  final int index;

  // Persisted character order. Only the scene changes, not the member ID.
  static const examples = [
    'شفت مجهودك، وفرحت لك.',
    'افتكرت كلامنا. إيه الأخبار؟',
    'لسه ما سمعناش رأيك.',
    'أهلاً، فيه مكان جنبنا.',
    'أسمعك بس ولا نفكّر سوا؟',
    'نجرّب أول خطوة سوا؟',
    'حقك عليّا، قاطعتك. أنا بسمعك.',
    'يمكن فهمت غلط. قصدك إيه؟',
  ];

  @override
  Widget build(BuildContext context) {
    assert(examples.length == neutralAliases.length);
    final c = Theme.of(context).colorScheme;
    final line = context.tr(examples[index % examples.length]);
    final label = context.tr('جملة من غريب');
    final small =
        MediaQuery.sizeOf(context).width < 360 ||
        MediaQuery.textScalerOf(context).scale(15) > 18;
    final alias = showAlias
        ? context.tr(neutralAliases[index % neutralAliases.length])
        : null;
    final motion = !MediaQuery.disableAnimationsOf(context);
    return Semantics(
      key: const ValueKey('character-sample'),
      liveRegion: true,
      excludeSemantics: true,
      label: [if (alias != null) alias, label, line].join('. '),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: AlignmentDirectional.centerStart,
            end: AlignmentDirectional.centerEnd,
            colors: [
              c.primary.withValues(alpha: .12),
              c.primary.withValues(alpha: .045),
            ],
          ),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: 12,
            vertical: compact ? 6 : 10,
          ),
          child: compact
              ? Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 10,
                  runSpacing: 2,
                  children: [
                    Text(
                      small ? context.tr('مثال') : label,
                      style: TextStyle(
                        color: c.primary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      line,
                      key: const ValueKey('character-line'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: c.onSurface,
                        fontSize: 15,
                        height: 1.6,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                )
              : Row(
                  children: [
                    AnimatedSwitcher(
                      duration: motion
                          ? const Duration(milliseconds: 165)
                          : Duration.zero,
                      switchInCurve: Curves.easeOutCubic,
                      transitionBuilder: _reveal,
                      child: CharacterPose(
                        key: ValueKey('character-preview-$index'),
                        index: index,
                        size: small ? 72 : 90,
                        fallback: alias ?? label,
                      ),
                    ),
                    SizedBox(width: small ? 10 : 15),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Wrap(
                            spacing: 10,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (alias != null)
                                Text(
                                  alias,
                                  style: TextStyle(
                                    color: c.primary,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 17,
                                  ),
                                ),
                              Text(
                                small ? context.tr('مثال') : label,
                                style: TextStyle(
                                  color: c.onSurfaceVariant,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            line,
                            key: const ValueKey('character-line'),
                            style: TextStyle(
                              color: c.onSurface,
                              fontSize: 16,
                              height: 1.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  static Widget _reveal(Widget child, Animation<double> animation) =>
      FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: Tween<double>(begin: .88, end: 1).animate(animation),
          child: child,
        ),
      );
}
