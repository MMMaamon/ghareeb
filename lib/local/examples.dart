part of 'world.dart';

/// Fictional exchanges for the local switcher. Each post, reply, reaction and
/// follow goes through the same rules as one written during the session.
/// The setup owns no login details, message history or network access.
extension LocalExamples on LocalWorld {
  void seedExamples() {
    if (members.isNotEmpty || posts.isNotEmpty || viewer.isNotEmpty) {
      throw StateError('Examples require a new local community');
    }
    final previousClock = clock;
    final base = (previousClock ?? DateTime.now()).toUtc();
    clock = base.subtract(const Duration(days: 8));
    try {
      final a = addMember(0);
      final b = addMember(5);
      final c = addMember(3);
      final d = addMember(6);

      void act(String actor, String op, Json fields) {
        viewer = actor;
        clock = clock!.add(Duration(minutes: op == 'pick' ? 1 : 3));
        mutate({'op': op, 'viewer': actor, ...fields});
      }

      String publish(
        String actor,
        String topic,
        String intent,
        String text, {
        String? source,
        String? target,
        int? passage,
        bool ask = false,
      }) {
        final row = posts[target];
        final id = uuid();
        act(actor, 'publish', {
          'id': id,
          'kind': row != null
              ? 'reply'
              : ask
              ? 'ask'
              : 'story',
          'topic': topic,
          'intent': intent,
          'body': text,
          if (source != null) 'quoteId': source,
          if (row != null) 'parent': row['parent_id'] ?? target,
          if (row?['parent_id'] != null) 'replyTo': target,
          if (passage != null) 'passage': passage,
        });
        return id;
      }

      String reply(
        String actor,
        String target,
        String intent,
        String text, {
        int? passage,
      }) => publish(
        actor,
        posts[target]!['topic'] as String,
        intent,
        text,
        target: target,
        passage: passage,
      );

      act(a, 'follow', {'member': b, 'enabled': true});
      act(b, 'follow', {'member': a, 'enabled': true});

      // One invitation, three first steps and a visible change of mind.
      clock = base.subtract(const Duration(days: 7));
      final outing = publish(
        b,
        'money',
        'invite',
        'صحابي اختاروا مكان للخروجة أغلى من ميزانيتي. اعتذرت مرتين بحجة الشغل، والمرّة دي نفسي أروح. لو مكاني هتقولوا إيه؟',
        ask: true,
      );
      final talk = reply(
        a,
        outing,
        'moveTalk',
        'هقول لهم إن نفسي أشوفهم، وإن المكان غالي عليّا الشهر ده. وهقترح نتمشى ونجيب حاجة نشربها.',
      );
      reply(
        c,
        outing,
        'moveWait',
        'هستنى أعرف الأول لو بقية الشلة حجزوا، عشان محدّش يخسر عربون.',
      );
      final help = reply(
        d,
        outing,
        'moveHelp',
        'هعرض أظبّط قعدة في البيت، وكل واحد يجيب حاجة بسيطة لو حابب.',
      );
      reply(
        b,
        outing,
        'relate',
        'لسّه محجزناش. أنا اللي اتكسفت أقول إن التكلفة فارقة معايا.',
      );
      reply(
        c,
        outing,
        'moveBoundary',
        'طالما لسه محجزتوش، هقول المبلغ اللي أقدر عليه دلوقتي. كنت هأجّل عشان الحجز بس.',
      );
      act(a, 'watch', {'post': outing, 'enabled': true});
      act(b, 'impact', {'post': talk, 'kind': 'support'});
      act(a, 'impact', {'post': help, 'kind': 'relief'});
      act(d, 'thank', {'impact': impacts.last['id'], 'enabled': true});
      act(a, 'save', {'post': help, 'enabled': true});

      clock = base.subtract(const Duration(days: 6));
      reply(
        b,
        talk,
        'tried',
        'قلتها زي ما هي. اتنين قالوا إنهم كمان كانوا هيتحرجوا من الحساب. اتمشينا وقعدنا على سور الكورنيش لحد المغرب.',
      );
      reply(
        b,
        talk,
        'effectSupport',
        'جملة «نفسي أشوفكم» سهلت عليّا أفتح الموضوع من غير ما أحس إني بكسّل عن الخروجة.',
      );
      final homeNote = reply(
        b,
        help,
        Heard.note.wire,
        'فكرة القعدة في البيت فرّحتني. بس من ساعتها وأنا بحسب هجيب إيه يكفّي الشلّة.\n\n'
        'كنت محتاج أسمع إنّي لو جيت بإيدي فاضية هبقى برضه معزوم.',
      );
      reply(
        d,
        homeNote,
        Heard.again.wire,
        'الخميس عندي. العيش والجبنة موجودين، وإنت عليك تختار لنا فيلم.\n\n'
        'كنت فاكر «لو حابب» كفاية. افتكرت إنّي مرّة استلفت تمن علبة حلو عشان ما أدخلش على صحابي بإيدي فاضية.',
      );

      // Keep a sibling between a question and its answer to demonstrate
      // that opening a conversation goes back to the words actually cited.
      clock = base.subtract(const Duration(days: 5));
      final meeting = publish(
        c,
        'work',
        'perspective',
        'زميلي بدأ يشرح فكرته واتقاطع مرتين. في آخر الاجتماع طلبت نرجع له، فبصّ في الأرض وسكت. خايف أكون حرجته.',
      );
      act(a, 'watch', {'post': meeting, 'enabled': true});
      final question = reply(
        d,
        meeting,
        'ask',
        'هو قال لك بعد الاجتماع كان محتاج إيه وقتها؟',
      );
      final dissent = reply(
        b,
        meeting,
        'disagree',
        'أنا كنت هوقف المقاطعة وقتها. لما بنرجع للكلام في الآخر، الناس بتكون خلاص خدت قرار.',
        passage: 1,
      );
      final answer = reply(
        c,
        question,
        'relate',
        'قال لي إنه كان محتاج ثواني يرتّب كلامه، وإنه اتوتر لما الكل بصّ له مرّة واحدة.',
      );
      reply(
        d,
        answer,
        'rethink',
        'كنت فاكر إنه محتاج حد يشجعه قدام الكل. المرة الجاية هسأله على جنب لو يحب أرجّع له الدور.',
      );
      reply(
        c,
        dissent,
        'rethink',
        'عندك حق في حتة التوقيت. ممكن أقول «ثانية بس، لسه الفكرة مخلصتش» وأسيب له المساحة.',
        passage: 1,
      );
      final check = reply(
        a,
        answer,
        'echoCheck',
        'قصدك إنه كان يفضّل محدش يتدخل خالص؟',
      );
      final clarification = reply(
        c,
        check,
        'echoClarify',
        'كان عايزنا نوقف المقاطعة، بس نسيبه هو يختار يكمل إمتى.',
      );
      reply(
        a,
        clarification,
        'effectPerspective',
        'كنت كل ما حد يتلخبط أكمل جملته. النهارده استنيت، وطلع هيقول حاجة تانية خالص.',
      );
      reply(
        b,
        clarification,
        'moveHear',
        'هسأله لو يحب نتفق على إشارة صغيرة بينا. لو احتاجني أرجّع له الدور، هبقى عارف من غير ما أخمّن.',
      );
      final missingIdea = reply(
        a,
        meeting,
        VoiceLine.wire,
        'أنا لسه سامع نص الفكرة يا جماعة. نرجع لها قبل ما نقرّر؟\n\n'
        'لما حد بيقول لي «كمّل، كلنا سامعينك» بتلغبط أكتر. عشان كده هتكلم عن الحتة اللي فاتتني أنا.',
      );
      reply(
        b,
        meeting,
        VoiceLine.wire,
        'أنا آسف إني حطّيتك في الموقف ده. تحب المرة الجاية أسيب لك إنت ترجع للكلام؟\n\n'
        'هستناه بعد الاجتماع. آخر مرة حد دافع عني قدّام الناس، قضيت باقي اليوم أطمنه إنه مضايقنيش.',
      );
      // Leave this one open. Only the starting persona can rephrase it.
      reply(
        c,
        missingIdea,
        Heard.note.wire,
        'ارتحت إنك اتكلمت عن اللي فاتك إنت. بس «نص الفكرة» فكّرتني ببصّته لما الكل استنّاه يكمّل.\n\n'
        'كان هيفرق معايا لو وقّفنا المقاطعة وسيبنا له هو يختار إمتى يرجع للكلام.',
      );
      act(a, 'save', {'post': meeting, 'enabled': true});
      act(c, 'follow', {'member': a, 'enabled': true});
      act(b, 'watch', {'post': meeting, 'enabled': true});

      // Practice can be a person's own proposal or a step from someone else.
      clock = base.subtract(const Duration(days: 4));
      publish(
        a,
        'relations',
        'didAdjust',
        'وقت ما اتفقنا على هدية لحد من الشلة، قلت من الأول هقدر أشارك بكام وسيبت لكل واحد حرية يحدد نصيبه.\n\n'
            'واحد اقترح نعمل ألبوم من صورنا القديمة. قعدنا ليلة نفتكر حكاية كل صورة ونكتبها تحتها.',
        source: talk,
      );
      publish(
        c,
        'money',
        'didRethink',
        'اتكلمت عن تكلفة الرحلة زي ما قريت هنا، بس سألت كل واحد قدام الباقيين يقدر يدفع كام. أول ما لقيت الكل ساكت وقفت.\n\n'
            'اعتذرت وبعتّ اختيارين بأسعار مختلفة في تصويت سري. لقينا كلنا مختارين الرحلة الأرخص.',
        source: talk,
      );
      final atHome = publish(
        b,
        'life',
        'didTry',
        'عرضت نعمل قعدة في البيت وكل واحد يجيب اللي يحبه.\n\n'
            'من غير ما نتفق، جبنا كلنا عيش. قضينا السهرة نجرّب مين يعمل أحلى ساندوتش من اللي في التلاجة.',
        source: help,
      );
      reply(
        c,
        atHome,
        'effectLaughter',
        'ضحكت لما تخيلت كل واحد داخل بنفس كيس العيش. إحنا مرّة جبنا أربع بطيخات ومحدش جاب سكينة!',
      );

      clock = base.subtract(const Duration(days: 3));
      final quiet = publish(
        a,
        'mind',
        'listen',
        'رجعت من يوم تقيل، وكل ما أبدأ أحكي ألاقي حد بيقول لي أعمل إيه. كنت محتاج بس حد يقعد معايا لحد ما أخلص كلامي.',
      );
      final companion = reply(
        b,
        quiet,
        'support',
        'خد وقتك. حتى لو الكلام مش مترتب، أنا سامعك.',
        passage: 1,
      );
      reply(
        a,
        companion,
        'effectUnderstood',
        'لما قلت إن الكلام مش لازم يبقى مترتب، قدرت أبدأ من أكتر حاجة وجعتني.',
        passage: 1,
      );
      reply(
        c,
        quiet,
        'echoCheck',
        'اللي تعبك إنهم استعجلوا الحل قبل ما يعرفوا إيه اللي حصل معاك؟',
      );
      act(b, 'save', {'post': quiet, 'enabled': true});

      clock = base.subtract(const Duration(days: 2));
      final parallel = publish(
        d,
        'relations',
        'kindness',
        'لما صاحبي قال لي إنه مش قادر يحكي، عملت شاي وقعدت جنبه. بعد شوية طلب نمشي من غير كلام. لفّينا حوالين البيت مرتين.',
        source: quiet,
      );
      final reflection = reply(
        a,
        parallel,
        'echoCheck',
        'السكوت بينكم كان طريقة إنك تفضل معاه من غير ما تضغط عليه يحكي؟',
      );
      reply(
        d,
        reflection,
        'echoConfirm',
        'بالضبط. وإحنا راجعين قال لي إنه كان خايف يطلب ده فأفتكر إنه عايزني أمشي.',
      );
      act(a, 'impact', {'post': parallel, 'kind': 'understood'});

      // Two different ways of protecting a friend's choice. The follow-up
      // belongs to the author of the exact reply, not to the thread starter.
      clock = base.subtract(const Duration(hours: 46));
      final photo = publish(
        d,
        'relations',
        'advice',
        'بعد لَمّة العيلة، ابن خالتي قال لي إنه مش حابب صورته تنزل. دي الصورة الوحيدة اللي جمعتنا كلنا. أعمل إيه؟',
      );
      final crop = reply(
        b,
        photo,
        'relate',
        'حصلت معايا. صاحبي كان واقف على الطرف، فقصّيت الصورة وورّيتهاله قبل ما أنزّلها.',
        passage: 0,
      );
      // Both replies address the friend in this comment. Keep the words
      // separate from what someone would say to the original poster's cousin.
      reply(
        a,
        crop,
        VoiceLine.wire,
        'بصّ كده، طرف جاكتك لسه باين. أقصّ حتّة كمان ولا نخلّيها عندنا؟\n\n'
        'مرّة عرفت صاحبي في صورة من ساعته بس. اللي عيني بتفوّته ممكن حد تاني ياخد باله منه.',
      );
      final emptyChairs = reply(
        c,
        crop,
        VoiceLine.wire,
        'خلاص، الصورة مش هتنزل. فاكر صورة الكراسي الفاضية بعد ما مشينا؟ هنزّل دي.\n\n'
        'لو فضلت أوريه كل شوية نسخة جديدة، يمكن يوافق عشان أسيبه في حاله. وصورة الكراسي أصلاً بتضحّكنا إحنا الاتنين.',
      );
      // The photographer in this comment, not the thread host, responds.
      final cropNote = reply(
        b,
        emptyChairs,
        Heard.note.wire,
        'لما قريت «يمكن يوافق عشان أسيبه في حاله» قلقت أكون زنّيت عليه.\n\n'
        'كان هيفرق معايا تسألني مين اقترح نقصّها. هو اللي طلب يشوفها بعد القص.',
      );
      reply(
        c,
        cropNote,
        Heard.again.wire,
        'هو اقترح تقصّوها؟ طب لو ارتاح للصورة كده، إيه رأيكم تحطّوا معاها صورة الكراسي؟\n\n'
        'أنا اللي كنت بزهق من كتر ما أصحابي يورّوني صور. افترضت إن صاحبك حاسس زيّي قبل ما أسألك.',
      );
      final differentPhoto = reply(
        a,
        crop,
        'groundSplit',
        'إنك رجعت له الأول. كان سهل تفترض إن القص كفاية.\n\n'
            'هسيب الصورة لينا، وأنزّل صورة السفرة بعد ما قمنا. كل واحد فينا هيعرف طبقه.',
      );
      reply(
        b,
        differentPhoto,
        'groundFollow',
        'لسّه هسأله. بس ضحكت وأنا بتخيّل طبق المحشي الفاضي. أنا وصاحبي بس اللي عارفين مين خلّصه!',
      );

      clock = base.subtract(const Duration(hours: 40));
      final errands = publish(
        c,
        'life',
        'perspective',
        'جارتنا رجعت من السفر متأخر. سيبت لها عيش ولبن على الباب وبعتّ لها إنهم برّه عشان متضطرش تستقبلني.',
      );
      // The starting persona can still join this exchange.
      reply(
        b,
        errands,
        VoiceLine.wire,
        'حمد لله ع السلامة! أنا في طابور الفرن، أحجز لك كام رغيف؟\n\n'
        'جارتي بتتكسف تطلب حاجة لو هانزل مخصوص. لما تعرف إني واقف هناك أصلًا بتوصّيني حتى على البقسماط.',
      );
      reply(
        d,
        errands,
        VoiceLine.wire,
        'نوّرتي العمارة. سيبت لك الفطار على الباب، وبكرة ابقي احكي لي عن الرحلة.\n\n'
        'بعد سفرية طويلة رجعت لقيت الأكل على الباب. أكتر حاجة ريّحتني يومها إني قدرت أنام وأقول شكرًا تاني يوم.',
      );
      final invitation = reply(
        b,
        errands,
        'groundSplit',
        'إنك وفّرت عليها نزلة الصبح وهي تعبانة.\n\n'
            'هسألها وأنا في الفرن تحب أجيب لها إيه. مرّة لقيت تلاتة جايبين لي عيش ومحدش جاب جبنة.',
      );
      reply(
        c,
        invitation,
        'groundFollow',
        'دي جارتنا من زمان وعارف طلبها. بس افتكرت إن آخر مرّة وصّتني على عيش بلدي، وأنا جبت لها فينو من غير ما أسأل.',
      );

      // Ask about a particular reply, not the whole meeting. The person
      // who wrote that reply gets to say what happened in their own words.
      clock = base.subtract(const Duration(hours: 35));
      final nextMeeting = reply(
        a,
        answer,
        'careAsk',
        'افتكرت حكاية الثواني اللي كان محتاجها زميلك. لو تحب تحكي، الاجتماع اللي بعده عدى إزاي؟',
      );
      clock = base.subtract(const Duration(hours: 30));
      final meetingUpdate = reply(
        c,
        nextMeeting,
        'careUpdate',
        'قبل الاجتماع سألته إيه اللي يريّحه. قال لي «بس بصّ لي». لما اتقاطع بصّيت له، رفع صباعه وقال «لسه عندي حتة». وكمّلها.',
      );

      clock = base.subtract(const Duration(hours: 20));
      final apology = publish(
        a,
        'work',
        'confession',
        'هزرت على غلطة في الشغل والناس ضحكت، بس صاحب الغلطة سكت. اعتذرت له بيني وبينه. حاسس إن لسه فيه حاجة ناقصة.',
      );
      final repair = reply(
        c,
        apology,
        'moveHear',
        'هسأله لو يحب أصلح ده قدام نفس الناس، عشان ما أرجعش أحرجه وأنا بحاول أعتذر.',
      );
      reply(
        b,
        apology,
        'moveOther',
        'هكتب اعتذاري الأول وأشيل منه أي تبرير. ساعتها سؤالي عن اللي يريّحه مش هيبقى طلب إنه يطمنّي.',
      );
      reply(
        d,
        apology,
        'moveBoundary',
        'لو حد كرر الهزار هوقفه وأقول إني غلطت لما بدأته.',
      );
      reply(
        a,
        repair,
        'repaired',
        'سألته، وفضّل منفتحش الموضوع قدامهم. لما حد كرر الإفيه قلت إني ندمت على الهزار ده وغيّرنا الكلام.',
      );
      reply(
        b,
        repair,
        'effectRelief',
        'ارتحت لفكرة إني أقدر أسأل صاحب الموقف بدل ما أفضل أخمّن لوحدي.',
      );

      clock = base.subtract(const Duration(hours: 17));
      final birthday = publish(
        a,
        'relations',
        'perspective',
        'اتأخرت على مفاجأة عيد ميلاد صاحبي. دخلت لقيتهم مولّعين الشمع. فضلت أشرح للكل إيه اللي عطّلني لحد ما لقيته بيطفي الشمع لوحده.',
      );

      clock = base.subtract(const Duration(hours: 14));
      final brother = publish(
        a,
        'relations',
        'perspective',
        'بعد مقابلة الشغل بقيت أسأل أخويا كل يوم «ردّوا عليك؟». امبارح قال لي «بقيت أخاف من رنّتك». قلت له هسيبك تحكي براحتك. النهارده وحشني صوته ومش عارف أفتح كلام.',
      );
      clock = base.subtract(const Duration(hours: 10));
      final afterApology = reply(
        d,
        apology,
        'careAsk',
        'قلت إنك حتى بعد ما اعتذرت كنت حاسس إن فيه حاجة ناقصة. الإحساس ده خفّ شوية؟',
      );
      clock = base.subtract(const Duration(hours: 7));
      reply(
        a,
        afterApology,
        'careUpdate',
        'شوية. كنت هسأله «إحنا تمام؟» بس افتكرت إنه طلب نقفل الموضوع. بعد الضهر جه بكوبايتين شاي وقعدنا نرغي في الكورة.',
      );
      act(a, 'later', {'post': parallel, 'enabled': true});

      // Both answers belong to the person booking the pitch, not to the
      // match story. Leave b free to join if a asks for another opinion.
      clock = base.subtract(const Duration(hours: 6));
      final match = publish(
        d,
        'relations',
        'perspective',
        'صاحبنا بقى يعتذر عن ماتش الخميس عشان بيقعد مع أبوه. المرّة دي لقيت اسمه اتشال من كشف اللعيبة قبل ما حد يسأله.',
      );
      final booking = reply(
        c,
        match,
        'ask',
        'أنا اللي بحجز الملعب. أعزمه إزاي من غير ما يحس إنه لازم يشرح ظروفه كل مرة؟',
      );
      reply(
        a,
        booking,
        'relate',
        'إحنا بنبعت المعاد في الجروب واللي جاي بيكتب اسمه. لو مش هقدر أروح، مش محتاج أعتذر.',
      );
      final missed = reply(
        d,
        booking,
        'relate',
        'كنت مكانه السنة اللي فاتت. رسالة الجروب كانت بتعدّي عليّا. اللي فرّق معايا إن صاحبي بعت لي لوحدي «ناقصنا هزارك حتى لو جاي تتفرّج».',
      );
      reply(
        c,
        missed,
        'rethink',
        'كنت هسأله «أحجز لك؟». بعتّ له «وحشني تعليقك ع الماتش». ردّ بتسجيل بيقلّد فيه المعلّق وهو بيعدّ الفرص اللي ضيّعتها.',
      );

      clock = base.subtract(const Duration(hours: 3));
      publish(
        d,
        'life',
        'invite',
        'النهارده واحد مستعجل طلب يعدّي قدامي في الطابور. معنديش مانع أستنى، بس ورايا ناس مستنيين برضه. لو مكاني هتعمل إيه؟',
        ask: true,
      );

      // Leave this one open for the starting persona, without pre-filling
      // an answer or presuming that the situation worked out.
      clock = base.subtract(const Duration(hours: 2));
      reply(
        b,
        brother,
        'careAsk',
        'جت في بالي حكاية رنّة التليفون. إنت وأخوك عاملين إيه؟ مفيش داعي تحكي عن الشغل.',
      );

      // The first card is ready for a fresh reply or reaction from the
      // starting viewer, with one already-linked acknowledgement to explore.
      clock = base.subtract(const Duration(minutes: 35));
      final seat = publish(
        b,
        'life',
        'today',
        'في الأتوبيس قمت أسيب مكاني لراجل كبير. قال لي «أنا نازل الجاية». رجعت قعدت وسألته عن المحطة. نزلنا مع بعض بعد خمس محطات، ولسّه مخلّصناش حكاوي.',
      );
      reply(
        c,
        seat,
        'effectPerspective',
        'كنت هفضل ألحّ عليه يقعد. عجبتني حكاية إنك احترمت اختياره وفضلتوا تحكوا طول السكة.',
        passage: 1,
      );
      // A fresh response on an older story, ready for the starting speaker.
      clock = base.subtract(const Duration(minutes: 11));
      final birthdayReply = reply(
        d,
        birthday,
        'groundSplit',
        'إنك كنت عايزه يعرف إن يومه فارق معاك.\n\n'
            'هقف جنبه وأغنّي معاهم، ولما نبقى لوحدنا هعتذر له عن التأخير وأسأله إيه اللي فاتني.',
      );
      // Each person chooses one post and one reply. Leave the starter's
      // own story blank so only their choices represent them.
      void pick(String author, String post, HighlightLens lens, String note) {
        act(author, 'pick', {'post': post, 'lens': lens.name, 'note': note});
      }

      pick(
        d,
        photo,
        HighlightLens.decision,
        'كنت مستني حد يقول لي إن صورة واحدة مش هتفرق. وأنا بكتب السؤال افتكرت إنه قالي لأ.',
      );
      pick(
        d,
        birthdayReply,
        HighlightLens.difference,
        'مرّة فضلت أبرّر تأخيري لحد ما التورتة اتقطعت. دلوقتي بحاول ألحق أفرح مع صاحب اليوم.',
      );
      pick(
        c,
        meeting,
        HighlightLens.retry,
        'خرجت من الاجتماع فاكر إني دافعت عنه. فضلت فاكر بصّته في الأرض لحد ما رحت سألته.',
      );
      pick(
        c,
        meetingUpdate,
        HighlightLens.support,
        'المرة دي اتفقنا سوا قبلها. ولما كمّل فكرته، اكتشفت إني كنت هكمّل جملته غلط.',
      );
      pick(
        b,
        seat,
        HighlightLens.everyday,
        'كنت هقوم تاني وأصرّ. لو عملت كده غالبًا مكنتش هعرف إنه كمان اتربّى في شارعنا.',
      );
      pick(
        b,
        crop,
        HighlightLens.difference,
        'أنا كنت شايف إن القص كفاية. لما ورّيتهاله، طلب أقصّ كمان حتة صغيرة من جاكته كانت لسه باينة.',
      );
      viewer = a;
    } finally {
      clock = previousClock;
    }
  }
}
