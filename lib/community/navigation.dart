import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/topic_ids.dart';
import 'state.dart';

enum CommunityTab {
  home,
  saved,
  profile,
  review;

  bool get supportsSearch => this == home || this == saved;
}

/// A tab can temporarily cover the feed. Keep its scope until the user
/// returns, without pushing tab selections onto the route stack.
class TabSelection {
  const TabSelection({
    this.tab = CommunityTab.home,
    this.homeEpoch = 0,
    this.topic,
    this.following = false,
  }) : assert(!following || topic == null);

  final CommunityTab tab;
  final int homeEpoch;
  final String? topic;
  final bool following;

  int get current => tab.index;
  bool get scoped => topic != null || following;
  bool get atRoot => tab == CommunityTab.home && !scoped;

  TabSelection withTab(CommunityTab next) => TabSelection(
    tab: next,
    homeEpoch: homeEpoch,
    topic: topic,
    following: following,
  );
}

final navigationProvider = NotifierProvider<TabNavigation, TabSelection>(
  TabNavigation.new,
);

class TabNavigation extends Notifier<TabSelection> {
  @override
  TabSelection build() {
    // Never carry a previous person's location or moderation tab into
    // a different session. Ordinary board updates retain the position.
    ref.watch(repositoryProvider);
    ref.watch(
      communityProvider.select((s) => (s.value?.me?.id, s.value?.moderator)),
    );
    return const TabSelection();
  }

  void select(CommunityTab tab) {
    if (tab == CommunityTab.review &&
        ref.read(communityProvider).value?.moderator != true) {
      return;
    }
    if (tab == CommunityTab.home) {
      if (state.tab == CommunityTab.home) {
        resetHome();
      } else {
        back();
      }
    } else if (state.tab != tab) {
      state = state.withTab(tab);
    }
  }

  /// A single Back closes a secondary tab OR a community, never both.
  void back() {
    if (state.atRoot) return;
    state = state.tab == CommunityTab.home
        ? TabSelection(homeEpoch: state.homeEpoch)
        : state.withTab(CommunityTab.home);
  }

  void showFeed({String? topic, bool following = false}) {
    if (topic != null && !topicIds.contains(topic)) return;
    state = TabSelection(
      homeEpoch: state.homeEpoch,
      topic: topic,
      following: topic == null && following,
    );
  }

  void resetHome() => state = TabSelection(homeEpoch: state.homeEpoch + 1);
}
