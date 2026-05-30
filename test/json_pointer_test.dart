// ignore_for_file: prefer_const_constructors, document_ignores
import 'package:jdiff/jdiff.dart';
import 'package:test/test.dart';

void main() {
  group('JsonPointer', () {
    // ──────────────────────────────────────────────────────────────────────
    // Parsing
    // ──────────────────────────────────────────────────────────────────────

    group('parse()', () {
      test('empty string → root pointer', () {
        final p = JsonPointer.parse('');
        expect(p.isRoot, isTrue);
        expect(p.tokens, isEmpty);
        expect(p.depth, equals(0));
        expect(p.toString(), equals(''));
      });

      test('single-level path', () {
        final p = JsonPointer.parse('/foo');
        expect(p.tokens, equals(['foo']));
        expect(p.depth, equals(1));
      });

      test('multi-level path', () {
        final p = JsonPointer.parse('/a/b/c');
        expect(p.tokens, equals(['a', 'b', 'c']));
        expect(p.depth, equals(3));
      });

      test('array index token', () {
        final p = JsonPointer.parse('/list/2');
        expect(p.tokens, equals(['list', '2']));
      });

      test('end-of-array token "-"', () {
        final p = JsonPointer.parse('/list/-');
        expect(p.lastToken, equals('-'));
      });

      test('RFC 6901: ~1 decodes to /', () {
        final p = JsonPointer.parse('/foo~1bar');
        expect(p.tokens, equals(['foo/bar']));
      });

      test('RFC 6901: ~0 decodes to ~', () {
        final p = JsonPointer.parse('/foo~0bar');
        expect(p.tokens, equals(['foo~bar']));
      });

      test('RFC 6901: ~01 decodes to ~/ (not ~1)', () {
        // "~01" → first ~0 becomes ~ then remaining "1" → "~1"
        final p = JsonPointer.parse('/~01');
        expect(p.tokens, equals(['~1']));
      });

      test('empty token between slashes', () {
        final p = JsonPointer.parse('/a//b');
        expect(p.tokens, equals(['a', '', 'b']));
      });

      test('invalid: no leading slash → throws', () {
        expect(
          () => JsonPointer.parse('invalid'),
          throwsA(
            isA<JsonPointerException>().having(
              (e) => e.message,
              'message',
              contains('"/"'),
            ),
          ),
        );
      });
    });

    // ──────────────────────────────────────────────────────────────────────
    // Static constructors
    // ──────────────────────────────────────────────────────────────────────

    group('root constant', () {
      test('is root', () {
        expect(JsonPointer.root.isRoot, isTrue);
      });
      test('serialises to empty string', () {
        expect(JsonPointer.root.toString(), equals(''));
      });
    });

    group('fromTokens()', () {
      test('builds correct pointer', () {
        final p = JsonPointer.fromTokens(['user', 'address', 'city']);
        expect(p.toString(), equals('/user/address/city'));
      });
    });

    // ──────────────────────────────────────────────────────────────────────
    // Properties
    // ──────────────────────────────────────────────────────────────────────

    group('lastToken', () {
      test('returns last token', () {
        expect(JsonPointer.parse('/a/b/c').lastToken, equals('c'));
      });
      test('throws on root', () {
        expect(
          () => JsonPointer.root.lastToken,
          throwsA(isA<JsonPointerException>()),
        );
      });
    });

    group('parent', () {
      test('returns parent pointer', () {
        expect(
          JsonPointer.parse('/a/b/c').parent,
          equals(JsonPointer.parse('/a/b')),
        );
      });
      test('one level deep → root', () {
        expect(JsonPointer.parse('/a').parent, equals(JsonPointer.root));
      });
      test('throws on root', () {
        expect(
          () => JsonPointer.root.parent,
          throwsA(isA<JsonPointerException>()),
        );
      });
    });

    // ──────────────────────────────────────────────────────────────────────
    // get()
    // ──────────────────────────────────────────────────────────────────────

    group('get()', () {
      final doc = <String, dynamic>{
        'name': 'Alice',
        'address': <String, dynamic>{
          'city': 'Riyadh',
          'zip': '12345',
          'nested': <String, dynamic>{'deep': 'value'},
        },
        'scores': <dynamic>[10, 20, 30],
        'nullField': null,
      };

      test('root pointer returns document itself', () {
        expect(JsonPointer.root.get(doc), same(doc));
      });

      test('top-level key', () {
        expect(JsonPointer.parse('/name').get(doc), equals('Alice'));
      });

      test('nested key (depth 2)', () {
        expect(
          JsonPointer.parse('/address/city').get(doc),
          equals('Riyadh'),
        );
      });

      test('deeply nested key (depth 3)', () {
        expect(
          JsonPointer.parse('/address/nested/deep').get(doc),
          equals('value'),
        );
      });

      test('array element by index', () {
        expect(JsonPointer.parse('/scores/0').get(doc), equals(10));
        expect(JsonPointer.parse('/scores/1').get(doc), equals(20));
        expect(JsonPointer.parse('/scores/2').get(doc), equals(30));
      });

      test('null value is returned correctly', () {
        expect(JsonPointer.parse('/nullField').get(doc), isNull);
      });

      test('missing key throws JsonPointerException', () {
        expect(
          () => JsonPointer.parse('/missing').get(doc),
          throwsA(isA<JsonPointerException>()),
        );
      });

      test('out-of-bounds index throws JsonPointerException', () {
        expect(
          () => JsonPointer.parse('/scores/99').get(doc),
          throwsA(isA<JsonPointerException>()),
        );
      });

      test('"-" token on read throws JsonPointerException', () {
        expect(
          () => JsonPointer.parse('/scores/-').get(doc),
          throwsA(isA<JsonPointerException>()),
        );
      });

      test('navigating into a scalar throws JsonPointerException', () {
        expect(
          () => JsonPointer.parse('/name/x').get(doc),
          throwsA(isA<JsonPointerException>()),
        );
      });
    });

    // ──────────────────────────────────────────────────────────────────────
    // exists()
    // ──────────────────────────────────────────────────────────────────────

    group('exists()', () {
      final doc = {'a': 1, 'b': null};

      test('existing key → true', () {
        expect(JsonPointer.parse('/a').exists(doc), isTrue);
      });
      test('null-valued key → true', () {
        expect(JsonPointer.parse('/b').exists(doc), isTrue);
      });
      test('missing key → false', () {
        expect(JsonPointer.parse('/c').exists(doc), isFalse);
      });
      test('"-" always → false', () {
        expect(JsonPointer.parse('/list/-').exists({'list': [1]}), isFalse);
      });
    });

    // ──────────────────────────────────────────────────────────────────────
    // set()
    // ──────────────────────────────────────────────────────────────────────

    group('set()', () {
      test('sets a top-level key', () {
        final result = JsonPointer.parse('/x').set({'x': 1}, 99);
        expect(result, equals({'x': 99}));
      });

      test('creates a new key', () {
        final result = JsonPointer.parse('/y').set({'x': 1}, 2);
        expect((result as Map)['y'], equals(2));
      });

      test('root → replaces document', () {
        expect(JsonPointer.root.set({'a': 1}, 42), equals(42));
      });

      test('nested set', () {
        final result = JsonPointer.parse('/a/b').set({'a': {'b': 1}}, 99);
        expect((result as Map)['a']['b'], equals(99));
      });

      test('does not mutate original', () {
        final orig = {'x': 1};
        JsonPointer.parse('/x').set(orig, 99);
        expect(orig['x'], equals(1));
      });
    });

    // ──────────────────────────────────────────────────────────────────────
    // insert()
    // ──────────────────────────────────────────────────────────────────────

    group('insert()', () {
      test('inserts into array at index', () {
        final result = JsonPointer.parse('/arr/1').insert({'arr': [1, 2, 3]}, 99);
        expect((result as Map)['arr'], equals([1, 99, 2, 3]));
      });

      test('insert at end via "-"', () {
        final result = JsonPointer.parse('/arr/-').insert({'arr': [1, 2]}, 3);
        expect((result as Map)['arr'], equals([1, 2, 3]));
      });
    });

    // ──────────────────────────────────────────────────────────────────────
    // remove()
    // ──────────────────────────────────────────────────────────────────────

    group('remove()', () {
      test('removes existing key', () {
        final result = JsonPointer.parse('/b').remove({'a': 1, 'b': 2});
        expect(result, equals({'a': 1}));
      });

      test('removes array element', () {
        final result = JsonPointer.parse('/arr/1').remove({'arr': [10, 20, 30]});
        expect((result as Map)['arr'], equals([10, 30]));
      });

      test('throws on root', () {
        expect(
          () => JsonPointer.root.remove({'a': 1}),
          throwsA(isA<JsonPointerException>()),
        );
      });

      test('throws when key missing', () {
        expect(
          () => JsonPointer.parse('/missing').remove({'a': 1}),
          throwsA(isA<JsonPointerException>()),
        );
      });
    });

    // ──────────────────────────────────────────────────────────────────────
    // isDescendantOf()
    // ──────────────────────────────────────────────────────────────────────

    group('isDescendantOf()', () {
      test('/a/b/c is descendant of /a/b', () {
        expect(
          JsonPointer.parse('/a/b/c').isDescendantOf(JsonPointer.parse('/a/b')),
          isTrue,
        );
      });
      test('/a/b is NOT descendant of /a/b (not proper)', () {
        expect(
          JsonPointer.parse('/a/b').isDescendantOf(JsonPointer.parse('/a/b')),
          isFalse,
        );
      });
      test('/x is NOT descendant of /a/b', () {
        expect(
          JsonPointer.parse('/x').isDescendantOf(JsonPointer.parse('/a/b')),
          isFalse,
        );
      });
      test('anything is descendant of root', () {
        expect(
          JsonPointer.parse('/a/b').isDescendantOf(JsonPointer.root),
          isTrue,
        );
      });
    });

    // ──────────────────────────────────────────────────────────────────────
    // child()
    // ──────────────────────────────────────────────────────────────────────

    group('child()', () {
      test('appends token', () {
        expect(
          JsonPointer.parse('/a').child('b').toString(),
          equals('/a/b'),
        );
      });
      test('escapes token with / in child()', () {
        expect(
          JsonPointer.parse('/a').child('b/c').toString(),
          equals('/a/b~1c'),
        );
      });
    });

    // ──────────────────────────────────────────────────────────────────────
    // toString() / serialisation
    // ──────────────────────────────────────────────────────────────────────

    group('toString()', () {
      test('round-trips /a/b/c', () {
        const s = '/a/b/c';
        expect(JsonPointer.parse(s).toString(), equals(s));
      });

      test('encodes ~ as ~0', () {
        final p = JsonPointer.fromTokens(['a~b']);
        expect(p.toString(), equals('/a~0b'));
      });

      test('encodes / as ~1', () {
        final p = JsonPointer.fromTokens(['a/b']);
        expect(p.toString(), equals('/a~1b'));
      });

      test('root serialises to empty string', () {
        expect(JsonPointer.root.toString(), equals(''));
      });
    });

    // ──────────────────────────────────────────────────────────────────────
    // Equality & hashing
    // ──────────────────────────────────────────────────────────────────────

    group('equality', () {
      test('same path → equal', () {
        expect(
          JsonPointer.parse('/a/b'),
          equals(JsonPointer.parse('/a/b')),
        );
      });
      test('different paths → not equal', () {
        expect(
          JsonPointer.parse('/a/b'),
          isNot(equals(JsonPointer.parse('/a/c'))),
        );
      });
      test('hash codes match for equal pointers', () {
        expect(
          JsonPointer.parse('/x/y').hashCode,
          equals(JsonPointer.parse('/x/y').hashCode),
        );
      });
    });
  });
}
