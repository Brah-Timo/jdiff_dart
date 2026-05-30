// ignore_for_file: unnecessary_library_directive, document_ignores
/// **jdiff** — Pure Dart implementation of RFC 6902 JSON Patch and RFC 6901
/// JSON Pointer.
///
/// ## Quick start
/// ```dart
/// import 'package:jdiff/jdiff.dart';
///
/// // ── Compute the diff ─────────────────────────────────────────────────────
/// final ops = JsonPatch.diff(
///   {'name': 'Alice', 'age': 30},
///   {'name': 'Alice', 'age': 31, 'verified': true},
/// );
/// // ops = [ReplaceOperation('/age', 31), AddOperation('/verified', true)]
///
/// // ── Serialise to JSON (ready to send over the wire) ────────────────────
/// final raw = JsonPatch.toJsonList(ops);
/// // [{"op":"replace","path":"/age","value":31},
/// //  {"op":"add","path":"/verified","value":true}]
///
/// // ── Apply a patch ────────────────────────────────────────────────────────
/// final result = JsonPatch.apply({'name': 'Alice', 'age': 30}, ops);
///
/// // ── Deserialise and apply a patch received from a server ────────────────
/// final patchFromServer = [
///   {'op': 'replace', 'path': '/status', 'value': 'published'},
/// ];
/// final updated = JsonPatch.applyJson(doc, patchFromServer);
/// ```
///
/// ## What is exported
/// | Symbol | Description |
/// |--------|-------------|
/// | [JsonPatch] | High-level static API (diff, apply, convert) |
/// | [JsonPointer] | Low-level RFC 6901 pointer navigation |
/// | [PatchOperation] | Sealed base class + all six concrete subtypes |
/// | [AddOperation] | `add` operation |
/// | [RemoveOperation] | `remove` operation |
/// | [ReplaceOperation] | `replace` operation |
/// | [MoveOperation] | `move` operation |
/// | [CopyOperation] | `copy` operation |
/// | [TestOperation] | `test` operation |
/// | [JsonPointerException] | Thrown on pointer parse / navigation errors |
/// | [JsonPatchException] | Thrown when a patch operation fails |
/// | [JsonPatchTestFailedException] | Thrown when a `test` assertion fails |
/// | [JsonPatchConflictException] | Thrown for illegal `move` paths |
library jdiff;

import 'src/patch_applier.dart';
import 'src/patch_differ.dart';
import 'src/patch_operation.dart';

export 'src/exceptions.dart';
export 'src/json_pointer.dart';
export 'src/patch_operation.dart';

// ─────────────────────────────────────────────────────────────────────────────
// JsonPatch — high-level static API
// ─────────────────────────────────────────────────────────────────────────────

/// The primary entry point for the jdiff package.
///
/// All methods are **static** so you can call them without instantiation:
///
/// ```dart
/// final ops = JsonPatch.diff(a, b);
/// final result = JsonPatch.apply(a, ops);
/// ```
///
/// ### Thread safety / isolate safety
/// `JsonPatch` uses two `const` singletons ([_applier], [_differ]) that carry
/// no mutable state, making every call inherently concurrent-safe.
abstract final class JsonPatch {
  // Prevent instantiation.
  JsonPatch._();

  // ── Singleton engines ─────────────────────────────────────────────────────

  static const _applier = PatchApplier();
  static const _differ = PatchDiffer();

  // ─────────────────────────────────────────────────────────────────────────
  // diff
  // ─────────────────────────────────────────────────────────────────────────

  /// Computes the [List<PatchOperation>] that transforms [source] into
  /// [target].
  ///
  /// Returns an empty list when [source] and [target] are deeply equal.
  ///
  /// ```dart
  /// final ops = JsonPatch.diff(
  ///   {'x': 1, 'y': 2},
  ///   {'x': 99, 'z': 3},
  /// );
  /// // [ReplaceOperation('/x', 99), RemoveOperation('/y'), AddOperation('/z', 3)]
  /// ```
  static List<PatchOperation> diff(Object? source, Object? target) =>
      _differ.diff(source, target);

  // ─────────────────────────────────────────────────────────────────────────
  // apply
  // ─────────────────────────────────────────────────────────────────────────

  /// Applies [operations] to [document] and returns the patched copy.
  ///
  /// The original [document] is **never mutated**.
  ///
  /// Throws [JsonPatchException] (or a subtype) if any operation fails.
  ///
  /// ```dart
  /// final result = JsonPatch.apply(
  ///   {'a': 1},
  ///   [AddOperation(path: '/b', value: 2)],
  /// );
  /// // {'a': 1, 'b': 2}
  /// ```
  static Object? apply(
    Object? document,
    List<PatchOperation> operations,
  ) =>
      _applier.apply(document, operations);

