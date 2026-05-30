// ignore_for_file: prefer_const_constructors, document_ignores
import 'package:jdiff/jdiff.dart';
import 'package:test/test.dart';

void main() {
  group('PatchOperation', () {
    // ──────────────────────────────────────────────────────────────────────
    // fromJson — happy paths
    // ──────────────────────────────────────────────────────────────────────

    group('fromJson() — valid inputs', () {
      test('add', () {
        final op = PatchOperation.fromJson({
          'op': 'add',
          'path': '/foo',
          'value': 42,
        });
        expect(op, isA<AddOperation>());
        expect((op as AddOperation).path, equals('/foo'));
        expect(op.value, equals(42));
        expect(op.op, equals('add'));
      });

      test('add with null value', () {
        final op = PatchOperation.fromJson({
          'op': 'add',
          'path': '/x',
          'value': null,
        });
        expect((op as AddOperation).value, isNull);
      });

      test('remove', () {
        final op = PatchOperation.fromJson({
          'op': 'remove',
          'path': '/bar',
        });
        expect(op, isA<RemoveOperation>());
        expect((op as RemoveOperation).path, equals('/bar'));
      });

      test('replace', () {
        final op = PatchOperation.fromJson({
          'op': 'replace',
          'path': '/baz',
          'value': 'hello',
        });
        expect(op, isA<ReplaceOperation>());
        expect((op as ReplaceOperation).value, equals('hello'));
      });

      test('move', () {
        final op = PatchOperation.fromJson({
          'op': 'move',
          'from': '/a',
          'path': '/b',
        });
        expect(op, isA<MoveOperation>());
        expect((op as MoveOperation).from, equals('/a'));
        expect(op.path, equals('/b'));
      });

      test('copy', () {
        final op = PatchOperation.fromJson({
          'op': 'copy',
          'from': '/src',
          'path': '/dst',
        });
        expect(op, isA<CopyOperation>());
        expect((op as CopyOperation).from, equals('/src'));
      });

      test('test', () {
        final op = PatchOperation.fromJson({
          'op': 'test',
          'path': '/status',
          'value': 'active',
        });
        expect(op, isA<TestOperation>());
        expect((op as TestOperation).value, equals('active'));
      });

      test('complex value (nested map)', () {
        final op = PatchOperation.fromJson({
          'op': 'add',
          'path': '/obj',
          'value': {'a': 1, 'b': [1, 2, 3]},
        });
        expect(
          (op as AddOperation).value,
          equals({'a': 1, 'b': [1, 2, 3]}),
        );
      });
    });

    // ──────────────────────────────────────────────────────────────────────
    // fromJson — error paths
    // ──────────────────────────────────────────────────────────────────────

    group('fromJson() — invalid inputs', () {
      test('missing "op" → throws', () {
        expect(
          () => PatchOperation.fromJson({'path': '/x', 'value': 1}),
          throwsA(isA<JsonPatchException>()),
        );
      });

      test('missing "path" → throws', () {
        expect(
          () => PatchOperation.fromJson({'op': 'add', 'value': 1}),
          throwsA(isA<JsonPatchException>()),
        );
      });

      test('unknown op → throws', () {
        expect(
          () => PatchOperation.fromJson({
            'op': 'mutate',
            'path': '/x',
            'value': 1,
          }),
          throwsA(
            isA<JsonPatchException>().having(
              (e) => e.message,
              'message',
              contains('Unknown RFC 6902 operation'),
            ),
          ),
        );
      });

      test('add without value → throws', () {
        expect(
          () => PatchOperation.fromJson({'op': 'add', 'path': '/x'}),
          throwsA(isA<JsonPatchException>()),
        );
      });

      test('move without "from" → throws', () {
        expect(
          () => PatchOperation.fromJson({'op': 'move', 'path': '/x'}),
          throwsA(isA<JsonPatchException>()),
        );
      });

      test('copy without "from" → throws', () {
        expect(
          () => PatchOperation.fromJson({'op': 'copy', 'path': '/x'}),
          throwsA(isA<JsonPatchException>()),
        );
      });
    });

    // ──────────────────────────────────────────────────────────────────────
    // toJson()
    // ──────────────────────────────────────────────────────────────────────

    group('toJson()', () {
      test('AddOperation round-trip', () {
        const op = AddOperation(path: '/x', value: 1);
        expect(op.toJson(), equals({'op': 'add', 'path': '/x', 'value': 1}));
      });

      test('RemoveOperation round-trip', () {
        const op = RemoveOperation(path: '/y');
        expect(op.toJson(), equals({'op': 'remove', 'path': '/y'}));
      });

      test('ReplaceOperation round-trip', () {
        const op = ReplaceOperation(path: '/z', value: 'v');
        expect(op.toJson(), equals({'op': 'replace', 'path': '/z', 'value': 'v'}));
      });

      test('MoveOperation round-trip', () {
        const op = MoveOperation(from: '/a', path: '/b');
        expect(op.toJson(), equals({'op': 'move', 'from': '/a', 'path': '/b'}));
      });

      test('CopyOperation round-trip', () {
        const op = CopyOperation(from: '/c', path: '/d');
        expect(op.toJson(), equals({'op': 'copy', 'from': '/c', 'path': '/d'}));
      });

      test('TestOperation round-trip', () {
        const op = TestOperation(path: '/s', value: 'ok');
        expect(op.toJson(), equals({'op': 'test', 'path': '/s', 'value': 'ok'}));
      });

      test('toJson() preserves null value', () {
        const op = AddOperation(path: '/n', value: null);
        expect(op.toJson()['value'], isNull);
        expect(op.toJson().containsKey('value'), isTrue);
      });
    });

    // ──────────────────────────────────────────────────────────────────────
    // Equality & hashCode
    // ──────────────────────────────────────────────────────────────────────

    group('equality', () {
      test('same AddOperation → equal', () {
        expect(
          const AddOperation(path: '/x', value: 1),
          equals(const AddOperation(path: '/x', value: 1)),
        );
      });

      test('different value → not equal', () {
        expect(
          const AddOperation(path: '/x', value: 1),
          isNot(equals(const AddOperation(path: '/x', value: 2))),
        );
      });

      test('same RemoveOperation → equal', () {
        expect(
          const RemoveOperation(path: '/y'),
          equals(const RemoveOperation(path: '/y')),
        );
      });

      test('same MoveOperation → equal', () {
        expect(
          const MoveOperation(from: '/a', path: '/b'),
          equals(const MoveOperation(from: '/a', path: '/b')),
        );
      });

      test('deep-equal nested value → equal', () {
        const a = AddOperation(path: '/x', value: {'k': [1, 2]});
        const b = AddOperation(path: '/x', value: {'k': [1, 2]});
        expect(a, equals(b));
      });
    });

    // ──────────────────────────────────────────────────────────────────────
    // toString()
    // ──────────────────────────────────────────────────────────────────────

    group('toString()', () {
      test('AddOperation has readable string', () {
        expect(
          const AddOperation(path: '/x', value: 1).toString(),
          contains('AddOperation'),
        );
      });
      test('MoveOperation shows from and path', () {
        final s = const MoveOperation(from: '/a', path: '/b').toString();
        expect(s, allOf(contains('/a'), contains('/b')));
      });
    });
  });
}
