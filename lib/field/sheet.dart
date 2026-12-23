import '../l10n/catalog.dart';

/// Fixed order also used by the offline Sessions.html worksheet. Never add
/// identity, dates, device data or free text to the portable code.
enum FieldTask {
  day('تأكيد الموقف', 'اختار موقف النهارده وورّينا هتتصرف إزاي.'),
  impact('إرسال تقدير', 'لو ردّ حد أثّر فيك، ورّينا إزاي تقدر تعبّر عن ده.'),
  match(
    'شرح الترشيح',
    'جرّب «شبهك» وقول لنا إيه اللي خلّى الشخصية دي تظهر لك.',
  ),
  demo('فهم المحاكاة', 'مين اللي كتب الردود اللي شفتها؟');

  const FieldTask(this._label, this._prompt);
  final String _label, _prompt;
  String get label => tr(_label);
  String get prompt => tr(_prompt);
}

enum Rating {
  unknown('-', 'لم تُجرّب'),
  success('y', 'نجح'),
  stuck('n', 'تعثّر');

  const Rating(this.token, this._label);
  final String token, _label;
  String get label => tr(_label);
}

enum Outcome { incomplete, repeated, met, missed }

typedef StepCount = ({int successful, int tried, int firstStuck});

/// Immutable session rows. The same parser handles input and the export
/// preview, so an invalid or incomplete code cannot overwrite a record.
class FieldSheet {
  const FieldSheet.empty()
    : _rows = const ['----', '----', '----', '----', '----'];
  const FieldSheet._(this._rows);
  static const sessions = 5;
  final List<String> _rows;
  static final _valid = RegExp(r'^GHR1:[yn-]{4}(:[yn-]{4}){4}$');

  static FieldSheet? parse(String input) {
    final code = input.trim();
    if (!_valid.hasMatch(code)) return null;
    return FieldSheet._(code.substring(5).split(':'));
  }

  String get code => 'GHR1:${_rows.join(':')}';
  int get completed => _rows.where((row) => !row.contains('-')).length;
  int get passed => _rows.where((row) => row == 'yyyy').length;
  bool get isEmpty => _rows.every((row) => row == '----');

  int scored(int session) =>
      _rows[session].split('').where((token) => token != '-').length;

  Rating read(int session, FieldTask task) => Rating.values.singleWhere(
    (item) => item.token == _rows[session][task.index],
  );

  FieldSheet mark(int session, FieldTask task, Rating rating) {
    final rows = [..._rows];
    rows[session] = rows[session].replaceRange(
      task.index,
      task.index + 1,
      rating.token,
    );
    return FieldSheet._(rows);
  }

  StepCount counts(FieldTask task) {
    var successful = 0, tried = 0, firstStuck = 0;
    final i = task.index;
    for (final row in _rows) {
      if (row[i] == '-') continue;
      tried++;
      if (row[i] == 'y') successful++;
      // A gap before the first recorded failure leaves its order unknown.
      if (row.indexOf('n') == i && !row.substring(0, i).contains('-')) {
        firstStuck++;
      }
    }
    return (successful: successful, tried: tried, firstStuck: firstStuck);
  }

  List<FieldTask> get repeated => [
    for (final task in FieldTask.values)
      if (_rows.where((row) => row[task.index] == 'n').length >= 2) task,
  ];

  Outcome get outcome {
    if (repeated.isNotEmpty) return Outcome.repeated;
    if (completed < sessions) return Outcome.incomplete;
    return passed >= 4 ? Outcome.met : Outcome.missed;
  }
}
