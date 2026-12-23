import '../l10n/catalog.dart';

/// Authored public turns in a local discussion. A follow-up carries no
/// implied agreement and a split records only its writer's perspective.
enum Ground {
  split('groundSplit', 'نتفق ونختلف'),
  follow('groundFollow', 'بعد ما سمعتك');

  const Ground(this.wire, this._label);
  final String wire, _label;
  String get label => tr(_label);
  static Ground? parse(Object? raw) => switch (raw) {
    'groundSplit' => split,
    'groundFollow' => follow,
    _ => null,
  };
}
