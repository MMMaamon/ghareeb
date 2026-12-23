/// Complete English readings for the built-in fictional conversations.
/// Only the local playground consults this table. No partial matching.
const exampleReadings = <String, String>{
  'صحابي اختاروا مكان للخروجة أغلى من ميزانيتي. اعتذرت مرتين بحجة الشغل، والمرّة دي نفسي أروح. لو مكاني هتقولوا إيه؟':
      'My friends picked a place that’s out of my budget. I’ve used work as an excuse twice, but I really want to go this time. What would you say if you were me?',
  'هقول لهم إن نفسي أشوفهم، وإن المكان غالي عليّا الشهر ده. وهقترح نتمشى ونجيب حاجة نشربها.':
      'I’d tell them I really want to see them and that the place is a bit expensive for me this month. I’d suggest going for a walk and grabbing a drink.',
  'هستنى أعرف الأول لو بقية الشلة حجزوا، عشان محدّش يخسر عربون.':
      'I’d first check if the others have booked so nobody loses a deposit.',
  'هعرض أظبّط قعدة في البيت، وكل واحد يجيب حاجة بسيطة لو حابب.':
      'I’d offer to host at home. Everyone could bring something small if they felt like it.',
  'لسّه محجزناش. أنا اللي اتكسفت أقول إن التكلفة فارقة معايا.':
      'We haven’t booked yet. I was just embarrassed to admit the cost mattered to me.',
  'طالما لسه محجزتوش، هقول المبلغ اللي أقدر عليه دلوقتي. كنت هأجّل عشان الحجز بس.':
      'If you haven’t booked, I’d tell them what I can afford now. The booking was the only reason I’d have waited.',
  'قلتها زي ما هي. اتنين قالوا إنهم كمان كانوا هيتحرجوا من الحساب. اتمشينا وقعدنا على سور الكورنيش لحد المغرب.':
      'I told them straight. Two friends said they’d have felt awkward about the bill too. We took a walk and sat on the sea wall until sunset.',
  'جملة «نفسي أشوفكم» سهلت عليّا أفتح الموضوع من غير ما أحس إني بكسّل عن الخروجة.':
      'Saying “I really want to see you” made it easier to bring it up without sounding like I couldn’t be bothered to come.',
  'فكرة القعدة في البيت فرّحتني. بس من ساعتها وأنا بحسب هجيب إيه يكفّي الشلّة.\n\nكنت محتاج أسمع إنّي لو جيت بإيدي فاضية هبقى برضه معزوم.':
      'I loved the idea of a night in. But ever since, I’ve been working out what I could bring that would feed everyone.\n\nI needed to hear that I’d still be welcome if I came empty-handed.',
  'الخميس عندي. العيش والجبنة موجودين، وإنت عليك تختار لنا فيلم.\n\nكنت فاكر «لو حابب» كفاية. افتكرت إنّي مرّة استلفت تمن علبة حلو عشان ما أدخلش على صحابي بإيدي فاضية.':
      'Thursday at my place. I’ve got bread and cheese. You pick the film.\n\nI thought “if you feel like it” was enough. Then I remembered borrowing money for a box of sweets so I wouldn’t turn up at a friend’s place empty-handed.',
  'زميلي بدأ يشرح فكرته واتقاطع مرتين. في آخر الاجتماع طلبت نرجع له، فبصّ في الأرض وسكت. خايف أكون حرجته.':
      'My colleague started explaining his idea and got interrupted twice. At the end of the meeting I asked if we could come back to him. He looked down and said nothing. I’m worried I embarrassed him.',
  'هو قال لك بعد الاجتماع كان محتاج إيه وقتها؟':
      'Did he tell you after the meeting what he needed at the time?',
  'أنا كنت هوقف المقاطعة وقتها. لما بنرجع للكلام في الآخر، الناس بتكون خلاص خدت قرار.':
      'I’d have stopped the interruption then and there. By the time we come back to something at the end, people have made up their minds.',
  'قال لي إنه كان محتاج ثواني يرتّب كلامه، وإنه اتوتر لما الكل بصّ له مرّة واحدة.':
      'He told me he needed a few seconds to collect his thoughts and got nervous when everyone looked at him at once.',
  'كنت فاكر إنه محتاج حد يشجعه قدام الكل. المرة الجاية هسأله على جنب لو يحب أرجّع له الدور.':
      'I thought he needed someone to encourage him in front of everyone. Next time I’ll ask him privately whether he’d like me to give him the floor again.',
  'عندك حق في حتة التوقيت. ممكن أقول «ثانية بس، لسه الفكرة مخلصتش» وأسيب له المساحة.':
      'You’re right about the timing. I could say “Hang on, he hasn’t finished his thought” and give him room.',
  'قصدك إنه كان يفضّل محدش يتدخل خالص؟':
      'Do you mean he’d have preferred nobody to step in at all?',
  'كان عايزنا نوقف المقاطعة، بس نسيبه هو يختار يكمل إمتى.':
      'He wanted us to stop the interruptions but let him decide when to carry on.',
  'كنت كل ما حد يتلخبط أكمل جملته. النهارده استنيت، وطلع هيقول حاجة تانية خالص.':
      'I used to finish people’s sentences when they stumbled. Today I waited, and it turned out he was going to say something completely different.',
  'هسأله لو يحب نتفق على إشارة صغيرة بينا. لو احتاجني أرجّع له الدور، هبقى عارف من غير ما أخمّن.':
      'I’ll ask if he’d like us to agree on a little signal. That way I’ll know when he wants me to give him the floor again.',
  'أنا لسه سامع نص الفكرة يا جماعة. نرجع لها قبل ما نقرّر؟\n\nلما حد بيقول لي «كمّل، كلنا سامعينك» بتلغبط أكتر. عشان كده هتكلم عن الحتة اللي فاتتني أنا.':
      'I only caught half of that idea. Can we go back to it before we decide?\n\nWhen someone says “Go on, we’re all listening,” I get even more flustered. So I’d talk about the part I missed.',
  'أنا آسف إني حطّيتك في الموقف ده. تحب المرة الجاية أسيب لك إنت ترجع للكلام؟\n\nهستناه بعد الاجتماع. آخر مرة حد دافع عني قدّام الناس، قضيت باقي اليوم أطمنه إنه مضايقنيش.':
      'I’m sorry I put you on the spot. Would you like me to leave it to you to come back to the conversation next time?\n\nI’ll wait for him after the meeting. The last time someone defended me in public, I spent the rest of the day reassuring them I wasn’t upset.',
  'ارتحت إنك اتكلمت عن اللي فاتك إنت. بس «نص الفكرة» فكّرتني ببصّته لما الكل استنّاه يكمّل.\n\nكان هيفرق معايا لو وقّفنا المقاطعة وسيبنا له هو يختار إمتى يرجع للكلام.':
      'I was glad you talked about what you missed. But “half of that idea” reminded me of the look on his face when everyone waited for him to finish.\n\nIt would have made a difference to me if we’d stopped the interruption and let him choose when to pick up where he left off.',
  'وقت ما اتفقنا على هدية لحد من الشلة، قلت من الأول هقدر أشارك بكام وسيبت لكل واحد حرية يحدد نصيبه.\n\nواحد اقترح نعمل ألبوم من صورنا القديمة. قعدنا ليلة نفتكر حكاية كل صورة ونكتبها تحتها.':
      'When we were deciding on a gift for a friend, I said upfront how much I could contribute and left everyone free to choose their share.\n\nSomeone suggested making an album of our old photos. We spent an evening remembering the story behind each one and writing it underneath.',
  'اتكلمت عن تكلفة الرحلة زي ما قريت هنا، بس سألت كل واحد قدام الباقيين يقدر يدفع كام. أول ما لقيت الكل ساكت وقفت.\n\nاعتذرت وبعتّ اختيارين بأسعار مختلفة في تصويت سري. لقينا كلنا مختارين الرحلة الأرخص.':
      'I brought up the cost of the trip, as I’d read here, but I asked each person what they could afford in front of everyone else. I stopped when everyone went quiet.\n\nI apologized and put two options at different prices to an anonymous vote. We’d all picked the cheaper trip.',
  'عرضت نعمل قعدة في البيت وكل واحد يجيب اللي يحبه.\n\nمن غير ما نتفق، جبنا كلنا عيش. قضينا السهرة نجرّب مين يعمل أحلى ساندوتش من اللي في التلاجة.':
      'I suggested a night in with everyone bringing whatever they liked.\n\nWithout planning it, we all brought bread. We spent the evening seeing who could make the best sandwich from what was in the fridge.',
  'ضحكت لما تخيلت كل واحد داخل بنفس كيس العيش. إحنا مرّة جبنا أربع بطيخات ومحدش جاب سكينة!':
      'I laughed imagining everyone walking in with the same bag of bread. We once brought four watermelons and nobody brought a knife!',
  'رجعت من يوم تقيل، وكل ما أبدأ أحكي ألاقي حد بيقول لي أعمل إيه. كنت محتاج بس حد يقعد معايا لحد ما أخلص كلامي.':
      'I came home after a tough day, and every time I started talking, someone told me what to do. I just needed someone to sit with me until I’d finished.',
  'خد وقتك. حتى لو الكلام مش مترتب، أنا سامعك.':
      'Take your time. Even if it comes out all jumbled, I’m listening.',
  'لما قلت إن الكلام مش لازم يبقى مترتب، قدرت أبدأ من أكتر حاجة وجعتني.':
      'When you said it didn’t have to come out in order, I could start with what hurt most.',
  'اللي تعبك إنهم استعجلوا الحل قبل ما يعرفوا إيه اللي حصل معاك؟':
      'Was it upsetting that they jumped to solutions before finding out what happened?',
  'لما صاحبي قال لي إنه مش قادر يحكي، عملت شاي وقعدت جنبه. بعد شوية طلب نمشي من غير كلام. لفّينا حوالين البيت مرتين.':
      'When my friend said he couldn’t talk about it, I made tea and sat beside him. After a while he asked if we could walk without talking. We went around the block twice.',
  'السكوت بينكم كان طريقة إنك تفضل معاه من غير ما تضغط عليه يحكي؟':
      'Was the silence a way to stay with him without pressuring him to talk?',
  'بالضبط. وإحنا راجعين قال لي إنه كان خايف يطلب ده فأفتكر إنه عايزني أمشي.':
      'Exactly. On our way back he said he’d been scared to ask in case I thought he wanted me to leave.',
  'بعد لَمّة العيلة، ابن خالتي قال لي إنه مش حابب صورته تنزل. دي الصورة الوحيدة اللي جمعتنا كلنا. أعمل إيه؟':
      'After a family gathering my cousin told me he didn’t want his photo posted. It’s the only one of us all together. What should I do?',
  'حصلت معايا. صاحبي كان واقف على الطرف، فقصّيت الصورة وورّيتهاله قبل ما أنزّلها.':
      'That happened to me. My friend was standing on the edge, so I cropped the photo and showed him before posting.',
  'بصّ كده، طرف جاكتك لسه باين. أقصّ حتّة كمان ولا نخلّيها عندنا؟\n\nمرّة عرفت صاحبي في صورة من ساعته بس. اللي عيني بتفوّته ممكن حد تاني ياخد باله منه.':
      'Look, the edge of your jacket is still showing. Should I crop it a little more or just keep the photo to ourselves?\n\nI once recognized a friend in a photo just by his watch. Someone else might spot what I miss.',
  'خلاص، الصورة مش هتنزل. فاكر صورة الكراسي الفاضية بعد ما مشينا؟ هنزّل دي.\n\nلو فضلت أوريه كل شوية نسخة جديدة، يمكن يوافق عشان أسيبه في حاله. وصورة الكراسي أصلاً بتضحّكنا إحنا الاتنين.':
      'Okay, I won’t post the photo. Remember the picture of the empty chairs after we left? I’ll post that one.\n\nIf I keep showing him new versions, he might say yes just to get me to leave him alone. And the photo of the chairs makes us both laugh.',
  'لما قريت «يمكن يوافق عشان أسيبه في حاله» قلقت أكون زنّيت عليه.\n\nكان هيفرق معايا تسألني مين اقترح نقصّها. هو اللي طلب يشوفها بعد القص.':
      'When I read “he might say yes just to get me to leave him alone,” I worried I might have been pestering him.\n\nI’d have appreciated you asking who suggested cropping the picture. He was the one who asked to see it cropped.',
  'هو اقترح تقصّوها؟ طب لو ارتاح للصورة كده، إيه رأيكم تحطّوا معاها صورة الكراسي؟\n\nأنا اللي كنت بزهق من كتر ما أصحابي يورّوني صور. افترضت إن صاحبك حاسس زيّي قبل ما أسألك.':
      'He suggested cropping it? If he likes it that way, how about posting the picture of the chairs alongside it?\n\nI used to get tired of my friends showing me photo after photo. I assumed your friend felt the same before I asked you.',
  'إنك رجعت له الأول. كان سهل تفترض إن القص كفاية.\n\nهسيب الصورة لينا، وأنزّل صورة السفرة بعد ما قمنا. كل واحد فينا هيعرف طبقه.':
      'You checked with him first. It would have been easy to assume cropping was enough.\n\nI’ll keep the photo for us and post a picture of the table after we got up. We’ll each recognize our own plate.',
  'لسّه هسأله. بس ضحكت وأنا بتخيّل طبق المحشي الفاضي. أنا وصاحبي بس اللي عارفين مين خلّصه!':
      'I still have to ask him. I laughed imagining the empty plate of stuffed vegetables. Only my friend and I know who finished it!',
  'جارتنا رجعت من السفر متأخر. سيبت لها عيش ولبن على الباب وبعتّ لها إنهم برّه عشان متضطرش تستقبلني.':
      'Our neighbor got home late from a trip. I left bread and milk at her door and sent a message so she wouldn’t feel she had to invite me in.',
  'حمد لله ع السلامة! أنا في طابور الفرن، أحجز لك كام رغيف؟\n\nجارتي بتتكسف تطلب حاجة لو هانزل مخصوص. لما تعرف إني واقف هناك أصلًا بتوصّيني حتى على البقسماط.':
      'Welcome back! I’m in line at the bakery. How many loaves should I get you?\n\nMy neighbor is shy about asking if I’m going out just for her. Once she knows I’m already there, she even asks for breadsticks.',
  'نوّرتي العمارة. سيبت لك الفطار على الباب، وبكرة ابقي احكي لي عن الرحلة.\n\nبعد سفرية طويلة رجعت لقيت الأكل على الباب. أكتر حاجة ريّحتني يومها إني قدرت أنام وأقول شكرًا تاني يوم.':
      'It’s good to have you back. I left breakfast at your door. Tell me about the trip tomorrow.\n\nI came back from a long trip to find food at my door. The best part was being able to sleep and say thank you the next day.',
  'إنك وفّرت عليها نزلة الصبح وهي تعبانة.\n\nهسألها وأنا في الفرن تحب أجيب لها إيه. مرّة لقيت تلاتة جايبين لي عيش ومحدش جاب جبنة.':
      'You saved her a trip out in the morning when she was tired.\n\nI’ll ask what she wants while I’m at the bakery. Once three people brought me bread and nobody brought cheese.',
  'دي جارتنا من زمان وعارف طلبها. بس افتكرت إن آخر مرّة وصّتني على عيش بلدي، وأنا جبت لها فينو من غير ما أسأل.':
      'She’s been our neighbor for years and I know her usual order. But I remembered she asked for baladi bread last time, and I got her rolls without asking.',
  'افتكرت حكاية الثواني اللي كان محتاجها زميلك. لو تحب تحكي، الاجتماع اللي بعده عدى إزاي؟':
      'I remembered the few seconds your colleague needed. If you feel like sharing, how did the next meeting go?',
  'قبل الاجتماع سألته إيه اللي يريّحه. قال لي «بس بصّ لي». لما اتقاطع بصّيت له، رفع صباعه وقال «لسه عندي حتة». وكمّلها.':
      'Before the meeting I asked what would help. He said “Just look at me.” When someone interrupted him, I looked at him. He raised a finger and said “I’ve got one more thing.” And he finished.',
  'هزرت على غلطة في الشغل والناس ضحكت، بس صاحب الغلطة سكت. اعتذرت له بيني وبينه. حاسس إن لسه فيه حاجة ناقصة.':
      'I joked about a mistake at work. Everyone laughed except the person who made it. I apologized to him privately. I feel like something is still missing.',
  'هسأله لو يحب أصلح ده قدام نفس الناس، عشان ما أرجعش أحرجه وأنا بحاول أعتذر.':
      'I’d ask whether he wants me to put it right in front of the same people so I don’t embarrass him again while trying to apologize.',
  'هكتب اعتذاري الأول وأشيل منه أي تبرير. ساعتها سؤالي عن اللي يريّحه مش هيبقى طلب إنه يطمنّي.':
      'I’d write down my apology first and take out any excuses. That way, asking what would help him won’t become a request for reassurance.',
  'لو حد كرر الهزار هوقفه وأقول إني غلطت لما بدأته.':
      'If someone repeats the joke, I’ll stop them and say it was wrong of me to start it.',
  'سألته، وفضّل منفتحش الموضوع قدامهم. لما حد كرر الإفيه قلت إني ندمت على الهزار ده وغيّرنا الكلام.':
      'I asked, and he preferred we didn’t bring it up in front of them. When someone repeated the joke, I said I regretted making it, and we changed the subject.',
  'ارتحت لفكرة إني أقدر أسأل صاحب الموقف بدل ما أفضل أخمّن لوحدي.':
      'It was a relief to realize I could ask the person involved instead of trying to guess.',
  'اتأخرت على مفاجأة عيد ميلاد صاحبي. دخلت لقيتهم مولّعين الشمع. فضلت أشرح للكل إيه اللي عطّلني لحد ما لقيته بيطفي الشمع لوحده.':
      'I was late to my friend’s surprise birthday party. They were lighting the candles as I walked in. I kept explaining to everyone what had held me up until I saw him blowing out the candles alone.',
  'بعد مقابلة الشغل بقيت أسأل أخويا كل يوم «ردّوا عليك؟». امبارح قال لي «بقيت أخاف من رنّتك». قلت له هسيبك تحكي براحتك. النهارده وحشني صوته ومش عارف أفتح كلام.':
      'After my brother’s job interview I kept asking him every day if he’d heard back. Yesterday he said he’d started dreading my calls. I told him I’d let him tell me in his own time. Today I miss his voice and don’t know how to start a conversation.',
  'قلت إنك حتى بعد ما اعتذرت كنت حاسس إن فيه حاجة ناقصة. الإحساس ده خفّ شوية؟':
      'You said that even after apologizing, you felt something was missing. Has that feeling eased at all?',
  'شوية. كنت هسأله «إحنا تمام؟» بس افتكرت إنه طلب نقفل الموضوع. بعد الضهر جه بكوبايتين شاي وقعدنا نرغي في الكورة.':
      'A little. I almost asked “Are we okay?” Then I remembered he’d asked to leave it there. In the afternoon he brought two cups of tea and we chatted about football.',
  'صاحبنا بقى يعتذر عن ماتش الخميس عشان بيقعد مع أبوه. المرّة دي لقيت اسمه اتشال من كشف اللعيبة قبل ما حد يسأله.':
      'Our friend has been missing Thursday football because he’s looking after his dad. This time I noticed someone had taken him off the team list without asking.',
  'أنا اللي بحجز الملعب. أعزمه إزاي من غير ما يحس إنه لازم يشرح ظروفه كل مرة؟':
      'I’m the one who books the pitch. How do I invite him without making him feel he has to explain himself every time?',
  'إحنا بنبعت المعاد في الجروب واللي جاي بيكتب اسمه. لو مش هقدر أروح، مش محتاج أعتذر.':
      'We post the time in the group and whoever can come adds their name. If I can’t make it, I don’t have to apologize.',
  'كنت مكانه السنة اللي فاتت. رسالة الجروب كانت بتعدّي عليّا. اللي فرّق معايا إن صاحبي بعت لي لوحدي «ناقصنا هزارك حتى لو جاي تتفرّج».':
      'I was in his shoes last year. I barely noticed the group messages. What mattered was the friend who messaged me privately saying “We miss your jokes, even if you just come to watch.”',
  'كنت هسأله «أحجز لك؟». بعتّ له «وحشني تعليقك ع الماتش». ردّ بتسجيل بيقلّد فيه المعلّق وهو بيعدّ الفرص اللي ضيّعتها.':
      'I almost asked “Should I save you a place?” Instead, I sent “I miss your match commentary.” He replied with a voice note impersonating a commentator counting all the chances I’d missed.',
  'النهارده واحد مستعجل طلب يعدّي قدامي في الطابور. معنديش مانع أستنى، بس ورايا ناس مستنيين برضه. لو مكاني هتعمل إيه؟':
      'Someone in a hurry asked to go ahead of me in line today. I don’t mind waiting, but there are other people waiting behind me too. What would you do?',
  'جت في بالي حكاية رنّة التليفون. إنت وأخوك عاملين إيه؟ مفيش داعي تحكي عن الشغل.':
      'I was thinking about what you said about the phone ringing. How are you and your brother? No need to talk about work.',
  'في الأتوبيس قمت أسيب مكاني لراجل كبير. قال لي «أنا نازل الجاية». رجعت قعدت وسألته عن المحطة. نزلنا مع بعض بعد خمس محطات، ولسّه مخلّصناش حكاوي.':
      'On the bus I got up to offer my seat to an older man. He said “I’m getting off at the next stop.” I sat back down and asked him about the stop. We got off together five stops later, still talking.',
  'كنت هفضل ألحّ عليه يقعد. عجبتني حكاية إنك احترمت اختياره وفضلتوا تحكوا طول السكة.':
      'I would have kept insisting he sit down. I liked how you respected his choice and kept chatting all the way.',
  'إنك كنت عايزه يعرف إن يومه فارق معاك.\n\nهقف جنبه وأغنّي معاهم، ولما نبقى لوحدنا هعتذر له عن التأخير وأسأله إيه اللي فاتني.':
      'You wanted him to know his special day mattered to you.\n\nI’d stand beside him and sing along. When we were alone, I’d apologize for being late and ask what I’d missed.',
};
