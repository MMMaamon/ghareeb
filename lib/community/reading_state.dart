import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/language.dart';
import '../l10n/messages.dart';
import '../translation/engine.dart';
import '../translation/online.dart';
import '../translation/online_consent.dart';
import '../translation/online_hint.dart';
import 'state.dart';

/// All illustrated examples in the viewport use the same immutable catalogue.
/// This avoids starting a separate device translation for each sample post.
final readingCatalogProvider = FutureProvider.autoDispose
    .family<Messages, AppLanguage>(
      (_, language) => const MessageDelegate().load(language.locale),
      retry: (_, _) => null,
    );

typedef ReadingRequest = ({String id, AppLanguage target});

/// Use only IDs and a language in provider keys and diagnostics. Resolve the
/// visible source again on edits or access changes. Disposing the last card
/// releases the device request, including a pending language detector.
final readingEntryProvider = FutureProvider.autoDispose
    .family<Translation?, ReadingRequest>((ref, request) async {
      ref.watch(repositoryProvider);
      final source = ref.watch(
        communityProvider.select((state) {
          final board = state.asData?.value;
          final entry = board?.entries[request.id];
          if (entry == null ||
              board?.me == null ||
              entry.translationSource != null) {
            return null;
          }
          return (
            reader: board!.me!.id,
            author: entry.authorId,
            text: entry.body,
          );
        }),
      );
      if (source == null || source.text.trim().isEmpty) return null;
      final factory = ref.watch(onlineFactoryProvider);
      final allowed =
          factory != null &&
          ref.watch(onlineConsentProvider.select((s) => s.automatic));
      final engine = TranslationEngine(
        ref.watch(readingTranslatorFactoryProvider)(),
      );
      ref.onDispose(engine.close);
      final Translation local;
      try {
        local = await engine.run(text: source.text, target: request.target);
      } finally {
        engine.close();
      }
      if (!allowed ||
          !ref.mounted ||
          local.text != null ||
          local.status == TranslationStatus.same) {
        return local;
      }
      final from = local.source ?? onlineHint(source.text);
      if (from == null || from == request.target) return local;
      final relay = factory();
      ref.onDispose(relay.close);
      final result = await relay.run(
        text: source.text,
        source: from,
        target: request.target,
      );
      if (!ref.mounted || result.text == null) return local;
      return Translation(
        TranslationStatus.machine,
        source: from,
        text: result.text,
      );
    }, retry: (_, _) => null);
