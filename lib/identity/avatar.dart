import 'package:flutter/material.dart';

import '../l10n/messages.dart';
import 'character_image.dart'
    if (dart.library.js_interop) 'character_image_web.dart';
import 'display_alias.dart';

/// The saved index identifies the artwork. A drawing never implies a trait,
/// score or mood, and a member can change it without changing their alias.
class PersonaAvatar extends StatelessWidget {
  const PersonaAvatar({super.key, required this.index, this.size = 48});

  final int index;
  final double size;

  static String characterAsset(int index) =>
      'branding/characters/face-${index % neutralAliases.length}.webp';

  @override
  Widget build(BuildContext context) {
    final label = context.tr(neutralAliases[index % neutralAliases.length]);
    return Semantics(
      image: true,
      label: label,
      child: CharacterPose(index: index, size: size, fallback: label),
    );
  }
}

/// The same eight illustrations are used inside anonymous prompts. Callers
/// supply the accessible name of the gesture, independently of the alias.
class CharacterPose extends StatelessWidget {
  const CharacterPose({
    super.key,
    required this.index,
    required this.size,
    required this.fallback,
  });
  final int index;
  final double size;
  final String fallback;

  // All figures stay white against evening skies. Keep the stored slot
  // order even when the on-screen grid is displayed right to left.
  static const _skies = <(Color, Color)>[
    (Color(0xff8062c4), Color(0xff35215d)),
    (Color(0xff608ad2), Color(0xff253961)),
    (Color(0xffb279b3), Color(0xff522c60)),
    (Color(0xffd4816c), Color(0xff74394e)),
    (Color(0xff53a5a4), Color(0xff154458)),
    (Color(0xff799b84), Color(0xff254745)),
    (Color(0xffc8748e), Color(0xff672944)),
    (Color(0xff7f81bb), Color(0xff292c53)),
  ];

  @override
  Widget build(BuildContext context) {
    assert(_skies.length == neutralAliases.length);
    final id = index % neutralAliases.length;
    final sky = _skies[id];
    // In a reply the eyes need a few more pixels. Crop only the edges of
    // the hem, keeping the face in the upper half of the circle.
    final compact = size <= 36;
    final scale = compact ? 1.10 : .92;
    return SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            center: const Alignment(-.24, -.45),
            radius: .82,
            colors: [sky.$1, sky.$2],
          ),
        ),
        child: ClipOval(
          child: FractionallySizedBox(
            widthFactor: scale,
            heightFactor: scale,
            alignment: compact ? const Alignment(0, -.46) : Alignment.center,
            child: Image(
              image: characterImage(PersonaAvatar.characterAsset(id)),
              fit: BoxFit.contain,
              filterQuality: FilterQuality.medium,
              excludeFromSemantics: true,
              errorBuilder: (_, _, _) => ExcludeSemantics(
                child: Center(
                  child: FractionallySizedBox(
                    widthFactor: .65,
                    heightFactor: .65,
                    child: FittedBox(
                      child: Text(
                        fallback.characters.firstOrNull ?? '…',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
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
