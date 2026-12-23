import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repository.dart';

/// Provided only in the debug loopback environment when its optional SQL
/// extension is installed. A paused chat service does not stop appeals.
final appealsProvider = Provider<AppealsRepository?>((_) => null);

abstract interface class AppealsRepository {
  Future<List<AppealCase>> mine();
  Future<List<AppealCase>> queue();
  Future<void> submit(String id, String reason);
  Future<void> decide(String id, AppealDecision decision);
}

enum AppealDecision { uphold, overturn }

enum AppealStatus { available, pending, upheld, overturned }

enum Sanction { hide, suspend }

enum CaseTarget { post, answer, message }

/// The client never retains a raw report. Evidence can only be decoded on
/// the review path, even if a personal history response has extra fields.
class AppealCase {
  AppealCase._(Json row, {required bool review})
    : id = row['id'] as String,
      action = Sanction.values.byName(row['action'] as String),
      target = CaseTarget.values.byName(row['target'] as String),
      status = AppealStatus.values.byName(row['status'] as String),
      created = DateTime.parse(row['created_at'] as String),
      submitted = _time(row['submitted_at']),
      resolved = _time(row['resolved_at']),
      evidence = review
          ? (reason: row['reason'] as String, body: row['body'] as String?)
          : null {
    if (review && status != AppealStatus.pending) {
      throw const FormatException('Expected a pending appeal');
    }
  }

  AppealCase.mine(Json row) : this._(row, review: false);
  AppealCase.review(Json row) : this._(row, review: true);

  static DateTime? _time(Object? value) =>
      value == null ? null : DateTime.parse(value as String);

  final String id;
  final Sanction action;
  final CaseTarget target;
  final AppealStatus status;
  final DateTime created;
  final DateTime? submitted, resolved;
  final ({String reason, String? body})? evidence;
}

const appealReasonLimit = 280;

bool validAppealReason(String reason) {
  final length = reason.trim().runes.length;
  return length > 0 && length <= appealReasonLimit;
}
