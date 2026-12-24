part of 'network.dart';

// What the owner needs before inviting people: links for friends, a sign when
// something breaks, a copy kept elsewhere, and a way to undo a suspension.

/// The code of an invitation link, if this address is one.
String? inviteCode86(Uri location) {
  final values = location.queryParametersAll['invite'];
  if (values == null || values.length != 1) return null;
  final code = values.single.trim().toLowerCase();
  return RegExp(r'^[a-f0-9]{24}$').hasMatch(code) ? code : null;
}

String _inviteLink86(String code) =>
    Uri.https(siteHost, '/', {'invite': code}).toString();

/// Sends through the phone's own sheet, or copies on a computer.
Future<void> _sendInvite86(BuildContext context, String code) async {
  final text = [
    context.tr('بجرّب غريب، مكان بنحكي فيه مواقف ونتناقش من غير أسماء حقيقية.'),
    context.tr('الدعوة دي ليك:'),
    _inviteLink86(code),
  ].join('\n');
  if (canSend82 && await send82(text)) return;
  if (context.mounted) await _copy75(context, text);
}

/// The place on a private report where a reviewer may also stop the account.
class _Suspend86 extends StatelessWidget {
  const _Suspend86({required this.hours, required this.choose});
  final int? hours;
  final ValueChanged<int?>? choose;

  static const spans = [24, 72, 168, 720];

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        context.tr('الحساب اللي اتبلّغ عنه'),
        style: Theme.of(
          context,
        ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 6),
      Wrap(
        spacing: 7,
        runSpacing: 4,
        children: [
          for (final value in [null, ...spans])
            ChoiceChip(
              key: ValueKey('suspend86-${value ?? 0}'),
              showCheckmark: false,
              selected: hours == value,
              label: Text(
                value == null
                    ? context.tr('من غير إيقاف')
                    : context.tr('إيقاف {0}', [_length83(context, value * 60)]),
              ),
              onSelected: choose == null ? null : (_) => choose!(value),
            ),
        ],
      ),
      if (hours != null) ...[
        const SizedBox(height: 6),
        Text(
          context.tr(
            'مش هيقدر ينشر أو يردّ أو يبعت رسايل خاصة. يقدر يقرا ويكلّم الدعم.',
          ),
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            height: 1.6,
          ),
        ),
      ],
    ],
  );
}

