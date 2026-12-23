import 'package:flutter/material.dart';

/// A short, localized status with one announcement for assistive technology.
/// Keep actions outside the status so retry remains a separate focus target.
class InlineStatus extends StatelessWidget {
  const InlineStatus(
    this.message, {
    super.key,
    this.error = false,
    this.icon,
    this.announce = true,
  });

  final String message;
  final bool error;
  final bool announce;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = theme.colorScheme;
    final accent = error ? palette.error : palette.primary;
    return Semantics(
      liveRegion: announce,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Color.alphaBlend(
            accent.withValues(alpha: .08),
            palette.surface,
          ),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                icon ?? (error ? Icons.error_outline : Icons.info_outline),
                color: accent,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: palette.onSurface,
                    height: 1.55,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
