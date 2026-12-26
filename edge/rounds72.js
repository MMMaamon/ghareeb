// "If you were me" is intentionally separate from the post table. A viewer
// may read the question before committing, never other people's decisions.
// The four original prompts and 100 editorial prompts have no seeded votes.
const roundDetails72 = new Map([
  ['friend', 'صاحبك كان بيدافع عنك، بس حكى سرّ يخصّك عشان يبرّر موقفك.'],
  ['work', 'زميلك بعتلك إنه مش عايز اسمه يتقال دلوقتي، لأن الفكرة لسه تحت التجربة.'],
  ['trust', 'صاحب الصورة بعتلك على الخاص وقال إنه مش عايز حد يجيب سيرته تاني في الجروب.'],
  ['street', 'حد وراك بيقول إنه راكب نفس القطر، ولو اتأخر دقيقة كمان مش هيلحقه.'],
  ['official001', 'قبل ما يمشي قال لك إنه ضحك عشان محدش يحس إنه اتضايق.'],
  ['official002', 'عرفت إنها بدّلت معاك مرتين قبل كده من غير ما تطلب مقابل.'],
  ['official003', 'واحد فيهم عايز يستغل المناسبة عشان يصالح التاني من غير مفاجآت.'],
  ['official004', 'اكتشفت إن الصورة الوحيدة اللي فيها المجموعة كلها من ضمن الصور دي.'],
  ['official005', 'اتقال في أول القعدة إن الفاتورة بالتساوي قبل ما يطلب المشروب.'],
  ['official006', 'الورشة مش هتتكرر السنة دي، وأخوك حاجز عربية النقل خلاص.'],
  ['official007', 'هي كانت بعتت لك إن أهم حاجة عندها إنكم تقضوا اليوم سوا.'],
  ['official008', 'قبل كده قال لك إن أكتر حاجة بتضايقه هي الوعود بمكالمة ما بتحصلش.'],
  ['official009', 'زميلك كان طلب منك تشرح غيابه للمسؤول بس.'],
  ['official010', 'الجار مش بيرد، والقريب مسافر بعد ساعتين.'],
  ['official011', 'عرفت إنه بيحوّل الملخصات لتسجيلات صوتية لزميل تاني من غير ما يقول.'],
  ['official012', 'طلع الضيف كان بيحاول يعتذر عن صنف معين ومقدرش يعبّر كويس.'],
  ['official013', 'فيه مكان واحد للمقابلة، وفيه مرشح تاني انت عارف شغله كويس.'],
  ['official014', 'كان مجهّز لك مفاجأة ومستني باقي العيلة توصل.'],
  ['official015', 'عرفت إن الصديقة طرف غير مباشر في القرار ومحرجة تقول رأيها.'],
  ['official016', 'المطعم أكد إن الطبق كان لطلب تاني وإنه هيجهز واحد بداله.'],
  ['official017', 'اللي كتب الكلمة مش حابب يظهر، وفيه شخص جديد نفسه يجرّب.'],
  ['official018', 'فيه صفحة فيها ذكرى مشتركة هي كانت ناسية تفاصيلها.'],
  ['official019', 'الاحتفال في شقة غير اللي افتكرتها وصوت المزيكا واصل لأكتر من دور.'],
  ['official020', 'آخر مرة عرضت عليه حل قال لك إنه حس إنك مستعجل تخلص الكلام.'],
  ['official021', 'واحد منهم بيشوف التاني لأول مرة بعد سنين من السفر.'],
  ['official022', 'هو بعت لك رسالة امبارح بيعترف فيها بجزء من الغلط.'],
  ['official023', 'هو جاي يخلص مشوار قريب ومش مستني منك تستضيفه طول اليوم.'],
  ['official024', 'فيه مساهم طلب من الأول إن محدش يعرف دفع كام.'],
  ['official025', 'هو كان مغير ميعاد تاني عشان يناسب وقتك.'],
  ['official026', 'هو بعت لك إنه لاحظ الخدش أول ما فتح الشنطة.'],
  ['official027', 'الجزء اللي زعّله خيالي تمامًا، لكنه قريب من موقف محدش يعرفه.'],
  ['official028', 'فيه شخص تاني الخميس هو يوم إجازته الوحيد.'],
  ['official029', 'الجمهور عارف واحد فيكم كويس وأول مرة يسمع التاني.'],
  ['official030', 'اللي طلب الأول ساكن قريب، والتاني آخر مواصلة عنده فاتت.'],
  ['official031', 'قال مؤخرًا إنه مشتاق يشوف المجموعة كلها في مكان واحد.'],
  ['official032', 'هو قال في أول التسجيل إن الكتابة صعبة عليه اليومين دول.'],
  ['official033', 'الغايب هو اللي حجز الملعب ودفع مقدم الشهر.'],
  ['official034', 'أكتر رد انتشر كان من حد اختلف معاك وانت رفضت تصحيحه وقتها.'],
  ['official035', 'صاحبك قال لك قبل كده إنه بيتوتر لما الكل يبص له فجأة.'],
  ['official036', 'هو لسه جديد في المكان وبيسألك عشان مش لاقي حد يدرّبه.'],
  ['official037', 'حد تاني رجع يدور على ظرف شبهه في نفس القاعة.'],
  ['official038', 'هو قال إن أكتر وقت بيحس فيه بالوحدة هو وقت الضهر.'],
  ['official039', 'المشوار ده مرتبط بميعاد حجز استناه شهر.'],
  ['official040', 'صديقك بعت لك إنه هيتأخر نص ساعة.'],
  ['official041', 'هي طلبت بالتحديد إنك تكتب رأي شخصي عن الجودة.'],
  ['official042', 'ناس تانية بدأت تستخدم نفس الهزار معاه.'],
  ['official043', 'هو كان شارك في التخطيط الأساسي اللي مبني عليه المشروع.'],
  ['official044', 'المدير ناوي يعلن تكريمه بعد أسبوع.'],
  ['official045', 'أخوك كان اتكلم معاك قبلها عن ضغط المقارنات عليه.'],
  ['official046', 'اللوحة فيها تفصيلة من بيتكم القديم هو فاكر إنك بتحبها.'],
  ['official047', 'الحجز الجماعي هيغلى على الباقيين لو حد انسحب.'],
  ['official048', 'البطء كان بسبب إنه خصص وقت يساعد زبون قبلك.'],
  ['official049', 'اتضح إن الإلغاء سببه ظرف عند حد من عيلته ومش بإيده.'],
  ['official050', 'واحد من الفريق شرح له قاعدة غلط قبل البداية.'],
  ['official051', 'الشخص عايز يردّ الجميل لصاحب المساعدة بنفسه.'],
  ['official052', 'قريبك ساعد في تجهيز المكان قبل ما يعرف إن التسجيل فتح.'],
  ['official053', 'هو شايف إن الاتفاق المكتوب معناه إنك مش واثق فيه.'],
  ['official054', 'هو كان قال لك إنه بيحب يحل الخلافات وش لوش.'],
  ['official055', 'هو قال قبل كده إن أكتر حاجة بتتعبه هي ترتيب المطبخ بعد الضيوف.'],
  ['official056', 'إدارة المكتبة هتقفل بدري عشان الجرد السنوي.'],
  ['official057', 'الضيف اللي مستنيه زميل تالت جاي يراجع معاه عرض الصبح.'],
  ['official058', 'شغله فيه مكالمات مهمة لكنها بتيجي من غير ميعاد ثابت.'],
  ['official059', 'هو عمل الهدية بإيده وتكلفتها الفعلية أقل بكتير من شكلها.'],
  ['official060', 'الخلاف بينهم قديم ومحدش فيهم اتكلم مع التاني من سنين.'],
  ['official061', 'طلع هو اللي اختار المكان الهادي عشان يكلّم أهله.'],
  ['official062', 'الإجابة عندك هتوفّر على زميلك شغل بيعمله دلوقتي.'],
  ['official063', 'هي بتطبخ زي زمان من وقت ما ولادها سافروا.'],
  ['official064', 'حد تاني بعت لك على انفراد إنه واقع في نفس المشكلة.'],
  ['official065', 'طلعوا فاكرين إنك مسافر لأنك كنت قلت لهم على خطة اتلغت.'],
  ['official066', 'صاحبك بيحكيها عشان يوري الناس إزاي أنقذته من موقف محرج.'],
  ['official067', 'هو طلب قبل كده إن صوره متظهرش على صفحات الشركة.'],
  ['official068', 'صاحب الاقتراح كان عضو في النادي التاني ولسه متعلق بالاسم.'],
  ['official069', 'هو قلقان يضغط على حاجة تغيّر بياناته.'],
  ['official070', 'هو بيقول إن وجودك بيخلّي الطريق الطويل أهون عليه.'],
  ['official071', 'الضيف قال إنه نفسه يجرّب يتكلم بلغتنا حتى لو غلط.'],
  ['official072', 'هو اتكسف من تعليق حد في المكان على مستواه.'],
  ['official073', 'هو حاول يسألك عن النطق قبل كده بس وقتها ماخدتش بالك.'],
  ['official074', 'هو كان طالب إن مساهمته المادية تحديدًا تفضل سر.'],
  ['official075', 'قال لك إنه تعب من سماع نفس الجمل من كل الناس.'],
  ['official076', 'الفريق التاني جاي له ضيف من بعيد ومش هيقدر يغيّر يومه.'],
  ['official077', 'هو جرب بدائل كتير ووصل لنفس النتيجة اللي انت اقترحتها.'],
  ['official078', 'صاحبتها عرفت بالاحتفال من صورة التجهيزات وافتكرت إن الاستبعاد مقصود.'],
  ['official079', 'هو عايز يلحق مسابقة آخر ميعاد لها بكرة.'],
  ['official080', 'حد في الفريق عرض يعملها لو لقى حد يعلّمه أول مرة.'],
  ['official081', 'هو فاكر إن التجديد اتلغى واشترك في خدمة تانية.'],
  ['official082', 'صاحبك عايز الناس تعرفه من اهتماماته بعيد عن شغله.'],
  ['official083', 'حد من البيت كان بيساعد من غير ما تعرف عن طريق متابعة النواقص.'],
  ['official084', 'هو كان طلب منك تساعده يفتح الموضوع لو لقى فرصة مناسبة.'],
  ['official085', 'هو استلم تعليمات جديدة مكنتش وصلتك.'],
  ['official086', 'دي أول رسالة هيبعتها بعد ترقية كان مستنيها سنين.'],
  ['official087', 'آخر مرتين اتأخر عشان كان بيوصّل حد تاني من المجموعة.'],
  ['official088', 'المطعم غيّر فريق المطبخ الأسبوع اللي فات.'],
  ['official089', 'واحد فيهم هو اللي عرفكم بالمسابقة والتاني ساعدك تجهز المشاركة.'],
  ['official090', 'المساعدة جزء من حملة محتاجة توثيق عدد المشاركات فقط.'],
  ['official091', 'قائد الفريق قال إنهم جمعوا آراء جديدة لأن التجربة السابقة ما نجحتش.'],
  ['official092', 'اللي مقدروش يدفعوا قضوا يوم كامل يجهزوا الاحتفال.'],
  ['official093', 'الفريق عنده ميزانية لتغطية المصاريف بس مش الأتعاب.'],
  ['official094', 'هو مسافر الصبح وهيبقى صعب تتقابلوا تاني قريب.'],
  ['official095', 'النتيجة هتحدد مين يختار النشاط الجاي للمجموعة.'],
  ['official096', 'المقابلة اتقدمت لبكرة الصبح وهي مشغولة باقي اليوم.'],
  ['official097', 'واحد من إخواتك كان عايز يحتفظ بيه لنفس السبب.'],
  ['official098', 'هو عند المدخل وبيساعد في تسجيل الحاضرين.'],
  ['official099', 'هو بيفكر يكرر نفس التجربة بطريقة مختلفة وعايز يسمع رأيك.'],
  ['official100', 'لقيت في آخر رسالته إنه بيدوّر على فرصة يعتذر.'],
]);

