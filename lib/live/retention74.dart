part of 'network.dart';

/// One opportunity per launch, sign-in or foreground transition. Neither
/// background sync nor keeping an idle tab open across midnight is a return.
class _ForegroundVisit74 {
  bool _opened = true;
  String? _owner, _sent;

  void resume() => _opened = true;

  void reset() {
    _owner = _sent = null;
    _opened = true;
  }

  void observe(LiveController controller, LiveState snapshot) {
    final owner = snapshot.me?.id;
    if (owner == null || !snapshot.signedIn || !snapshot.extended72) {
      reset();
      return;
    }
    if (_owner != owner) {
      reset();
      _owner = owner;
    }
    if (!_opened || !controller._visible) return;
    _opened = false;
    final ticket = snapshot.safety67['visit74'];
    if (snapshot.safety67['measure'] != true ||
        ticket is! String ||
        ticket.isEmpty ||
        ticket == _sent ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    _sent = ticket;
    unawaited(_record(controller, owner, ticket));
  }

  Future<void> _record(
    LiveController controller,
    String owner,
    String ticket,
  ) async {
    try {
      // No post bodies, client timestamps, device identifiers or navigation.
      final result = await controller._requestJson({
        'op': 'safety67',
        'choice': 'visit',
        'viewer': owner,
        'ticket': ticket,
      });
      if (result['ok'] == true) return;
    } catch (_) {
      // Measurement must never block the feed or schedule a background retry.
    }
    if (_owner == owner && _sent == ticket) _sent = null;
  }
}

/// Server totals and completed enrollment weeks are independent. We never
/// infer small groups by subtracting displayed totals or merging old counts.
class _Retention74 extends StatefulWidget {
  const _Retention74(this.stats);
  final Json stats;
  @override
  State<_Retention74> createState() => _RetentionState74();
}

class _RetentionState74 extends State<_Retention74> {
  String? week;

  @override
  Widget build(BuildContext context) {
    final locale = MaterialLocalizations.of(context);
    final fmt = locale.formatDecimal;
    final theme = Theme.of(context);
    final stats = widget.stats;
    final raw = stats['minimum'];
    final minimum = raw is int && raw >= 10 ? raw : 10;
    final periods = <String, Json>{};
    final dates = <String, String>{};
    if (stats['cohorts'] case final List<dynamic> groups) {
      for (final group in groups.whereType<Json>()) {
        final start = group['start'];
        if (start is! String) continue;
        final date = DateTime.tryParse(start);
        if (date == null) continue;
        periods[start] = group;
        dates[start] = locale.formatCompactDate(date);
      }
    }
    final selected = periods.containsKey(week) ? week : null;
    final records = selected == null
        ? stats['total']
        : periods[selected]!['rows'];
    final rows = <int, ({int returned, int eligible})>{};
    if (records is List) {
      for (final row in records.whereType<Json>()) {
        final day = row['day'],
            eligible = row['eligible'],
            returned = row['returned'];
        if (day is int &&
            const {1, 7, 30}.contains(day) &&
            eligible is int &&
            eligible >= minimum &&
            returned is int &&
            returned >= 0 &&
            returned <= eligible) {
          rows[day] = (returned: returned, eligible: eligible);
        }
      }
    }
    String label(String? id) => id == null
        ? context.tr('كل فترات الموافقة')
        : context.tr('أسبوع الموافقة من {0}', [dates[id]!]);
    Widget metric(int day) {
      final value = rows[day];
      final ratio = value == null ? null : value.returned / value.eligible;
      final percent = ratio == null ? 0 : (ratio * 100).round();
      return Padding(
        key: ValueKey('retention74-day-$day'),
        padding: const EdgeInsets.only(top: 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.tr('اليوم {0}', [fmt(day)]),
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                if (ratio != null)
                  Text(
                    ratio > 0 && percent == 0
                        ? '<1%'
                        : ratio < 1 && percent == 100
                        ? '>99%'
                        : '${fmt(percent)}%',
                    textDirection: TextDirection.ltr,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
              ],
            ),
            if (value == null)
              Text(
                context.tr('لسّه مفيش عيّنة كافية'),
                style: theme.textTheme.bodySmall,
              )
            else ...[
              const SizedBox(height: 6),
              ExcludeSemantics(
                child: LinearProgressIndicator(
                  value: ratio,
                  minHeight: 7,
                  borderRadius: BorderRadius.circular(6),
                  backgroundColor: theme.colorScheme.surfaceContainerHighest,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                context.tr('رجع {0} من {1}', [
                  fmt(value.returned),
                  fmt(value.eligible),
                ]),
              ),
            ],
          ],
        ),
      );
    }

    return Paper(
      key: const ValueKey('retention74'),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.tr('معدّل العودة'),
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            context.tr(
              'يوم الموافقة هو البداية. بنحسب اللي فتحوا غريب في اليوم المحدد بتوقيت UTC، بعد ما اليوم يخلص.',
            ),
          ),
          if (dates.isNotEmpty) ...[
            const SizedBox(height: 12),
            DropdownButton<String>(
              key: const ValueKey('retention74-period'),
              isExpanded: true,
              value: selected ?? '',
              items: [
                for (final id in <String?>[null, ...dates.keys])
                  DropdownMenuItem(
                    value: id ?? '',
                    child: Text(
                      label(id),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (value) => setState(() => week = value),
            ),
          ],
          if (rows.isEmpty) ...[
            const SizedBox(height: 18),
            Text(
              context.tr('لسّه مفيش عيّنة كافية'),
              style: theme.textTheme.titleMedium,
            ),
          ] else
            for (final day in [1, 7, 30]) metric(day),
          const SizedBox(height: 15),
          Text(
            context.tr(
              'بتظهر النسبة بعد اكتمال الفترة عند {0} مشاركين على الأقل.',
              [fmt(minimum)],
            ),
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 5),
          Text(
            context.tr('النتائج تخصّ اللي وافقوا على القياس من إصدار ٠٫٧٤.'),
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
