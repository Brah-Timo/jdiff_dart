// ignore_for_file: unnecessary_library_directive, document_ignores
/// Models for the six RFC 6902 JSON Patch operations.
///
/// Each operation is represented as an immutable value-type that:
///   - carries exactly the fields required by the spec (no extras),
///   - serialises to / deserialises from a plain `Map<String, dynamic>`,
///   - participates in exhaustive Dart 3 `switch` expressions via the
///     [PatchOperation] sealed class.
///
/// Reference: https://datatracker.ietf.org/doc/html/rfc6902#section-4
library;

import 'exceptions.dart';

// ─────────────────────────────────────────────────────────────────────────────
// PatchOperation — sealed base class
// ─────────────────────────────────────────────────────────────────────────────

/// The sealed base class for all RFC 6902 patch operations.
///
/// Use [PatchOperation.fromJson] to deserialise an operation received from
/// an API or stored in a database.  The concrete subtypes are:
///
/// | Subtype              | `op`      |
/// |----------------------|-----------|
/// | [AddOperation]       | `add`     |
/// | [RemoveOperation]    | `remove`  |
/// | [ReplaceOperation]   | `replace` |
/// | [MoveOperation]      | `move`    |
/// | [CopyOperation]      | `copy`    |
/// | [TestOperation]      | `test`    |
///
/// Because the class is `sealed`, every `switch` on a [PatchOperation] is
/// exhaustively checked at compile time:
///
/// ```dart
/// String describe(PatchOperation op) => switch (op) {
///   AddOperation()     => 'add ${op.path}',
///   RemoveOperation()  => 'remove ${op.path}',
///   ReplaceOperation() => 'replace ${op.path}',
///   MoveOperation()    => 'move ${op.from} → ${op.path}',
///   CopyOperation()    => 'copy ${op.from} → ${op.path}',
///   TestOperation()    => 'test ${op.path}',
/// };
/// ```
sealed class PatchOperation {
  /// Const constructor — all subclasses are deeply immutable.
  const PatchOperation({required this.path});

  // ── Common fields ─────────────────────────────────────────────────────────

  /// The target location expressed as an RFC 6901 JSON Pointer string.
  ///
  /// Must start with `"/"` or be `""` (the root).
  final String path;

  /// The RFC 6902 operation name, lower-cased (e.g. `"add"`, `"replace"`).
  String get op;

  // ── Serialisation ─────────────────────────────────────────────────────────

  /// Converts this operation to a `Map<String, dynamic>` that is directly
  /// serialisable to JSON via `dart:convert`.
  ///
  /// ```dart
  /// jsonEncode(op.toJson()); // e.g. '{"op":"add","path":"/x","value":1}'
  /// ```
  Map<String, dynamic> toJson();

  // ── Deserialisation ───────────────────────────────────────────────────────

  /// Deserialises a [PatchOperation] from a JSON map.
  ///
  /// Throws [JsonPatchException] if:
  ///   - `"op"` or `"path"` fields are missing or have the wrong type.
  ///   - `"value"` is missing for `add`, `replace`, or `test`.
  ///   - `"from"` is missing for `move` or `copy`.
  ///   - `"op"` is an unrecognised string.
  ///
  /// ```dart
  /// final op = PatchOperation.fromJson({
  ///   'op': 'add',
  ///   'path': '/name',
  ///   'value': 'Alice',
  /// });
  /// assert(op is AddOperation);
  /// ```
  factory PatchOperation.fromJson(Map<String, dynamic> json) {
    final op = _requireString(json, 'op');
    final path = _requireString(json, 'path');

    return switch (op) {
      'add' => AddOperation(
          path: path,
          value: _requireValue(json, op),
        ),
      'remove' => RemoveOperation(path: path),
      'replace' => ReplaceOperation(
          path: path,
          value: _requireValue(json, op),
        ),
      'move' => MoveOperation(
          path: path,
          from: _requireString(json, 'from'),
        ),
      'copy' => CopyOperation(
          path: path,
          from: _requireString(json, 'from'),
        ),
      'test' => TestOperation(
          path: path,
          value: _requireValue(json, op),
        ),
      _ => throw JsonPatchException(
          'Unknown RFC 6902 operation: "$op". '
          'Valid operations are: add, remove, replace, move, copy, test.',
        ),
    };
  }

  // ── Private parsing helpers ───────────────────────────────────────────────

