import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/mobile/storage_retry.dart';
import 'package:ghareeb/privacy/demo_boundary.dart';
import 'package:ghareeb/privacy/session_mode.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

void main() {
  testWidgets('Retry never offers a trial unless explicitly enabled', (
    t,
  ) async {
    await t.pumpWidget(
      StorageRetry(
        openStores: () async => false,
        launch: () async => throw StateError('Unexpected launch'),
      ),
    );
    expect(find.byKey(const ValueKey('storage-trial')), findsNothing);
    await t.tap(find.text('إعادة المحاولة'));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('storage-trial')), findsNothing);
  });

  testWidgets('Storage unavailable in demo: explicit trial skips disk', (
    t,
  ) async {
    await t.pumpWidget(
      StorageRetry(
        openStores: () async => throw StateError('Unexpected retry'),
        launch: () async => throw StateError('Unexpected launch'),
        trial: const DemoBoundary.trial(),
      ),
    );
    await t.tap(find.byKey(const ValueKey('storage-trial')));
    await t.pumpAndSettle();
    final container = ProviderScope.containerOf(
      t.element(find.byKey(const ValueKey('enter'))),
      listen: false,
    );
    expect(container.read(temporarySessionProvider), isTrue);
    expect(container.read(sessionControlsProvider)?.trialOnly, isTrue);
  });
}
