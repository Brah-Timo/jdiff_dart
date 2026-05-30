# Getting Started with jdiff

## Installation

Add to your `pubspec.yaml`:

```yaml
dependencies:
  jdiff: ^1.0.0
```

Then run:

```bash
dart pub get
```

## Quick Start

```dart
import 'package:jdiff/jdiff.dart';

void main() {
  // ── Compute a patch (diff) ──────────────────────────────────────────────
  final source = {'name': 'Alice', 'age': 30, 'city': 'London'};
  final target = {'name': 'Alice', 'age': 31, 'country': 'UK'};

  final patch = JsonDiff.diff(source, target);
  // patch contains RFC 6902 operations:
  //   replace /age    30 → 31
  //   remove  /city
  //   add     /country  "UK"

  // ── Apply the patch ─────────────────────────────────────────────────────
  final result = JsonPatch.apply(source, patch);
  print(result); // {name: Alice, age: 31, country: UK}

  // ── One-shot patch ──────────────────────────────────────────────────────
  final result2 = JsonPatch.patch(source, target);
  print(result2 == target); // true
}
```

## All Supported Operations (RFC 6902)

```dart
// Add
JsonPatch.apply(doc, [AddOperation(path: '/foo', value: 'bar')]);

// Remove
JsonPatch.apply(doc, [RemoveOperation(path: '/foo')]);

// Replace
JsonPatch.apply(doc, [ReplaceOperation(path: '/foo', value: 'new')]);

// Move
JsonPatch.apply(doc, [MoveOperation(from: '/foo', path: '/bar')]);

// Copy
JsonPatch.apply(doc, [CopyOperation(from: '/foo', path: '/bar')]);

// Test (throws JsonPatchTestFailedException if value doesn't match)
JsonPatch.apply(doc, [TestOperation(path: '/foo', value: 'bar')]);
```

## JSON Pointer (RFC 6901)

```dart
final doc = {'a': {'b': [1, 2, 3]}};

// Get
final val = JsonPointer.parse('/a/b/1').get(doc); // 2

// Set (returns modified copy)
final updated = JsonPointer.parse('/a/b/1').set(doc, 99);

// Add
final added = JsonPointer.parse('/a/b/-').add(doc, 4); // append to array

// Remove
final removed = JsonPointer.parse('/a/b/0').remove(doc);
```

## Applying Patches from JSON

```dart
final result = JsonPatch.applyJson(
  {'x': 1},
  [
    {'op': 'add', 'path': '/y', 'value': 2},
    {'op': 'replace', 'path': '/x', 'value': 10},
  ],
);
// result = {x: 10, y: 2}
```

## Error Handling

```dart
try {
  JsonPatch.apply(doc, [TestOperation(path: '/v', value: 'wrong')]);
} on JsonPatchTestFailedException catch (e) {
  print('Test failed: $e');
} on JsonPatchConflictException catch (e) {
  print('Conflict: $e');
} on JsonPatchException catch (e) {
  print('Patch error: $e');
}
```
