import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../community/state.dart';
import '../data/demo.dart';
import '../data/repository.dart';
import '../l10n/messages.dart';
import '../navigation/page_actions.dart';
import '../privacy/session_mode.dart';
import '../styles/brand.dart';
import '../styles/evening.dart';

part 'notebook.dart';

final privateSpaceEnabled = Provider<bool>(
  (ref) =>
      !ref.watch(temporarySessionProvider) &&
      ref.watch(repositoryProvider) is DemoRepository &&
      ref.watch(memberStoragePrefixProvider) == 'ghareeb' &&
      ref.watch(communityProvider.select((v) => v.value?.me?.id)) == 'me',
);

enum CoverPalette {
  night('ليل', Color(0xff210751)),
  lagoon('بحر', Color(0xff005464)),
  berry('توت', Color(0xff7a2147)),
  garden('نعناع', Color(0xff0a4c40));

  const CoverPalette(this._label, this.color);
  final String _label;
  String get label => tr(_label);
  final Color color;
}

enum Mood {
  none('من غير مزاج', Icons.remove_rounded),
  quiet('رايق', Icons.spa_outlined),
  thinking('بفكّر', Icons.bubble_chart_outlined),
  bright('متفائل', Icons.wb_sunny_outlined),
  charging('باخد نَفَس', Icons.air_rounded);

  const Mood(this._label, this.icon);
  final String _label;
  String get label => tr(_label);
  final IconData icon;
}

typedef Look = ({CoverPalette palette, Mood mood});
const originalLook = (palette: CoverPalette.night, mood: Mood.none);

final lookProvider = Provider<Look>((ref) {
  if (!ref.watch(privateSpaceEnabled)) return originalLook;
  final repo = ref.watch(repositoryProvider) as DemoRepository;
  final raw = repo.prefs.get(DemoShelf.look.key);
  if (raw is! String) return originalLook;
  final parts = raw.split('.');
  if (parts.length != 2) return originalLook;
  try {
    return (
      palette: CoverPalette.values.byName(parts.first),
      mood: Mood.values.byName(parts.last),
    );
  } on ArgumentError {
    return originalLook;
  }
});

class PrivateAction extends ConsumerWidget {
  const PrivateAction({super.key, required this.notebook});
  final bool notebook;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(privateSpaceEnabled)) return const SizedBox.shrink();
    final repo = ref.read(repositoryProvider) as DemoRepository;
    final icon = Icon(
      notebook ? Icons.menu_book_rounded : Icons.palette_outlined,
      size: 22,
    );
    final key = ValueKey(notebook ? 'profile-notes' : 'profile-look');
    void open() {
      if (notebook) {
        pushPage<void>(context, (_) => _Notebook(repo), private: true);
      } else {
        final initial = ref.read(lookProvider);
        showPageDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (_) => _PaletteEditor(repo, initial),
        );
      }
    }

    return TextButton.icon(
      key: key,
      onPressed: open,
      icon: icon,
      label: Text(notebook ? context.tr('دفتري') : context.tr('غلافي')),
    );
  }
}

class CoverArt extends StatelessWidget {
  const CoverArt(this.palette, {super.key});
  final CoverPalette palette;
  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      const ColoredBox(
        color: Color(0xff210751),
        child: EveningArt(
          'branding/plane.jpg',
          plane: true,
          alignment: Alignment(-.45, -.18),
        ),
      ),
      if (palette != CoverPalette.night)
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerRight,
              end: Alignment.centerLeft,
              colors: [
                palette.color,
                palette.color.withValues(alpha: .90),
                palette.color.withValues(alpha: .12),
              ],
              stops: const [0, .50, 1],
            ),
          ),
        ),
    ],
  );
}

class MoodLabel extends StatelessWidget {
  const MoodLabel(this.mood, {super.key});
  final Mood mood;
  @override
  Widget build(BuildContext context) => Wrap(
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 6,
    children: [
      Icon(mood.icon, size: 18, color: Colors.white),
      Text(
        mood.label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 15,
          fontWeight: FontWeight.bold,
        ),
      ),
    ],
  );
}

String _storageError(Object e) => e is CommunityError && e.code == 'gh_changed'
    ? tr('البيانات اتغيّرت. افتح التجربة من جديد قبل أي تعديل.')
    : errorText(const CommunityError('gh_store'));

class _PaletteEditor extends ConsumerStatefulWidget {
  const _PaletteEditor(this.repo, this.initial);
  final DemoRepository repo;
  final Look initial;
  @override
  ConsumerState<_PaletteEditor> createState() => _PaletteState();
}

class _PaletteState extends ConsumerState<_PaletteEditor> {
  late Look look = widget.initial;
  late final Object? previous;
  bool busy = false;
  String? error;
  @override
  void initState() {
    super.initState();
    previous = widget.repo.prefs.get(DemoShelf.look.key);
  }

  Future<void> save() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await widget.repo.saveShelf(
        DemoShelf.look,
        previous,
        look == originalLook ? null : '${look.palette.name}.${look.mood.name}',
      );
      if (!mounted) return;
      ref.invalidate(lookProvider);
      setState(() => busy = false);
      finishPage(context);
    } catch (e) {
      if (mounted) {
        setState(() {
          error = _storageError(e);
          busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return PopScope<void>(
      canPop: !busy,
      child: Dialog(
        insetPadding: const EdgeInsets.all(12),
        constraints: const BoxConstraints(maxWidth: 470),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            spacing: 12,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      context.tr('غلافي'),
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: context.tr('إغلاق'),
                    onPressed: busy ? null : () => closePage(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Stack(
                  children: [
                    Positioned.fill(child: CoverArt(look.palette)),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 30,
                        horizontal: 14,
                      ),
                      child: look.mood == Mood.none
                          ? Text(
                              context.tr('معاينة الغلاف'),
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            )
                          : MoodLabel(look.mood),
                    ),
                  ],
                ),
              ),
              Text(
                context.tr('لون الغلاف'),
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              Wrap(
                spacing: 8,
                children: [
                  for (final shade in CoverPalette.values)
                    ChoiceChip(
                      avatar: CircleAvatar(backgroundColor: shade.color),
                      showCheckmark: false,
                      selected: look.palette == shade,
                      label: Text(shade.label),
                      onSelected: busy
                          ? null
                          : (_) => setState(
                              () => look = (palette: shade, mood: look.mood),
                            ),
                    ),
                ],
              ),
              Text(
                context.tr('مزاجي'),
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              Wrap(
                spacing: 8,
                children: [
                  for (final mood in Mood.values)
                    ChoiceChip(
                      avatar: Icon(mood.icon, size: 17),
                      selected: look.mood == mood,
                      label: Text(mood.label),
                      onSelected: busy
                          ? null
                          : (_) => setState(
                              () => look = (palette: look.palette, mood: mood),
                            ),
                    ),
                ],
              ),
              Text(
                context.tr(
                  'الغلاف والمزاج على جهازك بس. اسمك وشخصيتك وترشيحات «شبهك» هيفضلوا زي ما هم.',
                ),
                style: TextStyle(color: c.onSurfaceVariant, height: 1.6),
              ),
              if (error != null) Text(error!, style: TextStyle(color: c.error)),
              FilledButton(
                onPressed: busy || look == widget.initial ? null : save,
                child: Text(context.tr('حفظ الغلاف')),
              ),
              TextButton(
                onPressed: busy || look == originalLook
                    ? null
                    : () => setState(() => look = originalLook),
                child: Text(context.tr('رجّع الشكل الأصلي')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
