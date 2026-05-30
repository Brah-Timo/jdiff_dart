// ignore_for_file: unnecessary_library_directive, document_ignores
/// Full implementation of RFC 6901 — JSON Pointer.
///
/// A JSON Pointer is a string syntax (defined by IETF RFC 6901) for identifying
/// a specific value within a JSON document. It enables precise navigation,
/// reading, writing, and removal of values at arbitrary depth.
///
/// Reference: https://datatracker.ietf.org/doc/html/rfc6901
library;

import 'exceptions.dart';

// ─────────────────────────────────────────────────────────────────────────────
// JsonPointer
// ─────────────────────────────────────────────────────────────────────────────

/// An immutable JSON Pointer that identifies a location within a JSON document.
///
/// ## Syntax
/// A JSON Pointer is a Unicode string of the form:
/// ```
/// "" | "/" reference-token *("/" reference-token)
/// ```
/// where each `reference-token` is a possibly-empty string.
///
/// The empty string `""` always refers to the **root** of the document.
///
/// ## Escape sequences (RFC 6901 §3)
/// | Encoded | Decoded |
/// |---------|---------|
/// | `~0`    | `~`     |
/// | `~1`    | `/`     |
///
/// > **Important**: `~1` must be un-escaped **before** `~0` when parsing, and
/// > `~` must be escaped **before** `/` when serialising, to avoid double-
/// > encoding bugs.
///
/// ## Array indices
/// For arrays, tokens must be either:
/// - A non-negative decimal integer with no leading zeros (e.g. `"0"`, `"3"`).
/// - The special token `"-"` which refers to the (non-existent) member **after**
///   the last element — valid only in `add` operations.
///
/// ## Examples
/// ```dart
/// final ptr = JsonPointer.parse('/user/address/city');
/// ptr.get({'user': {'address': {'city': 'Riyadh'}}}); // 'Riyadh'
///
/// final arrPtr = JsonPointer.parse('/scores/1');
/// arrPtr.get({'scores': [10, 20, 30]}); // 20
/// ```
final class JsonPointer {
  // ── Internal constructor ──────────────────────────────────────────────────

  const JsonPointer._(this._tokens);

  /// The decoded reference tokens that form this pointer.
  ///
  /// For the root pointer `""`, this list is empty.
  final List<String> _tokens;

  // ── Static constructors ───────────────────────────────────────────────────

  /// The root pointer `""` — refers to the document itself.
  static const JsonPointer root = JsonPointer._([]);

  /// Parses a JSON Pointer string according to RFC 6901.
  ///
  /// - `""` → root pointer (refers to the whole document).
  /// - `"/foo/bar"` → tokens `["foo", "bar"]`.
  /// - `"/a~1b"` → token `["a/b"]` (slash escaped as `~1`).
  /// - `"/a~0b"` → token `["a~b"]` (tilde escaped as `~0`).
  ///
  /// Throws [JsonPointerException] if [pointer] is non-empty and does not
  /// begin with `/`.
  factory JsonPointer.parse(String pointer) {
    if (pointer.isEmpty) return JsonPointer.root;

    if (!pointer.startsWith('/')) {
      throw JsonPointerException(
        'Invalid JSON Pointer: must start with "/" or be the empty string. '
        'Received: "$pointer".',
      );
    }

    // Split on "/" (drop the leading empty segment from the initial slash).
    final rawTokens = pointer.substring(1).split('/');

    // RFC 6901 §3: unescape ~1 → "/" then ~0 → "~" (ORDER MATTERS).
    final tokens = rawTokens
        .map((t) => t.replaceAll('~1', '/').replaceAll('~0', '~'))
        .toList(growable: false);

    return JsonPointer._(tokens);
  }

  /// Constructs a pointer from a pre-decoded list of [tokens].
  ///
  /// Use this when you already have the token list and want to avoid the
  /// overhead of serialising and re-parsing.
  factory JsonPointer.fromTokens(List<String> tokens) =>
      JsonPointer._(List<String>.unmodifiable(tokens));

  // ── Properties ────────────────────────────────────────────────────────────

  /// An unmodifiable view of the decoded reference tokens.
  List<String> get tokens => List<String>.unmodifiable(_tokens);

  /// `true` if this pointer refers to the document root.
  bool get isRoot => _tokens.isEmpty;

  /// The number of reference tokens (depth of nesting).
  int get depth => _tokens.length;

  /// The last reference token (the "leaf" of the path).
  ///
  /// Throws [JsonPointerException] on the root pointer.
  String get lastToken {
    if (isRoot) {
      throw const JsonPointerException('The root pointer has no last token.');
    }
    return _tokens.last;
  }

  /// Returns a pointer to the parent of this pointer's target.
  ///
  /// E.g. `/a/b/c`.parent == `/a/b`.
  ///
  /// Throws [JsonPointerException] on the root pointer.
  JsonPointer get parent {
    if (isRoot) {
      throw const JsonPointerException('The root pointer has no parent.');
    }
    return JsonPointer._(_tokens.sublist(0, _tokens.length - 1));
  }

