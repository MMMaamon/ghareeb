part of 'explore.dart';

class _TopicGallery extends StatelessWidget {
  const _TopicGallery({
    required this.counts,
    required this.followed,
    required this.onTopic,
  });
  final Map<String, int> counts;
  final Set<String> followed;
  final ValueChanged<String> onTopic;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
      final available = box.maxWidth / scale;
      final columns = available >= 930
          ? 5
          : available >= 580
          ? 3
          : available >= 340
          ? 2
          : 1;
      final keys = topics.keys.toList();
      return Column(
        spacing: 12,
        children: [
          for (var i = 0; i < keys.length; i += columns)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  for (final id in keys.skip(i).take(columns))
                    Expanded(
                      child: _TopicTile(
                        key: ValueKey('explore-topic-$id'),
                        topic: topics[id]!,
                        count: counts[id] ?? 0,
                        followed: followed.contains(id),
                        onTap: () => onTopic(id),
                      ),
                    ),
                ],
              ),
            ),
        ],
      );
    },
  );
}

class _TopicTile extends StatelessWidget {
  const _TopicTile({
    super.key,
    required this.topic,
    required this.count,
    required this.followed,
    required this.onTap,
  });
  final Topic topic;
  final int count;
  final bool followed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final ink = topicInk(context, topic);
    final number = MaterialLocalizations.of(context).formatDecimal(count);
    final label = context.tr('النقاشات  {0}', [number]);
    return Semantics(
      button: true,
      excludeSemantics: true,
      label:
          '${topic.label}، $label${followed ? context.tr('، من مجتمعاتي') : ''}',
      onTap: onTap,
      child: Material(
        borderRadius: BorderRadius.circular(19),
        clipBehavior: Clip.antiAlias,
        color: Color.alphaBlend(ink.withValues(alpha: .095), c.surface),
        child: Stack(
          children: [
            Positioned.fill(child: CustomPaint(painter: _TopicLandscape(ink))),
            PositionedDirectional(
              end: 11,
              bottom: 10,
              child: Transform.rotate(
                angle: -.18,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: topic.color,
                    borderRadius: BorderRadius.circular(13),
                    boxShadow: [
                      BoxShadow(
                        color: topic.color.withValues(alpha: .25),
                        blurRadius: 9,
                        offset: const Offset(1, 4),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Icon(topic.icon, size: 24, color: Colors.white),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 12, 13),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          topic.label,
                          style: TextStyle(
                            color: c.onSurface,
                            fontWeight: FontWeight.w700,
                            fontSize: 17,
                            height: 1.55,
                          ),
                        ),
                      ),
                      if (followed) ...[
                        const SizedBox(width: 4),
                        Icon(Icons.star_rounded, color: ink, size: 21),
                      ],
                    ],
                  ),
                  const SizedBox(height: 5),
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 44),
                    child: Text(
                      label,
                      style: TextStyle(
                        color: c.onSurfaceVariant,
                        fontWeight: FontWeight.w500,
                        fontSize: 13,
                        height: 1.55,
                      ),
                    ),
                  ),
                  const SizedBox(height: 13),
                  Icon(Icons.arrow_forward_rounded, color: ink, size: 18),
                ],
              ),
            ),
            Positioned.fill(
              child: Material(
                color: Colors.transparent,
                child: InkWell(onTap: onTap),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Keep the illustrated corner bounded so that it never covers labels when
/// a single community occupies the entire last row.
class _TopicLandscape extends CustomPainter {
  const _TopicLandscape(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    final w = size.width.clamp(0.0, 215.0).toDouble();
    final paint = Paint()..color = color.withValues(alpha: .12);
    canvas.drawCircle(Offset(19, h - 25), 43, paint);
    canvas.drawPath(
      Path()
        ..moveTo(0, h - 14)
        ..cubicTo(w * .26, h - 62, w * .35, h + 2, w * .65, h - 4)
        ..lineTo(w * .72, h)
        ..lineTo(0, h)
        ..close(),
      paint..color = color.withValues(alpha: .16),
    );
    paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = color.withValues(alpha: .26);
    canvas.drawCircle(Offset(19, h - 25), 49, paint);
    paint
      ..style = PaintingStyle.fill
      ..color = color.withValues(alpha: .65);
    canvas.drawCircle(Offset(63, h - 54), 2.4, paint);
    canvas.drawCircle(Offset(76, h - 41), 1.6, paint);
    canvas.drawCircle(Offset(61, h - 12), 1.4, paint);
  }

  @override
  bool shouldRepaint(_TopicLandscape oldDelegate) => color != oldDelegate.color;
}
