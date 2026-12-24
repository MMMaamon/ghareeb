part of 'network.dart';

/// Only the signed-in account can close itself. This operation is deliberately
/// separate from the local playground reset and the unused-registration undo.
Future<void> _openExit75(BuildContext context) async {
  if (!canOpenPage(context)) return;
  final scope = ProviderScope.containerOf(context, listen: false);
  final owner = scope.read(liveProvider).me?.id;
  if (owner == null || scope.read(_playground) != null) return;
  await showPageDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _Exit75(owner),
  );
}

class _Exit75 extends ConsumerStatefulWidget {
  const _Exit75(this.owner);
  final String owner;
  @override
  ConsumerState<_Exit75> createState() => _ExitState75();
}

class _ExitState75 extends ConsumerState<_Exit75> {
  final _name = TextEditingController();
  final _password = TextEditingController();
  bool _confirmed = false, _working = false;
  String? _issue;

  @override
  void dispose() {
    _name.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _close() async {
    if (_working || !_confirmed || !canOpenPage(context)) return;
    final state = ref.read(liveProvider);
    if (state.busy ||
        !state.signedIn ||
        state.me?.id != widget.owner ||
        ref.read(_playground) != null) {
      return;
    }
    final username = _name.text.trim();
    final password = _password.text;
    if (!_validName.hasMatch(username) || !_validPassword(password)) {
      setState(() => _issue = 'gh_login');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _working = true;
      _issue = null;
    });
    final controller = ref.read(liveProvider.notifier);
    final keys = controller._keys;
    try {
      final credential = await _vault(ref.read(liveVaultProvider), {
        'op': 'credential',
        'username': username,
        'password': password,
      });
      if (!mounted ||
          ref.read(liveProvider).me?.id != widget.owner ||
          ref.read(liveProvider.notifier) != controller ||
          controller._keys != keys ||
          !canOpenPage(context)) {
        return;
      }
      final reply = await controller._requestJson({
        'op': 'closeAccount',
        'confirm': true,
        'viewer': widget.owner,
        'username': username,
        'password': credential['password'],
      }, true);
      if (!mounted ||
          ref.read(liveProvider).me?.id != widget.owner ||
          ref.read(liveProvider.notifier) != controller ||
          controller._keys != keys) {
        return;
      }
      if (reply['ok'] != true || reply['closed'] != true) {
        throw const CommunityError('gh_network');
      }
      _password.clear();
      _name.clear();
      // Removing the local vault and push subscription also disposes this
      // entire account's navigator. No private screen is left on Back.
      await controller.logout();
    } catch (error) {
      if (mounted) {
        _password.clear();
        setState(() {
          _confirmed = false;
          _issue = error is CommunityError ? error.code : 'gh_network';
        });
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(liveProvider);
    if (state.me?.id != widget.owner || ref.watch(_playground) != null) {
      return const SizedBox.shrink();
    }
    final colors = Theme.of(context).colorScheme;
    final issue = switch (_issue) {
      null => null,
      'gh_login' ||
      'gh_invalid' => context.tr('راجع اسم الدخول وكلمة السر وجرّب تاني.'),
      'gh_limit' => context.tr('محاولات كتير. استنّى شوية وجرّب تاني.'),
      'gh_network' => context.tr(
        'الاتصال ما اكتملش. اتأكد من الإنترنت وجرّب تاني.',
      ),
      _ => context.tr('مش قادرين نكمّل دلوقتي. جرّب كمان شوية.'),
    };
    return PopScope<void>(
      canPop: !_working,
      child: Dialog(
        insetPadding: const EdgeInsets.all(12),
        constraints: const BoxConstraints(maxWidth: 490),
        backgroundColor: colors.surface,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                context.tr('حذف حسابي نهائيًا'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              Text(
                context.tr(
                  'هتخرج من كل الأجهزة. هتتحذف شخصيتك ومنشوراتك ومحادثاتك ومجموعاتك الخاصة. المجموعات المفتوحة بتكمّل من غير كلامك، وعضو تاني بيديرها. الحذف نهائي حتى برمز الاستعادة.',
                ),
                style: const TextStyle(height: 1.6),
              ),
              const SizedBox(height: 8),
              Text(
                context.tr(
                  'قد تفضل سجلات بلاغات وقرارات مراجعة من غير حسابك. الحذف مش بيمسح نسخ حفظها غيرك.',
                ),
                style: TextStyle(color: colors.onSurfaceVariant, height: 1.5),
              ),
              const SizedBox(height: 18),
              TextField(
                key: const ValueKey('exit75-name'),
                controller: _name,
                enabled: !_working,
                autocorrect: false,
                enableSuggestions: false,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: context.tr('اسم الدخول'),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey('exit75-password'),
                controller: _password,
                enabled: !_working,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                autofillHints: null,
                keyboardType: TextInputType.visiblePassword,
                decoration: InputDecoration(labelText: context.tr('كلمة السر')),
              ),
              CheckboxListTile(
                key: const ValueKey('exit75-confirm'),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _confirmed,
                title: Text(context.tr('فاهم إن حسابي مش هيرجع بعد الحذف.')),
                onChanged: _working
                    ? null
                    : (value) => setState(() => _confirmed = value == true),
              ),
              if (issue != null)
                Semantics(
                  liveRegion: true,
                  child: Text(issue, style: TextStyle(color: colors.error)),
                ),
              const SizedBox(height: 12),
              FilledButton(
                key: const ValueKey('exit75-submit'),
                style: FilledButton.styleFrom(
                  backgroundColor: colors.error,
                  foregroundColor: colors.onError,
                ),
                onPressed: _confirmed && !_working && !state.busy
                    ? _close
                    : null,
                child: Text(
                  _working
                      ? context.tr('لحظة واحدة…')
                      : context.tr('حذف حسابي نهائيًا'),
                ),
              ),
              TextButton(
                key: const ValueKey('exit75-cancel'),
                onPressed: _working ? null : () => closePage(context),
                child: Text(context.tr('إلغاء')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
