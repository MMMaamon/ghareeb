import 'dart:io';
import 'package:ghareeb/mobile/config.dart';
import 'package:ghareeb/mobile/project_check.dart';
import 'package:http/http.dart' as http;

/// Read-only preflight. No login, SMS, changes or secret keys.
Future<void> main(List<String> args) async {
  final staging = args.length == 1 && args.single == '--without-sms';
  if (args.isNotEmpty && !staging) {
    stderr.writeln('dart run tool/check_project.dart [--without-sms]');
    exitCode = 64;
    return;
  }
  final env = Platform.environment;
  final config = ProjectConfig(
    url: env['GHAREEB_SUPABASE_URL'] ?? '',
    key: env['GHAREEB_SUPABASE_PUBLISHABLE_KEY'] ?? '',
    instanceId: env['GHAREEB_INSTANCE_ID'] ?? '',
    local: env['GHAREEB_LOCAL'] == 'true',
    demo: env['GHAREEB_DEMO'] == 'true',
  );
  final client = http.Client();
  try {
    await checkProject(config, debug: config.local, client: client);
    if (staging) {
      stderr.writeln(
        'GHAREEB_SMS_ACTIVE | الهاتف مفعّل في الخدمة. راجع الإعدادات قبل المتابعة.',
      );
      exitCode = 1;
      return;
    }
    stdout.writeln(
      'GHAREEB_PROJECT_OK | تطابق المشروع وتفعيل تأكيد الهاتف. لم تُرسل رسالة اختبار.',
    );
  } on ProjectCheckException catch (e) {
    if (staging && e.issue == ProjectProblem.smsDisabled) {
      stdout.writeln(
        'GHAREEB_STAGING_OK | تطابق تثبيت غريب وخدمة الهاتف معطّلة. لم تُرسل أي رسالة.',
      );
      return;
    }
    stderr.writeln('GHAREEB_CHECK_FAILED (${e.issue.name}) | ${e.message}');
    exitCode = 1;
  } finally {
    client.close();
  }
}
