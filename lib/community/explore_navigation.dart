part of 'explore.dart';

enum _Section {
  all('الكل'),
  communities('مجتمعات'),
  questions('أسئلة'),
  stories('حكايات');

  const _Section(this._title);
  final String _title;
  String get title => tr(_title);
}

class _ExploreContent extends StatefulWidget {
  const _ExploreContent({
    super.key,
    required this.board,
    required this.followed,
    required this.onTopic,
    required this.onManage,
  });

  final Community board;
  final Set<String> followed;
  final ValueChanged<String> onTopic;
  final VoidCallback onManage;

  @override
  State<_ExploreContent> createState() => _ExploreContentState();
}

class _ExploreContentState extends State<_ExploreContent>
    with SingleTickerProviderStateMixin {
  // Keep only offsets per section, never cache a member's visible entries.
  final positions = PageStorageBucket();
  late final tabs = TabController(length: _Section.values.length, vsync: this);

  @override
  void dispose() {
    tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: tabs,
    child: _SectionBar(controller: tabs),
    builder: (context, bar) => _content(_Section.values[tabs.index], bar!),
  );

  Widget _content(_Section section, Widget bar) {
    final compact = MediaQuery.sizeOf(context).width < 600;
    final inset = compact ? 14.0 : 28.0;
    final padding = EdgeInsets.fromLTRB(inset, 12, inset, 34);
    final byKind = section == _Section.questions || section == _Section.stories;
    return PopScope<Object?>(
      canPop: section == _Section.all,
      onPopInvokedWithResult: (popped, _) {
        if (popped || !mounted || tabs.index == _Section.all.index) return;
        tabs.index = _Section.all.index;
      },
      child: Column(
        children: [
          bar,
          Expanded(
            child: PageStorage(
              bucket: positions,
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: byKind ? 800 : 1140),
                  child: byKind
                      ? _SectionList(
                          board: widget.board,
                          questions: section == _Section.questions,
                          padding: padding,
                        )
                      : SingleChildScrollView(
                          key: PageStorageKey(section),
                          padding: padding,
                          child: section == _Section.all
                              ? _Overview(
                                  board: widget.board,
                                  communities: _communities(),
                                )
                              : _communities(),
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _communities() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _Heading(
        tr('المجتمعات'),
        action: TextButton.icon(
          key: const ValueKey('explore-manage'),
          onPressed: widget.onManage,
          icon: const Icon(Icons.tune_rounded, size: 20),
          label: Text(tr('إدارة')),
        ),
      ),
      const SizedBox(height: 8),
      _TopicGallery(
        counts: widget.board.topicCounts,
        followed: widget.followed,
        onTopic: widget.onTopic,
      ),
    ],
  );
}

class _SectionBar extends StatelessWidget {
  const _SectionBar({required this.controller});
  final TabController controller;

  @override
  Widget build(BuildContext context) {
    final scaled = MediaQuery.textScalerOf(context).scale(15);
    final scroll = MediaQuery.sizeOf(context).width < scaled * 21;
    final height = scaled * 1.7 + 12;
    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 650),
          child: TabBar(
            controller: controller,
            isScrollable: scroll,
            tabAlignment: scroll ? TabAlignment.start : TabAlignment.fill,
            dividerColor: Colors.transparent,
            labelStyle: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 15,
            ),
            unselectedLabelStyle: const TextStyle(
              fontWeight: FontWeight.w500,
              fontSize: 15,
            ),
            labelPadding: EdgeInsets.symmetric(horizontal: scroll ? 12 : 5),
            tabs: [
              for (final section in _Section.values)
                Tab(
                  key: ValueKey('explore-tab-${section.name}'),
                  height: height < 50 ? 50 : height,
                  text: section.title,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
