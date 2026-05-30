// ignore_for_file: prefer_const_constructors, document_ignores
import 'package:jdiff/jdiff.dart';
import 'package:test/test.dart';

void main() {
  group('PatchApplier (via JsonPatch.apply)', () {
    // ──────────────────────────────────────────────────────────────────────
    // add
    // ──────────────────────────────────────────────────────────────────────

    group('add', () {
      test('adds a new key to an object', () {
        expect(
          JsonPatch.apply({'a': 1}, [AddOperation(path: '/b', value: 2)]),
          equals({'a': 1, 'b': 2}),
        );
      });

      test('updates an existing key in an object', () {
        expect(
          JsonPatch.apply({'a': 1}, [AddOperation(path: '/a', value: 99)]),
          equals({'a': 99}),
        );
      });

      test('inserts element at array index 0', () {
        expect(
          JsonPatch.apply(
            [1, 2, 3],
            [AddOperation(path: '/0', value: 0)],
          ),
          equals([0, 1, 2, 3]),
        );
      });

      test('inserts element in middle of array', () {
        expect(
          JsonPatch.apply(
            [1, 2, 3],
            [AddOperation(path: '/1', value: 99)],
          ),
          equals([1, 99, 2, 3]),
        );
      });

      test('appends to array via "-" token', () {
        expect(
          JsonPatch.apply([1, 2], [AddOperation(path: '/-', value: 3)]),
          equals([1, 2, 3]),
        );
      });

      test('add to root replaces document', () {
        expect(
          JsonPatch.apply({'old': true}, [AddOperation(path: '', value: {'new': true})]),
          equals({'new': true}),
        );
      });

      test('adds null value', () {
        final result = JsonPatch.apply({'a': 1}, [AddOperation(path: '/b', value: null)]);
        expect((result as Map).containsKey('b'), isTrue);
        expect((result)['b'], isNull);
      });

      test('adds nested object', () {
        expect(
          JsonPatch.apply(
            {'user': <String, dynamic>{}},
            [AddOperation(path: '/user/name', value: 'Alice')],
          ),
          equals({'user': {'name': 'Alice'}}),
        );
      });

      test('throws for missing parent path', () {
        expect(
          () => JsonPatch.apply(
            {'a': 1},
            [AddOperation(path: '/missing/deep', value: 1)],
          ),
          throwsA(isA<JsonPatchException>()),
        );
      });
    });

    // ──────────────────────────────────────────────────────────────────────
    // remove
    // ──────────────────────────────────────────────────────────────────────

    group('remove', () {
      test('removes a key from an object', () {
        expect(
          JsonPatch.apply({'a': 1, 'b': 2}, [RemoveOperation(path: '/a')]),
          equals({'b': 2}),
        );
      });

      test('removes first element from array', () {
        expect(
          JsonPatch.apply([10, 20, 30], [RemoveOperation(path: '/0')]),
          equals([20, 30]),
        );
      });

      test('removes middle element from array', () {
        expect(
          JsonPatch.apply([10, 20, 30], [RemoveOperation(path: '/1')]),
          equals([10, 30]),
        );
      });

      test('removes last element from array', () {
        expect(
          JsonPatch.apply([10, 20, 30], [RemoveOperation(path: '/2')]),
          equals([10, 20]),
        );
      });

      test('removes nested key', () {
        expect(
          JsonPatch.apply(
            {'user': {'name': 'A', 'age': 30}},
            [RemoveOperation(path: '/user/age')],
          ),
          equals({'user': {'name': 'A'}}),
        );
      });

      test('throws when removing root', () {
        expect(
          () => JsonPatch.apply({'a': 1}, [RemoveOperation(path: '')]),
          throwsA(isA<JsonPatchException>()),
        );
      });

      test('throws when key missing', () {
        expect(
          () => JsonPatch.apply({'a': 1}, [RemoveOperation(path: '/z')]),
          throwsA(isA<JsonPatchException>()),
        );
      });

      test('throws when index out of bounds', () {
        expect(
          () => JsonPatch.apply([1, 2], [RemoveOperation(path: '/5')]),
          throwsA(isA<JsonPatchException>()),
        );
      });
    });

    // ──────────────────────────────────────────────────────────────────────
    // replace
    // ──────────────────────────────────────────────────────────────────────

    group('replace', () {
      test('replaces scalar value', () {
        expect(
          JsonPatch.apply({'x': 1}, [ReplaceOperation(path: '/x', value: 99)]),
          equals({'x': 99}),
        );
      });

      test('replaces with null', () {
        final result = JsonPatch.apply(
          {'x': 1},
          [ReplaceOperation(path: '/x', value: null)],
        );
        expect((result as Map)['x'], isNull);
      });

      test('replaces root', () {
        expect(
          JsonPatch.apply({'a': 1}, [ReplaceOperation(path: '', value: 42)]),
          equals(42),
        );
      });

      test('replaces nested value', () {
        expect(
          JsonPatch.apply(
            {'a': {'b': 'old'}},
            [ReplaceOperation(path: '/a/b', value: 'new')],
          ),
          equals({'a': {'b': 'new'}}),
        );
      });

      test('replaces array element', () {
        expect(
          JsonPatch.apply([1, 2, 3], [ReplaceOperation(path: '/1', value: 99)]),
          equals([1, 99, 3]),
        );
      });

      test('throws when path missing', () {
        expect(
          () => JsonPatch.apply({'a': 1}, [ReplaceOperation(path: '/z', value: 0)]),
          throwsA(isA<JsonPatchException>()),
        );
      });
    });

    // ──────────────────────────────────────────────────────────────────────
    // move
    // ──────────────────────────────────────────────────────────────────────

    group('move', () {
      test('moves value from one key to another', () {
        expect(
          JsonPatch.apply(
            {'a': 1, 'b': 2},
            [MoveOperation(from: '/a', path: '/c')],
          ),
          equals({'b': 2, 'c': 1}),
        );
      });

      test('moves value in array', () {
        expect(
          JsonPatch.apply(
            [10, 20, 30],
            [MoveOperation(from: '/0', path: '/2')],
          ),
          // remove /0 → [20,30], add /2 value=10 → [20,30,10]
          equals([20, 30, 10]),
        );
      });

      test('renames a key', () {
        final result = JsonPatch.apply(
          {'old_name': 'value'},
          [MoveOperation(from: '/old_name', path: '/new_name')],
        ) as Map;
        expect(result.containsKey('old_name'), isFalse);
        expect(result['new_name'], equals('value'));
      });

      test('moves from nested to root level', () {
        final result = JsonPatch.apply(
          {'user': {'name': 'Alice'}, 'other': 99},
          [MoveOperation(from: '/user/name', path: '/name')],
        ) as Map;
        expect(result['name'], equals('Alice'));
        expect((result['user'] as Map).containsKey('name'), isFalse);
      });

      test('throws when moving to a descendant path', () {
        expect(
          () => JsonPatch.apply(
            {'a': {'b': 1}},
            [MoveOperation(from: '/a', path: '/a/b')],
          ),
          throwsA(isA<JsonPatchConflictException>()),
        );
      });

      test('throws when from path missing', () {
        expect(
          () => JsonPatch.apply({'a': 1}, [MoveOperation(from: '/z', path: '/b')]),
          throwsA(isA<JsonPatchException>()),
        );
      });
    });

    // ──────────────────────────────────────────────────────────────────────
    // copy
    // ──────────────────────────────────────────────────────────────────────

    group('copy', () {
      test('copies value to new key', () {
        expect(
          JsonPatch.apply({'a': 42}, [CopyOperation(from: '/a', path: '/b')]),
          equals({'a': 42, 'b': 42}),
        );
      });

      test('copy is a deep copy — no shared references', () {
        final orig = {'data': {'x': 1}};
        final result = JsonPatch.apply(
          orig,
          [CopyOperation(from: '/data', path: '/copy')],
        ) as Map;

        // Mutating the original should not affect the copy.
        ((result['data']) as Map)['x'] = 999;
        expect((result['copy'] as Map)['x'], equals(1));
      });

      test('copies array element', () {
        expect(
          JsonPatch.apply(
            [1, 2, 3],
            [CopyOperation(from: '/0', path: '/-')],
          ),
          equals([1, 2, 3, 1]),
        );
      });

      test('throws when from path missing', () {
        expect(
          () => JsonPatch.apply({'a': 1}, [CopyOperation(from: '/z', path: '/b')]),
          throwsA(isA<JsonPatchException>()),
        );
      });
    });

    // ──────────────────────────────────────────────────────────────────────
    // test
    // ──────────────────────────────────────────────────────────────────────

    group('test', () {
      test('passes when value matches scalar', () {
        expect(
          () => JsonPatch.apply(
            {'s': 'ok'},
            [TestOperation(path: '/s', value: 'ok')],
          ),
          returnsNormally,
        );
      });

      test('passes when value matches null', () {
        expect(
          () => JsonPatch.apply(
            {'n': null},
            [TestOperation(path: '/n', value: null)],
          ),
          returnsNormally,
        );
      });

      test('passes for deeply-equal nested object', () {
        expect(
          () => JsonPatch.apply(
            {'obj': {'a': 1, 'b': [1, 2, 3]}},
            [TestOperation(path: '/obj', value: {'a': 1, 'b': [1, 2, 3]})],
          ),
          returnsNormally,
        );
      });

      test('throws JsonPatchTestFailedException when value mismatches', () {
        expect(
          () => JsonPatch.apply(
            {'v': 1},
            [TestOperation(path: '/v', value: 2)],
          ),
          throwsA(isA<JsonPatchTestFailedException>()),
        );
      });

      test('test does not modify document', () {
        final doc = {'x': 1};
        final result = JsonPatch.apply(doc, [TestOperation(path: '/x', value: 1)]);
        expect(result, equals(doc));
      });

      test('throws when path missing', () {
        expect(
          () => JsonPatch.apply(
            {'a': 1},
            [TestOperation(path: '/missing', value: 1)],
          ),
          throwsA(isA<JsonPatchException>()),
        );
      });
    });

    // ──────────────────────────────────────────────────────────────────────
    // Atomicity
    // ──────────────────────────────────────────────────────────────────────

    group('atomicity', () {
      test('original document not mutated on failure', () {
        final original = <String, dynamic>{'a': 1, 'b': 2};
        final copy = Map<String, dynamic>.from(original);

        try {
          JsonPatch.apply(original, [
            AddOperation(path: '/c', value: 3),
            RemoveOperation(path: '/nonexistent'), // will fail
          ]);
        } catch (_) {}

        expect(original, equals(copy)); // untouched
      });

      test('multiple operations succeed in order', () {
        final result = JsonPatch.apply({'a': 1, 'b': 2}, [
          RemoveOperation(path: '/b'),
          AddOperation(path: '/c', value: 3),
          ReplaceOperation(path: '/a', value: 99),
        ]);
        expect(result, equals({'a': 99, 'c': 3}));
      });
    });

    // ──────────────────────────────────────────────────────────────────────
    // Convenience single-operation helpers
    // ──────────────────────────────────────────────────────────────────────

    group('convenience helpers', () {
      test('JsonPatch.add', () {
        expect(JsonPatch.add({'a': 1}, '/b', 2), equals({'a': 1, 'b': 2}));
      });
      test('JsonPatch.remove', () {
        expect(JsonPatch.remove({'a': 1, 'b': 2}, '/a'), equals({'b': 2}));
      });
      test('JsonPatch.replace', () {
        expect(
          JsonPatch.replace({'a': 1}, '/a', 99),
          equals({'a': 99}),
        );
      });
      test('JsonPatch.move', () {
        expect(
          JsonPatch.move({'a': 1}, from: '/a', path: '/b'),
          equals({'b': 1}),
        );
      });
      test('JsonPatch.copy', () {
        expect(
          JsonPatch.copy({'a': 1}, from: '/a', path: '/b'),
          equals({'a': 1, 'b': 1}),
        );
      });
      test('JsonPatch.test passes', () {
        expect(
          () => JsonPatch.test({'v': 'ok'}, '/v', 'ok'),
          returnsNormally,
        );
      });
    });
  });
}
