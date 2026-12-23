part of 'highlights.dart';

/// The controls stay above the scrollable post. Keep the full identity in the
/// accessible name even when a landscape phone only has room for one line.
class _ReaderTitle extends StatelessWidget {
  const _ReaderTitle({
    required this.name,
    required this.onProfile,
    required this.compact,
  });

  final String name;
  final VoidCallback? onProfile;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final large = MediaQuery.textScalerOf(context).scale(16) > 21;
    final inline = compact || large;
    const arrow = Icon(
      Icons.arrow_forward_rounded,
      size: 16,
      color: Colors.white,
    );
    return Semantics(
      button: onProfile != null,
      label: name,
      hint: onProfile == null ? null : context.tr('مشاركات وردود'),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: onProfile == null ? null : const ValueKey('highlight-author'),
          onTap: onProfile,
          borderRadius: BorderRadius.circular(14),
          child: ExcludeSemantics(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          name,
                          maxLines: large && !compact ? 2 : 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            height: 1.4,
                            fontWeight: FontWeight.bold,
                            shadows: [
                              Shadow(color: Colors.black54, blurRadius: 6),
                            ],
                          ),
                        ),
                      ),
                      if (onProfile != null && inline) ...[
                        const SizedBox(width: 6),
                        arrow,
                      ],
                    ],
                  ),
                  if (onProfile != null && !inline)
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            context.tr('مشاركات وردود'),
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              height: 1.65,
                              shadows: [
                                Shadow(color: Colors.black87, blurRadius: 5),
                              ],
                            ),
                          ),
                        ),
                        SizedBox(width: 4),
                        arrow,
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shows position only. No timer or dependence on the viewed-state rings.
/// For large communities, a single directional track keeps layout work bounded.
class _Segments extends StatelessWidget {
  const _Segments(this.index, this.total);
  final int index, total;
  static const _maxSegments = 18;

  @override
  Widget build(BuildContext context) {
    final digits = MaterialLocalizations.of(context).formatDecimal;
    return Semantics(
      label: context.tr('المشاركة {0} من {1}', [
        digits(index + 1),
        digits(total),
      ]),
      child: SizedBox(
        height: 4,
        child: total > _maxSegments
            ? DecoratedBox(
                decoration: const ShapeDecoration(
                  color: Colors.white30,
                  shape: StadiumBorder(),
                ),
                child: FractionallySizedBox(
                  alignment: AlignmentDirectional.centerStart,
                  widthFactor: (index + 1) / total,
                  child: const DecoratedBox(
                    decoration: ShapeDecoration(
                      color: Colors.white,
                      shape: StadiumBorder(),
                    ),
                  ),
                ),
              )
            : Row(
                spacing: 4,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < total; i++)
                    Expanded(
                      child: DecoratedBox(
                        decoration: ShapeDecoration(
                          color: i == index ? Colors.white : Colors.white30,
                          shape: const StadiumBorder(),
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

class _Reading extends StatelessWidget {
  const _Reading({
    required super.key,
    required this.post,
    required this.avatar,
    required this.shade,
    required this.accent,
    required this.stage,
    required this.latestReply,
  });

  final Entry post;
  final int avatar;
  final Color shade, accent;
  final double stage;
  final Widget? latestReply;

  Widget _content(String value, bool narrow) {
    final separator = value.indexOf('\n');
    final hasTitle = separator > 0 && separator <= 100;
    final body = hasTitle ? value.substring(separator + 1).trim() : value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (hasTitle) ...[
          Text(
            value.substring(0, separator),
            style: TextStyle(
              color: Colors.white,
              fontSize: narrow ? 21 : 25,
              fontWeight: FontWeight.bold,
              height: 1.48,
            ),
          ),
          const SizedBox(height: 10),
        ],
        Text(
          body,
          style: TextStyle(
            color: const Color(0xf5ffffff),
            fontSize: hasTitle || body.length > 220 ? 18 : 22,
            fontWeight: hasTitle ? FontWeight.normal : FontWeight.w600,
            height: 1.76,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (_, limits) {
        final narrow = limits.maxWidth < 320;
        // Reduce the illustration before the text on a short screen. Keeping
        // both in the same viewport lets a long text use its entire height.
        final fraction = latestReply == null ? .36 : .31;
        final height = (limits.maxHeight * fraction)
            .clamp(72.0, stage)
            .toDouble();
        return SingleChildScrollView(
          primary: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _HeroPortrait(
                avatar: avatar,
                height: height,
                shade: shade,
                accent: accent,
              ),
              Container(
                color: shade,
                constraints: BoxConstraints(
                  minHeight: (limits.maxHeight - height)
                      .clamp(0.0, double.infinity)
                      .toDouble(),
                ),
                padding: EdgeInsets.fromLTRB(
                  narrow ? 17 : 24,
                  0,
                  narrow ? 17 : 24,
                  20,
                ),
                child: Semantics(
                  liveRegion: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _PostContext(post: post, accent: accent),
                      SizedBox(height: narrow ? 12 : 16),
                      ReadingBody(
                        entry: post,
                        onDark: true,
                        builder: (value, _) => _content(value, narrow),
                      ),
                      if (latestReply case final preview?) ...[
                        const SizedBox(height: 16),
                        preview,
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Fade the scenery into an opaque reading surface before the first glyph.
class _HeroPortrait extends StatelessWidget {
  const _HeroPortrait({
    required this.avatar,
    required this.height,
    required this.shade,
    required this.accent,
  });
  final int avatar;
  final double height;
  final Color shade, accent;

  @override
  Widget build(BuildContext context) => Container(
    height: height,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          shade.withValues(alpha: 0),
          shade.withValues(alpha: .08),
          shade,
        ],
        stops: const [.12, .48, 1],
      ),
    ),
    child: DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white,
        boxShadow: [
          const BoxShadow(
            color: Color(0x60201336),
            blurRadius: 19,
            offset: Offset(0, 7),
          ),
          BoxShadow(color: accent.withValues(alpha: .28), spreadRadius: 6),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: PersonaAvatar(index: avatar, size: height * .56),
      ),
    ),
  );
}

class _PostContext extends StatelessWidget {
  const _PostContext({required this.post, required this.accent});
  final Entry post;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final subject = topics[post.topic];
    final tint = Color.lerp(accent, Colors.white, .78)!;
    return Wrap(
      spacing: 12,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (subject != null)
          DecoratedBox(
            decoration: ShapeDecoration(
              color: accent.withValues(alpha: .21),
              shape: const StadiumBorder(),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(subject.icon, size: 16, color: tint),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      subject.label,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: tint,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (post.intent case final intent?)
          Text(
            intent.label,
            style: const TextStyle(
              fontSize: 14,
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        Text(
          elapsed(post.created),
          style: const TextStyle(fontSize: 13, color: Color(0xd9ffffff)),
        ),
      ],
    );
  }
}
