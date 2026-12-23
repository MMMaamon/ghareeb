import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'post_intent.dart';
import 'repository.dart';
import 'text_policy.dart';
import 'topic_ids.dart';
import 'preferences.dart';
import 'models.dart';
import '../discovery/matcher.dart';
import '../impact/impact.dart';
import '../impact/summary.dart';
import '../scenarios/personal_history.dart';
import '../scenarios/scenario.dart';
import '../scenarios/catalog.dart';
import '../scenarios/visibility.dart';

part 'demo_storage.dart';
part 'demo_privacy.dart';
part 'demo_daily.dart';
part 'demo_withdrawal.dart';

/// One fictional board per installation. No messages leave the device.
/// The live repository enforces authorization independently in Postgres.
final class DemoRepository implements CommunityRepository {
  DemoRepository(this.prefs, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  late final _storage = _DemoStorage(prefs);
  bool get canRestore => _storage.backup != null;
  Future<void> restorePrevious() => _enqueue(_storage.restore);
  final SharedPreferences prefs;
  final DateTime Function() _clock;

  @override
  bool get demo => true;

  // Serialize reads too, as the first read may migrate an old installation.
  bool _retired = false;
  Future<void> _pending = Future.value();
  Future<T> _enqueue<T>(Future<T> Function() next) {
    final work = _pending.then((_) => next());
    _pending = work.then<void>((_) {}, onError: (Object _) {});
    return work;
  }

  @override
  Future<Json> load() => _enqueue(() async {
    final board = await _storage.open();
    return board?.visible(_clock()) ??
        {
          'me': null,
          'members': <Json>[],
          'posts': <Json>[],
          'blocked': <Json>[],
          'reports': <Json>[],
          'moderator': false,
        };
  });

  /// Never expose fixture or peer responses in the private journal.
  Future<List<ScenarioAnswer>> myAnswers() => _enqueue(() async {
    if (_retired) return const <ScenarioAnswer>[];
    final board = await _storage.open();
    if (board == null) return const <ScenarioAnswer>[];
    return List.unmodifiable(
      board.answers.values.where((a) => a.authorId == _Board._meId),
    );
  });

  @override
  Future<void> mutate(String name, Json params) =>
      _enqueue(() => _change(name, params));

  Future<void> _change(String name, Json params) async {
    if (_retired) throw const CommunityError('gh_forbidden');
    final date = _clock();
    final now = date.toUtc();
    // An old tab must not commit a snapshot containing a withdrawn post.
    final cached = prefs.get(_DemoStorage.current);
    await prefs.reload();
    if (cached != prefs.get(_DemoStorage.current)) {
      throw const CommunityError('gh_busy');
    }
    var board = await _storage.open();
    if (name == 'gh_join') {
      if (board != null) throw const CommunityError('gh_taken');
      board = _join(params, now);
    } else {
      if (board == null) throw const CommunityError('gh_forbidden');
      switch (name) {
        case 'gh_answer_scenario':
          board.answer(params, date);
        case 'gh_report_scenario':
          board.reportAnswer(params, date);
        case 'gh_set_impact':
          board.setImpact(params, date);
        case 'gh_discovery':
          final enabled = params['p_enabled'];
          if (enabled is! bool) throw const CommunityError('gh_invalid');
          board.discoverable = enabled;
        case 'gh_publish':
          board.publish(params, now);
        case 'gh_withdraw_local':
          final target = board._post(params['p_post']);
          if (target['author_id'] != _Board._meId) {
            throw const CommunityError('gh_forbidden');
          }
          board.withdraw(target['id'] as String);
          await _storage.commitWithdrawal(board, target);
          return;
        case 'gh_block':
          board.block(params);
        case 'gh_vote':
          board.vote(params);
        case 'gh_report':
          board.report(params, now);
        default:
          throw const CommunityError('gh_forbidden');
      }
    }
    await _storage.commit(board);
  }
}

DateTime _yearsAgo(DateTime now, int years) {
  final year = now.year - years;
  final lastDay = DateTime.utc(year, now.month + 1, 0).day;
  return DateTime.utc(year, now.month, now.day.clamp(1, lastDay));
}

_Board _join(Json params, DateTime now) {
  final input = params['p_birth'];
  if (input is! String || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(input)) {
    throw const CommunityError('gh_age');
  }
  final birth = DateTime.tryParse('${input}T00:00:00Z');
  if (birth == null ||
      birth.toIso8601String().substring(0, 10) != input ||
      birth.isBefore(_yearsAgo(now, 120)) ||
      birth.isAfter(_yearsAgo(now, 18))) {
    throw const CommunityError('gh_age');
  }
  final avatar = params['p_avatar'];
  if (avatar is! int ||
      avatar < 0 ||
      avatar >= aliases.length ||
      params['p_alias'] != aliases[avatar]) {
    throw const CommunityError('gh_invalid');
  }
  // Persist the date of joining only. Never save registration arguments.
  return _Board.seed(avatar, now);
}

final class _Board {
  _Board(this.me, this.members, this.posts, this.blocked, this.reports);

