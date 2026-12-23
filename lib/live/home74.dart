part of 'network.dart';

String _reason74(BuildContext context, HomeReason74 kind) => switch (kind) {
  HomeReason74.outcome => context.tr('رجع وحكى النتيجة بعد ردّ'),
  HomeReason74.exchange => context.tr('نقاش فيه أخذ وردّ'),
  HomeReason74.question => context.tr('مستني أول ردّ'),
  HomeReason74.chosen => context.tr('موضوع اخترته'),
  HomeReason74.familiar => context.tr('ردّيت في الموضوع ده قبل كده'),
};

enum _HomeAction74 { open, newest }

/// The label describes the visible exchange, never its participants. No
/// names, quotes or historic profile details are carried into the sheet.
class _HomeReason74 extends StatelessWidget {
  const _HomeReason74({
    required this.item,
    required this.hint,
    required this.hidden,
    required this.newest,
  });
  final Entry item;
  final HomeHint74 hint;
  final bool hidden;
  final VoidCallback newest;

  Future<void> explain(BuildContext context) async {
    if (!canOpenPage(context)) return;
    final scope = ProviderScope.containerOf(context, listen: false);
    final viewer = scope.read(liveProvider).me?.id;
    if (viewer == null || !_scopeCommunity72(scope)) return;
    final decision = await showPageSheet<_HomeAction74>(
      context: context,
      constraints: const BoxConstraints(maxWidth: 520),
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 2, 20, 18),
          children: [
            Text(
              ctx.tr('ليه ظهر لك؟'),
              style: Theme.of(ctx).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            Text(
              _reason74(ctx, hint.reason),
              style: TextStyle(
                color: Theme.of(ctx).colorScheme.primary,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              ctx.tr(
                'بنوّع الكتّاب وبنقدّم المواضيع اللي اخترتها، والحوارات اللي فيها ردّ ورجوع للموقف.',
              ),
              style: const TextStyle(height: 1.65, fontSize: 16),
            ),
            const SizedBox(height: 14),
            if (hint.anchor.parent != null)
              FilledButton.tonal(
                key: const ValueKey('home74-open'),
                onPressed: () => closePage(ctx, _HomeAction74.open),
                child: Text(ctx.tr('شوف الردّ في مكانه')),
              ),
            TextButton(
              key: const ValueKey('home74-newest'),
              onPressed: () => closePage(ctx, _HomeAction74.newest),
              child: Text(ctx.tr('رتّب بالأحدث')),
            ),
          ],
        ),
      ),
    );
    if (!context.mounted || decision == null || !_scopeCommunity72(scope)) {
      return;
    }
    final current = scope.read(liveProvider);
    final board = current.board;
    if (board == null || current.me?.id != viewer) return;
    if (decision == _HomeAction74.newest) {
      newest();
    } else if (_circleAnchorMatches(board, item) &&
        _circleAnchorMatches(board, hint.anchor)) {
      await _openBranch68(context, hint.anchor.id, hidden: hidden);
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return Tooltip(
      message: context.tr('ليه ظهر لك؟'),
      child: InkWell(
        key: ValueKey('home74-why-${item.id}'),
        onTap: () => explain(context),
        borderRadius: BorderRadius.circular(10),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.info_outline_rounded, size: 17, color: color),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  _reason74(context, hint.reason),
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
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
