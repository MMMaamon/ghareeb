part of 'intro.dart';

/// A fictional conversation, available before joining. The only state here
/// is the current page. Opening it again always starts at the first scene.
class _PortraitButton extends StatelessWidget {
  const _PortraitButton();

  @override
  Widget build(BuildContext context) => TextButton(
    key: const ValueKey('intro-portrait'),
    style: TextButton.styleFrom(
      foregroundColor: Rooftops.light,
      minimumSize: const Size(48, 48),
    ),
    onPressed: () => showPageDialog<void>(
      context: context,
      builder: (_) => const _PortraitDialog(),
    ),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(
          child: Text(
            context.tr('شخص واحد في ٣ مواقف'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
          ),
        ),
        const SizedBox(width: 10),
        const Icon(Icons.arrow_forward_rounded, size: 20),
      ],
    ),
  );
}

enum _Moment {
  listen,
  team,
  photo;

  String title(BuildContext context) => switch (this) {
    listen => context.tr('بعد يوم صعب'),
    team => context.tr('قدّام الفريق'),
    photo => context.tr('صورة الخروجة'),
  };

  CharacterScene get scene => switch (this) {
    listen => const CharacterScene.listen(),
    team => const CharacterScene.repair(),
    photo => const CharacterScene.invite(),
  };

  /// The other participant starts each scene. Show both replies from the
  /// recurring voice, including the response to the other person's feedback.
  List<String> lines(BuildContext context) => switch (this) {
    listen => [
      context.tr('ممكن أفضفض من غير ما نفكّر في حلول؟'),
      context.tr('طبعًا. إيه اللي حصل؟'),
      context.tr('هرتّب كلامي شوية.'),
      context.tr('براحتك، أنا هنا.'),
    ],
    team => [
      context.tr('الفكرة اللي عرضتها كانت فكرتي.'),
      context.tr('افتكرت إنهم عارفين.'),
      context.tr('بس الكل شكرك إنت.'),
      context.tr('حقك عليّ. كتبت في الجروب دلوقتي إن الفكرة فكرتك.'),
    ],
    photo => [
      context.tr('ممكن تشيل الصورة من الجروب؟'),
      context.tr('شلتها. ينفع أقصّ الجزء اللي إنت فيه؟'),
      context.tr('بفضّل إن الصورة ما تتبعتش خالص.'),
      context.tr('تمام، مش هبعتها تاني.'),
    ],
  };
}

class _PortraitDialog extends StatefulWidget {
  const _PortraitDialog();

  @override
  State<_PortraitDialog> createState() => _PortraitDialogState();
}

class _PortraitDialogState extends State<_PortraitDialog> {
  _Moment moment = _Moment.values.first;

  void move(int delta) {
    final next = moment.index + delta;
    if (next < 0 || next >= _Moment.values.length) return;
    setState(() => moment = _Moment.values[next]);
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final digits = Localizations.localeOf(context).languageCode == 'ar'
        ? '١٢٣'
        : '123';
    final first = moment == _Moment.values.first;
    final last = moment == _Moment.values.last;
    final small = MediaQuery.sizeOf(context).width < 360;
    final side = small ? 14.0 : 20.0;
    return PopScope<void>(
      canPop: first,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) move(-1);
      },
      child: AlertDialog(
        key: ValueKey(moment),
        scrollable: true,
        clipBehavior: Clip.antiAlias,
        backgroundColor: c.surface,
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        constraints: const BoxConstraints(maxWidth: 452),
        titlePadding: EdgeInsets.fromLTRB(side, 14, side, 4),
        contentPadding: EdgeInsets.fromLTRB(
          side,
          small ? 4 : 10,
          side,
          small ? 8 : 16,
        ),
        actionsPadding: EdgeInsets.fromLTRB(side, 6, side, 14),
        title: Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                liveRegion: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr('{0} · موقف {1} من ٣', [
                        context.tr('شخصيات خيالية'),
                        digits[moment.index],
                      ]),
                      style: TextStyle(
                        fontSize: 14,
                        color: c.primary,
                        height: 1.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      moment.title(context),
                      key: const ValueKey('intro-portrait-heading'),
                      style: const TextStyle(
                        fontSize: 20,
                        height: 1.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(width: small ? 82 : 100, height: 66, child: moment.scene),
          ],
        ),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (index, line) in moment.lines(context).indexed) ...[
              if (index != 0) SizedBox(height: small ? 6 : 10),
              _PortraitTurn(index, line),
            ],
            if (last) ...[
              const SizedBox(height: 16),
              Text(
                context.tr('إيه اللي لاحظته لما حد اعترض على تصرّفه؟'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ],
          ],
        ),
        actions: [
          Row(
            children: [
              if (!first)
                IconButton(
                  key: const ValueKey('intro-portrait-previous'),
                  tooltip: context.tr('الموقف السابق'),
                  onPressed: () => move(-1),
                  icon: const Icon(Icons.arrow_back_rounded),
                ),
              if (!last)
                IconButton(
                  key: const ValueKey('intro-portrait-close'),
                  tooltip: context.tr('إغلاق'),
                  onPressed: () => closePage(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  key: ValueKey(
                    last ? 'intro-portrait-close' : 'intro-portrait-next',
                  ),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 8,
                    ),
                  ),
                  onPressed: last ? () => closePage(context) : () => move(1),
                  child: Text(
                    last ? context.tr('إغلاق') : context.tr('الموقف التالي'),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PortraitTurn extends StatelessWidget {
  const _PortraitTurn(this.index, this.line);
  final int index;
  final String line;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final repeated = index.isOdd;
    final small = MediaQuery.sizeOf(context).width < 360;
    final inset = small ? 14.0 : 24.0;
    const corner = Radius.circular(16);
    const tip = Radius.circular(4);
    return Align(
      alignment: repeated
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: Container(
        margin: EdgeInsetsDirectional.only(
          start: repeated ? inset : 0,
          end: repeated ? 0 : inset,
        ),
        padding: EdgeInsets.symmetric(
          horizontal: small ? 9 : 14,
          vertical: small ? 6 : 8,
        ),
        decoration: BoxDecoration(
          color: repeated ? c.primaryContainer : c.surfaceContainerLow,
          borderRadius: BorderRadiusDirectional.only(
            topStart: repeated ? corner : tip,
            topEnd: repeated ? tip : corner,
            bottomStart: corner,
            bottomEnd: corner,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              repeated ? context.tr('نفس الشخص') : context.tr('الطرف التاني'),
              style: TextStyle(
                color: repeated ? c.onPrimaryContainer : c.onSurfaceVariant,
                fontSize: 13,
                height: 1.5,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              line,
              key: ValueKey('intro-portrait-line-$index'),
              style: TextStyle(
                color: repeated ? c.onPrimaryContainer : c.onSurface,
                fontSize: 16,
                height: 1.55,
                fontWeight: repeated ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