function roundText72(raw, min = 6, max = 240) {
  const text = ghText(raw, max);
  if ([...text].length < min) ghFail('gh_invalid');
  return text;
}

function roundWords72(first, second) {
  const words = [roundText72(first), roundText72(second)];
  // Screen the two fields together in case a phone number was split.
  return ghPracticeParts(ghText(words.join('\n\n')));
}

function roundDraft72(input) {
  if (!Array.isArray(input.choices) || input.choices.length !== 2) ghFail('gh_invalid');
  const prompt = roundText72(input.prompt, 12, 360);
  const choices = input.choices.map(raw => roundText72(raw, 2, 52));
  const normalize = text => text.toLowerCase().replace(/[\s\u0640\u064b-\u065f\p{P}]/gu, '');
  const keys = new Set(choices.map(normalize));
  if (choices.some(value => /[\r\n\u2028\u2029]/u.test(value)) ||
      keys.size !== 2 || keys.has(normalize('تصرف تاني')) || keys.has(normalize('Something else'))) {
    ghFail('gh_invalid');
  }
  ghText([prompt, ...choices].join(' '));
  if (input.detail == null || (typeof input.detail === 'string' && !input.detail.trim())) {
    return { prompt, choices };
  }
  const detail = roundText72(input.detail, 12);
  if (detail === prompt || choices.includes(detail)) ghFail('gh_invalid');
  ghText([prompt, ...choices, detail].join(' '));
  return { prompt, choices, detail };
}

