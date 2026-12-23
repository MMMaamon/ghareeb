import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/language.dart';
import '../l10n/messages.dart';
import '../navigation/page_actions.dart';
import 'pair_selector.dart';
import 'phrases.dart';
import 'text_panel.dart';
import 'translate_button.dart';

typedef PhraseSelection = ({
  String text,
  AppLanguage source,
  AppLanguage target,
});

/// Returns the original phrase. The caller previews it before changing a draft.
Future<PhraseSelection?> pickPhrase(
  BuildContext context, {
  required AppLanguage source,
  required AppLanguage target,
  bool Function(WidgetRef)? isCurrent,
}) {
  // A modal can appear above the chat's own provider overrides.
  final container = isCurrent == null
      ? null
      : ProviderScope.containerOf(context, listen: false);
  return showPageSheet<PhraseSelection>(
    context: context,
    constraints: translationWidth,
    builder: (_) {
      final picker = _PhrasePicker(source: source, target: target);
      if (container == null || isCurrent == null) return picker;
      return UncontrolledProviderScope(
        container: container,
        child: Consumer(
          builder: (_, ref, _) =>
              isCurrent(ref) ? picker : const TranslationUnavailable(),
        ),
      );
    },
  );
}

class _PhrasePicker extends StatefulWidget {
  const _PhrasePicker({required this.source, required this.target});

  final AppLanguage source, target;

  @override
  State<_PhrasePicker> createState() => _PhrasePickerState();
}

class _PhrasePickerState extends State<_PhrasePicker> {
  final _book = PhraseBook.load();
  final _search = TextEditingController();
  late AppLanguage _source = widget.source;
  late AppLanguage _target = widget.target == _source
      ? defaultTarget(context, source: _source)
      : widget.target;
  PhraseCategory? _category;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _swap() => setState(() {
    final previous = _source;
    _source = _target;
    _target = previous;
  });

  Widget _controls(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                context.tr('عبارات جاهزة'),
                style: theme.textTheme.titleLarge,
              ),
            ),
            IconButton(
              tooltip: context.tr('إغلاق العبارات'),
              onPressed: () => closePage(context),
              icon: const Icon(Icons.close_rounded),
            ),
          ],
        ),
        Text(
          context.tr('اختار عبارة لترجمتها على الجهاز.'),
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 12),
        TranslationPairSelector(
          source: _source,
          target: _target,
          fixed: false,
          allowAuto: false,
          onSwap: _swap,
          onSource: (language) {
            if (language == null) return;
            if (language == _target) return _swap();
            setState(() => _source = language);
          },
          onTarget: (language) {
            if (language == _source) return _swap();
            setState(() => _target = language);
          },
        ),
        const SizedBox(height: 12),
        TextField(
          key: const ValueKey('phrases-search'),
          controller: _search,
          onChanged: (_) => setState(() {}),
          textInputAction: TextInputAction.search,
          textDirection: _search.text.isEmpty
              ? null
              : contentDirection(_search.text, null),
          decoration: InputDecoration(
            hintText: context.tr('ابحث عن عبارة'),
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _search.text.isEmpty
                ? null
                : IconButton(
                    key: const ValueKey('phrases-clear'),
                    tooltip: context.tr('مسح البحث'),
                    onPressed: () => setState(_search.clear),
                    icon: const Icon(Icons.cancel_outlined),
                  ),
            filled: true,
            fillColor: theme.colorScheme.surfaceContainerLow,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final category in [null, ...PhraseCategory.values])
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: ChoiceChip(
                    key: ValueKey('phrase-category-${category?.name ?? "all"}'),
                    selected: category == _category,
                    onSelected: (selected) =>
                        setState(() => _category = selected ? category : null),
                    label: Text(_label(context, category)),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),
      ],
    );
  }

  String _label(BuildContext context, PhraseCategory? category) =>
      switch (category) {
        null => context.tr('كل العبارات'),
        PhraseCategory.greeting => context.tr('ترحيب وتعارف'),
        PhraseCategory.thanks => context.tr('شكر وتشجيع'),
        PhraseCategory.support => context.tr('فضفضة ودعم'),
        PhraseCategory.discussion => context.tr('نقاش وآراء'),
        PhraseCategory.cafe => context.tr('في القهوة'),
        PhraseCategory.plans => context.tr('الوقت والتواصل'),
      };

  Widget _results(BuildContext context, AsyncSnapshot<PhraseBook> snapshot) {
    if (snapshot.connectionState != ConnectionState.done) {
      return const SliverToBoxAdapter(
        child: Center(child: CircularProgressIndicator()),
      );
    }
    final results = (snapshot.data?.options ?? const <PhraseOption>[])
        .where(
          (phrase) =>
              (_category == null || phrase.category == _category) &&
              phrase.matches(_search.text, _source, _target),
        )
        .toList(growable: false);
    if (results.isEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Text(
            context.tr('مفيش عبارة مطابقة. جرّب كلمة تانية.'),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return SliverList.separated(
      itemCount: results.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final theme = Theme.of(context);
        final original = results[index].text(_source);
        final translation = results[index].text(_target);
        return ListTile(
          key: ValueKey('phrase-result-$index'),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 4,
            vertical: 6,
          ),
          title: Text(
            original,
            textDirection: contentDirection(original, _source),
            style: theme.textTheme.titleMedium,
          ),
          subtitle: Text(
            translation,
            textDirection: contentDirection(translation, _target),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => closePage<PhraseSelection>(context, (
            text: original,
            source: _source,
            target: _target,
          )),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .9,
          child: CustomScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                sliver: SliverToBoxAdapter(child: _controls(context)),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                sliver: FutureBuilder<PhraseBook>(
                  future: _book,
                  builder: _results,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
