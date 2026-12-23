part of 'demo.dart';

/// Aggregate counts only. The revision is private to the in-memory repository
/// and prevents a confirmation for one state from deleting a different one.
final class DeviceDataSummary {
  DeviceDataSummary._(this._owner, this._revision, _Board board)
    : posts = board.posts
          .where((p) => _mine(p) && p['parent_id'] == null)
          .length,
      replies = board.posts
          .where((p) => _mine(p) && p['parent_id'] != null)
          .length,
      answers = board.answers.length,
      impacts = board.impacts.where((r) => r.senderId == _Board._meId).length,
      reports = board.reports.length,
      blocked = board.blocked.length,
      notes = _noteCount(_owner.prefs.get(DemoShelf.notebook.key)),
      snapshots = _snapshots.where((k) => _owner.prefs.get(k) != null).length;

  static bool _mine(Json row) => row['author_id'] == _Board._meId;
  final DemoRepository _owner;
  final String _revision;
  final int posts,
      replies,
      answers,
      impacts,
      reports,
      blocked,
      notes,
      snapshots;
}

// Keep a narrow allow-list. In particular, never clear the entire preference
// store, remove the appearance setting, or touch a connected account.
const _snapshots = [
  _DemoStorage.legacy,
  _DemoStorage.previous,
  _DemoStorage.damaged,
];

final _related = [
  for (final shelf in DemoShelf.values) shelf.key,
  ..._snapshots,
  'ghareeb.saved.me',
  'ghareeb.readingLanguage.me',
  'ghareeb.topics.me',
  'ghareeb.activity.read.me',
  'ghareeb.drafts.v1.me',
];

enum DemoShelf {
  look('ghareeb.look.v1.me'),
  notebook('ghareeb.notebook.v1.me');

  const DemoShelf(this.key);
  final String key;
}

int _noteCount(Object? raw) {
  if (raw is! String) return 0;
  try {
    final list = jsonDecode(raw);
    return list is List ? list.length : 0;
  } on FormatException {
    return 0;
  }
}

extension DemoPrivacy on DemoRepository {
  // Keep private notes out of the board, its recovery copies and all RPCs.
  // Serialize with account erasure and reject stale saves from another tab.
  Future<void> saveShelf(DemoShelf shelf, Object? previous, String? next) =>
      _enqueue(() async {
        if (_retired) throw const CommunityError('gh_forbidden');
        final key = shelf.key;
        await prefs.reload();
        if (prefs.get(_DemoStorage.current) == null ||
            prefs.get(key) != previous) {
          throw const CommunityError('gh_changed');
        }
        await persistPreference(
          prefs,
          () => next == null ? prefs.remove(key) : prefs.setString(key, next),
        );
        await prefs.reload();
        if (prefs.get(key) != next) throw const CommunityError('gh_store');
      });

  String get _revision => jsonEncode([
    prefs.get(_DemoStorage.current),
    for (final key in _related) prefs.get(key),
  ]);

  Future<DeviceDataSummary> deviceData() => _enqueue(() async {
    if (_retired) throw const CommunityError('gh_forbidden');
    final board = await _storage.open();
    if (board == null) throw const CommunityError('gh_forbidden');
    return DeviceDataSummary._(this, _revision, board);
  });

  Future<void> eraseDeviceData(DeviceDataSummary consent) => _enqueue(() async {
    if (_retired || !identical(consent._owner, this)) {
      throw const CommunityError('gh_forbidden');
    }
    await withExclusivePreferences(prefs, () async {
      try {
        await prefs.reload();
        if (consent._revision != _revision) {
          throw const CommunityError('gh_changed');
        }
        final current = prefs.get(_DemoStorage.current);
        // Preserve the active board until *all* backups and secondary data are
        // confirmed absent on disk. A failed reset cannot trigger v1 recovery.
        for (final key in _related) {
          if (prefs.get(key) != null && !await prefs.remove(key)) {
            throw const CommunityError('gh_store');
          }
        }
        await prefs.reload();
        if (_related.any((key) => prefs.get(key) != null)) {
          throw const CommunityError('gh_store');
        }
        if (prefs.get(_DemoStorage.current) != current) {
          throw const CommunityError('gh_changed');
        }
        if (!await prefs.remove(_DemoStorage.current)) {
          throw const CommunityError('gh_store');
        }
        await prefs.reload();
        if (prefs.get(_DemoStorage.current) != null ||
            _related.any((key) => prefs.get(key) != null)) {
          throw const CommunityError('gh_store');
        }
        _retired = true;
      } catch (e) {
        // A remove can fail after the driver has changed its optimistic cache.
        try {
          await prefs.reload();
        } catch (_) {
          throw const CommunityError('gh_store');
        }
        if (e is CommunityError) rethrow;
        throw const CommunityError('gh_store');
      }
    });
  });
}
