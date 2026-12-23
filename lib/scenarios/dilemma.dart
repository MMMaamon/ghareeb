import 'package:flutter/material.dart';

import '../identity/character_scene.dart';
import '../l10n/messages.dart';
import '../navigation/page_actions.dart';
import '../translation/text_panel.dart' show contentDirection;
import '../widgets/common/character_counter.dart';
import 'dilemma_catalog.dart';

part 'dilemma_dialogue.dart';
part 'dilemma_editor.dart';

Future<void> showDilemma(BuildContext context) async {
  await pushPage<void>(context, (_) => const _Practice(), private: true);
}

class _Practice extends StatefulWidget {
  const _Practice();

  @override
  State<_Practice> createState() => _PracticeState();
}

class _PracticeState extends State<_Practice> {
  // The route owns the entire exercise. Changing story or leaving it discards
  // the branch. There is no connection to today's question or member data.
  int _story = 0;
  DilemmaPath? _path;
  String? _second;
  bool _own = false;
  final _draft = TextEditingController();

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  void _resetReply() {
    _second = null;
    _own = false;
    _draft.clear();
  }

  void _start(int index) => setState(() {
    _story = index;
    _path = null;
    _resetReply();
  });

  void _back() {
    if (_second != null) {
      setState(() => _second = null);
    } else if (_own) {
      setState(_resetReply);
    } else if (_path != null) {
      _start(_story);
    } else {
      closePage(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final story = dilemmas[_story];
    final path = _path;
    final second = _second;
    final width = MediaQuery.sizeOf(context).width;
    final wide =
        width >= 900 && MediaQuery.textScalerOf(context).scale(16) < 24;
    final side = width < 360 ? 12.0 : 18.0;
    final scene = _Scene(
      index: _story,
      onSelect: _start,
      wide: wide,
      compact: !wide && path != null,
    );
    final dialogue = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (second != null) _Heading(context.tr('الحوار بينكم')),
        if (path != null) ...[
          _Line(text: path.line, mine: true),
          _Line(text: path.reply, mine: false),
          if (second != null) _Line(text: second, mine: true, authored: _own),
          const SizedBox(height: 6),
        ],
        if (path == null) ...[
          _Heading(context.tr('اختار ردّك الأول')),
          for (final (i, branch) in story.paths.indexed)
            _Option(
              buttonKey: ValueKey('dilemma-first-$i'),
              text: branch.line,
              onPressed: () => setState(() => _path = branch),
            ),
        ] else ...[
          if (_own && second == null)
            _ReplyEditor(
              controller: _draft,
              onRead: (reply) => setState(() => _second = reply),
            )
          else if (second == null) ...[
            _Heading(context.tr('هتكمّل الكلام إزاي؟')),
            for (final (i, line) in path.options.indexed)
              _Option(
                buttonKey: ValueKey('dilemma-second-$i'),
                text: line,
                onPressed: () => setState(() => _second = line),
              ),
            FilledButton.tonalIcon(
              key: const ValueKey('dilemma-write'),
              onPressed: () => setState(() => _own = true),
              icon: const Icon(Icons.edit_outlined, size: 19),
              label: Text(
                context.tr('اكتب ردّك بطريقتك'),
                textAlign: TextAlign.center,
              ),
            ),
          ],
          if (_own && second != null)
            OutlinedButton(
              key: const ValueKey('dilemma-edit'),
              onPressed: _back,
              child: Text(context.tr('عدّل كلامك')),
            ),
          Wrap(
            spacing: 6,
            alignment: WrapAlignment.center,
            children: [
              TextButton(
                key: const ValueKey('dilemma-change-first'),
                onPressed: () => _start(_story),
                child: Text(context.tr('غيّر ردّك الأول')),
              ),
              if (_own)
                TextButton(
                  key: const ValueKey('dilemma-options'),
                  onPressed: () => setState(_resetReply),
                  child: Text(context.tr('ارجع للاختيارات')),
                )
              else if (second != null)
                TextButton(
                  key: const ValueKey('dilemma-change-second'),
                  onPressed: _back,
                  child: Text(context.tr('غيّر ردّك التاني')),
                ),
            ],
          ),
          if (second != null) ...[
            const SizedBox(height: 8),
            FilledButton.icon(
              key: const ValueKey('dilemma-next'),
              onPressed: () => _start((_story + 1) % dilemmas.length),
              iconAlignment: IconAlignment.end,
              icon: const Icon(Icons.arrow_forward_rounded),
              label: Text(
                context.tr('جرّب موقف تاني'),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ],
      ],
    );

    // The application's Escape shortcut delegates to maybePop, just like
    // system Back. The close button deliberately exits from any stage.
    return PopScope<void>(
      canPop: path == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              _Toolbar(onBack: _back),
              Expanded(
                child: SingleChildScrollView(
                  // Start each new turn at its first line, including at 200%.
                  key: ValueKey((_story, path, _own, second != null)),
                  padding: EdgeInsets.fromLTRB(side, wide ? 76 : 14, side, 26),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: wide ? 1024 : 600),
                      child: wide
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(flex: 5, child: scene),
                                const SizedBox(width: 36),
                                Expanded(flex: 6, child: dialogue),
                              ],
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                scene,
                                const SizedBox(height: 18),
                                dialogue,
                              ],
                            ),
                    ),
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

class _Toolbar extends StatelessWidget {
  const _Toolbar({required this.onBack});
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surface,
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1080),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
          child: Row(
            children: [
              IconButton(
                key: const ValueKey('dilemma-back'),
                tooltip: context.tr('رجوع'),
                onPressed: onBack,
                icon: const BackButtonIcon(),
              ),
              Expanded(
                child: Semantics(
                  header: true,
                  namesRoute: true,
                  child: Text(
                    context.tr('وقت الخلاف'),
                    style: Theme.of(context).appBarTheme.titleTextStyle,
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
              IconButton(
                key: const ValueKey('dilemma-close'),
                tooltip: context.tr('إغلاق'),
                onPressed: () => closePage(context),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Scene extends StatelessWidget {
  const _Scene({
    required this.index,
    required this.onSelect,
    required this.wide,
    required this.compact,
  });

  final int index;
  final ValueChanged<int> onSelect;
  final bool wide, compact;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final number = MaterialLocalizations.of(context).formatDecimal;
    final story = dilemmas[index];
    final small = MediaQuery.sizeOf(context).width < 360;
    return Material(
      color: c.primaryContainer,
      borderRadius: BorderRadius.circular(22),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: wide
              ? 26
              : small
              ? 12
              : 16,
          vertical: wide ? 24 : 12,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 6,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  context.tr('الموقف {0} من {1}', [
                    number(index + 1),
                    number(dilemmas.length),
                  ]),
                  style: TextStyle(
                    color: c.onPrimaryContainer,
                    fontSize: small ? 13 : 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final (i, item) in dilemmas.indexed)
                      Semantics(
                        selected: i == index,
                        child: Tooltip(
                          message: context.tr(item.title),
                          child: TextButton(
                            key: ValueKey('dilemma-story-$i'),
                            onPressed: () {
                              if (index != i) onSelect(i);
                            },
                            style: TextButton.styleFrom(
                              backgroundColor: i == index
                                  ? c.primary
                                  : Colors.transparent,
                              foregroundColor: i == index
                                  ? c.onPrimary
                                  : c.onPrimaryContainer,
                              padding: EdgeInsets.zero,
                              shape: const CircleBorder(),
                              minimumSize: const Size(40, 40),
                              tapTargetSize: MaterialTapTargetSize.padded,
                            ),
                            child: Text(
                              number(i + 1),
                              style: const TextStyle(fontSize: 16),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
            SizedBox(height: wide ? 20 : 5),
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    liveRegion: true,
                    child: Text(
                      context.tr(story.title),
                      style: TextStyle(
                        color: c.onPrimaryContainer,
                        fontWeight: FontWeight.bold,
                        fontSize: wide ? 26 : 21,
                        height: 1.5,
                      ),
                    ),
                  ),
                ),
                if (!compact && !small) ...[
                  const SizedBox(width: 12),
                  SizedBox(
                    width: wide ? 128 : 82,
                    height: wide ? 82 : 52,
                    child: switch (index) {
                      0 => const CharacterScene.repair(),
                      1 => const CharacterScene.listen(),
                      _ => const CharacterScene.invite(),
                    },
                  ),
                ],
              ],
            ),
            if (!compact) ...[
              const SizedBox(height: 8),
              Text(
                context.tr(story.prompt),
                style: TextStyle(
                  fontSize: wide
                      ? 21
                      : small
                      ? 17
                      : 18,
                  fontWeight: FontWeight.w500,
                  color: c.onSurface,
                  height: small ? 1.55 : 1.65,
                ),
              ),
            ],
            SizedBox(height: wide ? 24 : 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Icon(
                    Icons.lock_outline_rounded,
                    size: 17,
                    color: c.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    context.tr('تجربة خيالية، اختياراتك مش بتتحفظ.'),
                    style: TextStyle(
                      color: c.onPrimaryContainer,
                      fontSize: 13.5,
                      height: 1.55,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
