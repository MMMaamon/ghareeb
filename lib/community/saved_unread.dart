import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'activity_state.dart';
import 'state.dart';

/// Index the current visible activity once for the whole saved screen. Use
/// the bookmark order, independent of who started or replied to the thread.
final savedUnreadProvider =
    Provider.autoDispose<Map<String, List<ReplyActivity>>>((ref) {
      final saved = ref.watch(savedProvider);
      if (saved.isEmpty) return const {};
      final read = ref.watch(readRepliesProvider);
      final byThread = <String, List<ReplyActivity>>{};
      for (final row in ref.watch(activityProvider)) {
        if (saved.contains(row.thread.id) && !read.contains(row.reply.id)) {
          (byThread[row.thread.id] ??= []).add(row);
        }
      }
      return Map.unmodifiable({
        for (final id in saved)
          if (byThread[id] case final rows?)
            id: List<ReplyActivity>.unmodifiable(rows),
      });
    });
