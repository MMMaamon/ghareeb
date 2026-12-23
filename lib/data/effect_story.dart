import '../impact/impact.dart';

/// Public notes and private reactions share a vocabulary only. A public
/// note must be a deliberately published reply with a distinct wire value.
extension PublicEffect on ImpactKind {
  String get publicWire => switch (this) {
    ImpactKind.understood => 'effectUnderstood',
    ImpactKind.perspective => 'effectPerspective',
    ImpactKind.laughter => 'effectLaughter',
    ImpactKind.support => 'effectSupport',
    ImpactKind.relief => 'effectRelief',
  };

  static final _values = {for (final k in ImpactKind.values) k.publicWire: k};
  static ImpactKind? parse(Object? raw) => _values[raw];
}
