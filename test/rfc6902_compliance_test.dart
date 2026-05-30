// ignore_for_file: prefer_const_constructors, document_ignores
/// Official compliance tests for RFC 6902.
///
/// These test cases are taken directly from:
///   - RFC 6902 Appendix A (https://datatracker.ietf.org/doc/html/rfc6902#appendix-A)
///   - The JSON Patch tests community suite
///     (https://github.com/json-patch/json-patch-tests)
///
/// Every test is annotated with the section/test-case reference so failures
/// can be traced back to the spec.
library;

import 'package:jdiff/jdiff.dart';
import 'package:test/test.dart';

void main() {
  // ──────────────────────────────────────────────────────────────────────────
  // RFC 6902 Appendix A — Official Examples
  // ──────────────────────────────────────────────────────────────────────────

  group('RFC 6902 — Appendix A', () {
    test('A.1  Adding an Object Member', () {
      final doc = {'foo': 'bar'};
      final result = JsonPatch.apply(
        doc,
        [AddOperation(path: '/baz', value: 'qux')],
      );
      expect(result, equals({'foo': 'bar', 'baz': 'qux'}));
    });

    test('A.2  Adding an Array Element', () {
      final doc = {
        'foo': ['bar', 'baz'],
      };
      final result = JsonPatch.apply(
        doc,
        [AddOperation(path: '/foo/1', value: 'qux')],
      );
      expect(result, equals({'foo': ['bar', 'qux', 'baz']}));
    });

    test('A.3  Removing an Object Member', () {
      final doc = {'baz': 'qux', 'foo': 'bar'};
      final result = JsonPatch.apply(doc, [RemoveOperation(path: '/baz')]);
      expect(result, equals({'foo': 'bar'}));
    });

    test('A.4  Removing an Array Element', () {
      final doc = {
        'foo': ['bar', 'qux', 'baz'],
      };
      final result = JsonPatch.apply(doc, [RemoveOperation(path: '/foo/1')]);
      expect(result, equals({'foo': ['bar', 'baz']}));
    });

    test('A.5  Replacing a Value', () {
      final doc = {'baz': 'qux', 'foo': 'bar'};
      final result = JsonPatch.apply(
        doc,
        [ReplaceOperation(path: '/baz', value: 'boo')],
      );
      expect(result, equals({'baz': 'boo', 'foo': 'bar'}));
    });

    test('A.6  Moving a Value', () {
      final doc = {
        'foo': {
          'bar': 'baz',
          'waldo': 'fred',
        },
        'qux': {'corge': 'grault'},
      };
      final result = JsonPatch.apply(
        doc,
        [MoveOperation(from: '/foo/waldo', path: '/qux/thud')],
      );
      expect(result, equals({
        'foo': {'bar': 'baz'},
        'qux': {'corge': 'grault', 'thud': 'fred'},
      }));
    });

    test('A.7  Moving an Array Element', () {
      final doc = {
        'foo': ['all', 'grass', 'cows', 'eat'],
      };
      final result = JsonPatch.apply(
        doc,
        [MoveOperation(from: '/foo/1', path: '/foo/3')],
      );
      // Remove index 1 ("grass") → ["all","cows","eat"]
      // Insert at index 3 ("grass") → ["all","cows","eat","grass"]
      expect(result, equals({
        'foo': ['all', 'cows', 'eat', 'grass'],
      }));
    });

    test('A.8  Testing a Value: Success', () {
      final doc = {
        'baz': 'qux',
        'foo': ['a', 2, 'c'],
      };
      expect(
        () => JsonPatch.apply(doc, [
          TestOperation(path: '/baz', value: 'qux'),
          TestOperation(path: '/foo/0', value: 'a'),
        ]),
        returnsNormally,
      );
    });

    test('A.9  Testing a Value: Failure', () {
      final doc = {'baz': 'qux'};
      expect(
        () => JsonPatch.apply(doc, [TestOperation(path: '/baz', value: 'bar')]),
        throwsA(isA<JsonPatchTestFailedException>()),
      );
    });

    test('A.10  Adding a Nested Member Object', () {
      final doc = {'foo': 'bar'};
      final result = JsonPatch.apply(
        doc,
        [AddOperation(path: '/child', value: {'grandchild': <String, dynamic>{}})],
      );
      expect(result, equals({
        'foo': 'bar',
        'child': {'grandchild': <String, dynamic>{}},
      }));
    });

    test('A.11  Ignoring Unrecognized Elements', () {
      // Extra fields beyond "op", "path", "value" should be silently ignored.
      final op = PatchOperation.fromJson({
        'op': 'add',
        'path': '/extra',
        'value': 1,
        'unknown_field': 'ignored',
      });
      expect(op, isA<AddOperation>());
    });

    test('A.12  Adding to a Non-Existent Target (error)', () {
      // RFC §5: If the target location specifies a parent that does not exist,
      // the server must return an error.
      expect(
        () => JsonPatch.apply({}, [AddOperation(path: '/a/b', value: 1)]),
        throwsA(isA<JsonPatchException>()),
      );
    });

    test('A.13  Invalid JSON Patch Document — unknown op', () {
      expect(
        () => PatchOperation.fromJson({'op': 'increment', 'path': '/a'}),
        throwsA(isA<JsonPatchException>()),
      );
    });

    test('A.14  ~ Escape Ordering', () {
      // Key "m~n" is encoded as "m~0n" in pointer.
      final doc = {
        'foo': 1,
        'm~n': 8,
      };
      expect(JsonPointer.parse('/m~0n').get(doc), equals(8));
    });

    test('A.15  Comparing Strings and Numbers', () {
      // "1" (string) ≠ 1 (number).
      expect(
        () => JsonPatch.apply(
          {'a': '1'},
          [TestOperation(path: '/a', value: 1)],
        ),
        throwsA(isA<JsonPatchTestFailedException>()),
      );
    });

    test('A.16  Adding an Array Value', () {
      final doc = {'foo': ['bar']};
      final result = JsonPatch.apply(
        doc,
        [AddOperation(path: '/foo/-', value: ['abc', 'def'])],
      );
      expect(result, equals({
        'foo': [
          'bar',
          ['abc', 'def'],
        ],
      }));
    });
  });

  // ──────────────────────────────────────────────────────────────────────────
  // Community test suite — additional edge cases
  // ──────────────────────────────────────────────────────────────────────────

  group('Community tests — edge cases', () {
    test('empty string key in object', () {
      // RFC 6901: "" is a valid key; /'' accesses it.
      final doc = {'': 0, ' ': 7};
      expect(JsonPointer.parse('/').get(doc), equals(0));
      expect(JsonPointer.parse('/ ').get(doc), equals(7));
    });

    test('add to root replaces document entirely', () {
      final result = JsonPatch.apply(
        {'a': 1},
        [AddOperation(path: '', value: {'b': 2})],
      );
      expect(result, equals({'b': 2}));
    });

    test('remove from array adjusts subsequent indices', () {
      final result = JsonPatch.apply(
        [0, 1, 2, 3],
        [
          RemoveOperation(path: '/1'), // removes 1 → [0, 2, 3]
          RemoveOperation(path: '/1'), // removes 2 → [0, 3]
        ],
      );
      expect(result, equals([0, 3]));
    });

    test('null is a valid test value', () {
      expect(
        () => JsonPatch.apply(
          {'n': null},
          [TestOperation(path: '/n', value: null)],
        ),
        returnsNormally,
      );
    });

    test('false ≠ null (test fails)', () {
      expect(
        () => JsonPatch.apply(
          {'v': false},
          [TestOperation(path: '/v', value: null)],
        ),
        throwsA(isA<JsonPatchTestFailedException>()),
      );
    });

    test('0 ≠ false (test fails)', () {
      expect(
        () => JsonPatch.apply(
          {'v': 0},
          [TestOperation(path: '/v', value: false)],
        ),
        throwsA(isA<JsonPatchTestFailedException>()),
      );
    });

    test('nested test: deep object equality', () {
      expect(
        () => JsonPatch.apply(
          {'a': {'b': {'c': [1, 2, 3]}}},
          [TestOperation(path: '/a/b', value: {'c': [1, 2, 3]})],
        ),
        returnsNormally,
      );
    });

    test('copy does not share reference with original', () {
      final original = {'data': [1, 2, 3]};
      final result = JsonPatch.apply(
        original,
        [CopyOperation(from: '/data', path: '/backup')],
      ) as Map;
      // Mutating the copy's list should not change original.
      (result['backup'] as List).add(4);
      expect((result['data'] as List).length, equals(3));
    });

    test('move cannot move into own subtree — conflict error', () {
      expect(
        () => JsonPatch.apply(
          {'foo': {'bar': 1}},
          [MoveOperation(from: '/foo', path: '/foo/bar')],
        ),
        throwsA(isA<JsonPatchConflictException>()),
      );
    });

    test('multiple test ops all pass → document unchanged', () {
      final doc = {'v': 1, 'status': 'ok', 'list': [1, 2, 3]};
      final result = JsonPatch.apply(doc, [
        TestOperation(path: '/v', value: 1),
        TestOperation(path: '/status', value: 'ok'),
        TestOperation(path: '/list/2', value: 3),
      ]);
      expect(result, equals(doc));
    });

    test('patch with empty ops list → document unchanged', () {
      final doc = {'a': 1};
      expect(JsonPatch.apply(doc, const []), equals(doc));
    });

    test('applyJson convenience method', () {
      final result = JsonPatch.applyJson({'x': 1}, [
        {'op': 'add', 'path': '/y', 'value': 2},
      ]);
      expect(result, equals({'x': 1, 'y': 2}));
    });

    test('patch() convenience (diff + apply) equals target', () {
      final src = {'a': 1, 'b': [1, 2], 'c': {'d': 'old'}};
      final tgt = {'a': 2, 'b': [1, 3], 'c': {'d': 'new'}, 'e': true};
      expect(JsonPatch.patch(src, tgt), equals(tgt));
    });
  });
}
