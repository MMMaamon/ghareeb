import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../l10n/messages.dart';
import '../widgets/common/inline_status.dart';

String latinDigits(String value) => value.replaceAllMapped(
  RegExp('[٠-٩۰-۹]'),
  (m) => (m[0]!.codeUnitAt(0) % 16).toString(),
);

String? mobileNumber(String text) {
  var digits = latinDigits(text).replaceAll(RegExp(r'[\s()-]'), '');
  if (digits.startsWith('00')) digits = '+${digits.substring(2)}';
  if (RegExp(r'^01[0125][0-9]{8}$').hasMatch(digits)) digits = '+2$digits';
  return RegExp(r'^\+[1-9][0-9]{7,14}$').hasMatch(digits) ? digits : null;
}

class PhoneLogin extends StatefulWidget {
  const PhoneLogin(this.auth, {super.key});
  final GoTrueClient auth;
  @override
  State<PhoneLogin> createState() => _PhoneLoginState();
}

class _PhoneLoginState extends State<PhoneLogin> {
  final phone = TextEditingController(), token = TextEditingController();
  String? sentTo, error;
  bool busy = false;
  int remaining = 0;
  Timer? timer;
  @override
  void dispose() {
    timer?.cancel();
    phone.dispose();
    token.dispose();
    super.dispose();
  }

  Future<void> submit({bool resend = false}) async {
    if (busy || (resend && remaining > 0)) return;
    final number = mobileNumber(phone.text);
    final verify = sentTo != null && !resend;
    final otp = latinDigits(token.text.trim());
    if (number == null) {
      setState(
        () => error = tr('اكتب رقم موبايل مصري أو رقمًا دوليًا يبدأ بعلامة +.'),
      );
      return;
    }
    if (verify && !RegExp(r'^[0-9]{6,10}$').hasMatch(otp)) {
      setState(() => error = tr('راجع رمز التحقق.'));
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (verify) {
        await widget.auth.verifyOTP(
          phone: sentTo!,
          token: otp,
          type: OtpType.sms,
        );
      } else {
        await widget.auth.signInWithOtp(phone: number);
        if (!mounted) return;
        token.clear();
        setState(() {
          sentTo = number;
          remaining = 60;
        });
        timer?.cancel();
        timer = Timer.periodic(const Duration(seconds: 1), (t) {
          if (!mounted || remaining <= 1) t.cancel();
          if (mounted) setState(() => remaining--);
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => error = verify
              ? tr('تعذّر تأكيد الرمز. راجعه أو اطلب رمزًا جديدًا.')
              : tr('تعذّر إرسال الرمز. راجع الرقم وحاول لاحقًا.'),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final verify = sentTo != null;
    final c = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: CircleAvatar(
            radius: 30,
            backgroundColor: c.primaryContainer,
            foregroundColor: c.primary,
            child: Icon(
              verify ? Icons.sms_outlined : Icons.phonelink_lock_rounded,
              size: 30,
            ),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          verify ? context.tr('رمز التحقق') : context.tr('ادخل برقم موبايلك'),
          style: const TextStyle(fontSize: 27, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        Text(
          verify
              ? context.tr('اكتب الرمز اللي وصلك في رسالة نصية.')
              : context.tr(
                  'بنستخدم رقمك لتأكيد حساب واحد. الأعضاء بيشوفوا اسمك المستعار بس. غريب للبالغين من ١٨ سنة.',
                ),
          style: TextStyle(
            fontSize: 16,
            height: 1.65,
            color: c.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 24),
        TextField(
          key: ValueKey(verify),
          controller: verify ? token : phone,
          enabled: !busy,
          textDirection: TextDirection.ltr,
          textAlign: verify ? TextAlign.center : TextAlign.left,
          style: TextStyle(fontSize: 19, letterSpacing: verify ? 5 : .8),
          textInputAction: TextInputAction.done,
          onChanged: (_) {
            if (error != null) setState(() => error = null);
          },
          keyboardType: verify ? TextInputType.number : TextInputType.phone,
          autofillHints: [
            verify ? AutofillHints.oneTimeCode : AutofillHints.telephoneNumber,
          ],
          inputFormatters: [LengthLimitingTextInputFormatter(verify ? 10 : 24)],
          onSubmitted: (_) => submit(),
          decoration: InputDecoration(
            labelText: verify
                ? context.tr('رمز التحقق')
                : context.tr('رقم الموبايل'),
            hintText: verify ? '••••••' : '+20 1XX XXX XXXX',
          ),
        ),
        if (error != null) ...[
          const SizedBox(height: 12),
          InlineStatus(error!, error: true),
        ],
        const SizedBox(height: 18),
        FilledButton(
          onPressed: busy ? null : () => submit(),
          child: Text(
            busy
                ? context.tr('لحظة من فضلك…')
                : verify
                ? context.tr('تأكيد الرمز')
                : context.tr('إرسال رمز التحقق'),
          ),
        ),
        if (verify) ...[
          TextButton(
            onPressed: busy || remaining > 0
                ? null
                : () => submit(resend: true),
            child: Text(
              remaining > 0
                  ? context.tr('إعادة الإرسال بعد {0} ثانية', [remaining])
                  : context.tr('إعادة إرسال الرمز'),
            ),
          ),
          TextButton(
            onPressed: busy
                ? null
                : () => setState(() {
                    sentTo = null;
                    token.clear();
                    error = null;
                  }),
            child: Text(context.tr('تغيير الرقم')),
          ),
        ],
      ],
    );
  }
}
