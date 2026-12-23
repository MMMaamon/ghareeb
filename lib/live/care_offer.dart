part of 'network.dart';

/// Shown above every page, including an editor that is still closing, until
/// the author closes it. It does not move keyboard focus.
class _CareOffer extends StatelessWidget {
  const _CareOffer({required this.offer, required this.child});
  final ValueNotifier<bool> offer;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(child: child),
      Align(
        alignment: Alignment.bottomCenter,
        child: ValueListenableBuilder(
          valueListenable: offer,
          builder: (context, visible, _) =>
              visible ? _card(context) : const SizedBox.shrink(),
        ),
      ),
    ],
  );

  Widget _card(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return SafeArea(
      minimum: const EdgeInsets.all(12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Semantics(
          container: true,
          liveRegion: true,
          child: Material(
            key: const ValueKey('care-offer'),
            color: c.surface,
            elevation: 8,
            borderRadius: BorderRadius.circular(18),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    context.tr('كلامك وصل، وانت مهم'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    context.tr(
                      'لو بتفكر تأذي نفسك، كلّم حد بتثق فيه دلوقتي وما تفضلش لوحدك. في مصر، خط الدعم النفسي ١٦٣٢٨ شغّال ٢٤ ساعة. لو فيه خطر قريب، اطلب الإسعاف ١٢٣. لو برّه مصر، اتصل بالطوارئ في بلدك.',
                    ),
                    style: const TextStyle(height: 1.7),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    context.tr('محدش غيرك شايف الرسالة دي.'),
                    style: TextStyle(fontSize: 13, color: c.onSurfaceVariant),
                  ),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton(
                      key: const ValueKey('care-close'),
                      onPressed: () => offer.value = false,
                      child: Text(context.tr('إغلاق')),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