/// A stopped member learns it on the first page, not from a refused post.
class _PausedLine86 extends StatelessWidget {
  const _PausedLine86();

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Paper(
        key: const ValueKey('paused86'),
        padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 14, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.pause_circle_outline_rounded,
              color: c.primary,
              size: 22,
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr('حسابك متوقف مؤقتًا'),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    context.tr('القراءة والدعم شغّالين. النشر والرسائل لأ.'),
                    style: TextStyle(color: c.onSurfaceVariant, height: 1.6),
                  ),
                  TextButton(
                    key: const ValueKey('paused86-why'),
                    style: TextButton.styleFrom(padding: EdgeInsets.zero),
                    onPressed: () => _openSafety67(context),
                    child: Text(context.tr('اعرف السبب والمدة')),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What a suspended member reads about their own account.
class _Stopped86 extends StatelessWidget {
  const _Stopped86(this.row);
  final Json row;

  @override
  Widget build(BuildContext context) {
    final until = DateTime.tryParse('${row['until']}')?.toLocal();
    final locale = MaterialLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Paper(
        key: const ValueKey('stopped86'),
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.tr('حسابك متوقف مؤقتًا'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              context.tr(
                'الإدارة راجعت بلاغ عن كلام منك في رسالة أو مجموعة. تقدر تقرا وتكلّم الدعم، ومش هتقدر تنشر أو تبعت رسايل لحد ما المدة تخلص.',
              ),
              style: const TextStyle(height: 1.6),
            ),
            if (until != null) ...[
              const SizedBox(height: 6),
              Text(
                context.tr('الإيقاف لحد {0}', [
                  '${locale.formatShortDate(until)} · ${locale.formatTimeOfDay(TimeOfDay.fromDateTime(until))}',
                ]),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton(
                key: const ValueKey('stopped86-help'),
                onPressed: () => _openHelp75(context),
                child: Text(context.tr('اعترض عند الدعم')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Accounts stopped now. The owner may end any of them early.
class _SuspendedList86 extends StatelessWidget {
  const _SuspendedList86(this.rows, this.lift);
  final List<Json> rows;
  final ValueChanged<Json>? lift;

  @override
  Widget build(BuildContext context) => _Card83(
    title: context.tr('حسابات موقوفة مؤقتًا'),
    child: Column(
      children: [
        for (final row in rows)
          ListTile(
            key: ValueKey('owner86-${row['id']}'),
            contentPadding: EdgeInsets.zero,
            leading: PersonaAvatar(index: row['avatar'] as int, size: 38),
            title: Text(row['name'] as String),
            subtitle: Text(
              context.tr('الإيقاف لحد {0}', [
                _latin83(
                  MaterialLocalizations.of(context).formatMediumDate(
                    DateTime.parse(row['until'] as String).toLocal(),
                  ),
                ),
              ]),
            ),
            trailing: TextButton(
              onPressed: lift == null ? null : () => lift!(row),
              child: Text(context.tr('رجّعه دلوقتي')),
            ),
          ),
      ],
    ),
  );
}

/// Faults, today's use of the database and the last copy, in plain words.
class _Health86 extends StatelessWidget {
  const _Health86(this.health, {super.key, required this.backup});
  final Json health;
  final VoidCallback? backup;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final quiet = TextStyle(color: c.onSurfaceVariant, height: 1.6);
    final faults = health['faults'] as Json, reads = health['reads'] as Json;
    final items = (faults['items'] as List).cast<Json>();
    final today = reads['today'] as int, plan = reads['plan'] as int;
    final copied = DateTime.tryParse('${health['copied']}');
    String number(int value) =>
        MaterialLocalizations.of(context).formatDecimal(value);
    return _Card83(
      title: context.tr('حالة الموقع'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            items.isEmpty
                ? context.tr('مفيش أعطال في آخر أسبوع.')
                : context.tr('أعطال في آخر 24 ساعة: {0}', [
                    number(faults['today'] as int),
                  ]),
            key: const ValueKey('health86-faults'),
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: (faults['today'] as int) > 0 ? c.error : null,
            ),
          ),
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // The program's own words, useful to whoever repairs it.
                  Text(
                    '${item['place']} · ${item['detail']}',
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(fontSize: 13, height: 1.5),
                  ),
                  Text(
                    '${context.tr('اتكرر {0}', [number(item['hits'] as int)])} · '
                    '${_date83(context, DateTime.parse(item['at'] as String))}',
                    style: quiet.copyWith(fontSize: 13),
                  ),
                ],
              ),
            ),
          const Divider(height: 26),
          Text(
            context.tr('قراءات قاعدة البيانات النهارده: {0}', [number(today)]),
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: (today / plan).clamp(0, 1).toDouble(),
              minHeight: 8,
              backgroundColor: c.surfaceContainerHighest,
              color: reads['high'] == true ? c.error : c.primary,
              semanticsLabel: context.tr('من حصة الخطة المجانية'),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            context.tr(
              'الخطة المجانية فيها {0} في اليوم لكل برامجك على الحساب. هيوصلك تنبيه عند 70%.',
              [number(plan)],
            ),
            style: quiet,
          ),
          const Divider(height: 26),
          Text(
            copied == null
                ? context.tr('لسه مفيش نسخة احتياطية عندك.')
                : context.tr('آخر نسخة احتياطية {0}', [
                    _date83(context, copied),
                  ]),
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: _copyDue86(health) ? c.error : null,
            ),
          ),
          Text(
            context.tr(
              'نزّل نسخة مقفولة بكلمة سر كل أسبوع، واحفظها بعيد عن الموقع.',
            ),
            style: quiet,
          ),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FilledButton.tonal(
              key: const ValueKey('backup86-open'),
              onPressed: backup,
              child: Text(context.tr('نزّل نسخة احتياطية')),
            ),
          ),
        ],
      ),
    );
  }
}

