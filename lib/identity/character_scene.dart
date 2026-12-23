import 'package:flutter/material.dart';

import 'avatar.dart';
import 'character_image.dart'
    if (dart.library.js_interop) 'character_image_web.dart';

/// A pair of gestures represents the activity as a whole. Neither figure is
/// assigned to a participant. A story never derives a pose from a user's text.
class CharacterScene extends StatelessWidget {
  const CharacterScene.listen({super.key}) : _left = 2, _right = 4;
  const CharacterScene.repair({super.key}) : _left = 6, _right = 7;
  const CharacterScene.invite({super.key}) : _left = 3, _right = 2;
  final int _left, _right;

  Widget _figure(int index) => Image(
    image: characterImage(PersonaAvatar.characterAsset(index)),
    fit: BoxFit.contain,
    filterQuality: FilterQuality.medium,
    excludeFromSemantics: true,
    errorBuilder: (_, _, _) => const SizedBox.shrink(),
  );

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: FittedBox(
        fit: BoxFit.contain,
        child: SizedBox(
          width: 118,
          height: 74,
          child: Stack(
            children: [
              Positioned(
                left: 0,
                top: 5,
                width: 67,
                height: 67,
                child: _figure(_left),
              ),
              Positioned(
                right: 0,
                top: 0,
                width: 65,
                height: 65,
                child: Transform.flip(flipX: true, child: _figure(_right)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
