import 'package:flutter/material.dart';

import '../l10n/messages.dart';
import 'character_image.dart'
    if (dart.library.js_interop) 'character_image_web.dart';
import 'display_alias.dart';
import 'look.dart';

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

  @override
  Widget build(BuildContext context) {
    final look = Look.of(index);
    final id = look.figure;
    final sky = Look.colors[look.shownSky];
    // In a reply the eyes need a few more pixels. Crop only the edges of
    // the hem, keeping the face in the upper half of the circle.
    final compact = size <= 36;
    final scale = switch ((compact, look.tall)) {
      (true, false) => 1.10,
      (true, true) => .92,
      (false, false) => .92,
      (false, true) => .8,
    };
    final place = look.tall
        ? const Alignment(0, .8)
        : compact
        ? const Alignment(0, -.46)
        : Alignment.center;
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
          child: _behind(
            look,
            FractionallySizedBox(
              widthFactor: scale,
              heightFactor: scale,
              alignment: place,
              child: _worn(
                look,
                Image(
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
        ),
      ),
    );
  }

  // An undesigned ghost keeps exactly the widgets it always had.
  static Widget _behind(Look look, Widget figure) => look.scene == 0
      ? figure
      : CustomPaint(painter: ScenePainter(look.scene), child: figure);

  static Widget _worn(Look look, Widget image) => look.item == 0
      ? image
      : AspectRatio(
          aspectRatio: 1,
          child: CustomPaint(
            foregroundPainter: ItemPainter(look.item, look.figure),
            child: image,
          ),
        );
}
