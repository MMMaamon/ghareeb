import 'package:flutter/material.dart';

import '../l10n/messages.dart';
import '../scenarios/scenario.dart';
import '../styles/brand.dart';

// A match means a correct guess, not necessarily a shared preference.
typedef _Prompts = ({String guessed, String unexpected, String next});

final _promptsLookup = LocalizedMenu<Map<String, _Prompts>>(
  () => <String, _Prompts>{
    'outing': (
      guessed: tr('إيه اللي خلّى التصرّف ده متوقّع مع الشلّة؟'),
      unexpected: tr('كل واحد فيكم فكّر في مين الأول، صاحبكم ولا باقي الشلّة؟'),
      next: tr('إزاي تختاروا مكان يناسب الكل من غير ما تحرجوا حد؟'),
    ),
    'apology': (
      guessed: tr('إيه اللي خلّى طريقة الاعتذار دي تيجي في بالك؟'),
      unexpected: tr('كل واحد فهم سكوت صاحبكم بعد الإفيه إزاي؟'),
      next: tr('إيه أول جملة ممكن تفتح باب الكلام بينكم؟'),
    ),
    'time': (
      guessed: tr('إيه اللي رجّح الاختيار ده بعد نص ساعة انتظار؟'),
      unexpected: tr('كل واحد فيكم كان متخيّل إن القعدة محتاجة وقت قد إيه؟'),
      next: tr('لو المشوار اتلغى، إيه اللي هيتغيّر في خطتكم؟'),
    ),
    'credit': (
      guessed: tr('ليه توقّعت إن دي طريقة صاحبك في شكر زميله؟'),
      unexpected: tr('كل واحد شايف أنسب وقت لذكر دور الزميل إمتى؟'),
      next: tr('إزاي توصفوا دور كل واحد في الفكرة في جملة واحدة؟'),
    ),
    'privacy': (
      guessed: tr('إيه اللي خلّاك تتوقّع القرار ده بخصوص الصورة؟'),
      unexpected: tr('كل واحد تخيّل إن الصورة ممكن توصل لمين؟'),
      next: tr('إزاي تخلّوا الاعتذار عن التصوير سهل على الكل؟'),
    ),
    'disagreement': (
      guessed: tr('إيه اللي تعرفه عن طريقة صاحبك في مناقشة فيلم؟'),
      unexpected: tr('إمتى نقاش الفيلم يبقى ممتع حتى لو اختلفتوا؟'),
      next: tr('إزاي ممكن نفس المشهد يضحّك شخص ويضايق التاني؟'),
    ),
    'weekend': (
      guessed: tr('إيه أكتر حاجة في الخطة دي شبه صاحبك؟'),
      unexpected: tr('كل واحد فيكم كان متخيّل يوم الإجازة يبدأ إزاي؟'),
      next: tr('لو عندكم ساعتين بس، إزاي تجمعوا الراحة والتجديد؟'),
    ),
    'listening': (
      guessed: tr('إيه اللي خلّاك تتوقّع إن صاحبك هيبدأ بالطريقة دي؟'),
      unexpected: tr('كل واحد حسّ إن اللي بيحكي محتاج إيه في اللحظة دي؟'),
      next: tr('إزاي تعرفوا إن الوقت مناسب لاقتراح حل؟'),
    ),
    'rain': (
      guessed: tr('إيه اللي خلّاك تتوقّع الخطة دي أول ما مطرت؟'),
      unexpected: tr('كل واحد كان مستني إيه من التمشية دي؟'),
      next: tr('لو المطرة فضلت للّيل، تقترحوا تقضّوا اليوم إزاي؟'),
    ),
    'recipe': (
      guessed: tr('إيه اللي خلّاك تتوقّع طريقة صاحبك في تحضير العشا؟'),
      unexpected: tr('كل واحد كان عايز يحافظ على إيه في الوصفة؟'),
      next: tr('لو الطريقتين طلعوا حلوين، هتعملوا إيه المرة الجاية؟'),
    ),
    'ride': (
      guessed: tr('إيه اللي خلّاك تتوقّع إن صاحبك هيستمتع بكده في الرجوع؟'),
      unexpected: tr('كل واحد فهم الهدوء في آخر الرحلة إزاي؟'),
      next: tr('لو الطريق بقى عشر دقايق بس، تحبّوا تختموا الرحلة بإيه؟'),
    ),
    'puzzle': (
      guessed: tr('إيه اللي خلّاك تتوقّع النوع ده من المساعدة في اللغز؟'),
      unexpected: tr('فين الحد بين التلميح وكشف الحل عند كل واحد فيكم؟'),
      next: tr('لو فاضل دقيقة واللعبة تخلص، هتساعدوا بعض إزاي؟'),
    ),
    'surprise': (
      guessed: tr('إيه اللي في الوداع ده يشبه طريقة صاحبك في التعبير؟'),
      unexpected: tr('كل واحد تخيّل صاحبكم هيفتكر إيه وهو مسافر؟'),
      next: tr('إزاي تخلّوا ذكرى الوداع تكمل على مدار السنة؟'),
    ),
    'garden': (
      guessed: tr('إيه اللي خلّاك تتوقّع الاختيار ده لركن الجنينة؟'),
      unexpected: tr('كل واحد تخيّل الجيران بيستخدموا الركن ده إزاي؟'),
      next: tr('إيه اللي يخلّي الجيران يفضّلوا مهتمّين بالزرع بعد سنة؟'),
    ),
  },
);
Map<String, _Prompts> get _prompts => _promptsLookup.value;

/// Read-aloud prompts. No reply is collected or transmitted.
class AfterRound extends StatefulWidget {
  const AfterRound({super.key, required this.scenario, required this.matched});

  final Scenario scenario;
  final bool matched;

  @override
  State<AfterRound> createState() => _AfterRoundState();
}

class _AfterRoundState extends State<AfterRound> {
  bool _second = false;

  @override
  void didUpdateWidget(AfterRound oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.scenario.id != oldWidget.scenario.id ||
        widget.matched != oldWidget.matched) {
      _second = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final prompts = _prompts[widget.scenario.id];
    if (prompts == null) return const SizedBox.shrink();
    final first = widget.matched ? prompts.guessed : prompts.unexpected;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Paper(
      color: colors.primaryContainer,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.forum_outlined,
                size: 20,
                color: colors.onPrimaryContainer,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    context.tr('نكمّل كلام؟'),
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: colors.onPrimaryContainer,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Semantics(
            liveRegion: true,
            child: Text(
              _second ? prompts.next : first,
              key: const ValueKey('after-round-question'),
              style: theme.textTheme.bodyLarge?.copyWith(
                color: colors.onPrimaryContainer,
              ),
            ),
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton.icon(
              key: const ValueKey('after-round-toggle'),
              onPressed: () => setState(() => _second = !_second),
              icon: const Icon(Icons.swap_horiz_rounded, size: 20),
              label: Text(
                _second ? context.tr('السؤال الأول') : context.tr('سؤال تاني'),
              ),
              style: TextButton.styleFrom(
                foregroundColor: colors.onPrimaryContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
