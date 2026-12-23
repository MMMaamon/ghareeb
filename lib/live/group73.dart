part of 'network.dart';

// Public keys stay pinned for this sign-in across room changes and navigation.
// A new sign-in creates new session keys and drops the previous in-memory pins.
final _groupPins73 = Expando<Map<String, String>>();
final _public73 = RegExp(r'^04[0-9a-f]{128}$');

class _GroupKeys73 {
  const _GroupKeys73(
    this.identity,
    this.viewer,
    this.room,
    this.epoch,
    this.keys,
  );
  final _SessionKeys identity;
  final String viewer, room, epoch;
  final Map<String, String> keys;

  static _GroupKeys73? read(
    LiveController controller,
    Json room,
    String viewer,
  ) {
    final identity = controller._keys;
    final id = room['id'];
    final epoch = room['epoch'];
    final members = room['members'];
    if (identity == null ||
        id is! String ||
        !_uuid.hasMatch(id) ||
        epoch is! String ||
        !_uuid.hasMatch(epoch) ||
        members is! List ||
        members.isEmpty ||
        members.length > 81 ||
        members.toSet().length != members.length ||
        !members.contains(viewer) ||
        room['invited'] != false) {
      return null;
    }
    final rows = room['keys'];
    if (rows is! List || rows.length != members.length) return null;
    final pins = _groupPins73[identity] ??= <String, String>{};
    final keys = <String, String>{};
    for (final row in rows) {
      if (row is! Json) return null;
      final member = row['member'], pub = row['pub'];
      if (member is! String ||
          !_uuid.hasMatch(member) ||
          !members.contains(member) ||
          pub is! String ||
          !_public73.hasMatch(pub) ||
          keys.containsKey(member) ||
          keys.containsValue(pub) ||
          (pins[member] != null && pins[member] != pub)) {
        return null;
      }
      keys[member] = pub;
    }
    if (keys[viewer] != identity.envelope['pub']) return null;
    pins.addAll(keys);
    return _GroupKeys73(identity, viewer, id, epoch, keys);
  }

  bool same(_GroupKeys73? other) =>
      other != null &&
      identical(identity, other.identity) &&
      viewer == other.viewer &&
      room == other.room &&
      epoch == other.epoch &&
      keys.length == other.keys.length &&
      keys.entries.every((e) => other.keys[e.key] == e.value);

  Future<Json> seal(
    LiveController controller,
    String id,
    String body,
    String? reply,
  ) async {
    final fields = <String, dynamic>{
      'room': room,
      'epoch': epoch,
      'id': id,
      if (reply != null) 'reply': reply,
    };
    final boxes = <Json>[];
    final audience = keys.entries.toList();
    // Bound simultaneous WebCrypto work for larger pre-existing rooms.
    for (var i = 0; i < audience.length; i += 6) {
      if (!identical(controller._keys, identity)) {
        throw const CommunityError('gh_session');
      }
      boxes.addAll(
        await Future.wait(
          audience.skip(i).take(6).map((entry) async {
            final result = await controller.crypt({
              ...fields,
              'op': 'sealGroup',
              'sender': viewer,
              'recipient': entry.key,
              'peer': entry.value,
              'body': body,
            });
            if (result['box'] is! String) {
              throw const CommunityError('gh_vault');
            }
            return <String, dynamic>{'member': entry.key, 'box': result['box']};
          }),
        ),
      );
    }
    // Build a new transport object instead of removing fields from the draft.
    return {'action': 'send', ...fields, 'boxes': boxes};
  }
}

class _Opened73 {
  _Opened73(this.input);
  final Json input;
  String? text;
  bool pending = true;
}

// This cache belongs exclusively to the visible route. A stamp includes all
// authenticated fields, not just the message ID. Old results can never
// populate a replacement row, a different audience or another user's screen.
class _GroupWindow73 {
  _GroupKeys73? _keys;
  Map<String, _Opened73> _current = {};
  void clear() {
    _current.clear();
    _keys = null;
  }

