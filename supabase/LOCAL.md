# اختبار «غريب» مع Supabase محليًا

استخدم Supabase CLI 3.6.0 وDocker وPython 3 وFlutter. نفّذ الأوامر من جذر تطبيق غريب في نافذة Bash خاصة بهذا الاختبار، دون متغيرات أو مفاتيح تخص خادمًا آخر. تعمل الواجهة على الكمبيوتر نفسه. المنفذ 56321 للـ API والمنفذ 56322 لقاعدة PostgreSQL. لا تحتاج إلى تسجيل الدخول إلى Supabase أو ربط أي مشروع سحابي.

## فحص قاعدة البيانات دون خدمات خارجية

من جذر المشروع شغّل `bash supabase/local_tests/run.sh` مع PostgreSQL 16 أو أحدث. يستطيع هذا الفحص العمل دون Supabase CLI أو Docker. يحاكي مصادقة حسابات وهمية ويختبر الترحيلات الأربعة في تثبيتين مؤقتين. راجع [حدود الفحص](README.md). لا يستخدم الاختبار حسابات من الجهاز ولا بيانات `GHAREEB_DEMO`، ولا يفعّل الرسائل.

## فحص الإعدادات

`supabase config validate --resolve-env` يفحص الإعدادات دون تشغيل الخدمات. يتيح الملف تسجيل الدخول بالهاتف بعد تأكيده، ويعطّل الدخول المجهول والبريد. لا يحتوي على بيانات مزوّد رسائل أو رمز صالح للدخول. اختبارات قاعدة البيانات المنفصلة موضّحة في [دليل الخدمة](README.md).

## محاكاة التحقق من الهاتف

أنشئ نسخة مؤقتة من الإعدادات والترحيلات. يختار المثال رقمًا وهميًا ورمزًا جديدًا محليًا. يحتاج Supabase Auth إلى إعداد مزوّد حتى لأرقام الاختبار، لذلك تُضاف قيم وهمية في النسخة المؤقتة فقط. استخدم **الرقم التجريبي المولّد وحده**. لن تصلك رسالة. لا ترفع إعدادات الاختبار إلى خدمة مستضافة.

```bash
work="$(mktemp -d)"
mkdir "$work/supabase"
cp supabase/config.toml "$work/supabase/"
cp -R supabase/migrations "$work/supabase/"
export GHAREEB_TEST_PHONE="$(python3 -c 'import secrets; print(12025550100 + secrets.randbelow(100))')"
export GHAREEB_TEST_OTP="$(python3 -c 'import secrets; print(100000 + secrets.randbelow(900000))')"
cat >> "$work/supabase/config.toml" <<TOML

[auth.sms.test_otp]
"${GHAREEB_TEST_PHONE}" = "env(GHAREEB_TEST_OTP)"

[auth.sms.twilio]
enabled = true
account_sid = "placeholder"
message_service_sid = "placeholder"
auth_token = "placeholder"
TOML
supabase config validate --workdir "$work" --resolve-env
```

بعد نجاح الفحص، شغّل البيئة المؤقتة. تعرض أوامر الحالة مفاتيح محلية خاصة، فلا تشارك مخرجاتها.

```bash
supabase start --workdir "$work"
supabase status --workdir "$work"
supabase db query --workdir "$work" --read-only "select public.gh_instance();"
```

## ربط نسخة التطوير

تأكد أن الدالة أعادت `app = ghareeb` و`api = 3` واحتفظ بقيمة `instance_id` لهذا التثبيت. لا تجمع `GHAREEB_LOCAL` و`GHAREEB_DEMO` في بناء واحد.

تأكّد أن عنوان المشروع هو `http://127.0.0.1:56321`. أدخل مفتاح **Publishable** المحلي الذي يبدأ بـ `sb_publishable_` ثم قيمة `instance_id` من الاستعلام. استخدم وضع التطوير في Chrome وتجنّب مفاتيح الإدارة. لا تفعّل `GHAREEB_DEMO` في هذه التجربة.

```bash
read -r -p "Publishable key: " GHAREEB_SUPABASE_PUBLISHABLE_KEY
read -r -p "Instance ID: " GHAREEB_INSTANCE_ID
printf 'Test phone +%s\nTest code %s\n' "$GHAREEB_TEST_PHONE" "$GHAREEB_TEST_OTP"
flutter run -d chrome --debug --web-hostname=127.0.0.1 --web-port=56330 \
  --dart-define=GHAREEB_LOCAL=true \
  --dart-define=GHAREEB_SUPABASE_URL=http://127.0.0.1:56321 \
  --dart-define=GHAREEB_SUPABASE_PUBLISHABLE_KEY="$GHAREEB_SUPABASE_PUBLISHABLE_KEY" \
  --dart-define=GHAREEB_INSTANCE_ID="$GHAREEB_INSTANCE_ID"
```

أدخل الرقم المولّد بعلامة `+` ثم الرمز المعروض في نافذتك. عند الانتهاء، أوقف Flutter ثم نفّذ الأوامر التالية. إيقاف الخدمات بهذه الطريقة يحتفظ ببيانات الاختبار المحلية. الرمز التجريبي صالح طوال تشغيل تلك البيئة، فلا تعرض منافذها للإنترنت.

```bash
supabase stop --workdir "$work" --project-id ghareeb-community
unset GHAREEB_TEST_PHONE GHAREEB_TEST_OTP GHAREEB_SUPABASE_PUBLISHABLE_KEY GHAREEB_INSTANCE_ID
```

راجع [دليل Supabase لأرقام الاختبار](https://supabase.com/docs/guides/auth/testing-auth-flows) لمعرفة حدود استخدام هذه الأرقام.

## ملحق الدعوات والمحادثات

خارج الترحيلات التلقائية يوجد [اختبار الموافقتين والإشراف والاعتراضات](pilot/README.md). يبدأ متوقفًا ويتضمن فحص قبول متزامن على قاعدة PostgreSQL مؤقتة واختبار حذف متراجع عنه. لا تُدخل ملفات `local_tests` إلى Supabase.
