import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/preferences.dart';
import '../data/repository.dart';
import '../l10n/messages.dart';
import '../navigation/page_actions.dart';
import '../topics/topics.dart';
import 'state.dart';

final followedProvider = NotifierProvider<FollowedTopics, Set<String>>(
  FollowedTopics.new,
);

/// The topic list is private to the current profile on this installation.
/// Only known topic IDs are persisted. Never store discussion text here.
class FollowedTopics extends Notifier<Set<String>> {
  String? _key;
  bool _writing = false;

  @override
  Set<String> build() {
    final member = ref.watch(communityProvider.select((v) => v.value?.me?.id));
    if (member == null) {
      _key = null;
      return const {};
    }
    _key = '${ref.watch(memberStoragePrefixProvider)}.topics.$member';
    final stored = ref.watch(localStoreProvider).get(_key!);
    return Set.unmodifiable(
      stored is List<Object?>
          ? topics.keys.where(stored.contains)
          : const <String>[],
    );
  }

  Future<void> save(Set<String> choices) async {
    if (_writing) throw const CommunityError('gh_busy');
    final next = topics.keys.where(choices.contains).toList();
    final key = _key;
    if (key == null) throw const CommunityError('gh_forbidden');
    final store = ref.read(localStoreProvider);
    _writing = true;
    try {
      await persistPreference(store, () => store.setStringList(key, next));
      if (ref.mounted && key == _key) state = Set.unmodifiable(next);
    } finally {
      _writing = false;
    }
  }
}

Future<bool> manageTopics(
  BuildContext context,
  Map<String, int> counts,
) async =>
    await showPageDialog<bool>(
      context: context,
      builder: (_) => _TopicPicker(counts),
    ) ??
    false;

class _TopicPicker extends ConsumerStatefulWidget {
  const _TopicPicker(this.counts);
  final Map<String, int> counts;

  @override
  ConsumerState<_TopicPicker> createState() => _TopicPickerState();
}

class _TopicPickerState extends ConsumerState<_TopicPicker> {
  late final choices = Set.of(ref.read(followedProvider));
  bool saving = false;
  String? failure;

  Future<void> save() async {
    if (saving) return;
    setState(() {
      saving = true;
      failure = null;
    });
    try {
      await ref.read(followedProvider.notifier).save(choices);
      if (mounted) finishPage<bool>(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        saving = false;
        failure = errorText(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    return PopScope<bool>(
      canPop: !saving,
      child: Dialog(
        constraints: const BoxConstraints(maxWidth: 460),
        insetPadding: const EdgeInsets.all(12),
        clipBehavior: Clip.antiAlias,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      context.tr('مجتمعاتي'),
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: context.tr('إغلاق'),
                    onPressed: saving ? null : () => closePage<bool>(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              Text(
                context.tr(
                  'اختار المجتمعات اللي تحب تتابعها في مكان واحد. اختياراتك بتتحفظ على الجهاز ده بس.',
                ),
                style: TextStyle(color: c.onSurfaceVariant, height: 1.65),
              ),
              const SizedBox(height: 14),
              for (final MapEntry(key: id, value: topic) in topics.entries)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: choices.contains(id)
                        ? c.primaryContainer
                        : c.surfaceContainerLow,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                        color: choices.contains(id)
                            ? c.primary
                            : Colors.transparent,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: CheckboxListTile(
                      key: ValueKey('follow-$id'),
                      contentPadding: const EdgeInsetsDirectional.only(
                        start: 12,
                        end: 6,
                      ),
                      secondary: Icon(
                        topic.icon,
                        color: topicInk(context, topic),
                      ),
                      title: Text(
                        topic.label,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      subtitle: Text(
                        context.tr('النقاشات المتاحة  {0}', [
                          widget.counts[id] ?? 0,
                        ]),
                        style: TextStyle(
                          fontSize: 13,
                          color: c.onSurfaceVariant,
                        ),
                      ),
                      value: choices.contains(id),
                      onChanged: saving
                          ? null
                          : (picked) => setState(() {
                              if (picked == true) {
                                choices.add(id);
                              } else {
                                choices.remove(id);
                              }
                            }),
                    ),
                  ),
                ),
              if (failure != null)
                Text(failure!, style: TextStyle(color: c.error)),
              const SizedBox(height: 8),
              FilledButton(
                key: const ValueKey('save-topics'),
                onPressed: saving ? null : save,
                child: Text(
                  saving
                      ? context.tr('جارٍ الحفظ…')
                      : choices.isEmpty
                      ? context.tr('حفظ وعرض الكل')
                      : context.tr('حفظ وعرض مجتمعاتي'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