bool _copyDue86(Json health) {
  final copied = DateTime.tryParse('${health['copied']}');
  return copied == null ||
      DateTime.now().difference(copied) >= const Duration(days: 8);
}

/// Reads the whole site page by page, locks it with a password here in the
/// browser, and hands the file to the owner. Nothing readable is stored.
class _Backup86 extends ConsumerStatefulWidget {
  const _Backup86(this.owner);
  final String owner;
  @override
  ConsumerState<_Backup86> createState() => _BackupState86();
}

class _BackupState86 extends ConsumerState<_Backup86> {
  final first = TextEditingController(), second = TextEditingController();
  bool busy = false, shown = false;
  String? error;
  int rows = 0;

  @override
  void dispose() {
    first.dispose();
    second.dispose();
    super.dispose();
  }

  Future<Json> ask(Json fields) => ref.read(liveProvider.notifier)._requestJson(
    {'op': 'safety67', 'choice': 'backup86', 'viewer': widget.owner, ...fields},
  );

  Future<String> collect() async {
    // Someone may write while pages are read. Start again if that happens,
    // and settle for the last reading on a site that never stands still.
    for (var attempt = 0; ; attempt++) {
      setState(() => rows = 0);
      final tables = <Json>[];
      final marks = <Object?>{};
      var names = ['g48_accounts'];
      for (var i = 0; i < names.length; i++) {
        final found = <Object?>[];
        for (int? after = 0; after != null;) {
          final page = await ask({
            'action': 'page',
            'table': names[i],
            'after': after,
          });
          names = (page['tables'] as List).cast<String>();
          marks.add(page['mark']);
          found.addAll(page['rows'] as List);
          after = page['after'] as int?;
          if (mounted) setState(() => rows += (page['rows'] as List).length);
        }
        tables.add({'name': names[i], 'rows': found});
      }
      if (marks.length == 1 || attempt == 2) {
        return jsonEncode({
          'format': 1,
          'made': DateTime.now().toUtc().toIso8601String(),
          'tables': tables,
        });
      }
    }
  }

  Future<void> run() async {
    if (busy) return;
    if (first.text.runes.length < 12) {
      setState(() => error = context.tr('كلمة السر من ١٢ لـ١٢٨ حرف.'));
      return;
    }
    if (first.text != second.text) {
      setState(() => error = context.tr('الكلمتين مش زي بعض.'));
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final file = await sealFile86(first.text, await collect());
      final day = DateTime.now().toIso8601String().substring(0, 10);
      if (!saveFile86('ghareeb-$day.backup', file)) {
        throw const CommunityError('gh_network');
      }
      await ask({'action': 'saved'});
      if (mounted) closePage(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => error = _liveError(e is CommunityError ? e.code : null));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    Widget field(TextEditingController text, String label, Key id) => TextField(
      key: id,
      controller: text,
      enabled: !busy,
      obscureText: !shown,
      autocorrect: false,
      enableSuggestions: false,
      maxLength: 128,
      decoration: InputDecoration(
        labelText: label,
        counterText: '',
        suffixIcon: text == second
            ? null
            : IconButton(
                onPressed: () => setState(() => shown = !shown),
                tooltip: shown
                    ? context.tr('إخفاء كلمة السر')
                    : context.tr('إظهار كلمة السر'),
                icon: Icon(
                  shown
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                ),
              ),
      ),
      onChanged: (_) {
        if (error != null) setState(() => error = null);
      },
    );
    return AlertDialog(
      key: const ValueKey('backup86'),
      scrollable: true,
      title: Text(context.tr('نسخة احتياطية')),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.tr(
                'اختار كلمة سر للملف واحفظها في برنامج كلمات السر. من غيرها الملف مش هيتفتح، ومفيش طريقة نرجّعها.',
              ),
              style: const TextStyle(height: 1.6),
            ),
            const SizedBox(height: 14),
            field(first, context.tr('كلمة سر الملف'), const ValueKey('b86-1')),
            const SizedBox(height: 12),
            field(second, context.tr('اكتبها تاني'), const ValueKey('b86-2')),
            if (busy) ...[
              const SizedBox(height: 16),
              const LinearProgressIndicator(),
              const SizedBox(height: 6),
              Text(
                context.tr('اتقرا {0} سجل', [
                  MaterialLocalizations.of(context).formatDecimal(rows),
                ]),
              ),
            ],
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Semantics(
                  liveRegion: true,
                  child: Text(error!, style: TextStyle(color: c.error)),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => closePage(context),
          child: Text(context.tr('إلغاء')),
        ),
        FilledButton(
          key: const ValueKey('backup86-run'),
          onPressed: busy ? null : run,
          child: Text(context.tr('نزّل الملف')),
        ),
      ],
    );
  }
}

