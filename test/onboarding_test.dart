import 'review_helpers.dart' show loadReviewFonts, mountReview, saveReview;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/demo.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/identity/display_alias.dart';
import 'package:ghareeb/identity/phone.dart';
import 'package:ghareeb/identity/welcome.dart';
import 'package:ghareeb/styles/ghareeb_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthResponse, GoTrueClient, OtpChannel, OtpType;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('birth dates use day first and normalize both Arabic digit sets', () {
    expect(birthValue('٢٩ / ٠٢ / ٢٠٠٠'), '2000-02-29');
    expect(birthValue('۰۷.۰۹.۱۹۹۶'), '1996-09-07');
    expect(birthValue('15-04-1995'), '1995-04-15');
    expect(birthValue('03041991'), '1991-04-03');
  });

  test('impossible, incomplete and future birthdays are rejected', () {
    for (final input in [
      '',
      '010199',
      '١٥/٠٤/١٩٩',
      '31/04/1996',
      '29/02/2001',
      '00/05/2000',
      '02/13/2000',
      '31/12/1899',
      '01/01/9999',
    ]) {
      expect(birthValue(input), isNull, reason: input);
    }
  });

  test('local and international phone formats give the same identifier', () {
    for (final input in [
      '01012345678',
      '٠١٠ ١٢٣٤ ٥٦٧٨',
      '+۲۰ (۱۰) ۱۲۳۴-۵۶۷۸',
      '٠٠٢٠١٠١٢٣٤٥٦٧٨',
    ]) {
      expect(mobileNumber(input), '+201012345678', reason: input);
    }
    expect(mobileNumber('+٩٦٢ ٧٩ ١٢٣ ٤٥٦٧'), '+962791234567');
  });

  test('invalid numbers are stopped before requesting an SMS', () {
    for (final input in [
      '',
      '01312345678',
      '٠١٢٣٤٥',
      '+001012345678',
      '+2010abc45678',
      '++201012345678',
      '+1234567890123456',
    ]) {
      expect(mobileNumber(input), isNull, reason: input);
    }
  });

  group('Arabic onboarding', () {
    setUpAll(loadReviewFonts);

    for (final width in [320.0, 860.0, 1280.0]) {
      testWidgets('all personas and submit action are reachable at $width', (
        tester,
      ) async {
        await _welcome(tester, width: width);
        expect(
          Directionality.of(tester.element(find.byType(Welcome))),
          TextDirection.rtl,
        );
        expect(find.text('تجربة محلية'), findsOneWidget);
        expect(find.text('خلّي طبعك يبان.'), findsOneWidget);
        expect(find.text(neutralAliases.first), findsOneWidget);
        expect(
          tester.getCenter(_birth).dx,
          width >= 860 ? lessThan(width / 2) : closeTo(width / 2, 1),
        );
        for (var i = 0; i < aliases.length; i++) {
          final face = find.byKey(ValueKey('face-$i'));
          expect(face.hitTestable(), findsOneWidget);
          expect(tester.getSize(face).shortestSide, greaterThanOrEqualTo(48));
        }
        await tester.ensureVisible(_submit);
        await tester.pumpAndSettle();
        expect(_submit.hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets(
      'the two sample responses never join or unlock a daily prompt',
      (tester) async {
        final prefs = await _welcome(tester, width: 320);
        final trigger = find.byKey(const ValueKey('identity-preview'));
        final close = find.byKey(const ValueKey('close-identity-preview'));
        expect(
          tester.getTopLeft(trigger).dy,
          lessThan(tester.getTopLeft(find.byKey(const ValueKey('face-0'))).dy),
        );
        expect(find.textContaining('هقول للمجموعة'), findsNothing);
        await _tap(tester, trigger);
        expect(find.textContaining('هقول للمجموعة'), findsOneWidget);
        expect(find.textContaining('هسأل على انفراد'), findsOneWidget);
        expect(find.byKey(const ValueKey('scenario-open')), findsNothing);
        expect(find.byKey(const ValueKey('post-body')), findsNothing);
        expect(_submit.hitTestable(), findsNothing);
        await _tap(tester, close);
        expect(find.textContaining('هسأل على انفراد'), findsNothing);
        expect(tester.widget<TextField>(_birth).controller!.text, isEmpty);
        expect((await DemoRepository(prefs).load())['me'], isNull);
        expect(prefs.getKeys(), isEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    for (final (size, scale, dark) in const [
      (Size(320, 640), 1.35, true),
      (Size(390, 844), 1.0, false),
      (Size(1280, 900), 1.0, false),
    ]) {
      testWidgets('preview stays readable at ${size.width}', (tester) async {
        final tag = size.width.toInt();
        await mountReview(tester, size, scale, dark);
        final preview = find.byKey(const ValueKey('identity-preview'));
        expect(preview.hitTestable(), findsOneWidget);
        if (scale == 1) expect(_submit.hitTestable(), findsOneWidget);
        await saveReview(tester, 'identity-welcome-$tag');
        await tester.tap(preview);
        await tester.pumpAndSettle();
        await saveReview(tester, 'identity-preview-$tag');
        expect(find.textContaining('هسأل على انفراد'), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(preview.hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('invalid input and a minor do not create a local profile', (
      tester,
    ) async {
      final prefs = await _welcome(tester);
      await tester.enterText(_birth, '٣١٠٤١٩٩٦');
      await _tap(tester, _submit);
      expect(find.textContaining('اكتب يوم وشهر'), findsOneWidget);
      final minorYear = DateTime.now().toUtc().year - 12;
      await tester.enterText(_birth, '0101$minorYear');
      await _tap(tester, _submit);
      expect(
        find.text(errorText(const CommunityError('gh_age'))),
        findsOneWidget,
      );
      expect(prefs.getKeys(), isEmpty);
      expect((await DemoRepository(prefs).load())['me'], isNull);
    });

    testWidgets('the selected alias and portrait survive a fresh repository', (
      tester,
    ) async {
      final prefs = await _welcome(tester);
      await _tap(tester, find.byKey(const ValueKey('face-7')));
      expect(find.text(neutralAliases[7]), findsOneWidget);
      expect(find.text(neutralAliases.first), findsNothing);
      await tester.enterText(_birth, '١٥٠٤١٩٩٥');
      expect(tester.widget<TextField>(_birth).controller!.text, '15/04/1995');
      await _tap(tester, _submit);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(Welcome)),
        listen: false,
      );
      final member = container.read(communityProvider).requireValue.me!;
      expect(member.avatar, 7);
      expect(member.name, startsWith(neutralAliases[7]));
      await tester.pumpWidget(const SizedBox.shrink());
      await prefs.reload();
      final restored = (await DemoRepository(prefs).load())['me'] as Json;
      expect(restored['name'], '${aliases[7]} 5816');
      expect(member.name, '${neutralAliases[7]} 5816');
      expect(restored['avatar'], 7);
      expect(restored['id'], member.id);
    });

    testWidgets(
      'SMS verification uses the original number and normalized code',
      (tester) async {
        final auth = _SmsSpy();
        final prefs = await _welcome(tester, login: auth);
        final field = find.byType(TextField);
        await tester.enterText(field, '٠١٠١٢٣٤٥٦٧٨');
        await _tap(tester, find.byType(FilledButton));
        expect(auth.requested, '+201012345678');
        expect(tester.widget<TextField>(field).controller!.text, isEmpty);
        await tester.enterText(field, '١٢٣');
        await _tap(tester, find.byType(FilledButton));
        expect(auth.verified, isNull);
        await tester.enterText(field, '۰۱۲۳۴۵');
        await _tap(tester, find.byType(FilledButton));
        expect(auth.verified, ('+201012345678', '012345', OtpType.sms));
        expect(prefs.getKeys(), isEmpty);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  });
}

final _birth = find.byKey(const ValueKey('birth'));
final _submit = find.byKey(const ValueKey('enter'));

Future<SharedPreferences> _welcome(
  WidgetTester tester, {
  double width = 390,
  GoTrueClient? login,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 720);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        repositoryProvider.overrideWithValue(DemoRepository(prefs)),
        localStoreProvider.overrideWithValue(prefs),
      ],
      child: MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: ghareebTheme(false),
        home: Welcome(login: login),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return prefs;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

class _SmsSpy extends Fake implements GoTrueClient {
  String? requested;
  (String?, String?, OtpType)? verified;

  @override
  Future<void> signInWithOtp({
    String? email,
    String? phone,
    String? emailRedirectTo,
    bool? shouldCreateUser,
    Map<String, dynamic>? data,
    String? captchaToken,
    OtpChannel channel = OtpChannel.sms,
  }) async {
    requested = phone;
  }

  @override
  Future<AuthResponse> verifyOTP({
    String? email,
    String? phone,
    String? token,
    required OtpType type,
    String? redirectTo,
    String? captchaToken,
    String? tokenHash,
  }) async {
    verified = (phone, token, type);
    return AuthResponse();
  }
}
