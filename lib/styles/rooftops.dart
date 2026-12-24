import 'package:flutter/material.dart';
import 'evening.dart';

/// Paint the same evening scene as a portrait or as a cropped illustration.
/// The mask keeps all headings on a solid, readable background.
class Rooftops extends StatelessWidget {
  const Rooftops({super.key, this.portrait = false, this.alignment = .62});
  final bool portrait;
  final double alignment;
  static const sky = Color(0xff1d075a);
  static const light = Color(0xffffc599);

  @override
  Widget build(BuildContext context) {
    final scene = EveningArt(
      'branding/rooftops.webp',
      alignment: Alignment(0, portrait ? 0 : alignment),
    );
    return RepaintBoundary(
      child: ColoredBox(
        color: sky,
        child: Stack(
          fit: StackFit.expand,
          children: [
            scene,
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: portrait
                    ? const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xff1d075a), Color(0x001d075a)],
                        stops: [0.04, 0.32],
                      )
                    : const LinearGradient(
                        begin: AlignmentDirectional.centerEnd,
                        end: AlignmentDirectional.centerStart,
                        colors: [Color(0x001d075a), sky],
                        stops: [.61, 1],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
