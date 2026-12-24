part of 'network.dart';

enum _LoginMode { login, register, recover }

final _validName = RegExp(
  r'^[A-Za-z0-9_\u0621-\u063A\u0641-\u064A\u0660-\u0669\u06F0-\u06F9]{4,24}$',
);

bool _validPassword(String value) {
  final length = value.runes.length;
  return length >= 12 && length <= 128 && value.trim().isNotEmpty;
}

class _GhareebLogin extends ConsumerStatefulWidget {
  const _GhareebLogin();

  @override
  ConsumerState<_GhareebLogin> createState() => _GhareebLoginState();
}

class _GhareebLoginState extends ConsumerState<_GhareebLogin> {
  final _invite75 = TextEditingController();
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _repeat = TextEditingController();
  final _code = TextEditingController();
  final _nameFocus = FocusNode();
  final _passwordFocus = FocusNode();
  final _repeatFocus = FocusNode();
  final _codeFocus = FocusNode();
  // Someone following a friend's question is most likely new here.
  late _LoginMode _mode = ref.read(_pending75).empty
      ? _LoginMode.login
      : _LoginMode.register;
  bool get _register => _mode == _LoginMode.register;
  bool get _recover => _mode == _LoginMode.recover;
  bool get _newPassword => _mode != _LoginMode.login;
  bool _showInvite75 = false;
  bool _adult = false;
  bool _keep = false;
  bool _stay = false;
  bool _sending = false;
  bool _showPassword = false;
  bool _showRepeat = false;
  bool _showCode = false;
  String? _issue;

  @override
  void initState() {
    super.initState();
    _played = ref.read(_pending75).done..addListener(_joinNow);
    if (ref.read(_playground) != null) return;
    if (inviteCode86(ref.read(liveLocationProvider)) case final code?) {
      _invite75.text = code;
      _mode = _LoginMode.register;
    }
  }

  late final ValueNotifier<int> _played;

  /// Somebody just met a stranger here, and the next step is an account.
  void _joinNow() {
    if (mounted && _mode == _LoginMode.login) _changeMode(_LoginMode.register);
  }

  @override
  void dispose() {
    _played.removeListener(_joinNow);
    _invite75.dispose();
    _username.dispose();
    _password.dispose();
    _repeat.dispose();
    _code.dispose();
    _nameFocus.dispose();
    _passwordFocus.dispose();
    _repeatFocus.dispose();
    _codeFocus.dispose();
    super.dispose();
  }

  bool get _active {
    if (!mounted || _sending || !canOpenPage(context)) return false;
    final state = ref.read(liveProvider);
    return !state.signedIn && !state.busy;
  }

  void _changeMode(_LoginMode next) {
    if (!_active) return;
    FocusScope.of(context).unfocus();
    TextInput.finishAutofillContext(shouldSave: false);
    _password.clear();
    _repeat.clear();
    _code.clear();
    setState(() {
      _keep = false;
      _mode = next;
      _issue = null;
      _showPassword = false;
      _showRepeat = false;
      _showCode = false;
    });
  }

  void _edited(String _) {
    if (_issue != null) setState(() => _issue = null);
  }

  void _invalid(String code, FocusNode field) {
    setState(() => _issue = code);
    field.requestFocus();
  }

