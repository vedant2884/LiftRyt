/// Hive only shallow-types what it hands back: `box.get(key)` returns the
/// outer container as `Map<dynamic, dynamic>`/`List<dynamic>`, and every
/// nested map or list inside it is *also* untyped, no matter how deeply
/// you cast the outer value. A single call to
/// `Map<String, dynamic>.from(raw as Map)` at the call site only fixes
/// that top level — the moment a model's `fromJson` casts a nested field
/// (e.g. `json['today_workout']`) to `Map<String, dynamic>?`, it throws,
/// because that nested map is still `Map<dynamic, dynamic>` at runtime.
///
/// This walks the whole structure once so every level ends up shaped
/// exactly like real `jsonDecode` output (`Map<String, dynamic>` and
/// `List<dynamic>` throughout), which is what every `fromJson` in this
/// app already assumes. Every `*LocalDataSource` that caches a JSON blob
/// should route it through here before handing it to `fromJson` — not
/// just re-cast the outer map.
dynamic normalizeHiveJson(dynamic value) {
  if (value is Map) {
    return value.map(
      (key, val) => MapEntry(key as String, normalizeHiveJson(val)),
    );
  }
  if (value is List) {
    return value.map(normalizeHiveJson).toList();
  }
  return value;
}
