// ignore_for_file: prefer_const_constructors, document_ignores
import 'package:jdiff/jdiff.dart';
import 'package:test/test.dart';

void main() {
  group('Exceptions', () {
    // ──────────────────────────────────────────────────────────────────────
    // JsonPointerException
    // ──────────────────────────────────────────────────────────────────────

    group('JsonPointerException', () {
      test('implements Exception', () {
        expect(
          const JsonPointerException('msg'),
          isA<Exception>(),
        );
      });

      test('toString includes class name and message', () {
        const e = JsonPointerException('bad pointer');
        expect(e.toString(), contains('JsonPointerException'));
        expect(e.toString(), contains('bad pointer'));
      });

      test('const construction works', () {
        const a = JsonPointerException('x');
        const b = JsonPointerException('x');
        expect(a.message, equals(b.message));
      });
    });

    // ──────────────────────────────────────────────────────────────────────
    // JsonPatchException
    // ──────────────────────────────────────────────────────────────────────

    group('JsonPatchException', () {
      test('implements Exception', () {
        expect(const JsonPatchException('msg'), isA<Exception>());
      });

      test('toString contains message', () {
        const e = JsonPatchException('something failed');
        expect(e.toString(), contains('something failed'));
      });

      test('toString includes [op:] when operation provided', () {
        const e = JsonPatchException('err', operation: 'add');
        expect(e.toString(), contains('[op: add]'));
      });

      test('toString includes [path:] when path provided', () {
        const e = JsonPatchException('err', path: '/x/y');
        expect(e.toString(), contains('[path: /x/y]'));
      });

      test('toString shows both op and path', () {
        const e = JsonPatchException('err', operation: 'replace', path: '/a');
        final s = e.toString();
        expect(s, contains('[op: replace]'));
        expect(s, contains('[path: /a]'));
      });

      test('operation and path default to null', () {
        const e = JsonPatchException('bare');
        expect(e.operation, isNull);
        expect(e.path, isNull);
      });
    });

    // ──────────────────────────────────────────────────────────────────────
    // JsonPatchTestFailedException
    // ──────────────────────────────────────────────────────────────────────

    group('JsonPatchTestFailedException', () {
      test('is a JsonPatchException', () {
        expect(
          JsonPatchTestFailedException(
            path: '/x',
            expected: 1,
            actual: 2,
          ),
          isA<JsonPatchException>(),
        );
      });

      test('carries expected and actual values', () {
        final e = JsonPatchTestFailedException(
          path: '/v',
          expected: 'foo',
          actual: 'bar',
        );
        expect(e.expected, equals('foo'));
        expect(e.actual, equals('bar'));
      });

      test('toString mentions expected and actual', () {
        final e = JsonPatchTestFailedException(
          path: '/v',
          expected: 42,
          actual: 0,
        );
        expect(e.toString(), anyOf(contains('"42"'), contains('42')));
        expect(e.toString(), anyOf(contains('"0"'), contains('0')));
      });

      test('operation is "test"', () {
        final e = JsonPatchTestFailedException(
          path: '/v',
          expected: 1,
          actual: 2,
        );
        expect(e.operation, equals('test'));
      });

      test('path is preserved', () {
        final e = JsonPatchTestFailedException(
          path: '/a/b/c',
          expected: null,
          actual: 1,
        );
        expect(e.path, equals('/a/b/c'));
      });

      test('thrown by apply on test failure', () {
        JsonPatchTestFailedException? caught;
        try {
          JsonPatch.apply({'v': 1}, [TestOperation(path: '/v', value: 2)]);
        } on JsonPatchTestFailedException catch (e) {
          caught = e;
        }
        expect(caught, isNotNull);
        expect(caught!.expected, equals(2));
        expect(caught.actual, equals(1));
      });
    });

    // ──────────────────────────────────────────────────────────────────────
    // JsonPatchConflictException
    // ──────────────────────────────────────────────────────────────────────

    group('JsonPatchConflictException', () {
      test('is a JsonPatchException', () {
        expect(
          const JsonPatchConflictException(from: '/a', path: '/a/b'),
          isA<JsonPatchException>(),
        );
      });

      test('operation is "move"', () {
        const e = JsonPatchConflictException(from: '/a', path: '/a/b');
        expect(e.operation, equals('move'));
      });

      test('thrown for illegal move', () {
        expect(
          () => JsonPatch.apply(
            {'a': {'b': 1}},
            [MoveOperation(from: '/a', path: '/a/c')],
          ),
          throwsA(isA<JsonPatchConflictException>()),
        );
      });

      test('toString contains from and path', () {
        const e = JsonPatchConflictException(from: '/parent', path: '/parent/child');
        final s = e.toString();
        expect(s, contains('/parent'));
        expect(s, contains('/parent/child'));
      });
    });
  });
}