  Future<void> _submit() async {
    if (!_active) return;
    final name = _username.text.trim();
    if (!_validName.hasMatch(name)) {
      _invalid('name', _nameFocus);
      return;
    }
    final code = _code.text.replaceAll(RegExp(r'[\s-]'), '').toLowerCase();
    if (_recover && !RegExp(r'^[a-f0-9]{40}$').hasMatch(code)) {
      _invalid('code', _codeFocus);
      return;
    }
    // Keep password input verbatim, including spaces and non-BMP characters.
    final password = _password.text;
    if (!_validPassword(password)) {
      _invalid('length', _passwordFocus);
      return;
    }
    // A new member can look at what they typed. Replacing a lost password
    // also closes other sessions, so that one is still typed twice.
    if (_recover && _repeat.text != password) {
      _invalid('repeat', _repeatFocus);
      return;
    }
    if (_register && !_adult) {
      setState(() => _issue = 'adult');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _sending = true;
      _issue = null;
      _showPassword = false;
      _showRepeat = false;
      _showCode = false;
    });
    try {
      final controller = ref.read(liveProvider.notifier);
      if (_recover) {
        await controller.authenticate(
          'recover',
          name,
          password,
          recoveryCode: code,
        );
      } else {
        await controller.authenticate(
          _mode.name,
          name,
          password,
          keepLegacy: _keep,
          invite75: _register ? _invite75.text.trim() : '',
          stay: _stay,
          joinAs: _register ? math.Random().nextInt(Look.figures) : null,
        );
      }
      if (!mounted) return;
      TextInput.finishAutofillContext(
        shouldSave: ref.read(_playground) == null,
      );
      _password.clear();
      _repeat.clear();
      _code.clear();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _issue = error is CommunityError ? error.code : 'gh_network';
      });
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  // Most names that are refused hold a space, so offer the same name without.
  String _nameIssue(String rule) {
    final name = _username.text.trim();
    final joined = name.replaceAll(RegExp(r'\s+'), '_');
    return joined != name && _validName.hasMatch(joined)
        ? context.tr('اسم الدخول من غير مسافات. ممكن تكتبه كده: {0}', [joined])
        : rule;
  }

  String? _message() => switch (_issue) {
    null || 'name' || 'length' || 'repeat' || 'code' || 'adult' => null,
    'gh_taken' when _register => context.tr(
      'اسم الدخول ده مستخدم. اختار اسم تاني.',
    ),
    'gh_invite' => context.tr(
      'التسجيل بدعوة بس. اكتب كود صالح ما اتستخدمش قبل كده.',
    ),
    'gh_limit' => context.tr('محاولات كتير. استنّى شوية وجرّب تاني.'),
    'gh_login' || 'gh_invalid' || 'gh_recovery' when _recover => context.tr(
      'راجع اسم الدخول وآخر رمز استعادة حفظته.',
    ),
    'gh_login' ||
    'gh_invalid' ||
    'gh_taken' => context.tr('راجع اسم الدخول وكلمة السر وجرّب تاني.'),
    'gh_network' => context.tr(
      'الاتصال ما اكتملش. اتأكد من الإنترنت وجرّب تاني.',
    ),
    _ => context.tr('مش قادرين نكمّل دلوقتي. جرّب كمان شوية.'),
  };

  @override
  Widget build(BuildContext context) {
    final previous = ref.watch(liveProvider.select((s) => s.previousName));
    final colors = Theme.of(context).colorScheme;
    final busy = _sending || ref.watch(liveProvider.select((s) => s.busy));
    final nameHint = context.tr(
      'من ٤ لـ٢٤ خانة. حروف عربي أو إنجليزي، أرقام أو شرطة سفلية (_).',
    );
    final secondary = TextStyle(
      color: colors.onSurfaceVariant,
      fontSize: 14,
      height: 1.55,
    );
    return AutofillGroup(
      // Only a completed request should prompt the device to save credentials.
      onDisposeAction: AutofillContextAction.cancel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Semantics(
                header: true,
                child: Text(
                  switch (_mode) {
                    _LoginMode.login => context.tr('ادخل غريب'),
                    _LoginMode.register => context.tr('حساب جديد'),
                    _LoginMode.recover => context.tr('استعادة الحساب'),
                  },
                  style: TextStyle(
                    fontSize: 22,
                    height: 1.45,
                    fontWeight: FontWeight.bold,
                    color: colors.onSurface,
                  ),
                ),
              ),
              OutlinedButton(
                key: const ValueKey('live-toggle-register'),
                onPressed: busy
                    ? null
                    : () => _changeMode(
                        _newPassword ? _LoginMode.login : _LoginMode.register,
                      ),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                ),
                child: Text(
                  _recover
                      ? context.tr('رجوع للدخول')
                      : _register
                      ? context.tr('عندي حساب')
                      : context.tr('إنشاء حساب جديد'),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _recover
                ? context.tr(
                    'اكتب اسم الدخول ورمز الاستعادة اللي حفظته. هتختار كلمة سر جديدة وتحتفظ برسائلك.',
                  )
                : context.tr(
                    'اسم الدخول خاص بيك. الناس بتشوف لقبك في غريب بس.',
                  ),
            style: secondary,
          ),
          if (_register && ref.watch(_playground) == null) ...[
            TextButton(
              key: const ValueKey('register75-rules'),
              onPressed: () => _openRules75(context),
              child: Text(context.tr('الخصوصية وقواعد غريب')),
            ),
            if (_issue == 'gh_invite' ||
                _invite75.text.isNotEmpty ||
                _showInvite75)
              TextField(
                key: const ValueKey('register75-code'),
                controller: _invite75,
                enabled: !busy,
                textDirection: TextDirection.ltr,
                autocorrect: false,
                enableSuggestions: false,
                decoration: InputDecoration(
                  labelText: context.tr('كود الدعوة'),
                ),
              )
            else
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  onPressed: () => setState(() => _showInvite75 = true),
                  child: Text(context.tr('معاك كود دعوة؟')),
                ),
              ),
          ],
          if (_register && previous != null)
            CheckboxListTile(
              key: const ValueKey('live-keep'),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _keep,
              onChanged: busy
                  ? null
                  : (on) => setState(() => _keep = on == true),
              title: Text(
                context.tr(
                  'احتفظ بشخصيتي السابقة «{0}» ومشاركاتي مع الحساب الجديد.',
                  [previous],
                ),
              ),
            ),
          const SizedBox(height: 16),
          TextField(
            key: const ValueKey('live-username'),
            controller: _username,
            focusNode: _nameFocus,
            enabled: !busy,
            autocorrect: false,
            enableSuggestions: false,
            enableIMEPersonalizedLearning: false,
            autofillHints: ref.read(_playground) != null
                ? null
                : [
                    _register
                        ? AutofillHints.newUsername
                        : AutofillHints.username,
                  ],
            textInputAction: TextInputAction.next,
            onEditingComplete: () =>
                (_recover ? _codeFocus : _passwordFocus).requestFocus(),
            onChanged: _edited,
            decoration: InputDecoration(
              labelText: context.tr('اسم الدخول'),
              helperText: _register ? nameHint : null,
              helperMaxLines: 10,
              errorText: _issue == 'name' ? _nameIssue(nameHint) : null,
              errorMaxLines: 10,
            ),
          ),
          const SizedBox(height: 14),
          if (_recover) ...[
            TextField(
              key: const ValueKey('live-recovery-input'),
              controller: _code,
              focusNode: _codeFocus,
              enabled: !busy,
              textDirection: TextDirection.ltr,
              obscureText: !_showCode,
              autocorrect: false,
              enableSuggestions: false,
              enableIMEPersonalizedLearning: false,
              smartDashesType: SmartDashesType.disabled,
              smartQuotesType: SmartQuotesType.disabled,
              keyboardType: TextInputType.visiblePassword,
              autofillHints: null,
              textInputAction: TextInputAction.next,
              onEditingComplete: () => _passwordFocus.requestFocus(),
              onChanged: _edited,
              decoration: InputDecoration(
                labelText: context.tr('رمز الاستعادة'),
                errorText: _issue == 'code'
                    ? context.tr('اكتب الرمز كاملًا، ٨ مجموعات من ٥ خانات.')
                    : null,
                errorMaxLines: 6,
                suffixIcon: IconButton(
                  onPressed: busy
                      ? null
                      : () => setState(() => _showCode = !_showCode),
                  tooltip: _showCode
                      ? context.tr('إخفاء رمز الاستعادة')
                      : context.tr('إظهار رمز الاستعادة'),
                  icon: Icon(
                    _showCode
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
          ],
          _secretField(busy),
          if (_newPassword) ...[
            if (_recover) ...[
              const SizedBox(height: 14),
              _secretField(busy, repeat: true),
            ],
            const SizedBox(height: 10),
            Text(
              _recover
                  ? context.tr(
                      'بعد التغيير هتقفل جلساتك التانية، وهتاخد رمز جديد بدل القديم.',
                    )
                  : context.tr(
                      'بعد التسجيل هتاخد رمز استعادة خاص بيك. احتفظ بيه لو نسيت كلمة السر.',
                    ),
              style: secondary,
            ),
          ],
          if (_register)
            CheckboxListTile(
              key: const ValueKey('live-adult'),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _adult,
              isError: _issue == 'adult',
              onChanged: busy
                  ? null
                  : (on) => setState(() {
                      _adult = on == true;
                      if (_adult && _issue == 'adult') _issue = null;
                    }),
              title: Text(
                context.tr('عمري ١٨ سنة أو أكتر، وهحافظ على خصوصية الناس.'),
              ),
              subtitle: _issue == 'adult'
                  ? Text(
                      context.tr('غريب للبالغين بس. علّم هنا عشان تكمّل.'),
                      style: TextStyle(color: colors.error),
                    )
                  : null,
            ),
          if (!_recover && ref.watch(_playground) == null)
            CheckboxListTile(
              key: const ValueKey('live-stay'),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _stay,
              onChanged: busy
                  ? null
                  : (on) => setState(() => _stay = on == true),
              title: Text(context.tr('خلّيني داخل على الجهاز ده')),
              subtitle: Text(
                context.tr(
                  'هتفضل داخل ٣٠ يوم حتى لو قفلت الصفحة. ما تختارهاش لو حد تاني بيستخدم الجهاز.',
                ),
                style: secondary,
              ),
            ),
          if (_message() case final message?) ...[
            const SizedBox(height: 10),
            Semantics(
              liveRegion: true,
              child: Text(
                message,
                key: const ValueKey('live-login-error'),
                style: secondary.copyWith(color: colors.error),
              ),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton(
            key: ValueKey(switch (_mode) {
              _LoginMode.login => 'live-signin',
              _LoginMode.register => 'live-register',
              _LoginMode.recover => 'live-reset',
            }),
            onPressed: busy ? null : _submit,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
            child: Text(
              busy
                  ? context.tr('لحظة واحدة…')
                  : _recover
                  ? context.tr('تغيير كلمة السر')
                  : _register
                  ? context.tr('إنشاء الحساب')
                  : context.tr('دخول'),
              style: const TextStyle(fontSize: 17),
            ),
          ),
          if (!_newPassword)
            TextButton(
              key: const ValueKey('live-forgot'),
              onPressed: busy ? null : () => _changeMode(_LoginMode.recover),
              child: Text(context.tr('نسيت كلمة السر؟')),
            ),
        ],
      ),
    );
  }

  Widget _secretField(bool busy, {bool repeat = false}) {
    final next = _newPassword && !repeat;
    final shown = repeat ? _showRepeat : _showPassword;
    final rule = context.tr('كلمة السر من ١٢ لـ١٢٨ حرف.');
    return TextField(
      key: ValueKey(repeat ? 'live-repeat' : 'live-password'),
      controller: repeat ? _repeat : _password,
      focusNode: repeat ? _repeatFocus : _passwordFocus,
      enabled: !busy,
      obscureText: !shown,
      autocorrect: false,
      enableSuggestions: false,
      enableIMEPersonalizedLearning: false,
      smartDashesType: SmartDashesType.disabled,
      smartQuotesType: SmartQuotesType.disabled,
      keyboardType: TextInputType.visiblePassword,
      autofillHints: ref.read(_playground) != null
          ? null
          : [_newPassword ? AutofillHints.newPassword : AutofillHints.password],
      textInputAction: next ? TextInputAction.next : TextInputAction.done,
      onEditingComplete: next ? () => _repeatFocus.requestFocus() : null,
      onSubmitted: next ? null : (_) => _submit(),
      onChanged: _edited,
      decoration: InputDecoration(
        labelText: repeat
            ? context.tr('تأكيد كلمة السر')
            : _recover
            ? context.tr('كلمة السر الجديدة')
            : context.tr('كلمة السر'),
        helperText: next ? rule : null,
        helperMaxLines: 5,
        errorText: repeat
            ? (_issue == 'repeat'
                  ? context.tr('اكتب نفس كلمة السر في الخانتين.')
                  : null)
            : (_issue == 'length' ? rule : null),
        errorMaxLines: 5,
        suffixIcon: IconButton(
          key: ValueKey(repeat ? 'live-show-repeat' : 'live-show-password'),
          onPressed: busy
              ? null
              : () => setState(() {
                  if (repeat) {
                    _showRepeat = !_showRepeat;
                  } else {
                    _showPassword = !_showPassword;
                  }
                }),
          tooltip: shown
              ? context.tr('إخفاء كلمة السر')
              : context.tr('إظهار كلمة السر'),
          icon: Icon(
            shown ? Icons.visibility_off_outlined : Icons.visibility_outlined,
          ),
        ),
      ),
    );
  }
}
