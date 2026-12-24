part of 'network.dart';

/// One extra way to respond. The main menu keeps safety, following and links
/// within reach; everything else is listed here with a plain explanation.
typedef _Way81 = ({
  String value,
  Key? key,
  IconData icon,
  String title,
  String about,
});

Future<String?> _pickWay81(BuildContext context, List<_Way81> ways) =>
    showPageSheet<String>(
      context: context,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (ctx) {
        final c = Theme.of(ctx).colorScheme;
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(ctx).height * .78,
            ),
            child: SingleChildScrollView(
              key: const ValueKey('ways81'),
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
                    child: Text(
                      ctx.tr('طرق تانية للردّ'),
                      style: Theme.of(ctx).textTheme.titleLarge,
                    ),
                  ),
                  for (final way in ways)
                    ListTile(
                      key: way.key,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      leading: Icon(way.icon, color: c.primary),
                      title: Text(
                        way.title,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(way.about),
                      onTap: () => closePage<String>(ctx, way.value),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );

/// The reaction trigger states the current choice. The five gestures stay
/// closed until someone asks for them, so a post keeps a single row.
class _ReactTrigger81 extends StatelessWidget {
  const _ReactTrigger81({
    required this.id,
    required this.selected,
    required this.open,
    required this.onPressed,
    required this.onLongPress,
    this.bare = false,
  });
  final String id;
  final ImpactKind? selected;

  /// Only the picture: its words don't fit beside the other actions.
  final bool bare;
  final bool? open;
  final VoidCallback? onPressed, onLongPress;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final chosen = selected;
    final icon = chosen == null
        ? const Icon(Icons.add_reaction_outlined, size: 20)
        : SizedBox(width: 26, height: 26, child: _ImpactPose(chosen, size: 26));
    return CallbackShortcuts(
      bindings: {
        if (onLongPress != null)
          const SingleActivator(LogicalKeyboardKey.enter, shift: true):
              onLongPress!,
      },
      child: Semantics(
        selected: selected != null,
        expanded: open,
        onLongPressHint: onLongPress == null
            ? null
            : context.tr('فتح التفاعلات الخاصة'),
        child: bare
            ? IconButton(
                key: ValueKey('live-impact-$id'),
                onPressed: onPressed,
                onLongPress: onLongPress,
                tooltip: chosen?.label ?? context.tr('تفاعل'),
                style: IconButton.styleFrom(
                  backgroundColor: chosen == null ? null : c.primaryContainer,
                ),
                icon: icon,
              )
            : TextButton.icon(
                key: ValueKey('live-impact-$id'),
                onPressed: onPressed,
                onLongPress: onLongPress,
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  foregroundColor: selected == null
                      ? c.onSurfaceVariant
                      : c.onPrimaryContainer,
                  backgroundColor: selected == null ? null : c.primaryContainer,
                ),
                icon: icon,
                // The short form keeps one row on a phone. Screen readers and the
                // open list always use the full wording.
                label: chosen == null
                    ? Text(context.tr('تفاعل'))
                    : Text(
                        _shortImpact81(context, chosen),
                        semanticsLabel: chosen.label,
                      ),
              ),
      ),
    );
  }
}

/// The width of an action's words, in the buttons' own style.
double _labelWidth81(BuildContext context, String? label) {
  if (label == null) return 0;
  final painter = TextPainter(
    text: TextSpan(text: label, style: Theme.of(context).textTheme.labelLarge),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  final width = painter.width.ceilToDouble();
  painter.dispose();
  return width;
}

String _shortImpact81(BuildContext context, ImpactKind kind) => switch (kind) {
  ImpactKind.understood => context.tr('فاهمني'),
  ImpactKind.perspective => context.tr('غيّرت رأيي'),
  ImpactKind.support => context.tr('سندتني'),
  _ => kind.label,
};

/// Offer a translation only when the words could be in another language. A
/// script used by one interface language settles that without a request.
bool _ownScript81(BuildContext context, String text) {
  final script = switch (Localizations.localeOf(context).languageCode) {
    'ar' => RegExp(r'\p{Script=Arabic}', unicode: true),
    'ru' => RegExp(r'\p{Script=Cyrillic}', unicode: true),
    'zh' => RegExp(r'\p{Script=Han}', unicode: true),
    'ko' => RegExp(r'\p{Script=Hangul}', unicode: true),
    _ => null,
  };
  if (script == null) return false;
  final letters = RegExp(r'\p{L}', unicode: true).allMatches(text).length;
  return letters > 0 && script.allMatches(text).length >= letters * .8;
}

/// Controls owned by one visible turn: its inline editor and reactions.
typedef _Slots81 = ({
  VoidCallback? part,
  Widget? editor,
  VoidCallback? ask,
  bool reacting,
  VoidCallback? react,
});
const _Slots81 _noSlots81 = (
  part: null,
  editor: null,
  ask: null,
  reacting: false,
  react: null,
);

/// Above every open sheet, and read aloud once.
void _notice81(BuildContext context, String text) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (ctx) {
      final c = Theme.of(ctx).colorScheme;
      return Positioned(
        left: 14,
        right: 14,
        bottom: MediaQuery.viewInsetsOf(ctx).bottom + 18,
        child: SafeArea(
          child: Semantics(
            liveRegion: true,
            child: Material(
              color: c.inverseSurface,
              elevation: 6,
              borderRadius: BorderRadius.circular(14),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  text,
                  key: const ValueKey('notice81'),
                  style: TextStyle(color: c.onInverseSurface, height: 1.6),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
  overlay.insert(entry);
  Timer(const Duration(seconds: 5), entry.remove);
}

/// Break the recovery code between its groups, never inside one. Spaces and
/// line breaks are ignored when it is typed back in.
String _codeLines81(String code, double width) {
  final groups = code.split('-');
  final row = width >= 300 ? 4 : 2;
  return [
    for (var i = 0; i < groups.length; i += row)
      groups.skip(i).take(row).join('-'),
  ].join('\n');
}

/// One of this member's own posts is waiting for a moderator, or the account is
/// stopped for a while. The marks on the way to the safety page lead to why.
bool _held81(Json safety) =>
    safety['paused'] == true ||
    (safety['cases'] as List? ?? const []).whereType<Json>().any(
      (row) => row['mine'] != true && row['status'] == 'held',
    );