  // ─────────────────────────────────────────────────────────────────────────
  // applyJson
  // ─────────────────────────────────────────────────────────────────────────

  /// Deserialises [jsonList] into operations and applies them to [document].
  ///
  /// Convenience shorthand for:
  /// ```dart
  /// JsonPatch.apply(doc, JsonPatch.fromJsonList(rawList));
  /// ```
  ///
  /// Useful when receiving a patch from an API or a WebSocket:
  /// ```dart
  /// final updated = JsonPatch.applyJson(localDoc, serverPatch);
  /// ```
  static Object? applyJson(
    Object? document,
    List<dynamic> jsonList,
  ) =>
      apply(document, fromJsonList(jsonList));

  // ─────────────────────────────────────────────────────────────────────────
  // patch (diff + apply in one shot)
  // ─────────────────────────────────────────────────────────────────────────

  /// Computes the diff between [source] and [target] and immediately applies
  /// it to [source].
  ///
  /// The returned value deep-equals [target].  Useful in tests to verify that
  /// the diff → apply round-trip is lossless:
  ///
  /// ```dart
  /// final roundTripped = JsonPatch.patch(source, target);
  /// assert(deepEquals(roundTripped, target));
  /// ```
  ///
  /// Production code usually stores or transmits the ops list separately, so
  /// prefer [diff] + [apply] in most real-world scenarios.
  static Object? patch(Object? source, Object? target) =>
      apply(source, diff(source, target));

  // ─────────────────────────────────────────────────────────────────────────
  // Serialisation helpers
  // ─────────────────────────────────────────────────────────────────────────

  /// Converts [operations] into a `List<Map<String, dynamic>>` that is
  /// directly encodable with `dart:convert` `jsonEncode`.
  ///
  /// ```dart
  /// final raw = JsonPatch.toJsonList(ops);
  /// final wire = jsonEncode(raw);
  /// // '[{"op":"replace","path":"/age","value":31}]'
  /// ```
  static List<Map<String, dynamic>> toJsonList(
    List<PatchOperation> operations,
  ) =>
      operations.map((op) => op.toJson()).toList(growable: false);

  /// Deserialises a `List` of raw maps (decoded from JSON) into a
  /// [List<PatchOperation>].
  ///
  /// Each element must conform to the RFC 6902 operation object structure
  /// (`"op"`, `"path"`, and optionally `"value"` / `"from"`).
  ///
  /// Throws [JsonPatchException] if any element is malformed.
  ///
  /// ```dart
  /// final ops = JsonPatch.fromJsonList(jsonDecode(wireString) as List);
  /// ```
  static List<PatchOperation> fromJsonList(List<dynamic> jsonList) =>
      jsonList
          .cast<Map<String, dynamic>>()
          .map(PatchOperation.fromJson)
          .toList(growable: false);

  // ─────────────────────────────────────────────────────────────────────────
  // Utility: in-place-style helpers for single operations
  // ─────────────────────────────────────────────────────────────────────────

  /// Applies a single [AddOperation] described by [path] and [value].
  ///
  /// Equivalent to `apply(document, [AddOperation(path: path, value: value)])`.
  static Object? add(Object? document, String path, Object? value) =>
      apply(document, [AddOperation(path: path, value: value)]);

  /// Applies a single [RemoveOperation] at [path].
  static Object? remove(Object? document, String path) =>
      apply(document, [RemoveOperation(path: path)]);

  /// Applies a single [ReplaceOperation] at [path] with [value].
  static Object? replace(Object? document, String path, Object? value) =>
      apply(document, [ReplaceOperation(path: path, value: value)]);

  /// Applies a single [MoveOperation] from [from] to [path].
  static Object? move(Object? document, {required String from, required String path}) =>
      apply(document, [MoveOperation(from: from, path: path)]);

  /// Applies a single [CopyOperation] from [from] to [path].
  static Object? copy(Object? document, {required String from, required String path}) =>
      apply(document, [CopyOperation(from: from, path: path)]);

  /// Performs a [TestOperation] at [path] asserting [value].
  ///
  /// Returns [document] unchanged on success.
  /// Throws [JsonPatchTestFailedException] on failure.
  static Object? test(Object? document, String path, Object? value) =>
      apply(document, [TestOperation(path: path, value: value)]);
}
