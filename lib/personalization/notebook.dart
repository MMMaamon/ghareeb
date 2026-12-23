part of 'private_space.dart';

const _maxNotes = 30;
const _maxLength = 280;
typedef _Note = ({DateTime created, String text});

List<_Note> _readNotes(Object? raw) {
  if (raw == null) return const [];
  if (raw is! String) throw const FormatException();
  final data = jsonDecode(raw);
  if (data is! List || data.length > _maxNotes) throw const FormatException();
  return data
      .map((item) {
        if (item case {'text': String text, 'created': String created}) {
          final stamp = DateTime.tryParse(created);
          if (stamp != null &&
              text.trim().isNotEmpty &&
              text.runes.length <= _maxLength) {
            return (text: text, created: stamp);
          }
        }
        throw const FormatException();
      })
      .toList(growable: false);
}

class _Notebook extends StatefulWidget {
  const _Notebook(this.repo);
  final DemoRepository repo;
  @override
  State<_Notebook> createState() => _NotebookState();
}

class _NotebookState extends State<_Notebook> {
  final input = TextEditingController();
  Object? revision;
  List<_Note>? notes;
  bool busy = false;
  String? error;

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  void open() {
    setState(() {
      revision = widget.repo.prefs.get(DemoShelf.notebook.key);
      try {
        notes = _readNotes(revision);
      } on FormatException {
        error = tr('تعذّر فتح الدفتر. احتفظنا بالنسخة الموجودة من غير تغيير.');
      }
    });
  }

  Future<void> apply(List<_Note> next, {bool adding = false}) async {
    if (busy || next.length > _maxNotes) return;
    setState(() {
      busy = true;
      error = null;
    });
    final raw = next.isEmpty
        ? null
        : jsonEncode([
            for (final item in next)
              {
                'text': item.text,
                'created': item.created.toUtc().toIso8601String(),
              },
          ]);
    try {
      await widget.repo.saveShelf(DemoShelf.notebook, revision, raw);
      if (!mounted) return;
      revision = raw;
      notes = next;
      if (adding) {
        input.clear();
        FocusScope.of(context).unfocus();
      }
    } catch (e) {
      error = _storageError(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<bool> confirm(String title, String action) async =>
      await showPageDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          scrollable: true,
          title: Text(title),
          actions: [
            TextButton(
              onPressed: () => closePage(context, false),
              child: Text(tr('إلغاء')),
            ),
            FilledButton(
              onPressed: () => closePage(context, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _leave() async {
    if (busy || !canOpenPage(context)) return;
    // The editing controller may be ahead of the last frame when Back arrives.
    final draft = input.text;
    if (draft.trim().isNotEmpty &&
        !await confirm(
          tr('تخرج من غير حفظ الملاحظة؟'),
          tr('خروج من غير حفظ'),
        )) {
      return;
    }
    if (mounted && !busy && draft == input.text) closePage(context);
  }

  Future<void> remove(int index) async {
    if (!await confirm(tr('تمسح الملاحظة دي نهائيًا؟'), tr('مسح الملاحظة')) ||
        !mounted) {
      return;
    }
    await apply([...notes!]..removeAt(index));
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final content = notes;
    final text = input.text.trim();
    final length = input.text.runes.length;
    final loc = MaterialLocalizations.of(context);
    return PopScope<void>(
      canPop: content == null,
      onPopInvokedWithResult: (didPop, _) async {
        if (!didPop) await _leave();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(context.tr('دفتري')),
          automaticallyImplyLeading: !busy,
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 540),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 14,
                  children: [
                    Paper(
                      color: c.primaryContainer,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 8,
                        children: [
                          Icon(
                            Icons.menu_book_rounded,
                            color: c.onPrimaryContainer,
                          ),
                          Text(
                            context.tr(
                              'ملاحظاتك مش بتتنشر. بتتحفظ هنا بس من غير تشفير، وأي حد بيفتح التجربة على الجهاز يقدر يقراها. بلاش تكتب معلومات حساسة.',
                            ),
                            style: TextStyle(
                              color: c.onPrimaryContainer,
                              height: 1.65,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (error != null)
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          error!,
                          style: TextStyle(color: c.error, height: 1.6),
                        ),
                      ),
                    if (content == null)
                      FilledButton(
                        onPressed: open,
                        child: Text(context.tr('افتح دفتري')),
                      )
                    else ...[
                      if (content.length < _maxNotes) ...[
                        TextField(
                          key: const ValueKey('note-body'),
                          controller: input,
                          minLines: 3,
                          maxLines: 7,
                          maxLength: _maxLength,
                          onChanged: (_) => setState(() {}),
                          autocorrect: false,
                          enableSuggestions: false,
                          enableIMEPersonalizedLearning: false,
                          enabled: !busy,
                          decoration: InputDecoration(
                            labelText: context.tr('ملاحظة جديدة'),
                            hintText: context.tr('إيه اللي اتعلمته النهارده؟'),
                            hintMaxLines: 3,
                            counterText:
                                '${loc.formatDecimal(length)} / ${loc.formatDecimal(_maxLength)}',
                            errorText: length > _maxLength
                                ? context.tr('اختصر الملاحظة شوية.')
                                : null,
                          ),
                        ),
                        FilledButton.icon(
                          onPressed: busy || text.isEmpty || length > _maxLength
                              ? null
                              : () => apply([
                                  (created: DateTime.now(), text: text),
                                  ...content,
                                ], adding: true),
                          icon: const Icon(Icons.add),
                          label: Text(context.tr('حفظ الملاحظة')),
                        ),
                      ] else
                        Text(
                          context.tr(
                            'وصلت لـ ٣٠ ملاحظة. امسح واحدة عشان تضيف ملاحظة جديدة.',
                          ),
                        ),
                      if (content.isNotEmpty) const Divider(),
                      for (final (index, note) in content.indexed)
                        Paper(
                          padding: const EdgeInsetsDirectional.fromSTEB(
                            16,
                            8,
                            12,
                            16,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            spacing: 6,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      loc.formatFullDate(
                                        note.created.toLocal(),
                                      ),
                                      style: TextStyle(
                                        color: c.onSurfaceVariant,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: context.tr('مسح الملاحظة'),
                                    onPressed: busy
                                        ? null
                                        : () => remove(index),
                                    icon: Icon(
                                      Icons.delete_outline_rounded,
                                      color: c.error,
                                      size: 22,
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                note.text,
                                style: const TextStyle(
                                  fontSize: 16,
                                  height: 1.7,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
