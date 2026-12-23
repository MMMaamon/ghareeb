import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../community/drafts.dart';
import '../community/following.dart';
import '../community/state.dart';
import '../data/demo.dart';
import '../data/repository.dart';
import '../l10n/messages.dart';
import '../navigation/page_actions.dart';
import '../styles/brand.dart';
import 'demo_boundary.dart';

const _title = 'بياناتي على الجهاز';

class DeviceDataButton extends ConsumerWidget {
  const DeviceDataButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(repositoryProvider);
    final restart = ref.watch(restartDemoProvider);
    if (repo is! DemoRepository ||
        restart == null ||
        ref.watch(memberStoragePrefixProvider) != 'ghareeb') {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: OutlinedButton.icon(
        key: const ValueKey('device-data'),
        onPressed: () =>
            pushPage<void>(context, (_) => _DeviceData(repo, restart)),
        icon: const Icon(Icons.privacy_tip_outlined),
        label: Text(context.tr(_title), textAlign: TextAlign.center),
      ),
    );
  }
}

class _DeviceData extends ConsumerStatefulWidget {
  const _DeviceData(this.repo, this.restart);

  final DemoRepository repo;
  final VoidCallback restart;

  @override
  ConsumerState<_DeviceData> createState() => _DeviceDataState();
}

class _DeviceDataState extends ConsumerState<_DeviceData> {
  late Future<DeviceDataSummary> _read = widget.repo.deviceData();
  bool _busy = false;

  Future<void> _erase(DeviceDataSummary summary) async {
    if (_busy) return;
    final yes = await showPageDialog<bool>(
      context: context,
      builder: (context) {
        final c = Theme.of(context).colorScheme;
        return AlertDialog(
          scrollable: true,
          title: Text(tr('تمسح بيانات التجربة نهائيًا؟')),
          content: Text(
            tr(
              'هتتمسح شخصيتك وكل بياناتها، بما فيها الدفتر والغلاف والمسودات والبلاغات ونُسخ الاستعادة. هترجع لاختيار شخصية جديدة ومش هتقدر تتراجع. اقفل أي نافذة تانية مفتوحة لنفس التجربة الأول.',
            ),
            style: TextStyle(height: 1.65),
          ),
          actions: [
            TextButton(
              onPressed: () => closePage(context, false),
              child: Text(tr('إلغاء')),
            ),
            FilledButton(
              key: const ValueKey('confirm-erase'),
              style: FilledButton.styleFrom(
                backgroundColor: c.error,
                foregroundColor: c.onError,
              ),
              onPressed: () => closePage(context, true),
              child: Text(tr('مسح نهائي')),
            ),
          ],
        );
      },
    );
    if (yes != true || !mounted || _busy) return;
    if (!identical(widget.repo, ref.read(repositoryProvider))) return;
    setState(() => _busy = true);
    try {
      await widget.repo.eraseDeviceData(summary);
    } catch (error) {
      if (!mounted) return;
      final reason = error is CommunityError ? error.code : '';
      final message = switch (reason) {
        'gh_changed' => tr(
          'البيانات اتغيّرت بعد فتح الصفحة. افتحها تاني وراجعها قبل المسح.',
        ),
        'gh_busy' => tr('لسه فيه تغييرات بتتحفظ. استنى لحظة وجرب تاني.'),
        _ => tr(
          'ممكن يكون جزء من البيانات اتمسح. راجع البيانات بعد فتح التجربة من جديد وحاول تاني.',
        ),
      };
      await showPageDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          scrollable: true,
          title: Text(tr('تعذّر إتمام المسح')),
          content: Text(message, style: const TextStyle(height: 1.65)),
          actions: [
            FilledButton(
              onPressed: () => closePage(context),
              child: Text(tr('إعادة فتح التجربة')),
            ),
          ],
        ),
      );
    }
    // A failed storage operation can leave some local preferences removed.
    // Recreate the scope on both paths so those never reappear from RAM.
    if (mounted) widget.restart();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final saved = ref.watch(savedProvider.select((s) => s.length));
    final drafts = ref.watch(draftsProvider.select((s) => s.length));
    final topics = ref.watch(followedProvider.select((s) => s.length));
    return PopScope<void>(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !_busy,
          title: Text(context.tr(_title)),
        ),
        body: SafeArea(
          child: FutureBuilder<DeviceDataSummary>(
            future: _read,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                  child: TextButton.icon(
                    icon: const Icon(Icons.refresh),
                    onPressed: () =>
                        setState(() => _read = widget.repo.deviceData()),
                    label: Text(context.tr('تعذّر عرض البيانات. حاول تاني')),
                  ),
                );
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final data = snapshot.requireData;
              return SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 580),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Paper(
                          padding: const EdgeInsets.all(16),
                          color: colors.primaryContainer,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.devices_outlined,
                                color: colors.primary,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  context.tr(
                                    'البيانات دي موجودة في التجربة المفتوحة هنا بس. مفيش مزامنة أو إرسال للبلاغات. التخزين غير مشفّر، فخلي بالك لو الجهاز مشترك.',
                                  ),
                                  style: TextStyle(
                                    height: 1.7,
                                    color: colors.onPrimaryContainer,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        _Counts(
                          title: context.tr('مساهماتي'),
                          rows: [
                            (context.tr('المنشورات'), data.posts),
                            (context.tr('الردود'), data.replies),
                            (context.tr('إجابات المواقف'), data.answers),
                            (
                              context.tr('التقديرات اللي اخترتها'),
                              data.impacts,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _Counts(
                          title: context.tr('المحفوظ على الجهاز'),
                          rows: [
                            (context.tr('النقاشات المحفوظة'), saved),
                            (context.tr('المسودات'), drafts),
                            (context.tr('ملاحظات دفتري'), data.notes),
                            (context.tr('المجتمعات المتابَعة'), topics),
                            (context.tr('الشخصيات المحظورة'), data.blocked),
                            (context.tr('البلاغات المحلية'), data.reports),
                            (context.tr('نُسخ سابقة أو تالفة'), data.snapshots),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          context.tr(
                            'العدد يشمل المحتوى المخفي بالحظر. المسح بيشمل حالة قراءة الردود واختيار الظهور في «شبهك». مظهر التطبيق هيفضل زي ما اخترته.',
                          ),
                          style: TextStyle(
                            color: colors.onSurfaceVariant,
                            height: 1.65,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 14),
                        OutlinedButton.icon(
                          key: const ValueKey('erase-device-data'),
                          onPressed: _busy ? null : () => _erase(data),
                          icon: const Icon(Icons.delete_outline_rounded),
                          label: Text(
                            _busy
                                ? context.tr('جارٍ المسح…')
                                : context.tr('مسح بيانات التجربة'),
                            textAlign: TextAlign.center,
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: colors.error,
                            side: BorderSide(color: colors.error),
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Counts extends StatelessWidget {
  const _Counts({required this.title, required this.rows});
  final String title;
  final List<(String, int)> rows;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Paper(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              title,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 10),
          for (final (label, count) in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: MergeSemantics(
                child: Row(
                  children: [
                    Expanded(child: Text(label)),
                    const SizedBox(width: 10),
                    Text(
                      MaterialLocalizations.of(context).formatDecimal(count),
                      style: TextStyle(
                        color: colors.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
