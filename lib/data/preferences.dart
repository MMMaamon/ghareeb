import 'package:shared_preferences/shared_preferences.dart';

import 'repository.dart';

final _gates = Expando<_WriteGate>();

class _WriteGate {
  int writes = 0;
  bool erasing = false;
}

/// A reset must never overlap a pending bookmark, draft or other local write.
/// Scope the gate to the store instance, not a static global busy flag.
Future<void> withExclusivePreferences(
  SharedPreferences store,
  Future<void> Function() erase,
) async {
  final gate = _gates[store] ??= _WriteGate();
  if (gate.erasing || gate.writes != 0) throw const CommunityError('gh_busy');
  gate.erasing = true;
  try {
    await erase();
  } finally {
    gate.erasing = false;
  }
}

/// SharedPreferences mutates its cache before a write is confirmed.
/// Roll it back from disk on failure. Callers commit UI state only on success.
Future<void> persistPreference(
  SharedPreferences store,
  Future<bool> Function() write,
) async {
  final gate = _gates[store] ??= _WriteGate();
  if (gate.erasing) throw const CommunityError('gh_busy');
  gate.writes++;
  try {
    try {
      if (await write()) return;
    } catch (_) {
      // Some drivers return false and others throw.
    }
    try {
      await store.reload();
    } catch (_) {
      // A failed reload must not obscure the original storage failure.
    }
    throw const CommunityError('gh_store');
  } finally {
    gate.writes--;
  }
}