  static String _requireString(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value == null) {
      throw JsonPatchException('Missing required field "$key".');
    }
    if (value is! String) {
      throw JsonPatchException(
        'Field "$key" must be a String, got ${value.runtimeType}.',
      );
    }
    return value;
  }

  /// Extracts the `"value"` field.  `null` is a valid JSON value, so we
  /// distinguish "absent key" from "key present with null value" via
  /// `containsKey`.
  static Object? _requireValue(Map<String, dynamic> json, String opName) {
    if (!json.containsKey('value')) {
      throw JsonPatchException(
        'Operation "$opName" requires a "value" field.',
      );
    }
    return json['value'];
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// AddOperation — RFC 6902 §4.1
// ─────────────────────────────────────────────────────────────────────────────

/// **`add`** — adds a value to an object or inserts it into an array.
///
/// Behaviour by target type (RFC 6902 §4.1):
///
/// | Target   | Token       | Effect                                          |
/// |----------|-------------|-------------------------------------------------|
/// | Object   | any string  | If key absent → creates it. If present → same as `replace`. |
/// | Array    | integer `i` | Inserts [value] before element `i`; shifts later elements right. |
/// | Array    | `"-"`       | Appends [value] after the last element.         |
/// | Root     | `""`        | Replaces the entire document with [value].      |
///
/// ```dart
/// // Add a new key to an object:
/// AddOperation(path: '/age', value: 30)
///
/// // Append to an array:
/// AddOperation(path: '/tags/-', value: 'dart')
///
/// // Insert at index 1:
/// AddOperation(path: '/scores/1', value: 99)
/// ```
final class AddOperation extends PatchOperation {
  /// Creates an [AddOperation].
  const AddOperation({required super.path, required this.value});

  /// The value to add. May be any JSON-compatible Dart type including `null`.
  final Object? value;

  @override
  String get op => 'add';

  @override
  Map<String, dynamic> toJson() => {'op': op, 'path': path, 'value': value};

  @override
  String toString() => 'AddOperation(path: $path, value: $value)';

  @override
  bool operator ==(Object other) =>
      other is AddOperation &&
      other.path == path &&
      _deepEquals(other.value, value);

  @override
  int get hashCode => Object.hash(op, path, value);
}

// ─────────────────────────────────────────────────────────────────────────────
// RemoveOperation — RFC 6902 §4.2
// ─────────────────────────────────────────────────────────────────────────────

/// **`remove`** — removes the value at [path].
///
/// - For objects: deletes the key.
/// - For arrays: removes the element at the given index and shifts later
///   elements left.
///
/// The target location MUST exist; if it does not, the operation fails with a
/// [JsonPatchException].
///
/// ```dart
/// RemoveOperation(path: '/user/email')
/// RemoveOperation(path: '/scores/0')
/// ```
final class RemoveOperation extends PatchOperation {
  /// Creates a [RemoveOperation].
  const RemoveOperation({required super.path});

  @override
  String get op => 'remove';

  @override
  Map<String, dynamic> toJson() => {'op': op, 'path': path};

  @override
  String toString() => 'RemoveOperation(path: $path)';

  @override
  bool operator ==(Object other) =>
      other is RemoveOperation && other.path == path;

  @override
  int get hashCode => Object.hash(op, path);
}

// ─────────────────────────────────────────────────────────────────────────────
// ReplaceOperation — RFC 6902 §4.3
// ─────────────────────────────────────────────────────────────────────────────

/// **`replace`** — replaces the value at [path] with [value].
///
/// Semantically equivalent to `remove` followed by `add`, but the target
/// location MUST already exist (unlike `add`, which creates new keys in
/// objects).
///
/// ```dart
/// ReplaceOperation(path: '/status', value: 'published')
/// ReplaceOperation(path: '/scores/2', value: 100)
/// ```
final class ReplaceOperation extends PatchOperation {
  /// Creates a [ReplaceOperation].
  const ReplaceOperation({required super.path, required this.value});

  /// The replacement value. May be any JSON-compatible Dart type including `null`.
  final Object? value;

  @override
  String get op => 'replace';

  @override
  Map<String, dynamic> toJson() => {'op': op, 'path': path, 'value': value};

  @override
  String toString() => 'ReplaceOperation(path: $path, value: $value)';

  @override
  bool operator ==(Object other) =>
      other is ReplaceOperation &&
      other.path == path &&
      _deepEquals(other.value, value);

  @override
  int get hashCode => Object.hash(op, path, value);
}

// ─────────────────────────────────────────────────────────────────────────────
// MoveOperation — RFC 6902 §4.4
// ─────────────────────────────────────────────────────────────────────────────

/// **`move`** — moves the value at [from] to [path].
///
/// Equivalent to:
/// 1. `remove` the value at [from].
/// 2. `add` that value at [path].
///
/// Constraints (RFC 6902 §4.4):
/// - [path] MUST NOT be a proper descendant of [from] (would create infinite
///   recursion).
/// - [from] MUST exist.
///
/// ```dart
/// MoveOperation(from: '/user/firstName', path: '/user/first_name')
/// MoveOperation(from: '/temp/draft',    path: '/posts/0')
/// ```
final class MoveOperation extends PatchOperation {
  /// Creates a [MoveOperation].
  const MoveOperation({required super.path, required this.from});

  /// The source location (RFC 6901 JSON Pointer string).
  final String from;

  @override
  String get op => 'move';

  @override
  Map<String, dynamic> toJson() => {'op': op, 'from': from, 'path': path};

  @override
  String toString() => 'MoveOperation(from: $from, path: $path)';

  @override
  bool operator ==(Object other) =>
      other is MoveOperation && other.path == path && other.from == from;

  @override
  int get hashCode => Object.hash(op, path, from);
}

// ─────────────────────────────────────────────────────────────────────────────
// CopyOperation — RFC 6902 §4.5
// ─────────────────────────────────────────────────────────────────────────────

/// **`copy`** — copies the value at [from] to [path] without removing it.
///
/// The copied value is a **deep copy** — mutations to the copy do not affect
/// the original, and vice versa.
///
/// ```dart
/// CopyOperation(from: '/config/defaults', path: '/config/production')
/// ```
final class CopyOperation extends PatchOperation {
  /// Creates a [CopyOperation].
  const CopyOperation({required super.path, required this.from});

  /// The source location (RFC 6901 JSON Pointer string).
  final String from;

  @override
  String get op => 'copy';

  @override
  Map<String, dynamic> toJson() => {'op': op, 'from': from, 'path': path};

  @override
  String toString() => 'CopyOperation(from: $from, path: $path)';

  @override
  bool operator ==(Object other) =>
      other is CopyOperation && other.path == path && other.from == from;

  @override
  int get hashCode => Object.hash(op, path, from);
}

// ─────────────────────────────────────────────────────────────────────────────
// TestOperation — RFC 6902 §4.6
// ─────────────────────────────────────────────────────────────────────────────

/// **`test`** — asserts that the value at [path] deep-equals [value].
///
/// If the assertion fails, the entire patch array is aborted and a
/// [JsonPatchTestFailedException] is thrown.  All previously applied
/// operations in the same [JsonPatch.apply] call are discarded (because
/// [PatchApplier] works on a copy and only returns the copy on full success).
///
/// Common use-cases:
///
/// **Optimistic Locking** — ensure nobody else has modified the document
/// concurrently before you commit your changes:
///
/// ```dart
/// JsonPatch.apply(doc, [
///   TestOperation(path: '/version', value: 7), // guard
///   ReplaceOperation(path: '/title', value: 'New Title'),
///   ReplaceOperation(path: '/version', value: 8),
/// ]);
/// ```
///
/// **Pre-condition checks** — verify a field has the expected type/value
/// before making a risky structural change:
///
/// ```dart
/// JsonPatch.apply(doc, [
///   TestOperation(path: '/status', value: 'draft'), // must be draft
///   ReplaceOperation(path: '/status', value: 'published'),
///   AddOperation(path: '/publishedAt', value: '2026-05-29'),
/// ]);
/// ```
final class TestOperation extends PatchOperation {
  /// Creates a [TestOperation].
  const TestOperation({required super.path, required this.value});

  /// The expected value at [path]. Deep-equality is used for comparison.
  final Object? value;

  @override
  String get op => 'test';

  @override
  Map<String, dynamic> toJson() => {'op': op, 'path': path, 'value': value};

  @override
  String toString() => 'TestOperation(path: $path, value: $value)';

  @override
  bool operator ==(Object other) =>
      other is TestOperation &&
      other.path == path &&
      _deepEquals(other.value, value);

  @override
  int get hashCode => Object.hash(op, path, value);
}

// ─────────────────────────────────────────────────────────────────────────────
// Package-private deep-equality helper
// ─────────────────────────────────────────────────────────────────────────────

/// Structural deep equality for JSON-compatible Dart values.
///
/// Handles `Map<String, dynamic>`, `List<dynamic>`, and scalars
/// (`String`, `num`, `bool`, `null`).
bool _deepEquals(Object? a, Object? b) {
  if (identical(a, b)) return true;
  if (a == b) return true;

  if (a is Map<String, dynamic> && b is Map<String, dynamic>) {
    if (a.length != b.length) return false;
    for (final key in a.keys) {
      if (!b.containsKey(key)) return false;
      if (!_deepEquals(a[key], b[key])) return false;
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
