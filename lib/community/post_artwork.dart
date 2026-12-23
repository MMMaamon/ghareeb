import 'dart:math' as math;

import 'package:flutter/material.dart';

part 'cover_scenes.dart';
part 'cover_city.dart';
part 'cover_landscapes.dart';

/// Shared topic illustrations, with live controls and labels above the art.
class CommunityArtwork extends StatelessWidget {
  const CommunityArtwork({
    super.key,
    required this.topic,
    required this.avatar,
    required this.child,
    this.stacked = false,
  });

  final String topic;
  final int avatar;
  final Widget child;
  final bool stacked;

  @override
  Widget build(BuildContext context) => ClipRect(
    child: CustomPaint(
      painter: _Cover(avatar, topic, thumbnail: true, stacked: stacked),
      child: child,
    ),
  );
}

/// A locally drawn cover. The original text is kept intact for search, sharing
/// within the app and screen readers. No image file or upload is required.
class PostArtwork extends StatelessWidget {
  const PostArtwork({
    super.key,
    required this.avatar,
    required this.topic,
    required this.title,
    this.body = '',
    this.maxBodyLines,
    this.compact = false,
  });

  factory PostArtwork.fromText({
    Key? key,
    required int avatar,
    required String topic,
    required String text,
    int? maxBodyLines,
    bool compact = false,
  }) {
    final value = text.trim();
    final first = value.indexOf('\n');
    // Prefer the author's first line. Never cut a word, combining mark or
    // emoji sequence to invent a headline in the middle of a paragraph.
    int boundary = first > 0 && first <= 100 ? first : value.length;
    if (boundary > 100) {
      final space = value.lastIndexOf(RegExp(r'\s'), 78);
      if (space > 0) boundary = space;
    }
    return PostArtwork(
      key: key,
      avatar: avatar,
      topic: topic,
      title: value.substring(0, boundary).trimRight(),
      body: value.substring(boundary).trimLeft(),
      maxBodyLines: maxBodyLines,
      compact: compact,
    );
  }

  final int avatar;
  final String topic;
  final String title;
  final String body;
  final int? maxBodyLines;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (compact)
          LayoutBuilder(
            builder: (context, constraints) {
              final showArt =
                  constraints.maxWidth >=
                  MediaQuery.textScalerOf(context).scale(16) * 18;
              final heading = Semantics(
                header: true,
                child: Text(
                  title,
                  maxLines: maxBodyLines == null ? null : 4,
                  overflow: maxBodyLines == null ? null : TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    height: 1.48,
                  ),
                ),
              );
              if (!showArt) return heading;
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: heading),
                  const SizedBox(width: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: CommunityArtwork(
                      topic: topic,
                      avatar: avatar,
                      child: const SizedBox(width: 76, height: 56),
                    ),
                  ),
                ],
              );
            },
          )
        else
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: LayoutBuilder(
              builder: (context, b) {
                final wide = b.maxWidth >= 490;
                final scale = MediaQuery.textScalerOf(context).scale(18) / 18;
                final small =
                    scale > 1.45 ||
                    b.maxWidth < 270 ||
                    (scale > 1.2 && b.maxWidth < 320);
                final width = b.maxWidth;
                return CustomPaint(
                  painter: _Cover(avatar, topic, stacked: small),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: wide ? 165 : 128),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        small ? 16 : width * .32,
                        small ? 58 : 12,
                        wide ? 26 : 16,
                        14,
                      ),
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Semantics(
                          header: true,
                          child: Text(
                            title,
                            maxLines: maxBodyLines == null ? null : 4,
                            overflow: maxBodyLines == null
                                ? null
                                : TextOverflow.ellipsis,
                            textAlign: TextAlign.start,
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: wide ? 25 : 19,
                              height: 1.52,
                              shadows: const [
                                Shadow(color: Color(0x55221048), blurRadius: 5),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        if (body.isNotEmpty) ...[
          SizedBox(height: compact ? 6 : 8),
          Text(
            body,
            maxLines: maxBodyLines,
            overflow: maxBodyLines == null ? null : TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 16,
              height: 1.63,
              color: Color.lerp(scheme.onSurface, scheme.onSurfaceVariant, .16),
            ),
          ),
        ],
      ],
    );
  }
}
