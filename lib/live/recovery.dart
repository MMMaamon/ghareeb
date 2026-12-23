part of 'network.dart';

/// Used once after signup or reset. The code is not a route argument or a
/// restoration property. Its owner releases it when the user confirms.
class RecoveryCard extends StatelessWidget {
  const RecoveryCard({super.key, required this.code, required this.onDone});
  final String code;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    return PopScope<void>(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: _RecoveryPanel(
                child: _SaveCode(code: code, onDone: onDone),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RecoveryPanel extends StatelessWidget {
  const _RecoveryPanel({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final small = MediaQuery.sizeOf(context).width < 420;
    return Container(
      constraints: const BoxConstraints(maxWidth: 490),
      padding: EdgeInsets.all(small ? 18 : 32),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        color: colors.surface,
        border: Border.all(color: colors.outlineVariant),
      ),
      child: child,
    );
  }
}

class _SaveCode extends StatefulWidget {
  const _SaveCode({required this.code, required this.onDone});
  final String code;
  final VoidCallback onDone;

  @override
  State<_SaveCode> createState() => _SaveCodeState();
}

class _SaveCodeState extends State<_SaveCode> with WidgetsBindingObserver {
  bool _revealed = false;
  bool _opened = false;
  bool _saved = false;
  bool _finished = false;
  bool? _copied;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didUpdateWidget(_SaveCode oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.code == widget.code) return;
    _opened = _revealed = _saved = _finished = false;
    _copied = null;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && _revealed) {
      setState(() => _revealed = false);
    }
  }

  Future<void> _copy() async {
    if (!_revealed || !canOpenPage(context)) return;
    final code = widget.code;
    bool copied;
    try {
      await Clipboard.setData(ClipboardData(text: code));
      copied = true;
    } catch (_) {
      copied = false;
    }
    if (mounted && code == widget.code) setState(() => _copied = copied);
  }

  void _done() {
    if (_finished || !_saved || !canOpenPage(context)) return;
    _finished = true;
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final theme = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Center(
          child: ExcludeSemantics(child: PersonaAvatar(index: 1, size: 68)),
        ),
        const SizedBox(height: 14),
        Semantics(
          header: true,
          child: Text(
            context.tr('احفظ رمز الاستعادة'),
            textAlign: TextAlign.center,
            style: theme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          context.tr(
            'لو نسيت كلمة السر، هتحتاج اسم الدخول والرمز ده عشان تسترجع حسابك ورسائلك المشفّرة.',
          ),
          style: theme.bodyLarge,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 16),
        DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_revealed) ...[
                  LayoutBuilder(
                    builder: (context, box) => SelectableText(
                      _codeLines81(
                        widget.code,
                        box.maxWidth /
                            MediaQuery.textScalerOf(context).scale(1),
                      ),
                      key: const ValueKey('live-backup-value'),
                      textDirection: TextDirection.ltr,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: colors.onSurface,
                        fontWeight: FontWeight.w600,
                        fontSize: 18,
                        height: 1.6,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.tonal(
                    key: const ValueKey('live-copy-code'),
                    onPressed: _copy,
                    child: Text(
                      context.tr('نسخ الرمز'),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  if (_copied case final copied?)
                    Semantics(
                      liveRegion: true,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          copied
                              ? context.tr(
                                  'اتنسخ. احفظه في مكان آمن وامسح الحافظة.',
                                )
                              : context.tr(
                                  'تعذّر النسخ. حدّد الرمز وانسخه يدويًا.',
                                ),
                          style: TextStyle(
                            color: copied
                                ? colors.onSurfaceVariant
                                : colors.error,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                ],
                TextButton(
                  key: const ValueKey('live-reveal-code'),
                  onPressed: () => setState(() {
                    _revealed = !_revealed;
                    _opened = true;
                  }),
                  child: Text(
                    _revealed
                        ? context.tr('إخفاء رمز الاستعادة')
                        : context.tr('إظهار رمز الاستعادة'),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          context.tr(
            'الرمز هيتعرض هنا بس. ما تبعتوش لأي حد، حتى لو قال إنه من فريق غريب.',
          ),
          style: TextStyle(
            color: colors.onSurfaceVariant,
            fontSize: 14,
            height: 1.55,
          ),
        ),
        CheckboxListTile(
          key: const ValueKey('live-code-saved'),
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: _saved,
          onChanged: _opened
              ? (on) => setState(() => _saved = on == true)
              : null,
          title: Text(context.tr('حفظت الرمز في مكان آمن')),
        ),
        const SizedBox(height: 8),
        FilledButton(
          key: const ValueKey('live-code-done'),
          onPressed: _saved ? _done : null,
          child: Text(context.tr('متابعة')),
        ),
      ],
    );
  }
}

/// Ask for current credentials before invalidating the previous recovery code.
/// A new code stays on screen until explicitly acknowledged.
Future<void> showReplaceCode(BuildContext context, WidgetRef ref) async {
  if (!canOpenPage(context)) return;
  final owner = ref.read(liveProvider).me?.id;
  if (owner == null) return;
  await showPageDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _ReplaceCode(owner: owner),
  );
}

class _ReplaceCode extends ConsumerStatefulWidget {
  const _ReplaceCode({required this.owner});
  final String owner;
  @override
  ConsumerState<_ReplaceCode> createState() => _ReplaceCodeState();
}

class _ReplaceCodeState extends ConsumerState<_ReplaceCode> {
  final _username = TextEditingController();
  final _password = TextEditingController();
  String? _code;
  String? _issue;
  bool _busy = false;
  bool _reveal = false;

  @override
  void dispose() {
    _password.dispose();
    _username.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || _code != null || !canOpenPage(context)) return;
    if (ref.read(liveProvider).me?.id != widget.owner) return;
    final name = _username.text.trim();
    final password = _password.text;
    if (!_validName.hasMatch(name) || !_validPassword(password)) {
      setState(() => _issue = 'gh_login');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _reveal = false;
      _issue = null;
    });
    try {
      final code = await ref
          .read(liveProvider.notifier)
          .rotateCode(name, password);
      if (!mounted || ref.read(liveProvider).me?.id != widget.owner) return;
      _password.clear();
      _username.clear();
      setState(() => _code = code);
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _issue = error is CommunityError ? error.code : 'gh_network',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _edited(String _) {
    if (_issue != null) setState(() => _issue = null);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final issue = switch (_issue) {
      null => null,
      'gh_vault' ||
      'gh_login' ||
      'gh_invalid' => context.tr('راجع اسم الدخول وكلمة السر وجرّب تاني.'),
      'gh_limit' => context.tr('محاولات كتير. استنّى شوية وجرّب تاني.'),
      'gh_network' => context.tr(
        'الاتصال ما اكتملش. اتأكد من الإنترنت وجرّب تاني.',
      ),
      _ => context.tr('مش قادرين نكمّل دلوقتي. جرّب كمان شوية.'),
    };
    return PopScope<void>(
      canPop: !_busy && _code == null,
      child: Dialog(
        insetPadding: const EdgeInsets.all(12),
        constraints: const BoxConstraints(maxWidth: 490),
        backgroundColor: Colors.transparent,
        child: SingleChildScrollView(
          child: _RecoveryPanel(
            child: _code != null
                ? _SaveCode(code: _code!, onDone: () => closePage(context))
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          context.tr('تجديد رمز الاستعادة'),
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        context.tr(
                          'أول ما تطلب رمز جديد، الرمز القديم هيتلغي. كلمة السر ورسائلك هيفضلوا زي ما هم.',
                        ),
                        style: TextStyle(
                          color: colors.onSurfaceVariant,
                          fontSize: 16,
                          height: 1.55,
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        key: const ValueKey('live-rotate-username'),
                        controller: _username,
                        enabled: !_busy,
                        autocorrect: false,
                        enableSuggestions: false,
                        enableIMEPersonalizedLearning: false,
                        textInputAction: TextInputAction.next,
                        onChanged: _edited,
                        decoration: InputDecoration(
                          labelText: context.tr('اسم الدخول'),
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        key: const ValueKey('live-rotate-password'),
                        controller: _password,
                        enabled: !_busy,
                        obscureText: !_reveal,
                        autocorrect: false,
                        enableSuggestions: false,
                        enableIMEPersonalizedLearning: false,
                        smartDashesType: SmartDashesType.disabled,
                        smartQuotesType: SmartQuotesType.disabled,
                        keyboardType: TextInputType.visiblePassword,
                        textInputAction: TextInputAction.done,
                        onChanged: _edited,
                        onSubmitted: (_) => _submit(),
                        decoration: InputDecoration(
                          labelText: context.tr('كلمة السر'),
                          suffixIcon: IconButton(
                            onPressed: _busy
                                ? null
                                : () => setState(() => _reveal = !_reveal),
                            tooltip: _reveal
                                ? context.tr('إخفاء كلمة السر')
                                : context.tr('إظهار كلمة السر'),
                            icon: Icon(
                              _reveal
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                            ),
                          ),
                        ),
                      ),
                      if (issue != null) ...[
                        const SizedBox(height: 10),
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            issue,
                            style: TextStyle(color: colors.error),
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      FilledButton(
                        key: const ValueKey('live-replace-code'),
                        onPressed: _busy ? null : _submit,
                        child: Text(
                          _busy
                              ? context.tr('لحظة واحدة…')
                              : context.tr('إصدار رمز جديد'),
                        ),
                      ),
                      TextButton(
                        onPressed: _busy ? null : () => closePage(context),
                        child: Text(context.tr('إلغاء')),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
