import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../community/state.dart';
import '../privacy/session_mode.dart';
import 'sheet.dart';

final fieldOwnerProvider = Provider<String?>((ref) {
  if (!ref.watch(repositoryProvider).demo ||
      ref.watch(temporarySessionProvider)) {
    return null;
  }
  return ref.watch(
    communityProvider.select((value) => value.asData?.value.me?.id),
  );
});

// Kept in the current container across route changes. A new repository,
// guest boundary, or member must never inherit the previous worksheet.
final fieldProvider = NotifierProvider<FieldRecord, FieldSheet>(
  FieldRecord.new,
);

class FieldRecord extends Notifier<FieldSheet> {
  @override
  FieldSheet build() {
    ref.watch(repositoryProvider);
    ref.watch(fieldOwnerProvider);
    return const FieldSheet.empty();
  }

  void replace(FieldSheet next) {
    if (ref.read(fieldOwnerProvider) != null) state = next;
  }
}
