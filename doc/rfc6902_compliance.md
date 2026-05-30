# RFC 6902 Compliance Matrix — jdiff

This document maps every requirement from [RFC 6902](https://datatracker.ietf.org/doc/html/rfc6902)
and its Appendix A examples to the corresponding test in `test/rfc6902_compliance_test.dart`.

## Section 4 — Operations

| Operation | Status | Test |
|-----------|--------|------|
| 4.1 `add` | ✅ Compliant | `A.1`, `A.2`, `A.10`, `A.16` |
| 4.2 `remove` | ✅ Compliant | `A.3`, `A.4` |
| 4.3 `replace` | ✅ Compliant | `A.5` |
| 4.4 `move` | ✅ Compliant | `A.6`, `A.7` |
| 4.5 `copy` | ✅ Compliant | `copy does not share reference` |
| 4.6 `test` | ✅ Compliant | `A.8`, `A.9`, `A.15` |

## Appendix A — Official Examples

| Example | Description | Status |
|---------|-------------|--------|
| A.1 | Adding an Object Member | ✅ |
| A.2 | Adding an Array Element | ✅ |
| A.3 | Removing an Object Member | ✅ |
| A.4 | Removing an Array Element | ✅ |
| A.5 | Replacing a Value | ✅ |
| A.6 | Moving a Value | ✅ |
| A.7 | Moving an Array Element | ✅ |
| A.8 | Testing a Value: Success | ✅ |
| A.9 | Testing a Value: Failure | ✅ |
| A.10 | Adding a Nested Member Object | ✅ |
| A.11 | Ignoring Unrecognized Elements | ✅ |
| A.12 | Adding to a Non-Existent Target | ✅ |
| A.13 | Invalid JSON Patch Document | ✅ |
| A.14 | `~` Escape Ordering | ✅ |
| A.15 | Comparing Strings and Numbers | ✅ |
| A.16 | Adding an Array Value | ✅ |

## Section 5 — Error Handling

| Requirement | Status |
|-------------|--------|
| Operations are atomic (all-or-nothing) | ✅ |
| `test` failure stops processing | ✅ |
| Invalid `op` throws error | ✅ |
| Move into own subtree is a conflict | ✅ |

## RFC 6901 — JSON Pointer

| Feature | Status |
|---------|--------|
| Basic path traversal | ✅ |
| Array index access | ✅ |
| `-` token (array append) | ✅ |
| `~0` escape for `~` | ✅ |
| `~1` escape for `/` | ✅ |
| Empty string key `""` | ✅ |
| Root pointer `""` | ✅ |