function roundVote72(scenario, value) {
  const options = roundDetails72.has(scenario) ? 4 : 3;
  if (!Number.isInteger(value) || value < 0 || value >= options) ghFail('gh_invalid');
  return value;
}

// Group the stored records once and reuse the viewer's exact projection as
// the permission check for replies, reports and crediting a helpful answer.
function roundIndex72(c) {
  const questions = new Map(), hidden = new Set();
  const groups = new Map();
  for (const row of c.rows) {
    if (row.kind === 'roundFlag' && row.actor === c.me) hidden.add(row.parent);
  }
  for (const row of c.rows) {
    if (row.kind === 'roundQuestion' && row.scope === row.id && ghUuid.test(row.id) &&
        !hidden.has(row.id) && !isHidden72(c, row.id, 'round') && c.visible(row.actor)) {
      questions.set(row.id, row);
    }
  }
  for (const row of c.rows) {
    if (!['roundComment','roundAnswer'].includes(row.kind) ||
        !c.visible(row.actor) || isHidden72(c, row.id, 'round')) continue;
    const host = questions.get(row.scope);
    if (host) {
      if (row.data.host !== host.actor || row.data.asked !== host.created_at ||
          c.blocked(row.actor, host.actor) || row.created_at <= host.created_at ||
          (row.kind === 'roundAnswer' && row.actor === host.actor)) continue;
    } else if (!roundDetails72.has(row.scope)) {
      continue;
    }
    let group = groups.get(row.scope);
    if (!group) {
      group = { answers: new Map(), comments: [] };
      groups.set(row.scope, group);
    }
    if (row.kind === 'roundAnswer') group.answers.set(row.actor, row);
    else if (!hidden.has(row.id)) group.comments.push(row);
  }
  return { questions, groups, hidden };
}