  factory _Board.fromJson(Json value, {required bool legacy}) {
    final board = _Board(
      value['me'] as Json,
      (value['members'] as List<dynamic>).cast<Json>(),
      (value['posts'] as List<dynamic>).cast<Json>(),
      (value['blocked'] as List<dynamic>).cast<String>(),
      value['reports'] as Json,
    );
    final withdrawn = value['withdrawn'];
    if (withdrawn != null) {
      board.withdrawn.addAll((withdrawn as List<dynamic>).cast<Json>());
    }
    if (!legacy) {
      board.discoverable = value['discoverable'] as bool? ?? false;
      final stored = value['answers'] as Json;
      for (final entry in stored.entries) {
        board.answers[entry.key] = storedScenarioAnswer(entry.value as Json);
      }
      board.impacts.addAll(
        (value['impacts'] as List<dynamic>).cast<Json>().map(
          ImpactRecord.fromJson,
        ),
      );
    }
    return board;
  }

  static const _meId = 'me';
  final Json me;
  final List<Json> members;
  final List<Json> posts;
  final List<String> blocked;
  final Json reports;
  final withdrawn = <Json>[];

  final answers = <String, ScenarioAnswer>{};
  final impacts = <ImpactRecord>[];
  bool discoverable = false;

  Json toJson() => {
    'version': 2,
    'answers': answers.map((day, item) => MapEntry(day, item.toJson())),
    'impacts': impacts.map((i) => i.toJson()).toList(),
    'discoverable': discoverable,
    'me': me,
    'members': members,
    'posts': posts,
    if (withdrawn.isNotEmpty) 'withdrawn': withdrawn,
    'blocked': blocked,
    'reports': reports,
  };

  Iterable<Json> get _visiblePosts {
    final accessible = posts.where(
      (p) => !blocked.contains(p['author_id']) && topicIds.contains(p['topic']),
    );
    final roots = {
      for (final p in accessible)
        if (p['parent_id'] == null) p['id'] as String,
    };
    return accessible.where(
      (p) => p['parent_id'] == null || roots.contains(p['parent_id']),
    );
  }

  Json visible(DateTime date) => {
    ...dailyView(date),
    'post_intents': postIntentsEnabled,
    'me': me,
    'members': [me, ...members.where((m) => !blocked.contains(m['id']))],
    'posts': visibleReplyLinks(_visiblePosts.map(_present)),
    'blocked': members.where((m) => blocked.contains(m['id'])).toList(),
    'reports': <Json>[],
    'moderator': false,
  };

  // Trust only the exact bundled example, not another post with the same
  // text or a reused ID from a previous installation. This flag is added to
  // the visible copy only and never written back to preferences.
  static final _examples = {
    for (final (i, thread) in _threads.indexed) ...{
      ('t$i', 'm${thread.who}', thread.body),
      for (final (j, (who, _, body)) in thread.replies.indexed)
        ('t$i-r$j', 'm$who', body),
    },
  };

