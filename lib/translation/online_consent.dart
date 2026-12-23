import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../community/state.dart';
import 'online.dart';

/// Manual taps and automatic feed reading have separate permissions.
/// Neither is persisted. Switching members or repositories revokes both.
typedef OnlineConsent = ({bool manual, bool automatic});

final onlineConsentProvider =
    NotifierProvider<ConsentController, OnlineConsent>(ConsentController.new);

class ConsentController extends Notifier<OnlineConsent> {
  static const _off = (manual: false, automatic: false);

  @override
  OnlineConsent build() {
    ref.watch(repositoryProvider);
    ref.watch(communityProvider.select((s) => s.asData?.value.me?.id));
    ref.watch(onlineFactoryProvider);
    return _off;
  }

  void allowManual() => state = (manual: true, automatic: state.automatic);
  void automatic(bool enabled) =>
      state = (manual: state.manual, automatic: enabled);
  void revoke() => state = _off;
}