function roundEntry72(row) {
  return { id: row.id, member: row.actor, created_at: ghDate(row.created_at) };
}

function roundRead72(c, index, scenario) {
  const question = index.questions.get(scenario);
  const host = question?.actor;
  const group = index.groups.get(scenario);
  const mine = group?.answers.get(c.me);
  if (!mine && host !== c.me && c.ballots.get(scenario)?.mine == null) return null;
  const detail = question ? question.data.detail : roundDetails72.get(scenario);
  const canCompare = !!detail && (host === c.me || !!mine?.data.second71);
  const answers = new Map(), first = new Map();
  for (const row of group?.answers.values() ?? []) {
    // A personal hide concerns this branch only. It should not remove
    // independently written replies on other visible branches.
    if (index.hidden.has(row.id)) continue;
    const { vote, action, why, second71 } = row.data;
    const answer = { ...roundEntry72(row), vote, action, why, comments: [] };
    if (canCompare && second71) {
      answer.second71 = { vote: second71.vote, why: second71.why, created_at: second71.created_at };
    }
    if(row.actor===c.me && row.data.quietResult93===true)answer.quietResult93=true;
    answers.set(row.id, answer);
  }
  for (const note of group?.comments.sort((a, b) => a.created_at - b.created_at) ?? []) {
    const answer = answers.get(note.parent);
    if (!answer || (note.actor !== host && !group.answers.has(note.actor)) ||
        c.blocked(note.actor, answer.member) || ghDate(note.created_at) <= answer.created_at) continue;
    const target = note.data.to ?? null;
    const addressed = target === null ? answer : first.get(target);
    if (!addressed || (target !== null && addressed.root !== answer.id) ||
        note.actor === addressed.member || note.target !== addressed.member ||
        c.blocked(note.actor, addressed.member) || ghDate(note.created_at) <= addressed.created_at) continue;
    const value = { ...roundEntry72(note), body: note.data.body, target };
    answer.comments.push(value);
    if (target === null) first.set(note.id, { ...value, root: answer.id });
  }
  const list = [...answers.values()].sort((a, b) => a.created_at.localeCompare(b.created_at));
  const result = { list, mine, detail };
  const saved = question?.data.return70;
  if (saved) {
    result.outcome = {
      id: saved.id, scenario, member: host,
      action: saved.action, result: saved.result, created_at: saved.created_at,
      ...(answers.has(saved.inspiredBy) ? { inspiredBy: saved.inspiredBy } : {}),
    };
  }
  return result;
}

