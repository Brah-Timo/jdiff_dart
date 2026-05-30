// ignore_for_file: unnecessary_library_directive, document_ignores
/// Diff algorithm: computes the minimal patch to transform one JSON document
/// into another.
///
/// The algorithm produces a valid RFC 6902 patch that, when applied to
/// [source] via [PatchApplier], yields a document that deep-equals [target].
library;

import 'patch_operation.dart';

// ─────────────────────────────────────────────────────────────────────────────
// PatchDiffer
// ─────────────────────────────────────────────────────────────────────────────

/// Computes the diff between two JSON-compatible Dart objects.
///
/// The resulting [List<PatchOperation>] is:
/// - **Correct**: applying the patch to [source] produces [target].
/// - **Minimal for objects**: only changed / added / removed keys emit ops.
/// - **Stable for primitives**: unequal scalars emit a single `replace`.
/// - **Element-wise for arrays**: each changed position emits a `replace`;
///   extra target elements are appended via `add /-`; extra source elements
///   are removed from the back (high-index first to preserve indices).
///
/// ## Usage
/// ```dart
/// const differ = PatchDiffer();
///
/// final ops = differ.diff(
///   {'a': 1, 'b': 2},
///   {'a': 99, 'c': 3},
/// );
/// // ops = [
/// //   ReplaceOperation(path: '/a', value: 99),
/// //   RemoveOperation(path: '/b'),
/// //   AddOperation(path: '/c', value: 3),
/// // ]
/// ```
final class PatchDiffer {
  /// Creates a const [PatchDiffer] — safe to reuse across calls.
  const PatchDiffer();

  // ── Public API ────────────────────────────────────────────────────────────

  /// Returns the list of [PatchOperation]s needed to transform [source]
  /// into [target].
  ///
  /// If [source] and [target] are deeply equal, an empty list is returned.
  List<PatchOperation> diff(Object? source, Object? target) {
    final ops = <PatchOperation>[];
    _diffValues(source, target, '', ops);
    return List<PatchOperation>.unmodifiable(ops);
  }

  // ── Core recursive dispatcher ─────────────────────────────────────────────

  void _diffValues(
    Object? src,
    Object? tgt,
    String path,
    List<PatchOperation> ops,
  ) {
    // Fast-path: deeply equal — nothing to do.
    if (_deepEquals(src, tgt)) return;

    // Both maps → recurse key-by-key.
    // Accept both Map<String, dynamic> and Map<dynamic, dynamic> (e.g. {}).
    if (src is Map && tgt is Map) {
      _diffMaps(
        src.cast<String, dynamic>(),
        tgt.cast<String, dynamic>(),
        path,
        ops,
      );
      return;
    }

    // Both lists → element-wise diff.
    if (src is List && tgt is List) {
      _diffArrays(src, tgt, path, ops);
      return;
    }

    // Type changed, or scalars with different values → replace.
    ops.add(ReplaceOperation(path: path, value: tgt));
  }

  // ── Object / Map diffing ──────────────────────────────────────────────────

  void _diffMaps(
    Map<String, dynamic> src,
    Map<String, dynamic> tgt,
    String path,
    List<PatchOperation> ops,
  ) {
    // 1. Keys present in source but absent in target → remove.
    //    Collect removals first so we don't mess up pointer indices as we go.
    for (final key in src.keys) {
      if (!tgt.containsKey(key)) {
        ops.add(RemoveOperation(path: '$path/${_escapeToken(key)}'));
      }
    }

    // 2. Keys in target — either new (add) or changed (recurse).
    for (final key in tgt.keys) {
      final childPath = '$path/${_escapeToken(key)}';
      if (!src.containsKey(key)) {
        // New key.
        ops.add(AddOperation(path: childPath, value: tgt[key]));
      } else {
        // Existing key — compare recursively.
        _diffValues(src[key], tgt[key], childPath, ops);
      }
    }
  }

  // ── Array diffing ─────────────────────────────────────────────────────────

  /// Element-wise array diff strategy.
  ///
  /// ### Algorithm
  /// 1. For each index `i` in `0 ..< min(src.length, tgt.length)`:
  ///    - Recursively diff `src[i]` vs `tgt[i]` at path `$path/$i`.
  ///      (This produces `replace` ops for changed scalars, or deeper diffs
  ///      for nested objects/arrays.)
  /// 2. If `tgt` is longer, append extra target elements via `add /-`.
  /// 3. If `src` is longer, remove extra source elements from the **back**
  ///    first (highest index first) to preserve validity of earlier indices.
  ///
  /// ### Correctness guarantee
  /// Applying the produced ops to [src] always yields a document that
  /// deep-equals [tgt].
  void _diffArrays(
    List<dynamic> src,
    List<dynamic> tgt,
    String path,
    List<PatchOperation> ops,
  ) {
    final commonLen = src.length < tgt.length ? src.length : tgt.length;

    // Step 1: diff common prefix element-by-element.
    for (var i = 0; i < commonLen; i++) {
      _diffValues(src[i], tgt[i], '$path/$i', ops);
    }

    // Step 2: append extra target elements.
    for (var i = commonLen; i < tgt.length; i++) {
      ops.add(AddOperation(path: '$path/-', value: tgt[i]));
    }

    // Step 3: remove extra source elements (back-to-front to keep indices
    // valid as elements are removed).
    for (var i = src.length - 1; i >= tgt.length; i--) {
      ops.add(RemoveOperation(path: '$path/$i'));
    }
  }

  // ── Utilities ─────────────────────────────────────────────────────────────

  /// Escapes a map key for use as a JSON Pointer reference token (RFC 6901).
  ///
  /// `~` → `~0`  (must be done first)
  /// `/` → `~1`
  String _escapeToken(String key) =>
      key.replaceAll('~', '~0').replaceAll('/', '~1');

  // ─────────────────────────────────────────────────────────────────────────
  // Deep equality
  // ─────────────────────────────────────────────────────────────────────────

  bool _deepEquals(Object? a, Object? b) {
    if (identical(a, b)) return true;
    if (a == b) return true;

    // Accept any Map variant (Map<String,dynamic> or Map<dynamic,dynamic>).
    if (a is Map && b is Map) {
      if (a.length != b.length) return false;
      for (final key in a.keys) {
        if (!b.containsKey(key) || !_deepEquals(a[key], b[key])) return false;
      }
      return true;
    }

    if (a is List && b is List) {
      if (a.length != b.length) return false;
      for (var i = 0; i < a.length; i++) {
        if (!_deepEquals(a[i], b[i])) return false;
      }
      return true;
    }

    return false;
  }
}
