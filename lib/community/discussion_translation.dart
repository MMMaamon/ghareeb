import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models.dart';
import '../data/repository.dart';
import '../l10n/language.dart';
import '../l10n/messages.dart';
import '../navigation/page_actions.dart';
import '../privacy/guest_session.dart';
import '../translation/reader_navigation.dart';
import '../translation/sheet.dart';
import '../translation/translate_button.dart';
import 'reading_controls.dart';
import 'state.dart';

/// Store only identifiers. Resolve the post and its neighbours from the
/// reader's current board each time, including after a block or deletion.
class DiscussionReaderButton extends ConsumerWidget {
  const DiscussionReaderButton({
    super.key,
    required this.entry,
    required this.target,
  });
  final Entry entry;
  final AppLanguage target;

  @override
  Widget build(BuildContext context, WidgetRef ref) => TextButton.icon(
    icon: const Icon(Icons.menu_book_outlined, size: 18),
    label: Text(context.tr('قارئ النقاش')),
    onPressed: () {
      final repository = ref.read(repositoryProvider);
      final reader = ref.read(communityProvider).asData?.value.me?.id;
      if (reader == null) return;
      final localOnly = GuestSession.active(context);
      final root = entry.parent ?? entry.id;
      final start = entry.id;
      showPageSheet<void>(
        context: context,
        constraints: translationWidth,
        builder: (_) => _Reader(
          reader: reader,
          repository: repository,
          root: root,
          start: start,
          initialTarget: target,
          localOnly: localOnly,
        ),
      );
    },
  );
}

class _Reader extends ConsumerStatefulWidget {
  const _Reader({
    required this.reader,
    required this.repository,
    required this.root,
    required this.start,
    required this.initialTarget,
    required this.localOnly,
  });
  final String reader, root, start;
  final CommunityRepository repository;
  final AppLanguage initialTarget;
  final bool localOnly;

  @override
  ConsumerState<_Reader> createState() => _ReaderState();
}

class _ReaderState extends ConsumerState<_Reader> {
  late String _current = widget.start;
  late AppLanguage _target = widget.initialTarget;

  @override
  Widget build(BuildContext context) {
    final board = ref.watch(communityProvider).asData?.value;
    final entry = board?.entries[_current];
    if (!identical(ref.watch(repositoryProvider), widget.repository) ||
        board == null ||
        board.me?.id != widget.reader ||
        entry == null ||
        (entry.parent ?? entry.id) != widget.root ||
        !board.entries.containsKey(widget.root)) {
      return const TranslationUnavailable();
    }
    final replies = board.replies[widget.root] ?? const <Entry>[];
    final position = entry.parent == null
        ? 0
        : 1 + replies.indexWhere((item) => item.id == entry.id);
    void go(int index) {
      final next = index == 0 ? widget.root : replies[index - 1].id;
      setState(() => _current = next);
    }

    return TranslationSheet(
      key: ObjectKey(entry),
      content: entry.translationSource ?? entry.body,
      example: entry.translationSource != null,
      initialTarget: _target,
      targetAction: (target) => ApplyReadingLanguage(target),
      onTargetChanged: (value) => _target = value,
      localOnly: widget.localOnly,
      navigation: replies.isEmpty
          ? null
          : ReaderNavigation(
              author: board.members[entry.authorId]!.name,
              position: position,
              count: replies.length,
              go: go,
            ),
    );
  }
}
