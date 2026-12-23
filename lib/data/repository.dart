import '../l10n/catalog.dart';

typedef Json = Map<String, dynamic>;

const aliases = [
  'بومة الليل',
  'ثعلب فضولي',
  'قط هادئ',
  'دب دافئ',
  'بطريق مسافر',
  'أرنب حالم',
  'ضفدع مرح',
  'باندا شارد',
];

abstract interface class CommunityRepository {
  bool get demo;
  Future<Json> load();
  Future<void> mutate(String name, Json params);
}

class CommunityError implements Exception {
  const CommunityError(this.code);
  final String code;
}

String errorText(Object error) => switch (error is CommunityError
    ? error.code
    : '') {
  'gh_day' => tr('بدأ يوم جديد. راجع موقف النهارده قبل ما تجاوب.'),
  'gh_answered' => tr('إجابتك عن الموقف ده اتحفظت قبل كده.'),
  'gh_corrupt' => tr(
    'تعذّر قراءة بيانات التجربة. حافظنا على النسخة الموجودة من غير تغيير.',
  ),
  'gh_minor' => tr(
    'غريب للبالغين ١٨+ بس. لو بتحكي عن زمان، اكتب «لما كان عندي…».',
  ),
  'gh_age' => tr('غريب متاح لمن أتمّوا ١٨ سنة فقط.'),
  'gh_limit' => tr(
    'وصلت لحدّ النشر. في أول أسبوع متاح ٣ منشورات و١٠ ردود كل ٢٤ ساعة.',
  ),
  'gh_abuse' => tr('فيه تعبير جارح في كلامك. جرّب تصيغ فكرتك بأسلوب أهدى.'),
  'gh_contact' => tr(
    'احذف أرقام التواصل والروابط أو البريد الإلكتروني لحماية الخصوصية.',
  ),
  'gh_duplicate' => tr('سجّلنا البلاغ ده قبل كده.'),
  'gh_missing' => tr('المشاركة لم تعد متاحة.'),
  'gh_invalid' => tr('راجع البيانات المكتوبة وحاول تاني.'),
  'gh_forbidden' => tr('الإجراء ده غير متاح لحسابك.'),
  'gh_taken' => tr('الحساب مرتبط بشخصية بالفعل. أعد فتح غريب لاسترجاعها.'),
  'gh_suspended' => tr('تم تعليق الحساب بواسطة فريق الإشراف.'),
  'gh_phone' => tr('يلزم تسجيل الدخول برقم الهاتف المؤكّد المرتبط بالحساب.'),
  'gh_store' => tr('تعذّر الحفظ على جهازك. راجع مساحة التخزين وحاول مجددًا.'),
  'gh_busy' => tr('استنى لحظة لحد ما يكتمل الإجراء السابق.'),
  _ => tr('تعذّر الاتصال. راجع اتصالك وحاول من جديد.'),
};
