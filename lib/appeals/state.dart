import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../community/state.dart';
import '../data/repository.dart';
import '../l10n/catalog.dart';
import 'repository.dart';

typedef AppealAccess = ({
  AppealsRepository client,
  String? member,
  bool moderator,
});

final appealAccessProvider = Provider.autoDispose<AppealAccess?>((ref) {
  final client = ref.watch(appealsProvider);
  if (client == null || ref.watch(repositoryProvider).demo) return null;
  final board = ref.watch(communityProvider);
  if (board.isLoading) return null;
  if (board.error case CommunityError(code: 'gh_suspended')) {
    // A suspended member cannot load the community. The server still checks
    // the current account and phone binding on each personal appeal request.
    return (client: client, member: null, moderator: false);
  }
  final data = board.asData?.value;
  if (data == null || data.me == null) return null;
  return (client: client, member: data.me!.id, moderator: data.moderator);
});

final appealListProvider = FutureProvider.autoDispose
    .family<List<AppealCase>, bool>((ref, review) {
      final access = ref.watch(appealAccessProvider);
      if (access == null || (review && !access.moderator)) {
        throw const CommunityError('gh_forbidden');
      }
      return review ? access.client.queue() : access.client.mine();
    }, retry: (_, _) => null);

String appealIssue(Object error) =>
    switch (error is CommunityError ? error.code : '') {
      'gh_stale' => tr('فيه قرار أحدث. ارجع للمسؤول قبل تغيير الإجراء.'),
      'gh_duplicate' => tr('سبق إرسال الاعتراض ده. حدّث القائمة لمتابعته.'),
      'gh_missing' => tr('القرار ده مبقاش متاح للمراجعة. حدّث القائمة.'),
      'gh_unavailable' => tr('الاعتراضات مش متاحة على الخادم ده حاليًا.'),
      'gh_forbidden' => tr('مراجعة الطلب ده مش متاحة لحسابك.'),
      _ => errorText(error),
    };
