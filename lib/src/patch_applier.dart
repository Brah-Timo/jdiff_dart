// ignore_for_file: unnecessary_library_directive, document_ignores
/// The core engine that applies RFC 6902 patch operations to a JSON document.
///
/// Reference: https://datatracker.ietf.org/doc/html/rfc6902#section-5
library;

import 'exceptions.dart';
import 'json_pointer.dart';
import 'patch_operation.dart';

// ─────────────────────────────────────────────────────────────────────────────
// PatchApplier
// ─────────────────────────────────────────────────────────────────────────────

/// Applies a sequence of [PatchOperation]s to a JSON-compatible Dart document.
///
/// ## Atomicity (RFC 6902 §5)
/// The applier works on an **in-memory copy** of the document. If any
/// operation fails mid-way, the exception propagates and the original document
/// is left untouched. Only the fully-patched copy is returned on success.
///
/// ## Immutability
/// Every map and list along the modified path is shallow-copied before
/// mutation, so the input [document] is **never mutated in place**.
///
/// ## Usage
/// ```dart
/// const applier = PatchApplier();
///
/// final result = applier.apply(
///   {'a': 1, 'b': 2},
///   [
///     ReplaceOperation(path: '/a', value: 99),
///     AddOperation(path: '/c', value: 3),
///   ],
/// );
/// // {'a': 99, 'b': 2, 'c': 3}
/// ```
final class PatchApplier {
  /// Creates a const [PatchApplier] — safe to reuse across calls.
  const PatchApplier();

  // ── Public API ────────────────────────────────────────────────────────────

  /// Applies every operation in [operations] to [document] in order.
  ///
  /// Returns the patched document. The original is never mutated.
  ///
  /// Throws [JsonPatchException] (or a subtype) if any operation fails.
  Object? apply(Object? document, List<PatchOperation> operations) {
    var result = document;
    for (final op in operations) {
      result = _dispatch(result, op);
    }
    return result;
  }

  // ── Dispatch ──────────────────────────────────────────────────────────────

  Object? _dispatch(Object? doc, PatchOperation op) => switch (op) {
        AddOperation(:final path, :final value) =>
          _applyAdd(doc, path, value),
        RemoveOperation(:final path) =>
          _applyRemove(doc, path),
        ReplaceOperation(:final path, :final value) =>
          _applyReplace(doc, path, value),
        MoveOperation(:final from, :final path) =>
          _applyMove(doc, from, path),
        CopyOperation(:final from, :final path) =>
          _applyCopy(doc, from, path),
        TestOperation(:final path, :final value) =>
          _applyTest(doc, path, value),
      };

  // ─────────────────────────────────────────────────────────────────────────
  // add (RFC 6902 §4.1)
  // ─────────────────────────────────────────────────────────────────────────

