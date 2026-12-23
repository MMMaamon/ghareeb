import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/preferences.dart';
import '../data/post_intent.dart';
import '../data/repository.dart';
import '../topics/topics.dart';
import 'state.dart';

typedef Draft = ({String body, String topic, String kind});
typedef DraftMap = Map<String?, Draft>;

/// One original post (null) and one reply per discussion. Never cache the
/// quoted post, author details, or anything the member hasn't chosen to save.
final draftsProvider = NotifierProvider<Drafts, DraftMap>(Drafts.new);

class Drafts extends Notifier<DraftMap> {
  late String _key;
  bool _writing = false;
  // Only the single root draft can have an intent. Commit it with the
  // existing draft row, including when an unrelated reply draft changes.
  bool _rootIllustrated = false;
  bool get rootIllustrated => _rootIllustrated;
  PostIntent? _rootIntent;
  PostIntent? get rootIntent => _rootIntent;

  @override
  DraftMap build() {
    // AccountBoundary gives every account a fresh provider container. Keep
    // the key stable during a publish even if the next feed refresh fails.
    _rootIntent = null;
    _rootIllustrated = false;
    final prefix = ref.read(memberStoragePrefixProvider);
    final id = ref.read(communityProvider).requireValue.me!.id;
    _key = '$prefix.drafts.v1.$id';
    final raw = ref.read(localStoreProvider).get(_key);
    if (raw is! String) return const {};
    final drafts = <String?, Draft>{};
    try {
      final rows = jsonDecode(raw);
      if (rows is! List<dynamic>) return const {};
      for (final row in rows) {
        if (row case {
          'parent': String? parent,
          'body': String body,
          'topic': String topic,
          'kind': String kind,
        }) {
          final draft = (body: body, topic: topic, kind: kind);
          if (_valid(parent, draft)) {
            drafts[parent] = draft;
            if (parent == null) {
              _rootIntent = PostIntent.parse(row['intent']);
              _rootIllustrated =
                  row['illustrated'] == true &&
                  ref.read(repositoryProvider).demo;
            }
          }
        }
      }
    } on FormatException {
      // A malformed preference must not prevent opening the home screen.
      return const {};
    }
    return Map.unmodifiable(drafts);
  }

  bool _valid(String? parent, Draft draft) =>
      draft.body.trim().isNotEmpty &&
      draft.body.runes.length <= 1200 &&
      topics.containsKey(draft.topic) &&
      (parent == null
          ? draft.kind == 'ask' || draft.kind == 'story'
          : parent.isNotEmpty && draft.kind == 'reply');

  Future<void> save(
    String? parent,
    Draft draft, {
    PostIntent? intent,
    bool illustrated = false,
  }) async {
    if (illustrated && (parent != null || !ref.read(repositoryProvider).demo)) {
      throw const CommunityError('gh_invalid');
    }
    if (!_valid(parent, draft)) throw const CommunityError('gh_invalid');
    if (intent != null &&
        (parent != null ||
            !ref.read(communityProvider).requireValue.postIntents)) {
      throw const CommunityError('gh_invalid');
    }
    await _write(
      {...state, parent: draft},
      parent == null ? intent : _rootIntent,
      parent == null ? illustrated : _rootIllustrated,
    );
  }

  Future<void> remove(String? parent) async {
    if (state.containsKey(parent)) {
      await _write(
        {...state}..remove(parent),
        parent == null ? null : _rootIntent,
        parent != null && _rootIllustrated,
      );
    }
  }

  Future<void> clear() => _write(const {}, null, false);

  Future<void> _write(
    DraftMap next,
    PostIntent? intent,
    bool illustrated,
  ) async {
    if (_writing) throw const CommunityError('gh_busy');
    final store = ref.read(localStoreProvider);
    _writing = true;
    try {
      await persistPreference(store, () {
        if (next.isEmpty) return store.remove(_key);
        final rows = [
          for (final entry in next.entries)
            {
              'parent': entry.key,
              'body': entry.value.body,
              'kind': entry.value.kind,
              'topic': entry.value.topic,
              if (entry.key == null && intent != null) 'intent': intent.name,
              if (entry.key == null && illustrated) 'illustrated': true,
            },
        ];
        return store.setString(_key, jsonEncode(rows));
      });
      if (ref.mounted) {
        _rootIntent = intent;
        _rootIllustrated = illustrated;
        state = Map.unmodifiable(next);
      }
    } finally {
      _writing = false;
    }
  }
}
