part of 'feed.dart';

enum _WidenSearch {
  kinds('لقينا نتائج لبحثك في أنواع تانية من النقاشات.'),
  saved('فيه نتائج في مجتمعات تانية من محفوظاتك.'),
  topics('لقينا نتائج لبحثك في مجتمعات تانية.');

  const _WidenSearch(this._message);
  final String _message;
  String get message => tr(_message);
}

/// Build the empty state from the same visible search snapshot as the list.
/// Each optional reset is present only while its corresponding filter is on.
class _EmptyFeed extends StatelessWidget {
  const _EmptyFeed({
    required this.feed,
    required this.index,
    required this.saved,
    required this.collection,
    required this.clearCollection,
    required this.clearFilter,
    required this.showRead,
  });

  final DiscussionFeed feed;
  final DiscussionSearch index;
  final Set<String>? saved;
  final String? collection;
  final VoidCallback clearCollection;
  final VoidCallback? clearFilter, showRead;

  bool get searching => feed.query.isNotEmpty;
  bool get noTopics => feed.followedTopics?.isEmpty ?? false;
  bool get scoped => feed.topic != null || feed.followedTopics != null;

  // First try removing only the kind filter. Never broaden a bookmark
  // search beyond its saved IDs, even if that set happens to be empty.
  _WidenSearch? _widening() {
    if (!searching) return null;
    if (clearFilter != null &&
        index
            .find(
              query: feed.query,
              topic: feed.saved ? collection : feed.topic,
              saved: saved,
              followedTopics: feed.followedTopics,
            )
            .isNotEmpty) {
      return _WidenSearch.kinds;
    }
    if (feed.saved) {
      if (collection != null &&
          index.find(query: feed.query, saved: saved).isNotEmpty) {
        return _WidenSearch.saved;
      }
      return null;
    }
    if (scoped &&
        feed.onSearchAllTopics != null &&
        index.find(query: feed.query).isNotEmpty) {
      return _WidenSearch.topics;
    }
    return null;
  }

  IconData get _icon {
    if (searching) return Icons.search_off_rounded;
    if (noTopics) return Icons.interests_outlined;
    if (feed.saved) return Icons.bookmark_outline_rounded;
    return Icons.forum_outlined;
  }

  String get _message {
    if (showRead != null) {
      return searching || clearFilter != null || collection != null
          ? tr('مفيش ردود جديدة بالاختيارات دي.')
          : tr('قرأت كل الردود في محفوظاتك.');
    }
    if (noTopics) {
      return tr('اختار المجتمعات اللي تهمّك عشان تتابع نقاشاتها هنا.');
    }
    if (searching) return tr('مفيش نقاشات مطابقة لبحثك.');
    if (clearFilter != null) return tr('مفيش نقاشات بالاختيار ده حاليًا.');
    if (feed.saved) return tr('مفيش مشاركات محفوظة هنا.');
    return tr('مفيش مشاركات هنا لسه.');
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final alternative = _widening();
    return Paper(
      child: Column(
        children: [
          CircleAvatar(
            radius: 36,
            backgroundColor: c.primaryContainer,
            child: Icon(_icon, size: 36, color: c.primary),
          ),
          const SizedBox(height: 16),
          Text(
            alternative?.message ?? _message,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
          if (showRead != null && alternative == null)
            FilledButton.tonal(
              key: const ValueKey('saved-unread-reset'),
              onPressed: showRead,
              child: Text(context.tr('إلغاء تصفية الردود الجديدة')),
            ),
          if (feed.saved &&
              showRead == null &&
              !searching &&
              clearFilter == null) ...[
            const SizedBox(height: 8),
            Text(
              context.tr(
                'اضغط على علامة الحفظ تحت أي نقاش عشان ترجع له هنا من نفس الجهاز.',
              ),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: c.onSurfaceVariant,
                fontSize: 15,
                height: 1.65,
              ),
            ),
            const SizedBox(height: 18),
            FilledButton.tonal(
              onPressed: () => feed.onTopic(null),
              child: Text(context.tr('تصفّح النقاشات')),
            ),
          ],
          if (alternative == _WidenSearch.saved)
            FilledButton.tonal(
              key: const ValueKey('saved-expand'),
              onPressed: () {
                clearCollection();
                clearFilter?.call();
              },
              child: Text(context.tr('ابحث في كل المحفوظات')),
            )
          else if (alternative != null) ...[
            const SizedBox(height: 12),
            FilledButton.tonal(
              key: const ValueKey('widen-search'),
              onPressed: alternative == _WidenSearch.kinds
                  ? clearFilter
                  : feed.onSearchAllTopics,
              child: Text(
                alternative == _WidenSearch.kinds
                    ? context.tr('البحث في كل الأنواع')
                    : context.tr('البحث في كل المجتمعات'),
                textAlign: TextAlign.center,
              ),
            ),
          ] else if (noTopics && feed.onManage != null)
            TextButton(
              onPressed: feed.onManage,
              child: Text(context.tr('إدارة المجتمعات')),
            )
          else if (searching && feed.onClearSearch != null)
            TextButton.icon(
              key: const ValueKey('clear-empty-search'),
              onPressed: () {
                clearFilter?.call();
                feed.onClearSearch!();
              },
              icon: const Icon(Icons.close_rounded, size: 19),
              label: Text(
                clearFilter != null
                    ? context.tr('مسح البحث والتصفية')
                    : context.tr('مسح البحث'),
              ),
            )
          else if (clearFilter != null || scoped)
            TextButton(
              onPressed: clearFilter ?? () => feed.onTopic(null),
              child: Text(
                clearFilter != null
                    ? context.tr('عرض الكل')
                    : context.tr('تصفّح كل المجتمعات'),
              ),
            ),
        ],
      ),
    );
  }
}