  static Json _present(Json row) {
    final example = _examples.contains((
      row['id'],
      row['author_id'],
      row['body'],
    ));
    final illustrated =
        row['author_id'] != _meId &&
        row['parent_id'] == null &&
        const {'t0', 't3', 't7'}.contains(row['id']) &&
        !row.containsKey('illustrated');
    if (!example && !illustrated) return row;
    return {
      ...row,
      if (example) 'demo_example': true,
      if (illustrated) 'illustrated': true,
    };
  }

  Json _post(Object? id) => _visiblePosts.firstWhere(
    (p) => p['id'] == id,
    orElse: () => throw const CommunityError('gh_missing'),
  );

  Json _otherPost(Object? id) {
    final post = _post(id);
    if (post['author_id'] == _meId) throw const CommunityError('gh_forbidden');
    return post;
  }

  void vote(Json params) {
    final post = _otherPost(params['p_post']);
    final member = members.firstWhere((m) => m['id'] == post['author_id']);
    final voted = post['voted'] as bool;
    final change = voted ? -1 : 1;
    post['voted'] = !voted;
    post['helpful'] = (post['helpful'] as int) + change;
    member['points'] = (member['points'] as int) + change * 5;
  }

  void block(Json params) {
    final id = params['p_member'];
    final hide = params['p_blocked'];
    if (id == _meId) throw const CommunityError('gh_forbidden');
    if (id is! String || hide is! bool) {
      throw const CommunityError('gh_invalid');
    }
    if (!members.any((m) => m['id'] == id)) {
      throw const CommunityError('gh_missing');
    }
    blocked.remove(id);
    if (hide) blocked.add(id);
  }

  void report(Json params, DateTime now) {
    final id = _otherPost(params['p_post'])['id'] as String;
    recordReport(id, params, now);
  }

  void recordReport(String id, Json params, DateTime now) {
    final reason = demoBody(params['p_reason'], 200);
    if (reports.containsKey(id)) throw const CommunityError('gh_duplicate');
    final cutoff = now.subtract(const Duration(hours: 24));
    final recent = reports.values.cast<Json>().where(
      (entry) => DateTime.parse(entry['created_at'] as String).isAfter(cutoff),
    );
    if (recent.length >= 30) throw const CommunityError('gh_limit');
    reports[id] = {'reason': reason, 'created_at': now.toIso8601String()};
  }

  void publish(Json params, DateTime now) {
    final body = screenDemoText(params['p_body']);
    Object? topic = params['p_topic'];
    final kind = params['p_kind'];
    final parent = params['p_parent'];
    final replyTo = params['p_reply_to'];
    if (replyTo != null && (replyTo is! String || kind != 'reply')) {
      throw const CommunityError('gh_invalid');
    }
    final illustrated = params['p_illustrated'];
    if (illustrated != null &&
        (illustrated is! bool || kind == 'reply' || parent != null)) {
      throw const CommunityError('gh_invalid');
    }
    final intent = params['p_intent'];
    if (intent != null &&
        (!postIntentsEnabled ||
            kind == 'reply' ||
            PostIntent.parse(intent) == null)) {
      throw const CommunityError('gh_invalid');
    }
    if (kind == 'reply') {
      final root = _post(parent);
      if (root['parent_id'] != null) throw const CommunityError('gh_missing');
      if (replyTo != null && _post(replyTo)['parent_id'] != parent) {
        throw const CommunityError('gh_missing');
      }
      topic = root['topic'];
    } else if (parent != null ||
        (kind != 'ask' && kind != 'story') ||
        !topicIds.contains(topic)) {
      throw const CommunityError('gh_invalid');
    }
    _checkLimit(now, reply: parent != null);
    posts.insert(0, {
      'id': _nextPostId(),
      'author_id': _meId,
      'topic': topic,
      'kind': kind,
      if (intent != null) 'intent': intent,
      if (illustrated == true) 'illustrated': true,
      'body': body,
      'parent_id': parent,
      if (replyTo != null) 'reply_to': replyTo,
      'created_at': now.toIso8601String(),
      'helpful': 0,
      'voted': false,
    });
  }

