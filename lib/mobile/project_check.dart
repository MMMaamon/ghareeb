import 'dart:convert';

import 'package:http/http.dart' as http;

import '../l10n/catalog.dart';
import 'config.dart';

enum ProjectProblem {
  configuration,
  mismatch,
  unavailable,
  smsLocked,
  smsDisabled,
  autoConfirm,
}

class ProjectCheckException implements Exception {
  const ProjectCheckException(this.issue);
  final ProjectProblem issue;

  String get message => switch (issue) {
    ProjectProblem.configuration => tr(
      'إعدادات غريب غير مكتملة أو فيها خلط بين التجربة والحسابات الحقيقية.',
    ),
    ProjectProblem.mismatch => tr(
      'قاعدة البيانات غير مطابقة لنسخة غريب دي. أوقفنا تسجيل الدخول لحماية حسابك.',
    ),
    ProjectProblem.unavailable => tr(
      'تعذّر الاتصال بخدمة غريب. راجع اتصالك وحاول من جديد.',
    ),
    ProjectProblem.smsLocked => tr(
      'تسجيل الدخول بالموبايل متوقف في هذه النسخة. لم تُرسل أي رسالة.',
    ),
    ProjectProblem.smsDisabled => tr(
      'تسجيل الدخول بالموبايل غير مفعّل حاليًا. لم يتم إرسال أي رسالة.',
    ),
    ProjectProblem.autoConfirm => tr(
      'خدمة التحقق من ملكية رقم الهاتف غير جاهزة. لم يتم إرسال أي رسالة.',
    ),
  };
}

/// Optional local features are discovered during the existing preflight.
/// A feature marker is a UI hint only. It never grants permissions.
typedef ProjectFeatures = ({bool localAppeals});

/// Only the public project key is sent here. No Auth client, member session,
/// user-entered value or cached credentials are loaded before this succeeds.
/// The read-only CLI can check readiness while hosted login is locked.
Future<ProjectFeatures> checkProject(
  ProjectConfig config, {
  required bool debug,
  required http.Client client,
  bool forLogin = false,
}) async {
  if (!config.valid(debug: debug)) {
    throw const ProjectCheckException(ProjectProblem.configuration);
  }
  // Valid local configurations are limited to the debug loopback endpoint.
  if (forLogin && !config.local && !config.enableSms) {
    throw const ProjectCheckException(ProjectProblem.smsLocked);
  }
  Future<Object?> request(String path, {bool post = false}) async {
    final req =
        http.Request(post ? 'POST' : 'GET', Uri.parse('${config.url}$path'))
          ..followRedirects = false
          ..headers['apikey'] = config.key
          ..headers['Accept'] = 'application/json';
    if (post) {
      req.headers['Content-Type'] = 'application/json';
      req.body = '{}';
    }
    final result = await http.Response.fromStream(await client.send(req));
    if (result.statusCode == 404 ||
        result.statusCode == 401 ||
        result.statusCode == 403) {
      throw const ProjectCheckException(ProjectProblem.mismatch);
    }
    if (result.statusCode != 200) {
      throw const ProjectCheckException(ProjectProblem.unavailable);
    }
    return jsonDecode(utf8.decode(result.bodyBytes));
  }

  try {
    const timeout = Duration(seconds: 8);
    final instance = await request(
      '/rest/v1/rpc/gh_instance',
      post: true,
    ).timeout(timeout);
    if (instance is! Map<String, dynamic> ||
        instance['app'] != 'ghareeb' ||
        instance['api'] != 3 ||
        instance['instance_id'] != config.instanceId) {
      throw const ProjectCheckException(ProjectProblem.mismatch);
    }
    final settings = await request('/auth/v1/settings').timeout(timeout);
    if (settings case {'external': {'phone': false}}) {
      throw const ProjectCheckException(ProjectProblem.smsDisabled);
    }
    if (settings case {'external': {'phone': true}}) {
      if (settings['phone_autoconfirm'] != false) {
        throw const ProjectCheckException(ProjectProblem.autoConfirm);
      }
      return (
        localAppeals: config.local && debug && instance['appeals'] == true,
      );
    }
    throw const ProjectCheckException(ProjectProblem.unavailable);
  } on ProjectCheckException {
    rethrow;
  } on Exception {
    throw const ProjectCheckException(ProjectProblem.unavailable);
  }
}
