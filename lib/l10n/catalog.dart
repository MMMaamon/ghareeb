/// Arabic source strings are the fallback keys. Only app-owned copy goes
/// through this formatter. User text, IDs and stored values stay untouched.
class Messages {
  const Messages(this.code, this.translations);
  static const arabic = Messages('ar', {});
  final String code;
  final Map<String, String> translations;
  static final _slot = RegExp(r'\{(\d+)\}');

  String format(String source, [List<Object?> values = const []]) {
    final pattern = translations[source] ?? source;
    if (values.isEmpty) return pattern;
    // Substitute in one pass so a user-supplied "{1}" stays literal.
    return pattern.replaceAllMapped(_slot, (match) {
      final index = int.parse(match[1]!);
      return index < values.length ? '${values[index]}' : match[0]!;
    });
  }
}

// One display language per Flutter isolate. Immutable labels (enums, prompts,
// error messages) without a BuildContext follow the active MaterialApp.
Messages _display = Messages.arabic;
Messages get displayMessages => _display;
void activateMessages(Messages messages) => _display = messages;
String tr(String source, [List<Object?> values = const []]) =>
    _display.format(source, values);

/// Build static menus lazily, retaining only the current locale's copy.
class LocalizedMenu<T> {
  LocalizedMenu(this._create);
  final T Function() _create;
  Messages? _language;
  late T _value;
  T get value {
    if (!identical(_language, _display)) {
      _value = _create();
      _language = _display;
    }
    return _value;
  }
}