  void _checkLimit(DateTime now, {required bool reply}) {
    final joined = DateTime.parse(me['created_at'] as String);
    final isNew = now.difference(joined) < const Duration(days: 7);
    final quota = reply ? (isNew ? 10 : 100) : (isNew ? 3 : 30);
    final cutoff = now.subtract(const Duration(hours: 24));
    // A block must not reset quotas for replies in the now hidden thread.
    final recent = posts
        .followedBy(withdrawn)
        .where(
          (p) =>
              p['author_id'] == _meId &&
              (p['parent_id'] != null) == reply &&
              DateTime.parse(p['created_at'] as String).isAfter(cutoff),
        );
    if (recent.length >= quota) throw const CommunityError('gh_limit');
  }

  factory _Board.seed(int avatar, DateTime now) {
    Json member(String id, int index, String tag, DateTime joined) => {
      'id': id,
      'name': '${aliases[index]} $tag',
      'avatar': index,
      'points': 0,
      'created_at': joined.toIso8601String(),
    };

    const tags = [
      '1572',
      '2937',
      '1994',
      '3078',
      '2406',
      '7951',
      '4062',
      '1389',
    ];
    final members = [
      for (var i = 0; i < tags.length; i++)
        member('m$i', i, tags[i], now.subtract(Duration(days: 180 - 13 * i))),
    ];
    const directedReplies = {
      't0-r2': 't0-r1',
      't7-r2': 't7-r0',
      't7-r3': 't7-r1',
      't7-r4': 't7-r3',
      't7-r5': 't7-r2',
      't8-r2': 't8-r1',
      't8-r3': 't8-r2',
    };
    final posts = <Json>[];
    for (final (i, thread) in _threads.indexed) {
      final root = 't$i';
      void add(String id, int index, int votes, int minutes, String body) {
        final owner = members[index];
        owner['points'] = (owner['points'] as int) + 5 * votes;
        posts.add({
          'id': id,
          'author_id': owner['id'],
          'topic': thread.topic,
          'kind': id == root ? thread.kind : 'reply',
          if (id == root && postIntentsEnabled && thread.intent != null)
            'intent': thread.intent!.name,
          'body': body,
          'parent_id': id == root ? null : root,
          if (directedReplies[id] case final target?) 'reply_to': target,
          'created_at': now
              .subtract(Duration(minutes: minutes))
              .toIso8601String(),
          'helpful': votes,
          'voted': false,
        });
      }

      add(root, thread.who, thread.votes, thread.minutes, thread.body);
      for (final (j, (who, votes, reply)) in thread.replies.indexed) {
        add('$root-r$j', who, votes, thread.minutes - 5 * (j + 1), reply);
      }
    }
    return _Board(member(_meId, avatar, '5816', now), members, posts, [], {});
  }
}

const _threads = [
  (
    who: 1,
    topic: 'work',
    kind: 'ask',
    minutes: 24,
    intent: PostIntent.advice,
    votes: 18,
    body:
        'إزاي أغيّر مجالي من غير ما أخاطر بشغلي؟\n'
        'بقالي خمس سنين في المبيعات ونفسي أشتغل في التصميم. عندي ساعة فاضية كل يوم. لو حد بدأ من الصفر، إيه أول حاجة عملها؟',
    replies: [
      (
        0,
        12,
        'أنا بدأت بتصميم منيو للمطعم اللي تحت البيت. أول ما الشيف جرّب يقراه من بعيد، فهمت حاجات عن حجم الخط ما كنتش واخد بالي منها.',
      ),
      (
        5,
        7,
        'شغلك في المبيعات هيفيدك. جرّب تعيد تصميم عرض من اللي بتعملها من غير أي بيانات تخص العملاء، واسأل زميلك إيه اللي بقى أوضح.',
      ),
      (
        1,
        2,
        'فكرة العرض قريبة مني فعلًا. هاخد شريحة واحدة وأجرب فيها النهارده.',
      ),
    ],
  ),
  (
    who: 2,
    topic: 'relations',
    kind: 'story',
    minutes: 53,
    intent: PostIntent.listen,
    votes: 26,
    body:
        'أول مرة أقول لصاحبي إني محتاج أقعد لوحدي\n'
        'كنت كل ما أبقى مرهق أختلق حجة عشان ما أنزلش. المرة دي قلت الحقيقة، فقال لي «طب نخليها الجمعة ونتمشى؟» فضلت مستغرب إني كنت بخاف أقولها.',
    replies: [
      (
        3,
        6,
        'حكيت مرة إني تعبان، وكل اللي سمعته كان حلول. كان نفسي حد يسألني زي صاحبك كده. حسّيت بإيه لما قال لك نخليها الجمعة؟',
      ),
      (
        0,
        4,
        'بقيت أقول «أنا محتاج أرتاح، ينفع بكرة؟» بدل ما أفضل أفكر في عذر طول اليوم.',
      ),
    ],
  ),
  (
    who: 4,
    topic: 'mind',
    kind: 'ask',
    minutes: 104,
    intent: null,
    votes: 15,
    body:
        'بتفصلوا إزاي بين آخر الشغل وأول وقتكم؟\n'
        'بشتغل من البيت وبلاقي نفسي حتى وأنا بتعشى لسه بفكر في اللي ما خلصتوش. إيه عادة صغيرة فرقت معاكم؟',
    replies: [
      (
        7,
        9,
        'بكتب أول خطوة هبدأ بيها بكرة على ورقة وبسيبها فوق اللابتوب. ده خلاني أبطل أراجع اليوم كله في دماغي.',
      ),
      (6, 3, 'بلف حوالين البيت عشر دقايق. بسميها مشوار الرجوع من الشغل.'),
      (
        2,
        2,
        'نقلت المكتب من جنب السرير وقفلته بستارة خفيفة. الغرفة بقت مكان ليا تاني.',
      ),
    ],
  ),
  (
    who: 5,
    topic: 'money',
    kind: 'story',
    minutes: 167,
    intent: PostIntent.confession,
    votes: 31,
    body:
        'اكتشفت إن نص مشترياتي كان مستني دوره في الدرج\n'
        'قبل ما أشتري أدوات جديدة صورت اللي عندي ورتبت الصور في ألبوم. امبارح كنت هاشتري كابل، فتحت الألبوم ولقيت عندي اتنين لسه في الكيس!',
    replies: [
      (
        1,
        6,
        'دي تنفع مع التوابل برضه. لقيت عندي تلات علب كمون الأسبوع اللي فات.',
      ),
      (
        4,
        4,
        'أنا بكتب مكان الحاجة في وصف الصورة عشان ما اقلبش البيت وأنا بدور عليها.',
      ),
    ],
  ),
  (
    who: 0,
    topic: 'life',
    kind: 'ask',
    minutes: 295,
    intent: null,
    votes: 13,
    body:
        'لو عندك نص ساعة من غير شاشة، هتعمل إيه؟\n'
        'نفسي أرجع أعمل حاجة بإيدي بعد الشغل. بدور على هواية تتعمل في مساحة صغيرة ومش محتاجة تجهيز كتير.',
    replies: [
      (
        6,
        9,
        'جربت أرسم نفس الشجرة من الشباك كل يوم. بعد شهر بقيت ألاحظ تفاصيل في الشارع ما كنتش بشوفها.',
      ),
      (
        5,
        3,
        'أنا بتعلم طي الورق من كتيب قديم. أول مرة الورقة اتكرمشت مني، فبدأت بتذكرة أتوبيس قديمة. جرّب بمسودة عندك وقول لي أول شكل طلع إيه؟',
      ),
    ],
  ),
  (
    who: 7,
    topic: 'work',
    kind: 'story',
    minutes: 451,
    intent: null,
    votes: 11,
    body:
        'سؤال صغير غيّر اجتماعات الفريق عندنا\n'
        'قبل ما نقفل بقيت أسأل «مين محتاج حاجة عشان يبدأ؟». اكتشفنا إن اتنين مستنيين نفس الملف وكل واحد فاكر إنه عند التاني.',
    replies: [
      (
        3,
        5,
        'سألت سؤال قريب منه في أول يوم ليا. وفّر عليا نص يوم كنت هقضيه بدور على صلاحية مش عندي أصلًا.',
      ),
    ],
  ),
  (
    who: 6,
    topic: 'money',
    kind: 'ask',
    minutes: 655,
    intent: null,
    votes: 9,
    body:
        'إزاي بتتقاسموا مصاريف الخروجات من غير إحراج؟\n'
        'أصحابي بيحبوا يجرّبوا أماكن جديدة وأنا بحاول أظبط ميزانيتي. عايز أفضل أشوفهم من غير ما أحسبها بقلق كل مرة.',
    replies: [
      (
        2,
        4,
        'مرة اقترحت نتمشى وناخد القهوة معانا. طلع فيه اتنين كمان كانوا مستنيين حد يقترح حاجة بسيطة.',
      ),
      (
        4,
        1,
        'مرة اخترت مكان غالي من غير ما أسأل. صاحبي اعتذر عن الخروجة، ولما فهمت السبب اعتذرت له بيني وبينه. دلوقتي بنتفق على الميزانية الأول.',
      ),
    ],
  ),
  (
    who: 3,
    topic: 'mind',
    kind: 'story',
    minutes: 810,
    intent: PostIntent.kindness,
    votes: 17,
    body:
        'رسالة صغيرة كتبتها لنفسي في يوم صعب\n'
        'كتبت إني خرجت أجيب عيش واتصلت بحد واحشني. لما رجعت للورقة بالليل افتكرت إن اليوم كان فيه حاجات كويسة حتى لو بسيطة.',
    replies: [
      (
        0,
        2,
        'أنا بحط تذاكر السينما وورق الهدايا في علبة صغيرة وبافتحها من وقت للتاني.',
      ),
      (
        5,
        0,
        'لفتني إنك اتصلت بحد واحشك. إيه أكتر حاجة في المكالمة تستاهل تتكتب في الورقة؟',
      ),
      (3, 0, 'افتكرت إن عندي تذكرة من أول خروجة لينا. هحطّها مع الورقة.'),
      (
        3,
        0,
        'بصراحة، تفاصيل المكالمة تخصّنا. كفاية عليّ إني كتبت إننا اتكلّمنا.',
      ),
      (5, 0, 'أكيد، والتفاصيل تفضل بينكم. حقّك عليّ إني سألت.'),
      (0, 0, 'حلوة فكرة التذكرة مع الورقة. هجرّب أكتب سطر جنب كل تذكرة عندي.'),
    ],
  ),
  (
    who: 4,
    topic: 'relations',
    kind: 'ask',
    minutes: 1120,
    intent: PostIntent.perspective,
    votes: 8,
    body:
        'إزاي أرجع أكلم صديق قديم بعد غياب طويل؟\n'
        'لقينا نفسنا في مدينتين مختلفتين وبطلنا نسأل بالتدريج. وحشني الكلام معاه بس مش عايز أول مكالمة تبقى كلها عتاب.',
    replies: [
      (
        7,
        5,
        'أنا بعت لصديقي اسم أغنية كنا بنسمعها سوا وقلت له إنها فكرتني بيه. رجعنا نتكلم واحدة واحدة.',
      ),
      (3, 2, 'جملة «وحشتني وحبيت أطمن عليك» كانت كفاية عندي.'),
      (4, 0, 'طب لو سألني ليه غبت كل ده؟ أنا كمان قصّرت في حقه.'),
      (
        3,
        0,
        'لما صاحبي سألني قلت له إني كنت بأجّل المكالمة عشان مكسوف، واعتذرت له من غير ما ألومه.',
      ),
    ],
  ),
  (
    who: 5,
    topic: 'life',
    kind: 'story',
    minutes: 1530,
    intent: PostIntent.today,
    votes: 12,
    body:
        'زرعت نعناع على شباك المطبخ\n'
        'كنت فاكر إني محتاج بلكونة كبيرة. بدأت بعقلة في كوباية لحد ما طلعت جذور، والنهارده شربت أول شاي بورق من زرعي.',
    replies: [
      (
        6,
        3,
        'أنا بدأت بنفس الطريقة مع الريحان. أحلى حاجة ريحته كل ما أفتح الشباك.',
      ),
    ],
  ),
];