  List<Json> project(
    LiveController controller,
    _GroupKeys73? keys,
    List<Json> lines,
    VoidCallback changed,
  ) {
    if (keys == null || !keys.same(_keys)) clear();
    _keys = keys;
    final result = <Json>[];
    final next = <String, _Opened73>{};
    final waiting = <MapEntry<String, _Opened73>>[];
    // Start with the most recent rows, which are at the bottom of the page.
    for (final line in lines.reversed) {
      if (line['legacy'] == true &&
          line['body'] is String &&
          !line.containsKey('box') &&
          !line.containsKey('epoch')) {
        result.add(line);
        continue;
      }
      _Opened73? item;
      if (keys != null &&
          line['box'] is String &&
          !line.containsKey('body') &&
          line['legacy'] != true &&
          keys.keys.containsKey(line['actor'])) {
        final input = <String, dynamic>{
          'op': 'openGroup',
          'peer': keys.keys[line['actor']],
          'room': keys.room,
          'epoch': line['epoch'],
          'id': line['id'],
          'sender': line['actor'],
          'recipient': keys.viewer,
          'reply': line['reply'],
          'box': line['box'],
        };
        final stamp = jsonEncode(input);
        item = _current[stamp] ?? _Opened73(input);
        next[stamp] = item;
        if (!_current.containsKey(stamp)) waiting.add(MapEntry(stamp, item));
      }
      result.add({
        ...line,
        'legacy': false,
        'locked': item?.text == null,
        'body':
            item?.text ??
            (item?.pending == true ? '…' : tr('تعذّر فتح الرسالة المشفّرة.')),
      });
    }
    _current = next;
    if (waiting.isNotEmpty) unawaited(_open(controller, waiting, changed));
    return result.reversed.toList();
  }

  Future<void> _open(
    LiveController controller,
    List<MapEntry<String, _Opened73>> jobs,
    VoidCallback changed,
  ) async {
    for (var i = 0; i < jobs.length; i += 8) {
      final batch = jobs
          .skip(i)
          .take(8)
          .where((e) => identical(_current[e.key], e.value))
          .toList();
      if (batch.isEmpty) continue;
      await Future.wait(
        batch.map((e) async {
          final item = e.value;
          try {
            final opened = await controller.crypt(item.input);
            item.text = opened['body'] as String;
          } on Object {
            // Never substitute an unauthenticated body, including in a quote.
            item.text = null;
          } finally {
            item.pending = false;
          }
        }),
      );
      if (batch.any((e) => identical(_current[e.key], e.value))) changed();
    }
  }
}

Future<void> _groupPrivacy73(
  BuildContext context,
  WidgetRef ref,
  _GroupKeys73? keys,
  Map<String, Member> people,
) async {
  final id = await showPageSheet<String>(
    context: context,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (sheet) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
        children: [
          Text(sheet.tr('خصوصية'), style: Theme.of(sheet).textTheme.titleLarge),
          const SizedBox(height: 10),
          Text(
            sheet.tr(
              'رسائل المجموعة الجديدة مشفّرة من طرف لطرف. اسم المجموعة وقائمة الأعضاء والمشاركات المحددة مش مشفّرين. لو حد بلّغ عن رسالة، يقدر يفتحها للإدارة ومعاها لحد ٢٠ رسالة قبلها.',
            ),
          ),
          if (keys != null && keys.keys.length > 1) ...[
            const Divider(height: 24),
            Text(
              sheet.tr('بصمة المحادثة'),
              style: Theme.of(sheet).textTheme.titleMedium,
            ),
            Text(
              sheet.tr(
                'قارنوا البصمة دي من خلال وسيلة تانية موثوقة. لو اختلفت، وقفوا المحادثة.',
              ),
            ),
            for (final member in keys.keys.keys)
              if (member != keys.viewer)
                if (people[member] case final person?)
                  ListTile(
                    leading: PersonaAvatar(index: person.avatar, size: 36),
                    title: Text(person.name),
                    trailing: const Icon(Icons.fingerprint),
                    onTap: () => closePage(sheet, member),
                  ),
          ],
        ],
      ),
    ),
  );
  if (!context.mounted || id == null || keys == null || !canOpenPage(context)) {
    return;
  }
  final controller = ref.read(liveProvider.notifier);
  if (!identical(controller._keys, keys.identity)) return;
  try {
    final proof = await controller.crypt({
      'op': 'fingerprint',
      'peer': keys.keys[id],
    });
    if (!context.mounted || !identical(controller._keys, keys.identity)) return;
    await showPageDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: Text(people[id]!.name),
        content: SelectableText(
          proof['fingerprint'] as String,
          textDirection: TextDirection.ltr,
          style: const TextStyle(fontFamily: 'monospace', height: 1.6),
        ),
        actions: [
          TextButton(
            onPressed: () => closePage(dialog),
            child: Text(dialog.tr('إغلاق')),
          ),
        ],
      ),
    );
  } on Object {
    if (context.mounted) {
      notice(context, context.tr('تعذّر تأمين المحادثة. سجّل الدخول من جديد.'));
    }
  }
}
