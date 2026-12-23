import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/language.dart';
import '../l10n/messages.dart';
import '../navigation/page_actions.dart';
import 'engine.dart';
import 'reader_navigation.dart';
import 'sheet.dart';
import 'translate_button.dart';

class ReaderItem {
  const ReaderItem({
    required this.id,
    required this.author,
    required this.text,
    this.original,
  });

  final String id, author, text;

  /// Only supplied for examples in the bundled Arabic catalogue.
  final String? original;
}

typedef VisibleMessages = List<ReaderItem> Function(WidgetRef);

class TranslationReaderButton extends StatelessWidget {
  const TranslationReaderButton({
    super.key,
    required this.startId,
    required this.items,
    this.color,
    this.tooltip,
    this.initialTarget,
  });

  final String startId;
  final VisibleMessages items;
  final Color? color;
  final String? tooltip;
  final AppLanguage? initialTarget;

  @override
  Widget build(BuildContext context) => TranslationIcon(
    label: tooltip ?? context.tr('ترجمة المحادثة'),
    color: color,
    onPressed: () {
      final scope = ProviderScope.containerOf(context, listen: false);
      showPageSheet<void>(
        context: context,
        constraints: translationWidth,
        builder: (_) => UncontrolledProviderScope(
          container: scope,
          child: _MessageReader(
            startId: startId,
            items: items,
            target: initialTarget,
          ),
        ),
      );
    },
  );
}

class _MessageReader extends ConsumerStatefulWidget {
  const _MessageReader({
    required this.startId,
    required this.items,
    this.target,
  });
  final String startId;
  final VisibleMessages items;
  final AppLanguage? target;

  @override
  ConsumerState<_MessageReader> createState() => _MessageReaderState();
}

class _MessageReaderState extends ConsumerState<_MessageReader> {
  late String _current = widget.startId;
  late AppLanguage? _target = widget.target;

  @override
  Widget build(BuildContext context) {
    // Resolve by id on every change. Reporting a neighbour must not silently
    // switch the current message, and losing access must dismiss the reader.
    final visible = widget.items(ref);
    final index = visible.indexWhere((item) => item.id == _current);
    if (index < 0) return const TranslationUnavailable();
    final item = visible[index];
    _target ??= defaultTarget(
      context,
      source: item.original == null
          ? scriptHint(item.text)
          : AppLanguage.arabic,
    );
    return TranslationSheet(
      key: ValueKey((item.id, item.text, item.original)),
      content: item.original ?? item.text,
      example: item.original != null,
      localOnly: true,
      conversation: true,
      initialTarget: _target!,
      onTargetChanged: (value) => _target = value,
      navigation: visible.length == 1
          ? null
          : ReaderNavigation(
              messages: true,
              author: item.author,
              position: index,
              count: visible.length - 1,
              go: (next) => setState(() => _current = visible[next].id),
            ),
    );
  }
}
