# API Reference — jdiff

## JsonDiff

Computes a minimal RFC 6902 patch from `source` to `target`.

```dart
static List<PatchOperation> diff(Object? source, Object? target)
```

Returns a list of `PatchOperation`s that when applied to `source` produce `target`.

## JsonPatch

### `apply`
```dart
static Object? apply(Object? document, List<PatchOperation> operations)
```
Applies a list of operations to `document`. Returns the modified document.
Operations are applied atomically — if any fails, the original document
is not modified.

### `applyJson`
```dart
static Object? applyJson(Object? document, List<Map<String, dynamic>> ops)
```
Same as `apply` but accepts raw JSON operation maps.

### `patch`
```dart
static Object? patch(Object? source, Object? target)
```
Convenience: computes the diff then applies it. Equivalent to
`apply(source, diff(source, target))`.

---

## PatchOperation (abstract)

### Subclasses

| Class                      | `op`      | Required fields          |
|----------------------------|-----------|--------------------------|
| `AddOperation`             | `add`     | `path`, `value`          |
| `RemoveOperation`          | `remove`  | `path`                   |
| `ReplaceOperation`         | `replace` | `path`, `value`          |
| `MoveOperation`            | `move`    | `from`, `path`           |
| `CopyOperation`            | `copy`    | `from`, `path`           |
| `TestOperation`            | `test`    | `path`, `value`          |

### `PatchOperation.fromJson`
```dart
factory PatchOperation.fromJson(Map<String, dynamic> json)
```
Parses a JSON object into the correct `PatchOperation` subclass.
Throws `JsonPatchException` for unknown `op` values.

### `toJson`
```dart
Map<String, dynamic> toJson()
```
Serialises the operation back to a JSON-compatible map.

---

## JsonPointer

RFC 6901 JSON Pointer implementation.

### `JsonPointer.parse`
```dart
factory JsonPointer.parse(String pointer)
```
Parses a JSON Pointer string (e.g. `'/foo/0/bar'`).
Throws `FormatException` for invalid pointers.

### Methods

| Method                           | Description                              |
|----------------------------------|------------------------------------------|
| `get(Object? doc) → Object?`     | Read the value at this pointer           |
| `set(Object? doc, Object? val)`  | Return copy with value replaced          |
| `add(Object? doc, Object? val)`  | Return copy with value added             |
| `remove(Object? doc)`            | Return copy with value removed           |
| `exists(Object? doc) → bool`     | True if the pointer resolves             |

---

## Exceptions

| Exception                      | When thrown                                    |
|--------------------------------|------------------------------------------------|
| `JsonPatchException`           | Base class for all jdiff exceptions            |
| `JsonPatchTestFailedException` | `TestOperation` value mismatch                 |
| `JsonPatchConflictException`   | Illegal operation (e.g. move into own subtree) |
| `JsonPointerException`         | Invalid pointer or missing path component      |
