import 'package:flutter/material.dart';

import '../l10n/catalog.dart';

@immutable
final class CafeTopic {
  const CafeTopic({
    required this.id,
    required this.title,
    required String question,
    required this.hint,
    required Map<String, String> replies,
  }) : sourceQuestion = question,
       sourceReplies = replies;

  final String id;
  final String title;
  final String sourceQuestion;
  final String hint;
  final Map<String, String> sourceReplies;

  // Retain the scripted Arabic keys even when the app displays another language.
  String get question => tr(sourceQuestion);
  Map<String, String> get replies => identical(displayMessages, Messages.arabic)
      ? sourceReplies
      : Map.unmodifiable(
          sourceReplies.map((id, text) => MapEntry(id, tr(text))),
        );
}

@immutable
final class CafeTable {
  const CafeTable({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.topics,
  });

  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final List<CafeTopic> topics;
}

// The replies are scripted for specific fictional members. Resolve their
// identities against the visible board, never from private session content.
final _cafeTablesLookup = LocalizedMenu<List<CafeTable>>(
  () => <CafeTable>[
    CafeTable(
      id: 'friends',
      title: tr('بين أصحاب'),
      subtitle: tr('سؤال وونس وعتاب'),
      icon: Icons.people_alt_rounded,
      color: Color(0xFF913553),
      topics: [
        CafeTopic(
          id: 'checkin',
          title: tr('طمني عليك'),
          question:
              'صاحبك مش على طبيعته. إزاي تطمّن عليه من غير ما تضغط عليه يحكي؟',
          hint: tr('هتقول له إيه؟'),
          replies: {
            'm3':
                'بعتّ لصاحبي «لو حابب نتمشّى شوية أنا فاضي». وسيبت له اختيار الوقت.',
            'm0': 'أنا ساعات بسأل الأول «تحب أسمعك ولا نفكّر سوا؟»',
            'm5': 'لو مش جاهز يحكي، برجع أطمن عليه تاني يوم من غير أسئلة كتير.',
          },
        ),
        CafeTopic(
          id: 'reconnect',
          title: tr('بعد غياب'),
          question: 'بقالك سنة ما كلمتش صاحب عزيز عليك. هتفتح الكلام إزاي؟',
          hint: tr('اكتب أول رسالة'),
          replies: {
            'm3': '«لسه فاكر سندوتشات الفول بتاعة زمان؟ وحشتني قعدتنا الصبح».',
            'm0': 'هقوله «كل ما أقول هكلّمك بقول اتأخرت أوي، وأهو اتشجعت».',
            'm5': 'هبعت له أغنية كنا بنغنيها غلط سوا. أكيد هيكمّل الكوبليه!',
          },
        ),
        CafeTopic(
          id: 'boundaries',
          title: tr('هزار تقيل'),
          question: 'صاحبك هزّر على حاجة ضايقتك وسط الشلة. هتعمل إيه؟',
          hint: tr('هتتصرف إزاي؟'),
          replies: {
            'm3': 'هستناه وإحنا مروّحين وأقوله إن الحتة دي بتوجعني بجد.',
            'm0': 'بقولها ساعتها «كفاية على كده يا جماعة» وبغيّر الموضوع.',
            'm5':
                'مرة ضحكت معاهم وندمت. تاني يوم كلمته وفهم إن ضحكي كان من الكسوف.',
          },
        ),
      ],
    ),
    CafeTable(
      id: 'work',
      title: tr('شغل وحلم'),
      subtitle: tr('خطوة نفسك تاخدها'),
      icon: Icons.rocket_launch_rounded,
      color: Color(0xFF633C9F),
      topics: [
        CafeTopic(
          id: 'apprentice',
          title: tr('يوم على التجربة'),
          question: 'لو تقدر تجرّب أي شغلانة ليوم واحد، تختار إيه؟',
          hint: tr('تخيّل أول يوم ليك'),
          replies: {
            'm3': 'أشتغل في فرن. عايز أشوف وش أول زبون بياخد العيش سخن.',
            'm0':
                'أقدّم برنامج راديو بعد نص الليل وأسمع حكايات الناس اللي سهرانة.',
            'm5':
                'أرسم أغلفة كتب. عندي كشكول مليان أغلفة لروايات لسه ما اتكتبتش.',
          },
        ),
        CafeTopic(
          id: 'smallwin',
          title: tr('مكسب صغير'),
          question:
              'إيه حاجة بسيطة عملتها في شغلك وفرحت بيها حتى لو محدش خد باله؟',
          hint: tr('احكي عن لحظة فرحتك'),
          replies: {
            'm3':
                'كتبت خطوات الشغل لزميل جديد. شفته بيشرحها لحد تاني بعد أسبوع.',
            'm0': 'قفلت اللابتوب في معادي تلات أيام ورا بعض. دي سابقة عندي!',
            'm5':
                'أول مرة أقول فكرتي في اجتماع من غير ما أبدأ بـ«معلش ممكن تكون غريبة».',
          },
        ),
        CafeTopic(
          id: 'firststep',
          title: tr('نص ساعة'),
          question: 'لو فضيت نص ساعة كل يوم لحلم مأجّله، هتبدأ بإيه النهارده؟',
          hint: tr('اختار أول خطوة'),
          replies: {
            'm3': 'أجرّب وصفة الكحك بتاعة جدتي بنص الكمية عشان لو باظت.',
            'm0':
                'هسجّل أول دقيقة من البودكاست على الموبايل وأسمع صوتي من غير ما أمسحها.',
            'm5': 'هرسم البلكونة اللي قصادي. نفسي أعمل كتاب رسومات عن الشارع.',
          },
        ),
      ],
    ),
    CafeTable(
      id: 'stories',
      title: tr('حكايات'),
      subtitle: tr('تفاصيل لسه فاكرها'),
      icon: Icons.auto_stories_rounded,
      color: Color(0xFF984513),
      topics: [
        CafeTopic(
          id: 'scent',
          title: tr('ريحة زمان'),
          question: 'إيه الريحة اللي بترجّعك في ثانية لمكان من طفولتك؟',
          hint: tr('الريحة خدتك لفين؟'),
          replies: {
            'm3':
                'السمنة وهي بتسيح في الحلة. ببقى تاني واقف على كرسي جنب جدتي.',
            'm0':
                'ريحة الكراريس الجديدة. كنت بكتب بأحلى خط عندي في أول صفحة وبس.',
            'm5':
                'ريحة الأرض بعد رش الميّه قدام البيت. دي عندي بداية أجازة الصيف.',
          },
        ),
        CafeTopic(
          id: 'stranger',
          title: tr('جميل من غريب'),
          question: 'فاكر موقف صغير من حد قابلته مرة واحدة ولسه بتفتكره بخير؟',
          hint: tr('احكي الموقف من غير أسماء'),
          replies: {
            'm3': 'واحد في القطر قسم معايا فطيره لما عرف إني نسيت شنطة الأكل.',
            'm0':
                'اتوهت في أول يوم جامعة. بنت مشيت معايا لحد المدرج ورجعت من نفس السكة.',
            'm5':
                'ست في الأتوبيس شافتني برسم، وقبل ما تنزل قالتلي «كمّل». لسه بكمّل.',
          },
        ),
        CafeTopic(
          id: 'keepsake',
          title: tr('حاجة غالية'),
          question: 'إيه حاجة عندك ملهاش تمن بس عمرك ما ترضى ترميها؟',
          hint: tr('إيه حكايتها؟'),
          replies: {
            'm3':
                'مفتاح بيتنا القديم. لسه في الميدالية مع إن الباب نفسه اتغيّر.',
            'm0': 'شريط كاسيت عليه صوتنا وإحنا بنعمل إذاعة في الصالة.',
            'm5':
                'وردة ناشفة بين صفحتين. نسيت رقم الصفحة وبفرح كل ما ألاقيها صدفة.',
          },
        ),
      ],
    ),
    CafeTable(
      id: 'light',
      title: tr('فاصل خفيف'),
      subtitle: tr('خيال وضحكة على الماشي'),
      icon: Icons.wb_sunny_rounded,
      color: Color(0xFF126562),
      topics: [
        CafeTopic(
          id: 'drink',
          title: tr('مزاجك في فنجان'),
          question: 'لو مزاجك النهارده مشروب على منيو القهوة، هتسمّيه إيه؟',
          hint: tr('سمّي المشروب بتاعك'),
          replies: {
            'm3': '«حضن في مج». سحلب تقيل بقرفة ومكسرات زيادة.',
            'm0': '«خمس دقايق كمان». قهوة دبل بتقدّمها مع مخدة.',
            'm5':
                '«الصيف وصل بدري». لمون بالنعناع وشمسية ورق أكبر من الكوباية.',
          },
        ),
        CafeTopic(
          id: 'superpower',
          title: tr('قوة عجيبة'),
          question: 'لو عندك قوة خارقة تحلّ مشكلة تافهة بس، هتختار إيه؟',
          hint: tr('اختار قوتك الخارقة'),
          replies: {
            'm3': 'أعرف البطيخة الحمرا من أول خبطة. هبقى بطل العيلة طول الصيف.',
            'm0': 'ألاقي أول طرف في بكرة السلوتيب من غير ما أدوّر.',
            'm5': 'أرجّع كل فردة شراب للتانية. عندي درج كامل مستني اللحظة دي.',
          },
        ),
        CafeTopic(
          id: 'movie',
          title: tr('فيلم يومك'),
          question: 'لو يومك النهارده فيلم، إيه الاسم اللي هتكتبه على الأفيش؟',
          hint: tr('اكتب اسم الفيلم'),
          replies: {
            'm3': '«المهمة المستحيلة في طابور العيش». والعيش خلص قبلي بواحد.',
            'm0': '«الاجتماع اللي كان ممكن يبقى رسالة». الجزء السابع.',
            'm5': '«المطر وأنا والغسيل». فيلم أكشن قصير جدًا.',
          },
        ),
      ],
    ),
  ],
);
List<CafeTable> get cafeTables => _cafeTablesLookup.value;

String cafeNumber(int number) => displayMessages.code != "ar"
    ? number.toString()
    : number
          .toString()
          .split('')
          .map((digit) => '٠١٢٣٤٥٦٧٨٩'[int.parse(digit)])
          .join();
