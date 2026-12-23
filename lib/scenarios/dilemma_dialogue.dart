part of 'dilemma.dart';

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Semantics(
      header: true,
      liveRegion: true,
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 19,
          height: 1.5,
          fontWeight: FontWeight.bold,
        ),
      ),
    ),
  );
}

class _Option extends StatelessWidget {
  const _Option({
    required this.buttonKey,
    required this.text,
    required this.onPressed,
  });
  final Key buttonKey;
  final String text;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final wide = MediaQuery.sizeOf(context).width >= 900;
    return Padding(
      padding: EdgeInsets.only(bottom: wide ? 14 : 10),
      child: TextButton(
        key: buttonKey,
        onPressed: onPressed,
        style: TextButton.styleFrom(
          foregroundColor: c.onSurface,
          backgroundColor: c.surface,
          side: BorderSide(color: c.outlineVariant),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          minimumSize: Size(48, wide ? 78 : 62),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                context.tr(text),
                style: TextStyle(
                  fontSize: wide ? 18 : 17,
                  height: 1.6,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Icon(Icons.arrow_forward_rounded, size: 21, color: c.primary),
          ],
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.text, required this.mine, this.authored = false});
  final String text;
  final bool mine, authored;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    const corner = Radius.circular(19);
    const tip = Radius.circular(4);
    return Padding(
      padding: EdgeInsetsDirectional.only(
        start: mine ? 0 : 26,
        end: mine ? 26 : 0,
        bottom: 10,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: mine ? c.surface : c.primaryContainer,
          border: mine ? Border.all(color: c.outlineVariant) : null,
          borderRadius: BorderRadiusDirectional.only(
            topStart: mine ? tip : corner,
            topEnd: mine ? corner : tip,
            bottomStart: corner,
            bottomEnd: corner,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          child: Semantics(
            liveRegion: !mine,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  mine ? context.tr('ردّك') : context.tr('الطرف التاني'),
                  style: TextStyle(
                    color: mine ? c.onSurfaceVariant : c.onPrimaryContainer,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  authored ? text : context.tr(text),
                  textDirection: authored ? contentDirection(text, null) : null,
                  style: TextStyle(
                    fontSize: 17,
                    height: 1.55,
                    fontWeight: mine ? FontWeight.w500 : FontWeight.w700,
                    color: c.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