/// Everything a member wrote, as one file on their own device.
class _Mine86 extends ConsumerStatefulWidget {
  const _Mine86();
  @override
  ConsumerState<_Mine86> createState() => _MineState86();
}

class _MineState86 extends ConsumerState<_Mine86> {
  bool busy = false;

  Future<void> run() async {
    final me = ref.read(liveProvider).me?.id;
    if (busy || me == null) return;
    setState(() => busy = true);
    String? message;
    try {
      final reply = await ref.read(liveProvider.notifier)._requestJson({
        'op': 'safety67',
        'choice': 'mine86',
        'viewer': me,
      });
      final text = const JsonEncoder.withIndent('  ').convert(reply['file']);
      if (!saveFile86('ghareeb-my-data.json', text)) {
        throw const CommunityError('gh_network');
      }
      if (mounted) message = context.tr('ملف بياناتك اتنزّل.');
    } catch (e) {
      message = _liveError(e is CommunityError ? e.code : null);
    }
    if (!mounted) return;
    setState(() => busy = false);
    notice(context, message!);
  }

  @override
  Widget build(BuildContext context) => ListTile(
    key: const ValueKey('mine86'),
    leading: const Icon(Icons.download_rounded),
    title: Text(context.tr('نزّل بياناتي')),
    subtitle: Text(
      context.tr('مواقفك وردودك واختياراتك. الرسايل الخاصة مش في الملف.'),
    ),
    onTap: busy || ref.watch(liveProvider.select((s) => s.offline))
        ? null
        : run,
  );
}

// A crash in somebody's browser never reaches the server by itself. Send the
// program's own words, never the page's, and at most three from one visit.
final _faults86 = <String>{};
bool _watching86 = false;

void _watchFaults86(LiveController controller) {
  if (!kReleaseMode || _watching86) return;
  _watching86 = true;
  final shown = FlutterError.onError;
  FlutterError.onError = (details) {
    shown?.call(details);
    _reportFault86(controller, details.exception);
  };
  final before = PlatformDispatcher.instance.onError;
  PlatformDispatcher.instance.onError = (error, stack) {
    _reportFault86(controller, error);
    return before?.call(error, stack) ?? false;
  };
}

void _reportFault86(LiveController controller, Object error) {
  // Refused requests and lost connections already have their own words.
  if (error is CommunityError || error is http.ClientException) return;
  final me = controller._signedMember86;
  final words = '${error.runtimeType} $error';
  final detail = words.length > 280 ? words.substring(0, 280) : words;
  if (me == null || _faults86.length >= 3 || !_faults86.add(detail)) return;
  controller._requestJson({
    'op': 'safety67',
    'choice': 'fault86',
    'viewer': me,
    'version': appVersion86,
    'detail': detail,
  }).ignore();
}
