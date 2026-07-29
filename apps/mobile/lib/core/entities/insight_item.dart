import 'package:flutter/foundation.dart';

/// One sentence of analytics narrative — shared by the Insights tab's
/// "story" and the Exercise Detail "intelligence" strip, since both are
/// the same kind of thing: a plain, descriptive claim backed by a real
/// number, never a chart-less assertion. Lives in `core/` (not either
/// feature) because both `features/insights` and `features/exercises`
/// need it and neither should depend on the other.
@immutable
class InsightItem {
  const InsightItem({required this.type, required this.message});

  final String type; // "positive" | "warning" | "neutral"
  final String message;
}
