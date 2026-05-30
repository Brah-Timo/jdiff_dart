// ignore_for_file: prefer_const_constructors, document_ignores
import 'package:jdiff/jdiff.dart';
import 'package:test/test.dart';

void main() {
  group('PatchDiffer (via JsonPatch.diff)', () {
    // ──────────────────────────────────────────────────────────────────────
    // No-op cases
    // ──────────────────────────────────────────────────────────────────────

    group('no-op (equal documents)', () {
      test('identical empty maps', () {
        expect(JsonPatch.diff({}, {}), isEmpty);
      });
      test('identical scalar', () {
        expect(JsonPatch.diff(42, 42), isEmpty);
      });
      test('identical string', () {
        expect(JsonPatch.diff('hello', 'hello'), isEmpty);
      });
      test('identical null', () {
        expect(JsonPatch.diff(null, null), isEmpty);
      });
      test('identical flat map', () {
        expect(JsonPatch.diff({'a': 1, 'b': 'x'}, {'a': 1, 'b': 'x'}), isEmpty);
      });
      test('identical nested map', () {
        expect(
          JsonPatch.diff({'user': {'name': 'A'}}, {'user': {'name': 'A'}}),
          isEmpty,
        );
      });
      test('identical array', () {
        expect(JsonPatch.diff([1, 2, 3], [1, 2, 3]), isEmpty);
      });
    });

    // ──────────────────────────────────────────────────────────────────────
    // Map diffs
    // ──────────────────────────────────────────────────────────────────────

    group('map diffs', () {
      test('one key changed → one replace', () {
        final ops = JsonPatch.diff({'a': 1}, {'a': 2});
        expect(ops, hasLength(1));
        final op = ops.first as ReplaceOperation;
        expect(op.path, equals('/a'));
        expect(op.value, equals(2));
      });

      test('new key added → one add', () {
        final ops = JsonPatch.diff({'a': 1}, {'a': 1, 'b': 2});
        expect(ops, hasLength(1));
        expect(ops.first, isA<AddOperation>());
        expect((ops.first as AddOperation).path, equals('/b'));
      });

      test('key removed → one remove', () {
        final ops = JsonPatch.diff({'a': 1, 'b': 2}, {'a': 1});
        expect(ops, hasLength(1));
        expect(ops.first, isA<RemoveOperation>());
        expect((ops.first as RemoveOperation).path, equals('/b'));
      });

      test('multiple changes at once', () {
        final ops = JsonPatch.diff(
          {'a': 1, 'b': 2, 'c': 3},
          {'a': 99, 'd': 4},
        );
        final types = ops.map((o) => o.op).toSet();
        expect(types, containsAll(['replace', 'remove', 'add']));
      });

      test('key with special chars → pointer escaping', () {
        final ops = JsonPatch.diff(
          {'a/b': 1},
          {'a/b': 2},
        );
        expect(ops.first.path, equals('/a~1b'));
      });

      test('key with tilde → ~0 escape', () {
        final ops = JsonPatch.diff({'a~b': 1}, {'a~b': 2});
        expect(ops.first.path, equals('/a~0b'));
      });

      test('nested change → correct deep path', () {
        final ops = JsonPatch.diff(
          {'user': {'name': 'Alice', 'age': 30}},
          {'user': {'name': 'Bob', 'age': 30}},
        );
        expect(ops, hasLength(1));
        expect(ops.first.path, equals('/user/name'));
      });

      test('nested add', () {
        final ops = JsonPatch.diff(
          {'user': <String, dynamic>{}},
          {'user': {'email': 'x@x.com'}},
        );
        expect(ops.first, isA<AddOperation>());
        expect(ops.first.path, equals('/user/email'));
      });
    });

    // ──────────────────────────────────────────────────────────────────────
    // Array diffs
    // ──────────────────────────────────────────────────────────────────────

    group('array diffs', () {
      test('element added at end', () {
        final ops = JsonPatch.diff([1, 2], [1, 2, 3]);
        expect(ops, hasLength(1));
        expect(ops.first, isA<AddOperation>());
      });

      test('element removed from end', () {
        final ops = JsonPatch.diff([1, 2, 3], [1, 2]);
        expect(ops, hasLength(1));
        expect(ops.first, isA<RemoveOperation>());
      });

      test('element value changed', () {
        final ops = JsonPatch.diff([1, 2, 3], [1, 99, 3]);
        expect(ops, hasLength(1));
        expect(ops.first, isA<ReplaceOperation>());
      });

      test('element inserted in middle', () {
        final ops = JsonPatch.diff([1, 3], [1, 2, 3]);
        expect(ops, isNotEmpty);
        // Round-trip correctness is the key assertion:
        final result = JsonPatch.apply([1, 3], ops);
        expect(result, equals([1, 2, 3]));
      });

      test('element removed from middle', () {
        final ops = JsonPatch.diff([1, 2, 3], [1, 3]);
        final result = JsonPatch.apply([1, 2, 3], ops);
        expect(result, equals([1, 3]));
      });

      test('completely different arrays', () {
        final ops = JsonPatch.diff([1, 2, 3], [4, 5, 6]);
        final result = JsonPatch.apply([1, 2, 3], ops);
        expect(result, equals([4, 5, 6]));
      });

      test('empty → non-empty', () {
        final ops = JsonPatch.diff([], [1, 2, 3]);
        final result = JsonPatch.apply([], ops);
        expect(result, equals([1, 2, 3]));
      });

      test('non-empty → empty', () {
        final ops = JsonPatch.diff([1, 2, 3], []);
        final result = JsonPatch.apply([1, 2, 3], ops);
        expect(result, equals([]));
      });
    });

    // ──────────────────────────────────────────────────────────────────────
    // Type change
    // ──────────────────────────────────────────────────────────────────────

    group('type change', () {
      test('number → string → replace', () {
        final ops = JsonPatch.diff({'a': 1}, {'a': 'one'});
        expect(ops.first, isA<ReplaceOperation>());
      });

      test('object → array → replace', () {
        final ops = JsonPatch.diff({'a': {'b': 1}}, {'a': [1, 2]});
        expect(ops.first, isA<ReplaceOperation>());
      });

      test('scalar root change', () {
        final ops = JsonPatch.diff(1, 2);
        expect(ops, hasLength(1));
        expect(ops.first, isA<ReplaceOperation>());
      });
    });

    // ──────────────────────────────────────────────────────────────────────
    // Round-trip correctness (the ultimate test)
    // ──────────────────────────────────────────────────────────────────────

    group('round-trip: apply(diff(src, tgt)) == tgt', () {
      void roundTrip(Object? src, Object? tgt) {
        final ops = JsonPatch.diff(src, tgt);
        final result = JsonPatch.apply(src, ops);
        expect(result, equals(tgt),
            reason: 'diff(src, tgt) applied to src should equal tgt');
      }

      test('flat map change', () => roundTrip({'a': 1, 'b': 2}, {'a': 99}));
      test('nested map change', () => roundTrip(
        {'u': {'n': 'A', 'age': 20}},
        {'u': {'n': 'B', 'age': 21, 'verified': true}},
      ));
      test('array change', () => roundTrip([1, 2, 3], [0, 2, 4]));
      test('mixed arrays and maps', () => roundTrip(
        {'tags': ['dart', 'flutter'], 'v': 1},
        {'tags': ['dart', 'pub'], 'v': 2, 'new': 'x'},
      ));
      test('null values', () => roundTrip({'a': null}, {'a': 1}));
      test('boolean change', () => roundTrip({'f': false}, {'f': true}));
      test('deep nesting (4 levels)', () => roundTrip(
        {'a': {'b': {'c': {'d': 1}}}},
        {'a': {'b': {'c': {'d': 99, 'e': 2}}}},
      ));
      test('add many keys', () => roundTrip(
        {},
        {'a': 1, 'b': 2, 'c': 3, 'd': 4},
      ));
      test('remove many keys', () => roundTrip(
        {'a': 1, 'b': 2, 'c': 3, 'd': 4},
        {},
      ));
    });

    // ──────────────────────────────────────────────────────────────────────
    // Serialisation helpers
    // ──────────────────────────────────────────────────────────────────────

    group('toJsonList / fromJsonList', () {
      test('ops survive JSON round-trip', () {
        final ops = JsonPatch.diff({'a': 1, 'b': 2}, {'a': 99, 'c': 3});
        final raw = JsonPatch.toJsonList(ops);
        final restored = JsonPatch.fromJsonList(raw);

        // Types are preserved.
        for (var i = 0; i < ops.length; i++) {
          expect(restored[i].op, equals(ops[i].op));
          expect(restored[i].path, equals(ops[i].path));
        }
      });

      test('applying restored ops gives same result', () {
        final src = {'x': 1, 'y': [1, 2, 3]};
        final tgt = {'x': 2, 'y': [1, 2, 3, 4], 'z': true};

        final raw = JsonPatch.toJsonList(JsonPatch.diff(src, tgt));
        final restored = JsonPatch.fromJsonList(raw);
        expect(JsonPatch.apply(src, restored), equals(tgt));
      });
    });
  });
}
