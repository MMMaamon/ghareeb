import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../appeals/entry.dart';
import '../data/models.dart';
import '../data/repository.dart' show CommunityRepository;
import '../discovery/consent.dart';
import '../field/field.dart';
import '../field/state.dart';
import '../ghareeb_app.dart';
import '../identity/avatar.dart';
import '../impact/history.dart';
import '../impact/impact_summary.dart';
import '../l10n/language_picker.dart';
import '../l10n/messages.dart';
import '../live/entry.dart';
import '../navigation/page_actions.dart';
import '../pair/pair.dart';
import '../personalization/private_space.dart';
import '../privacy/device_data.dart';
import '../privacy/session_mode.dart';
import '../relay/relay.dart';
import '../scenarios/journal.dart';
import '../sharing/quick_round.dart';
import '../styles/appearance.dart';
import '../styles/brand.dart';
import '../topics/topics.dart';
import 'actions.dart';
import 'compose.dart';
import 'drafts.dart';
import 'encounter_reader.dart';
import 'encounters.dart';
import 'entry_card.dart';
import 'following.dart';
import 'my_drafts.dart';
import 'navigation.dart';
import 'post_artwork.dart';
import 'reading_body.dart';
import 'search.dart' show contributionMatcher;
import 'state.dart';

part 'profile_activity.dart';
part 'profile_history.dart';

class Rules extends StatelessWidget {
  const Rules({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Paper(
      padding: const EdgeInsets.all(17),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              context.tr('قواعد غريب'),
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
          ),
          for (final (icon, rule) in [
            (Icons.forum_outlined, context.tr('ناقش الفكرة باحترام.')),
            (
              Icons.lock_outline_rounded,
              context.tr('متشاركش أسماء حقيقية أو بيانات تواصل.'),
            ),
            (
              Icons.outlined_flag_rounded,
              context.tr('بلّغ عن الإساءة من قائمة المشاركة.'),
            ),
          ])
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Icon(icon, color: c.primary, size: 18),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      rule,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.62,
                        color: c.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 14),
          const Divider(),
          const SizedBox(height: 12),
          Text(
            context.tr('أول أسبوع متاح ٣ منشورات و١٠ ردود كل ٢٤ ساعة.'),
            style: TextStyle(
              fontSize: 14,
              height: 1.6,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class ProfilePage extends ConsumerStatefulWidget {
  const ProfilePage({super.key});

  @override
  ConsumerState<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends ConsumerState<ProfilePage> {
  final privacy = GlobalKey();

  void revealPrivacy() {
    final section = privacy.currentContext;
    if (section == null) return;
    Scrollable.ensureVisible(
      section,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final board = ref.watch(communityProvider).value;
    final me = board?.me;
    if (board == null || me == null) return const SizedBox.shrink();
    final drafts = ref.watch(draftsProvider.select((all) => all.isNotEmpty));
    final demo = ref.watch(repositoryProvider).demo;
    final activity = _ProfileActivity(
      key: ValueKey(me.id),
      me: me,
      board: board,
      onPrivacy: revealPrivacy,
    );
    final main = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        activity,
        if (drafts) const MyDrafts(),
        if (board.journal != null && demo) const JournalPanel(),
        if (board.scenario != null) const ImpactSummary(),
        if (demo) _Shortcuts(showHistory: board.scenario != null),
      ],
    );
    final controls = Column(
      key: privacy,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        const LanguageButton(),
        if (board.scenario != null) const DiscoveryPanel(),
        _PrivacyCard(blocked: board.blocked),
        const Rules(),
      ],
    );
    return LayoutBuilder(
      builder: (_, bounds) {
        final wide =
            bounds.maxWidth >= 760 &&
            MediaQuery.textScalerOf(context).scale(16) <= 20;
        return ListView(
          key: const ValueKey('profile-list'),
          primary: false,
          padding: const EdgeInsets.only(top: 14, bottom: 32),
          children: [
            if (wide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: main),
                  const SizedBox(width: 18),
                  Expanded(flex: 2, child: controls),
                ],
              )
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [main, controls],
              ),
          ],
        );
      },
    );
  }
}

/// Preserve the independent entry points, with a single visual treatment
/// instead of a series of full-width outlined actions below each post list.
class _Shortcuts extends StatelessWidget {
  const _Shortcuts({required this.showHistory});
  final bool showHistory;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final items = [
      if (showHistory) const ImpactHistoryButton(),
      if (quickRoundEnabled) const QuickRoundButton(),
      if (pairEnabled) const PairButton(),
      if (relayEnabled) const ReceiveCardButton(),
      if (liveEnabled) const LiveJoin(),
    ];
    if (items.isEmpty) return const SizedBox.shrink();
    const minimum = Size(48, 50);
    const inset = EdgeInsets.symmetric(horizontal: 14, vertical: 8);
    return Paper(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: OutlinedButtonTheme(
        data: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            minimumSize: minimum,
            alignment: AlignmentDirectional.centerStart,
            padding: inset,
            side: BorderSide.none,
            foregroundColor: c.onSurface,
            iconColor: c.primary,
          ),
        ),
        child: TextButtonTheme(
          data: TextButtonThemeData(
            style: TextButton.styleFrom(
              minimumSize: minimum,
              alignment: AlignmentDirectional.centerStart,
              padding: inset,
              foregroundColor: c.onSurface,
              iconColor: c.primary,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, item) in items.indexed) ...[
                if (index > 0 && item is! LiveJoin)
                  const Divider(indent: 14, endIndent: 14),
                item,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PrivacyCard extends ConsumerWidget {
  const _PrivacyCard({required this.blocked});
  final List<Member> blocked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final demo = ref.watch(repositoryProvider).demo;
    final c = Theme.of(context).colorScheme;
    return Paper(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.shield_outlined, color: c.primary, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    context.tr('الخصوصية والحظر'),
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            ref.watch(temporarySessionProvider)
                ? context.tr(
                    'اختياراتك وكتاباتك مؤقتة، وبتتمسح لما تنهي الجلسة أو تعيد التحميل. محدّش بيراجع البلاغات هنا.',
                  )
                : demo
                ? context.tr(
                    'دي تجربة محلية. الشخصية والكتابات والبلاغات محفوظة على الجهاز ده فقط. محدّش بيراجع البلاغات هنا.',
                  )
                : context.tr(
                    'رقمك مش ظاهر للأعضاء. اسمك وصورتك ثابتين. المشاركات متاحة لأعضاء غريب.',
                  ),
            style: TextStyle(height: 1.65, color: c.onSurfaceVariant),
          ),
          const SizedBox(height: 14),
          const Divider(),
          const SizedBox(height: 12),
          if (blocked.isEmpty)
            Text(
              context.tr('مفيش شخصيات محظورة حاليًا.'),
              style: TextStyle(height: 1.6, fontSize: 14),
            ),
          for (final person in blocked)
            Row(
              children: [
                PersonaAvatar(index: person.avatar, size: 34),
                const SizedBox(width: 8),
                Expanded(child: Text(person.name)),
                Flexible(
                  child: TextButton(
                    onPressed: () =>
                        changeBlock(context, ref, person, block: false),
                    child: Text(
                      context.tr('إلغاء الحظر'),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            ),
          if (demo) const DeviceDataButton(),
          if (demo)
            SessionButton(
              hasFieldNotes: ref.watch(
                fieldProvider.select((sheet) => !sheet.isEmpty),
              ),
            ),
          if (demo) const FieldButton(),
          if (!demo) const AppealEntry(),
          if (!demo) const LogoutButton(),
        ],
      ),
    );
  }
}