// Derive events from the final visible tree. They contain no prompt, answer,
// private vote, or independent copy of a withdrawn comment.
function roundView72(c) {
  const index = roundIndex72(c);
  const view = { answered: [], rounds: {}, returns: {} };
  c.feed.place69 = view;
  const added = new Set();
  c._roundPeople = added;
  const people = new Set([c.me, ...c.feed.members.map(profile => profile.id)]);
  function include(actor) {
    if (!people.has(actor) && c.visible(actor) && c.members.has(actor)) {
      people.add(actor);
      added.add(actor);
      c.feed.members.push(c.members.get(actor));
    }
  }
  if (index.questions.size) {
    view.prompts = [...index.questions.values()]
      .sort((a, b) => b.created_at - a.created_at).map(row => {
        include(row.actor);
        return { ...roundEntry72(row), prompt: row.data.prompt, choices: row.data.choices };
      });
  }
  for (const scenario of [...roundDetails72.keys(), ...index.questions.keys()]) {
    const result = roundRead72(c, index, scenario);
    if (!result) continue;
    const { mine, list, detail, outcome } = result;
    const quiet = c.ballots.get(scenario);
    if (mine || quiet?.mine != null) view.answered.push(scenario);
    if (quiet) (view.ballots81 ??= {})[scenario] = quiet;
    view.rounds[scenario] = list;
    if (detail) (view.details71 ??= {})[scenario] = detail;
    const host = index.questions.get(scenario)?.actor === c.me;
    function notify(row, kind) {
      if (row.member === c.me) return;
      c.feed.activity.push({
        id: row.id, actor: row.member, kind, scenario, created_at: row.created_at,
      });
    }
    for (const answer of list) {
      include(answer.member);
      if (host) notify(answer, 'placeAnswer');
      const myComments = new Set();
      for (const note of answer.comments) {
        include(note.member);
        if (!note.target) {
          if (note.member === c.me) myComments.add(note.id);
          else if (answer.member === c.me) notify(note, 'placeComment');
        } else if (myComments.has(note.target)) {
          notify(note, 'placeReply');
        }
      }
    }
    if (outcome) {
      view.returns[scenario] = outcome;
      if (mine && !mine.data.quietResult93 && outcome.created_at > ghDate(mine.created_at)) notify(outcome, 'placeReturn');
    }
  }
}