  Object? _applyAdd(Object? doc, String pathStr, Object? value) {
    final pointer = _parsePointer(pathStr, 'add');

    // Adding to root replaces the whole document.
    if (pointer.isRoot) return value;

    final parent = pointer.parent;
    final token = pointer.lastToken;
    final Object? parentNode;

    try {
      parentNode = parent.get(doc);
    } on JsonPointerException catch (e) {
      throw JsonPatchException(
        'add: parent path does not exist — ${e.message}',
        operation: 'add',
        path: pathStr,
      );
    }

    if (parentNode is Map) {
      // Objects: add creates or updates the key.
      final updated = Map<String, dynamic>.of(parentNode.cast<String, dynamic>())..[token] = value;
      return _setParent(doc, parent, updated);
    }

    if (parentNode is List<dynamic>) {
      final copy = List<dynamic>.of(parentNode);
      if (token == '-') {
        copy.add(value);
      } else {
        final idx = _parseInsertIndex(token, copy.length, pathStr, 'add');
        copy.insert(idx, value);
      }
      return _setParent(doc, parent, copy);
    }

    throw JsonPatchException(
      'add: parent at "$pathStr" is a ${parentNode.runtimeType}, '
      'but only objects and arrays support children.',
      operation: 'add',
      path: pathStr,
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // remove (RFC 6902 §4.2)
  // ─────────────────────────────────────────────────────────────────────────

  Object? _applyRemove(Object? doc, String pathStr) {
    final pointer = _parsePointer(pathStr, 'remove');

    if (pointer.isRoot) {
      throw JsonPatchException(
        'remove: cannot remove the document root.',
        operation: 'remove',
        path: pathStr,
      );
    }

    try {
      return pointer.remove(doc);
    } on JsonPointerException catch (e) {
      throw JsonPatchException(
        'remove: ${e.message}',
        operation: 'remove',
        path: pathStr,
      );
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // replace (RFC 6902 §4.3)
  // ─────────────────────────────────────────────────────────────────────────

  Object? _applyReplace(Object? doc, String pathStr, Object? value) {
    final pointer = _parsePointer(pathStr, 'replace');

    // Root replacement.
    if (pointer.isRoot) return value;

    // The target MUST exist (unlike add).
    _requireExists(doc, pointer, pathStr, 'replace');

    try {
      return pointer.set(doc, value);
    } on JsonPointerException catch (e) {
      throw JsonPatchException(
        'replace: ${e.message}',
        operation: 'replace',
        path: pathStr,
      );
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // move (RFC 6902 §4.4)
  // ─────────────────────────────────────────────────────────────────────────

  Object? _applyMove(Object? doc, String fromStr, String pathStr) {
    final fromPointer = _parsePointer(fromStr, 'move');
    final toPointer = _parsePointer(pathStr, 'move');

    // RFC 6902 §4.4: "path" must not be a proper descendant of "from".
    if (toPointer.isDescendantOf(fromPointer)) {
      throw JsonPatchConflictException(from: fromStr, path: pathStr);
    }

    // 1. Read the value at "from".
    final Object? value;
    try {
      value = fromPointer.get(doc);
    } on JsonPointerException catch (e) {
      throw JsonPatchException(
        'move: "from" location error — ${e.message}',
        operation: 'move',
        path: pathStr,
      );
    }

    // 2. Remove from "from".
    final afterRemove = _applyRemove(doc, fromStr);

    // 3. Add at "path".
    return _applyAdd(afterRemove, pathStr, value);
  }

  // ─────────────────────────────────────────────────────────────────────────
  // copy (RFC 6902 §4.5)
  // ─────────────────────────────────────────────────────────────────────────

  Object? _applyCopy(Object? doc, String fromStr, String pathStr) {
    final fromPointer = _parsePointer(fromStr, 'copy');

    final Object? value;
    try {
      value = fromPointer.get(doc);
    } on JsonPointerException catch (e) {
      throw JsonPatchException(
        'copy: "from" location error — ${e.message}',
        operation: 'copy',
        path: pathStr,
      );
    }

    // Deep-copy so the copy is independent of the original.
    return _applyAdd(doc, pathStr, _deepCopy(value));
  }

  // ─────────────────────────────────────────────────────────────────────────
  // test (RFC 6902 §4.6)
  // ─────────────────────────────────────────────────────────────────────────

  Object? _applyTest(Object? doc, String pathStr, Object? expected) {
    final pointer = _parsePointer(pathStr, 'test');

    final Object? actual;
    try {
      actual = pointer.get(doc);
    } on JsonPointerException catch (e) {
      throw JsonPatchException(
        'test: target does not exist — ${e.message}',
        operation: 'test',
        path: pathStr,
      );
    }

    if (!_deepEquals(actual, expected)) {
      throw JsonPatchTestFailedException(
        path: pathStr,
        expected: expected,
        actual: actual,
      );
    }

    // test never modifies the document.
    return doc;
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Private helpers
  // ─────────────────────────────────────────────────────────────────────────

  /// Parses a JSON Pointer string, wrapping parse errors as [JsonPatchException].
  JsonPointer _parsePointer(String pathStr, String opName) {
    try {
      return JsonPointer.parse(pathStr);
    } on JsonPointerException catch (e) {
      throw JsonPatchException(
        '$opName: invalid path — ${e.message}',
        operation: opName,
        path: pathStr,
      );
    }
  }

  /// Ensures [pointer] resolves in [doc]; throws [JsonPatchException] if not.
  void _requireExists(
    Object? doc,
    JsonPointer pointer,
    String pathStr,
    String opName,
  ) {
    try {
      pointer.get(doc);
    } on JsonPointerException catch (e) {
      throw JsonPatchException(
        '$opName: target does not exist — ${e.message}',
        operation: opName,
        path: pathStr,
      );
    }
  }

  /// Applies [value] at [parent] within [doc] — rebuilds the spine from root
  /// to parent.
  Object? _setParent(Object? doc, JsonPointer parent, Object? value) {
    if (parent.isRoot) return value;
    try {
      return parent.set(doc, value);
    } on JsonPointerException catch (e) {
      throw JsonPatchException('Internal error setting parent: ${e.message}');
    }
  }

  /// Parses an array insertion index (0 … length inclusive).
  int _parseInsertIndex(
    String token,
    int length,
    String pathStr,
    String opName,
  ) {
    // Reject leading zeros for indices > 0 (RFC 6901).
    if (token.length > 1 && token.startsWith('0')) {
      throw JsonPatchException(
        '$opName: array index "$token" has a leading zero.',
        operation: opName,
        path: pathStr,
      );
    }
    final index = int.tryParse(token);
    if (index == null || index < 0) {
      throw JsonPatchException(
        '$opName: "$token" is not a valid array index.',
        operation: opName,
        path: pathStr,
      );
    }
    if (index > length) {
      throw JsonPatchException(
        '$opName: array index $index exceeds array length $length.',
        operation: opName,
        path: pathStr,
      );
    }
    return index;
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Deep equality
  // ─────────────────────────────────────────────────────────────────────────

  bool _deepEquals(Object? a, Object? b) {
    if (identical(a, b)) return true;
    if (a == b) return true;

    if (a is Map && b is Map) {
      if (a.length != b.length) return false;
      for (final key in a.keys) {
        if (!b.containsKey(key) || !_deepEquals(a[key], b[key])) return false;
      }
      return true;
    }

    if (a is List<dynamic> && b is List<dynamic>) {
      if (a.length != b.length) return false;
      for (var i = 0; i < a.length; i++) {
        if (!_deepEquals(a[i], b[i])) return false;
      }
      return true;
    }

    return false;
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Deep copy
  // ─────────────────────────────────────────────────────────────────────────

  /// Returns a structurally independent deep copy of [value].
  ///
  /// Primitive Dart types (`String`, `num`, `bool`, `null`) are immutable and
  /// are returned as-is.  `Map` and `List` nodes are recursively copied so
  /// that no reference is shared between the copy and the original.
  Object? _deepCopy(Object? value) {
    if (value is Map) {
      return value.cast<String, dynamic>().map((k, v) => MapEntry(k, _deepCopy(v)));
    }
    if (value is List<dynamic>) {
      return value.map(_deepCopy).toList(growable: true);
    }
    // Primitives (String, num, bool, null) — immutable, safe to share.
    return value;
  }
}
