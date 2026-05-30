// ignore_for_file: unnecessary_library_directive, document_ignores
/// Custom exceptions for the jdiff package.
///
/// Every exception carries a clear, actionable message to help developers
/// pinpoint the exact cause of failure without guesswork.
library;

// ─────────────────────────────────────────────────────────────────────────────
// JsonPointerException
// ─────────────────────────────────────────────────────────────────────────────

/// Thrown when a JSON Pointer string is syntactically invalid (RFC 6901)
/// or when pointer navigation fails (e.g. missing key, out-of-bounds index).
///
/// Examples:
/// ```dart
/// // Pointer that doesn't start with "/"
/// JsonPointer.parse('invalid'); // throws JsonPointerException
///
/// // Navigating into a missing key
/// JsonPointer.parse('/missing').get({'a': 1}); // throws JsonPointerException
/// ```
final class JsonPointerException implements Exception {
  /// Creates a [JsonPointerException] with the given [message].
  const JsonPointerException(this.message);

  /// Human-readable explanation of what went wrong.
  final String message;

  @override
  String toString() => 'JsonPointerException: $message';
}

// ─────────────────────────────────────────────────────────────────────────────
// JsonPatchException
// ─────────────────────────────────────────────────────────────────────────────

/// Thrown when a patch operation fails during application (RFC 6902).
///
/// Carries optional [operation] and [path] context so the caller can
/// identify exactly which operation in the patch array failed.
///
/// Examples:
/// ```dart
/// // Replacing a path that does not exist
/// JsonPatch.apply({'a': 1}, [ReplaceOperation(path: '/b', value: 2)]);
/// // throws JsonPatchException(operation: 'replace', path: '/b')
/// ```
class JsonPatchException implements Exception {
  /// Creates a [JsonPatchException].
  ///
  /// [message] is required. [operation] and [path] are optional context.
  const JsonPatchException(
    this.message, {
    this.operation,
    this.path,
  });

  /// Human-readable explanation of what went wrong.
  final String message;

  /// The RFC 6902 operation name (e.g. `"add"`, `"replace"`) that failed,
  /// or `null` if not applicable.
  final String? operation;

  /// The JSON Pointer path involved in the failure, or `null` if not applicable.
  final String? path;

  @override
  String toString() {
    final opPart = operation != null ? ' [op: $operation]' : '';
    final pathPart = path != null ? ' [path: $path]' : '';
    return 'JsonPatchException: $message$opPart$pathPart';
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// JsonPatchTestFailedException
// ─────────────────────────────────────────────────────────────────────────────

/// Thrown specifically when a `test` operation fails — i.e. the actual value
/// at [path] does not deep-equal the [expected] value.
///
/// Per RFC 6902 §4.6, a failed `test` MUST abort the entire patch array.
/// This exception enables callers to implement optimistic-locking patterns:
///
/// ```dart
/// try {
///   JsonPatch.apply(doc, [
///     TestOperation(path: '/version', value: 5),
///     ReplaceOperation(path: '/data', value: 'new'),
///   ]);
/// } on JsonPatchTestFailedException catch (e) {
///   // Document was concurrently modified — retry with fresh data.
///   print('Conflict detected: $e');
/// }
/// ```
final class JsonPatchTestFailedException extends JsonPatchException {
  /// Creates a [JsonPatchTestFailedException] describing the mismatch.
  JsonPatchTestFailedException({
    required String path,
    required this.expected,
    required this.actual,
  }) : super(
          'Test failed at "$path": '
          'expected ${_q(expected)} but found ${_q(actual)}.',
          operation: 'test',
          path: path,
        );

  /// The value that the patch expected to find at [path].
  final Object? expected;

  /// The value that was actually found at [path].
  final Object? actual;

  // Helper: wrap strings in quotes for readable error messages.
  static String _q(Object? v) => v is String ? '"$v"' : '$v';
}

// ─────────────────────────────────────────────────────────────────────────────
// JsonPatchConflictException
// ─────────────────────────────────────────────────────────────────────────────

/// Thrown when a `move` operation's [path] is a proper descendant of [from],
/// which is forbidden by RFC 6902 §4.4.
///
/// ```dart
/// // Illegal: cannot move a node into one of its own children
/// MoveOperation(from: '/a', path: '/a/b');
/// // throws JsonPatchConflictException
/// ```
final class JsonPatchConflictException extends JsonPatchException {
  /// Creates a [JsonPatchConflictException].
  const JsonPatchConflictException({
    required String from,
    required String path,
  }) : super(
          'Move conflict: "path" ("$path") must not be a descendant of '
          '"from" ("$from").',
          operation: 'move',
          path: path,
        );
}