// A busy question can have thousands of answers, and every open tab reads it
// again after each change. Send totals for the vote, with the newest answers
// and any that this member needs for a reply, alert, profile or outcome.
const roundPage = 20, roundPageMax = 500;
function roundTrim72(c, params) {
  const { place69: view, activity } = c.feed;
  const linked = new Set(activity.map(item => item.id));
  const followed = new Set(c.follows.filter(f => f.actor === c.me).map(f => f.target));
  const person = ghFocus(params, 'person');
  const wanted = params.get('round');
  const take = Number(params.get('take'));
  for (const [scenario, list] of Object.entries(view.rounds)) {
    const size = scenario === wanted && Number.isInteger(take) && take > roundPage
      ? Math.min(take, roundPageMax) : roundPage;
    if (list.length <= size) continue;
    const counts = [0, 0, 0, 0];
    for (const answer of list) counts[answer.vote]++;
    let friends = 0;
    const credited = view.returns[scenario]?.inspiredBy;
    const kept = new Set();
    for (let i = list.length - 1; i >= 0; i--) {
      const answer = list[i];
      if (list.length - i <= size || answer.member === c.me || answer.member === person ||
          answer.id === credited || linked.has(answer.id) ||
          answer.comments.some(note => note.member === c.me || linked.has(note.id)) ||
          (followed.has(answer.member) && ++friends <= roundPage)) kept.add(i);
    }
    // Keep the anonymous number of each speaker stable as pages load.
    const seats = new Map(list.map((answer, i) => [answer.member, i + 1]));
    view.rounds[scenario] = list.filter((_, i) => kept.has(i)).map(answer => ({
      ...answer, seat: seats.get(answer.member),
      comments: answer.comments.map(note => ({ ...note, seat: seats.get(note.member) })),
    }));
    (view.totals ??= {})[scenario] = { counts, answers: list.length };
  }
  if (!view.totals) return;
  const used = new Set(activity.map(item => item.actor));
  for (const prompt of view.prompts ?? []) used.add(prompt.member);
  for (const outcome of Object.values(view.returns)) used.add(outcome.member);
  for (const list of Object.values(view.rounds)) for (const answer of list) {
    used.add(answer.member);
    for (const note of answer.comments) used.add(note.member);
  }
  c.feed.members = c.feed.members.filter(m => !c._roundPeople.has(m.id) || used.has(m.id));
}

function roundNew72(c, kind, scope, data, options = {}) {
  const time = Math.max(c.now, (options.after ?? 0) + 1);
  return {
    kind, id: options.id ?? crypto.randomUUID(), actor: c.me, scope,
    target: options.target ?? null, parent: options.parent ?? null, data,
    created_at: time, updated_at: time,
  };
}

function roundRate72(c, kind, limit) {
  const count = c.rows.filter(row => row.kind === kind && row.actor === c.me &&
    row.created_at > c.now - ghDay).length;
  if (count >= limit) ghFail('gh_limit', 429);
}

async function roundCreate72(c, input) {
  guard72(c, 'publish');
  const id = ghId(input.id);
  const draft = roundDraft72(input);
  const old = c.rows.find(row => row.kind === 'roundQuestion' && row.id === id);
  if (old && old.actor === c.me && old.data.prompt === draft.prompt &&
      old.data.detail === draft.detail &&
      draft.choices.every((v, i) => v === old.data.choices[i])) return;
  const key = 'round:' + id;
  if (c.members.has(id) || c.rows.some(row => row.id === id) ||
      await c.db.prepare('SELECT id FROM g47_entries WHERE id=? UNION ALL SELECT id FROM g72_versions WHERE id=?')
        .bind(id, key).first()) {
    ghFail('gh_invalid');
  }
  roundRate72(c, 'roundQuestion', 45);
  // Reserve just the random ID. Even account erasure cannot revive a
  // deleted question by replaying its original creation request.
  c.write(c.db.prepare('INSERT INTO g72_versions (id,version) VALUES (?,1)').bind(key));
  c.save(roundNew72(c, 'roundQuestion', id, draft, { id }));
}

function roundFlag72(c, scenario, input, question, visible) {
  const id = ghId(input.id ?? scenario);
  const reason = input.task === 'hide' ? 'hide' : input.reason;
  if (input.task === 'report' && !['abuse', 'privacy', 'spam'].includes(reason)) {
    ghFail('gh_invalid');
  }
  let target = id === scenario ? question?.actor : null;
  for (const row of visible?.list ?? []) {
    if (row.id === id) target = row.member;
    const comment = row.comments.find(note => note.id === id);
    if (comment) target = comment.member;
  }
  if (!target || target === c.me) ghFail('gh_missing', 404);
  roundRate72(c, 'roundFlag', 60);
  c.save(roundNew72(c, 'roundFlag', scenario, { reason }, { target, parent: id }));
}