  // ── Navigation ────────────────────────────────────────────────────────────

  /// Resolves this pointer against [document] and returns the referenced value.
  ///
  /// [document] may be a `Map<String, dynamic>`, `List<dynamic>`, or a scalar.
  ///
  /// Throws [JsonPointerException] if any token along the path cannot be
  /// resolved (missing key, out-of-bounds index, or navigating into a scalar).
  Object? get(Object? document) {
    if (isRoot) return document;

    Object? current = document;
    for (var i = 0; i < _tokens.length; i++) {
      current = _navigate(current, _tokens[i], i);
    }
    return current;
  }

  /// Returns `true` if this pointer can be resolved against [document]
  /// without throwing.
  bool exists(Object? document) {
    try {
      // "-" on arrays cannot be "got" — treat as non-existent.
      if (!isRoot && lastToken == '-') return false;
      get(document);
      return true;
    } on JsonPointerException {
      return false;
    }
  }

  // ── Mutation (returns new document — original is never mutated) ────────────

  /// Returns a **new** document with the value at this pointer set to [value].
  ///
  /// - For objects: sets (or creates) the key identified by [lastToken].
  /// - For arrays:
  ///   - An integer index replaces the element at that index.
  ///   - The special token `"-"` appends [value] to the end of the array.
  ///
  /// Throws [JsonPointerException] if the path cannot be traversed.
  Object? set(Object? document, Object? value) {
    if (isRoot) return value;
    return _setAt(document, 0, value);
  }

  /// Returns a **new** document with the value at this pointer inserted
  /// (rather than replaced).
  ///
  /// For objects: equivalent to [set] (objects don't distinguish insert vs
  /// replace at the structural level — that's enforced by [PatchApplier]).
  ///
  /// For arrays: inserts [value] **before** the element at the given index,
  /// or appends when the token is `"-"`.
  ///
  /// Throws [JsonPointerException] if the path cannot be traversed.
  Object? insert(Object? document, Object? value) {
    if (isRoot) return value;
    return _insertAt(document, 0, value);
  }

  /// Returns a **new** document with the node at this pointer removed.
  ///
  /// - For objects: removes the key identified by [lastToken].
  /// - For arrays: removes the element at the given index and shifts later
  ///   elements down.
  ///
  /// Throws [JsonPointerException] if the root pointer or the path cannot be
  /// traversed.
  Object? remove(Object? document) {
    if (isRoot) {
      throw const JsonPointerException(
        'Cannot remove the root of a document. '
        'Use replace with a new root value instead.',
      );
    }
    return _removeAt(document, 0);
  }

  // ── Private helpers: navigation ───────────────────────────────────────────

  Object? _navigate(Object? node, String token, int tokenIndex) {
    if (node is Map) {
      if (!node.containsKey(token)) {
        throw JsonPointerException(
          'Key "$token" not found at pointer token index $tokenIndex.',
        );
      }
      return node[token];
    }

    if (node is List<dynamic>) {
      if (token == '-') {
        throw const JsonPointerException(
          'The "-" token refers to a non-existent array element and cannot '
          'be used for read operations (RFC 6901 §4).',
        );
      }
      final index = _parseArrayIndex(token, node.length, allowEnd: false);
      return node[index];
    }

    throw JsonPointerException(
      'Cannot navigate into a ${node.runtimeType} value '
      'with token "$token" at index $tokenIndex.',
    );
  }

  // ── Private helpers: set (replace in-place) ───────────────────────────────

  Object? _setAt(Object? node, int depth, Object? value) {
    final token = _tokens[depth];
    final isLeaf = depth == _tokens.length - 1;

    if (node is Map) {
      final copy = Map<String, dynamic>.of(node.cast<String, dynamic>());
      if (isLeaf) {
        copy[token] = value;
      } else {
        if (!copy.containsKey(token)) {
          throw JsonPointerException(
            'Cannot traverse into missing key "$token" during set.',
          );
        }
        copy[token] = _setAt(copy[token], depth + 1, value);
      }
      return copy;
    }

    if (node is List<dynamic>) {
      final copy = List<dynamic>.of(node);
      if (isLeaf) {
        if (token == '-') {
          copy.add(value);
        } else {
          final idx = _parseArrayIndex(token, copy.length, allowEnd: true);
          if (idx == copy.length) {
            copy.add(value);
          } else {
            copy[idx] = value;
          }
        }
      } else {
        final idx = _parseArrayIndex(token, copy.length, allowEnd: false);
        copy[idx] = _setAt(copy[idx], depth + 1, value);
      }
      return copy;
    }

    throw JsonPointerException(
      'Cannot set a child of a ${node.runtimeType} value '
      'using token "$token".',
    );
  }

  // ── Private helpers: insert (before element) ─────────────────────────────

