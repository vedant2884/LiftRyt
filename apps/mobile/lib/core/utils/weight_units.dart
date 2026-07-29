/// The user's preferred display unit for every body-weight and lifted-
/// weight number in the app. Storage and the API are always kilograms —
/// canonical, unambiguous, and unaffected by a preference change; this
/// enum and its extension are the *only* place kg-to-lb math happens, so
/// every screen converts consistently or not at all.
enum WeightUnit {
  kg,
  lb;

  /// Maps the backend's `unit_preference` string (`'kg'`/`'lb'`) — falls
  /// back to kg for anything unrecognized, matching the backend's own
  /// column default rather than crashing on a future/unknown value.
  factory WeightUnit.fromApiValue(String value) =>
      value == 'lb' ? WeightUnit.lb : WeightUnit.kg;

  String get suffix => this == WeightUnit.kg ? 'kg' : 'lb';

  String get apiValue => this == WeightUnit.kg ? 'kg' : 'lb';
}

const double _kgPerLb = 0.45359237;

extension WeightUnitConversion on WeightUnit {
  /// Kilograms (canonical) → this unit, for display.
  double displayValue(double kg) => this == WeightUnit.kg ? kg : kg / _kgPerLb;

  /// This unit (as typed by the user) → kilograms, for storage/the API.
  double toKg(double displayValue) =>
      this == WeightUnit.kg ? displayValue : displayValue * _kgPerLb;

  /// e.g. `82.5 kg` or `181.9 lb`.
  String format(double kg, {int decimals = 1}) =>
      '${displayValue(kg).toStringAsFixed(decimals)} $suffix';
}