// When an answer is withdrawn remove that person's comments elsewhere in
// this round too, and all dependent replies. Rejoining starts a fresh tree.
function roundDrop72(c, records, removed) {
  for (const row of records) if (removed.has(row.parent)) removed.add(row.id);
  for (const row of records) if (removed.has(row.data.to)) removed.add(row.id);
  for (const row of [...c.rows]) {
    if (row.kind.startsWith('round') &&
        (removed.has(row.id) || (row.kind === 'roundFlag' && removed.has(row.parent)))) {
      c.remove(row.kind, row.id);
    }
    if (row.kind === 'roundQuestion' && !removed.has(row.id) &&
        removed.has(row.data.return70?.inspiredBy)) {
      const outcome = { ...row.data.return70 };
      delete outcome.inspiredBy;
      c.save({ ...row, data: { ...row.data, return70: outcome }, updated_at: Math.max(c.now, row.updated_at + 1) });
    }
  }
}

function roundWithdraw72(c, records, id) {
  const root = records.find(row => row.id === id && row.actor === c.me);
  if (!root) ghFail('gh_missing', 404);
  const removed = new Set([id]);
  if (root.kind === 'roundAnswer') {
    for (const row of records) if (row.actor === c.me) removed.add(row.id);
  }
  roundDrop72(c, records, removed);
}

// A block is reversible and checked on every read. Erasing an account is
// permanent and must also remove other members' dependent branches.
function roundErase72(c) {
  const records = c.rows.filter(row =>
    ['roundQuestion','roundAnswer','roundComment','roundFlag'].includes(row.kind));
  const owned = new Set(records.filter(row => row.kind === 'roundQuestion' && row.actor === c.me)
    .map(row => row.id));
  const removed = new Set(records.filter(row => row.actor === c.me || owned.has(row.scope))
    .map(row => row.id));
  roundDrop72(c, records, removed);
}

function roundReturn72(c, input, question, visible) {
  if (question?.actor !== c.me) ghFail('gh_missing', 404);
  const data = { ...question.data };
  let updated = Math.max(c.now, question.updated_at + 1);
  if (Object.hasOwn(input, 'withdraw')) {
    if (data.return70?.id !== ghId(input.withdraw)) ghFail('gh_missing', 404);
    delete data.return70;
  } else {
    if (data.return70) ghFail('gh_answered', 409);
    guard72(c, 'publish');
    if (!visible?.list.length) ghFail('gh_missing', 404);
    const inspiredBy = input.inspiredBy == null ? null : ghId(input.inspiredBy);
    if (inspiredBy && !visible.list.some(row => row.id === inspiredBy)) ghFail('gh_missing', 404);
    const [action, result] = roundWords72(input.action, input.result);
    updated = Math.max(updated, Date.parse(visible.list.at(-1).created_at) + 1);
    data.return70 = {
      id: crypto.randomUUID(), action, result, created_at: ghDate(updated),
      ...(inspiredBy ? { inspiredBy } : {}),
    };
  }
  c.save({ ...question, data, updated_at: updated });
}

function roundSecond72(c, input, visible) {
  const id = ghId(input.answer);
  const mine = visible?.mine;
  if (!mine || mine.id !== id || !visible.detail) ghFail('gh_missing', 404);
  const data = { ...mine.data };
  const updated = Math.max(c.now, mine.updated_at + 1);
  if (input.task === 'withdrawSecond') {
    if (!data.second71 || data.second71.created_at !== input.created_at) ghFail('gh_missing', 404);
    delete data.second71;
  } else {
    guard72(c, 'publish');
    if (mine.target) guard72(c, 'reply', mine.target);
    if (data.second71) ghFail('gh_answered', 409);
    const vote = roundVote72(mine.scope, input.vote);
    const why = roundText72(input.why);
    ghText([data.action, data.why, why].join(' '));
    data.second71 = { vote, why, created_at: ghDate(updated) };
  }
  c.save({ ...mine, data, updated_at: updated });
}