  Object? _insertAt(Object? node, int depth, Object? value) {
    final token = _tokens[depth];
    final isLeaf = depth == _tokens.length - 1;

    if (node is Map) {
      final copy = Map<String, dynamic>.of(node.cast<String, dynamic>());
      if (isLeaf) {
        // At the leaf of a Map, insert behaves like set (add/replace key).
        copy[token] = value;
      } else {
        if (!copy.containsKey(token)) {
          throw JsonPointerException(
            'Cannot traverse into missing key "$token" during insert.',
          );
        }
        // Recurse with _insertAt so array descendants get insert semantics.
        copy[token] = _insertAt(copy[token], depth + 1, value);
      }
      return copy;
    }

    if (node is List<dynamic>) {
      final copy = List<dynamic>.of(node);
      if (isLeaf) {
        if (token == '-') {
          copy.add(value);
        } else {
          final idx = _parseArrayIndex(token, copy.length, allowEnd: true);
          copy.insert(idx, value);
        }
      } else {
        final idx = _parseArrayIndex(token, copy.length, allowEnd: false);
        copy[idx] = _insertAt(copy[idx], depth + 1, value);
      }
      return copy;
    }

    throw JsonPointerException(
      'Cannot insert a child into a ${node.runtimeType} value '
      'using token "$token".',
    );
  }

  // ── Private helpers: remove ───────────────────────────────────────────────

  Object? _removeAt(Object? node, int depth) {
    final token = _tokens[depth];
    final isLeaf = depth == _tokens.length - 1;

    if (node is Map) {
      final copy = Map<String, dynamic>.of(node.cast<String, dynamic>());
      if (isLeaf) {
        if (!copy.containsKey(token)) {
          throw JsonPointerException(
            'Cannot remove: key "$token" does not exist.',
          );
        }
        copy.remove(token);
      } else {
        if (!copy.containsKey(token)) {
          throw JsonPointerException(
            'Cannot traverse into missing key "$token" during remove.',
          );
        }
        copy[token] = _removeAt(copy[token], depth + 1);
      }
      return copy;
    }

    if (node is List<dynamic>) {
      final copy = List<dynamic>.of(node);
      if (isLeaf) {
        final idx = _parseArrayIndex(token, copy.length, allowEnd: false);
        copy.removeAt(idx);
      } else {
        final idx = _parseArrayIndex(token, copy.length, allowEnd: false);
        copy[idx] = _removeAt(copy[idx], depth + 1);
      }
      return copy;
    }

    throw JsonPointerException(
      'Cannot remove a child from a ${node.runtimeType} value '
      'using token "$token".',
    );
  }

  // ── Private helpers: index parsing ───────────────────────────────────────

  /// Parses a string array-index token.
  ///
  /// [maxLen] is the current array length.
  /// When [allowEnd] is `true`, index == maxLen is acceptable (append position).
  int _parseArrayIndex(
    String token,
    int maxLen, {
    required bool allowEnd,
  }) {
    // RFC 6901 §4: array indices must be "0" or a positive integer with no
    // leading zeros.
    if (token.length > 1 && token.startsWith('0')) {
      throw JsonPointerException(
        'Array index "$token" has a leading zero, which is not allowed by '
        'RFC 6901.',
      );
    }

    final index = int.tryParse(token);
    if (index == null || index < 0) {
      throw JsonPointerException(
        '"$token" is not a valid array index. '
        'Indices must be non-negative integers.',
      );
    }

    final limit = allowEnd ? maxLen : maxLen - 1;
    if (index > limit) {
      throw JsonPointerException(
        'Array index $index is out of bounds '
        '(array length: $maxLen, max allowed: $limit).',
      );
    }

    return index;
  }

  // ── Pointer arithmetic ────────────────────────────────────────────────────

  /// Returns `true` if [other] is a proper ancestor of this pointer.
  ///
  /// E.g. `/a/b` is an ancestor of `/a/b/c` and `/a/b/c/d`, but not of
  /// `/a/b` itself (a pointer is not its own ancestor).
  bool isDescendantOf(JsonPointer other) {
    if (other.isRoot && !isRoot) return true;
    if (_tokens.length <= other._tokens.length) return false;
    for (var i = 0; i < other._tokens.length; i++) {
      if (_tokens[i] != other._tokens[i]) return false;
    }
    return true;
  }

  /// Returns a new pointer formed by appending [token] to this pointer.
  ///
  /// The token is stored **decoded** (no escaping needed here; escaping is
  /// applied only when [toString] is called).
  JsonPointer child(String token) =>
      JsonPointer._([..._tokens, token]);

  // ── Serialisation ─────────────────────────────────────────────────────────

  /// Serialises this pointer back into an RFC 6901 string.
  ///
  /// Each token is escaped: `~` → `~0`, `/` → `~1` (order matters).
  @override
  String toString() {
    if (isRoot) return '';
    final sb = StringBuffer();
    for (final token in _tokens) {
      sb
        ..write('/')
        ..write(token.replaceAll('~', '~0').replaceAll('/', '~1'));
    }
    return sb.toString();
  }

  // ── Equality & hashing ────────────────────────────────────────────────────

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is JsonPointer && toString() == other.toString());

  @override
  int get hashCode => toString().hashCode;
}
