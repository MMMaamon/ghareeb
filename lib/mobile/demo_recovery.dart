import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../community/state.dart';
import '../data/demo.dart';
import '../data/repository.dart';
import '../l10n/messages.dart';
import '../navigation/page_actions.dart';
import '../styles/brand.dart';

class DemoRecovery extends ConsumerStatefulWidget {
  const DemoRecovery(this.repository, {super.key});
  final DemoRepository repository;
  @override
  ConsumerState<DemoRecovery> createState() => _DemoRecoveryState();
}

class _DemoRecoveryState extends ConsumerState<DemoRecovery> {
  bool busy = false;
  String? error;
  Future<void> restore() async {
    final yes = await showPageDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(tr('ترجع للنسخة السابقة؟')),
        content: Text(
          tr(
            'هنحتفظ بنسخة من البيانات التالفة. آخر تغييراتك ممكن ما تظهرش بعد الاستعادة. هنقفل الظهور في «شبهك» لحد ما تفعّله بنفسك. راجع قائمة الحظر بعد الرجوع.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => closePage(context),
            child: Text(tr('إلغاء')),
          ),
          FilledButton(
            onPressed: () => closePage(context, true),
            child: Text(tr('تأكيد الاستعادة')),
          ),
        ],
      ),
    );
    if (!mounted || yes != true) return;
    setState(() => busy = true);
    try {
      await widget.repository.restorePrevious();
      if (mounted) ref.invalidate(communityProvider);
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = errorText(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final available = widget.repository.canRestore;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const GhareebMark(width: 80),
                  const SizedBox(height: 24),
                  Text(
                    errorText(const CommunityError('gh_corrupt')),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  if (available)
                    FilledButton(
                      onPressed: busy ? null : restore,
                      child: Text(context.tr('استعادة النسخة السابقة')),
                    )
                  else
                    Text(
                      context.tr(
                        'مفيش نسخة سليمة متاحة على الجهاز ده. جرّب فتح غريب من نفس المتصفّح والعنوان اللي استخدمتهم قبل كده، واحتفظ ببيانات الموقع.',
                      ),
                      textAlign: TextAlign.center,
                    ),
                  if (error != null)
                    Text(
                      error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  TextButton(
                    onPressed: busy
                        ? null
                        : () async {
                            try {
                              await widget.repository.prefs.reload();
                              if (mounted) ref.invalidate(communityProvider);
                            } catch (_) {
                              if (mounted) {
                                setState(
                                  () => error = errorText(
                                    const CommunityError('gh_store'),
                                  ),
                                );
                              }
                            }
                          },
                    child: Text(context.tr('إعادة المحاولة')),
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