async function roundAction72(c, input) {
  if (!c.me || input.viewer !== c.me) ghFail('gh_session', 403);
  if (input.op === 'place69' && input.task === 'create') return roundCreate72(c, input);
  const scenario = input.scenario;
  const index = roundIndex72(c);
  const question = index.questions.get(scenario);
  if (!question && !roundDetails72.has(scenario)) ghFail('gh_missing', 404);
  const visible = roundRead72(c, index, scenario);
  if (input.op === 'return70') return roundReturn72(c, input, question, visible);
  if (input.op !== 'place69') ghFail('gh_invalid');
  const host = question?.actor;
  if(input.task==='result93'){
    const mine=visible?.mine;
    if(!question||!mine||mine.id!==input.id||visible.outcome)ghFail('gh_missing',404);
    if(typeof input.enabled!=='boolean')ghFail('gh_invalid');
    const data={...mine.data};
    if(input.enabled)delete data.quietResult93;else data.quietResult93=true;
    c.save({...mine,data,updated_at:Math.max(c.now,mine.updated_at+1)});
    return;
  }
  if (input.task === 'delete') {
    if (host !== c.me) ghFail('gh_forbidden', 403);
    for (const row of [...c.rows]) {
      if (row.scope === scenario && ['roundQuestion','roundAnswer','roundComment','roundFlag'].includes(row.kind)) {
        c.remove(row.kind, row.id);
      }
    }
    c.write(dropRound81(c.db, scenario));
    return;
  }
  if (input.task === 'hide' || input.task === 'report') {
    return roundFlag72(c, scenario, input, question, visible);
  }
  if (input.task === 'second' || input.task === 'withdrawSecond') {
    return roundSecond72(c, input, visible);
  }
  const records = c.rows.filter(row => row.scope === scenario &&
    (row.kind === 'roundAnswer' || row.kind === 'roundComment'));
  if (input.task === 'withdraw') return roundWithdraw72(c, records, ghId(input.id));
  const own = records.filter(row => row.actor === c.me);
  const meta = question ? { host, asked: question.created_at } : {};
  const answered = own.some(row => row.kind === 'roundAnswer');
  if (input.task === 'vote') {
    checkBallot81(c, scenario, input, host, answered);
    return;
  }
  if (input.task === 'unvote') {
    if (c.ballots.get(scenario)?.mine == null) ghFail('gh_missing', 404);
    c.write(dropBallot81(c.db, c.me, scenario));
    return;
  }
  if (input.task === 'answer') {
    if (host === c.me) ghFail('gh_forbidden', 403);
    guard72(c, 'publish');
    if (host) guard72(c, 'reply', host);
    if (answered) ghFail('gh_answered', 409);
    const vote = roundVote72(scenario, input.vote);
    // The choice was made before seeing anyone else's. Words can't change it.
    const quiet = c.ballots.get(scenario)?.mine;
    if (quiet != null && quiet !== vote) ghFail('gh_answered', 409);
    const [action, why] = roundWords72(input.action, input.why);
    roundRate72(c, 'roundAnswer', 180);
    c.save(roundNew72(c, 'roundAnswer', scenario, { ...meta, action, why, vote }, {
      target: host, after: question?.updated_at,
    }));
    return;
  }
  if (input.task !== 'comment') ghFail('gh_invalid');
  // A reply stands next to the speaker's own reasons, not a number.
  if (!answered && host !== c.me) ghFail('gh_missing', 404);
  const id = ghId(input.answer);
  const to = input.target == null ? null : ghId(input.target);
  const answer = visible?.list.find(row => row.id === id);
  const parent = to ? answer?.comments.find(note => note.id === to && !note.target) : answer;
  if (!parent || parent.member === c.me) ghFail('gh_missing', 404);
  guard72(c, 'publish');
  guard72(c, 'reply', parent.member);
  if (own.some(row => row.kind === 'roundComment' && row.parent === id && row.data.to === to)) {
    ghFail('gh_answered', 409);
  }
  const body = roundText72(input.body);
  roundRate72(c, 'roundComment', 180);
  c.save(roundNew72(c, 'roundComment', scenario, { ...meta, body, to }, {
    parent: id, target: parent.member, after: Date.parse(parent.created_at),
  }));
}
