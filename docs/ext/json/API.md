# eu-json — API Reference

> Auto-generated from `--**` docstrings in `include/ext/json/` by `gen_ext_docs.py`.

## Modules

- [`codec.e`](#codec) — 12 routines, 5 constants
- [`doc.e`](#doc) — 76 routines, 35 constants
- [`json_threaded.e`](#json-threaded) — 3 routines, 0 constants
- [`loader.e`](#loader) — 8 routines, 8 constants

## `codec.e`

### Constants

| Name | Description |
| :--- | :--- |
| `JSON_NULL` | Sentinel representing JSON `null` (use `is_json_null(x)` to test). |
| `JSON_TRUE` | Sentinel representing JSON `true` in typed mode. |
| `JSON_FALSE` | Sentinel representing JSON `false` in typed mode. |
| `JSON_OBJECT` | Tag for typed object nodes: `{JSON_OBJECT, {{key, val}, ...}}`. |
| `JSON_ARRAY` | Tag for typed array nodes: `{JSON_ARRAY, {elem1, elem2, ...}}`. |

### Routines

#### `is_json_null`

```euphoria
public function is_json_null(object x)
```

Return `1` if `x` is the `JSON_NULL` sentinel, else `0`.
Safely handles empty and 1-element sequences.

#### `is_json_bool`

```euphoria
public function is_json_bool(object x)
```

Return `1` if `x` is either `JSON_TRUE` or `JSON_FALSE`, else `0`.

#### `is_json_object`

```euphoria
public function is_json_object(object x)
```

Return `1` if `x` is a typed JSON object node `{JSON_OBJECT, pairs}`, else `0`.

#### `is_json_array`

```euphoria
public function is_json_array(object x)
```

Return `1` if `x` is a typed JSON array node `{JSON_ARRAY, items}`, else `0`.

#### `json_decode_val`

```euphoria
public function json_decode_val(atom val)
```

Recursively decode an immutable value handle using simple Layer 1 representation:
`std/map.e` for objects, plain sequences for arrays, UTF-8 strings, numbers,
`1`/`0` booleans, and `JSON_NULL`.

Note: `std/map.e` handles live in thread-local `eumem:ram_space` and must not
be shared across threads. Use `json_decode_val_typed()` for cross-thread sharing.

#### `json_decode`

```euphoria
public function json_decode(sequence text, atom flags = 0)
```

Decode a UTF-8 JSON (or JSON5) string into ergonomic Layer 1 Euphoria values.

Objects become `std/map.e` maps (`map:get`, `map:nested_get`), arrays become plain
sequences, booleans become `1`/`0`, and `null` becomes `JSON_NULL`.

Parameters:
- `text`: UTF-8 JSON (or JSON5) input string.
- `flags`: optional `EUJSON_READ_*` bitmask (default `0`).

Returns:
Decoded value, or `JSON_NULL` on parse error (check `json_last_error()`).

#### `json_decode_val_typed`

```euphoria
public function json_decode_val_typed(atom val)
```

Recursively decode an immutable value handle using strict, lossless, thread-safe
Layer 2 representation (`{JSON_OBJECT, pairs}`, `{JSON_ARRAY, items}`, `JSON_TRUE`,
`JSON_FALSE`, `JSON_NULL`, atoms, and plain UTF-8 strings).

#### `json_decode_typed`

```euphoria
public function json_decode_typed(sequence text, atom flags = 0)
```

Decode a UTF-8 JSON (or JSON5) string into strict typed pure Euphoria sequences
suitable for lossless round-tripping and cross-thread sharing (`shared_freeze()`).

Parameters:
- `text`: UTF-8 JSON (or JSON5) input string.
- `flags`: optional `EUJSON_READ_*` bitmask (default `0`).

Returns:
Typed value tree, or `JSON_NULL` on parse error (check `json_last_error()`).

#### `json_get`

```euphoria
public function json_get(object text_or_doc, sequence pointer, object default = JSON_NULL, atom flags = 0)
```

Resolve an RFC 6901 JSON Pointer on either raw JSON text or a document handle
and decode the matched value using simple Layer 1 decoding.

Parameters:
- `text_or_doc`: UTF-8 JSON string or document handle from `json_parse()`.
- `pointer`: JSON Pointer path, e.g. `"/users/0/name"`.
- `default`: returned when parsing fails or `pointer` does not exist.
- `flags`: optional `EUJSON_READ_*` bitmask when passing raw text (default `0`).

Returns:
Decoded value at `pointer`, or `default` if absent.

Example:
```euphoria
sequence name = json_get(`{"users":[{"name":"Alice"}]}`, "/users/0/name", "anon")
```

#### `json_encode`

```euphoria
public function json_encode(object val, atom pretty = 0)
```

Encode plain Euphoria values or typed JSON nodes to a UTF-8 JSON string.

Bare `{}` encodes as `[]`. Never calls `map:map()` recursively on integer atoms
(avoiding `std/map.e` handle collisions with `1, 2, 3, ...`). Use `json_encode_map()`
for flat maps or `json_encode_typed()` for nested strict round-trips.

Parameters:
- `val`: Euphoria value or typed node to serialize.
- `pretty`: `0` (compact), `2` (2-space indent), `1`/`4` (4-space indent), or raw `EUJSON_WRITE_*` flags.

Returns:
Serialized JSON string.

#### `json_encode_map`

```euphoria
public function json_encode_map(map:map m, atom pretty = 0)
```

Encode a flat `std/map.e` object safely without ambiguous recursive `map:map()` checks.
Values may be scalars, strings, arrays, `JSON_NULL`/`TRUE`/`FALSE`, or typed nodes.

Parameters:
- `m`: `std/map.e` map handle.
- `pretty`: `0` (compact), `2` (2-space indent), `1`/`4` (4-space indent), or raw `EUJSON_WRITE_*` flags.

Returns:
Serialized JSON object string.

#### `json_encode_typed`

```euphoria
public function json_encode_typed(object val, atom pretty = 0)
```

Strictly encode a typed value tree produced by `json_decode_typed()`.
Every bare sequence (including `{}` and control bytes) is encoded as a UTF-8 string,
guaranteeing 100% lossless round-tripping.

Parameters:
- `val`: typed JSON value tree.
- `pretty`: `0` (compact), `2` (2-space indent), `1`/`4` (4-space indent), or raw `EUJSON_WRITE_*` flags.

Returns:
Serialized JSON string.

## `doc.e`

### Constants

| Name | Description |
| :--- | :--- |
| `EUJSON_TYPE_NONE` | No value / NULL pointer. |
| `EUJSON_TYPE_NULL` | JSON `null`. |
| `EUJSON_TYPE_BOOL` | JSON boolean (`true` / `false`). |
| `EUJSON_TYPE_INT64` | Signed integer fitting in `int64_t`. |
| `EUJSON_TYPE_UINT64` | Unsigned integer greater than `INT64_MAX` (up to `UINT64_MAX`). |
| `EUJSON_TYPE_DOUBLE` | IEEE 754 floating-point number (`double`). |
| `EUJSON_TYPE_STR` | UTF-8 string (may contain embedded NUL bytes). |
| `EUJSON_TYPE_ARRAY` | JSON array. |
| `EUJSON_TYPE_OBJECT` | JSON object. |
| `EUJSON_TYPE_RAW` | Raw numeric/literal slice (when `EUJSON_READ_NUMBER_AS_RAW` or `BIGNUM_AS_RAW` is used). |
| `EUJSON_READ_NOFLAG` | Strict RFC 8259 parsing. |
| `EUJSON_READ_STOP_WHEN_DONE` | Stop after the first JSON value (useful for NDJSON streaming). |
| `EUJSON_READ_ALLOW_TRAILING_COMMAS` | Allow trailing commas in arrays and objects. |
| `EUJSON_READ_ALLOW_COMMENTS` | Allow C-style `//` and `/* ... */` comments. |
| `EUJSON_READ_ALLOW_INF_AND_NAN` | Allow `Inf`, `Infinity`, and `NaN` literals. |
| `EUJSON_READ_NUMBER_AS_RAW` | Read all numbers as raw strings (`EUJSON_TYPE_RAW`). |
| `EUJSON_READ_ALLOW_INVALID_UNICODE` | Allow invalid UTF-8 bytes in string values. |
| `EUJSON_READ_BIGNUM_AS_RAW` | Read integers/floats that overflow 64-bit/double as raw strings. |
| `EUJSON_READ_ALLOW_BOM` | Skip a leading UTF-8 BOM if present. |
| `EUJSON_READ_ALLOW_EXT_NUMBER` | Allow hex numbers, leading/trailing dots, and leading `+`. |
| `EUJSON_READ_ALLOW_EXT_ESCAPE` | Allow extended escape sequences (`\a`, `\v`, `\xNN`, etc.). |
| `EUJSON_READ_ALLOW_EXT_WHITESPACE` | Allow extended Unicode whitespace characters. |
| `EUJSON_READ_ALLOW_SINGLE_QUOTED` | Allow single-quoted strings. |
| `EUJSON_READ_ALLOW_UNQUOTED_KEY` | Allow unquoted object keys. |
| `EUJSON_READ_JSON5` | Full JSON5 compatibility flag set (comments, trailing commas, single quotes, unquoted keys, etc.). |
| `EUJSON_WRITE_NOFLAG` | Compact output with no extra whitespace. |
| `EUJSON_WRITE_PRETTY` | Pretty-print with 4-space indentation. |
| `EUJSON_WRITE_ESCAPE_UNICODE` | Escape non-ASCII characters as `\uXXXX`. |
| `EUJSON_WRITE_ESCAPE_SLASHES` | Escape forward slashes as `\/`. |
| `EUJSON_WRITE_ALLOW_INF_AND_NAN` | Serialize `Inf` and `NaN` literals (non-standard). |
| `EUJSON_WRITE_INF_AND_NAN_AS_NULL` | Serialize `Inf` and `NaN` as `null` (overrides `ALLOW_INF_AND_NAN`). |
| `EUJSON_WRITE_ALLOW_INVALID_UNICODE` | Allow invalid UTF-8 bytes when serializing strings. |
| `EUJSON_WRITE_PRETTY_TWO_SPACES` | Pretty-print with 2-space indentation (overrides `EUJSON_WRITE_PRETTY`). |
| `EUJSON_WRITE_NEWLINE_AT_END` | Append a trailing `\n` (helpful for NDJSON). |
| `EUJSON_WRITE_LOWERCASE_HEX` | Use lowercase hex digits for `\uXXXX` escapes. |

### Routines

#### `json_version`

```euphoria
public function json_version()
```

Return the `eu-json` shim version string (e.g. `"0.1.0"`).

Returns:
A UTF-8 string identifying the loaded `eu-json` library version.

#### `json_yyjson_version`

```euphoria
public function json_yyjson_version()
```

Return the embedded `yyjson` version string (e.g. `"0.13.0"`).

Returns:
A UTF-8 string identifying the compiled `yyjson` version.

#### `json_reader_depth_limit`

```euphoria
public function json_reader_depth_limit()
```

Return the maximum nesting depth enforced by the JSON reader.

Returns:
Positive integer depth limit (compiled default: `512`).

#### `json_writer_depth_limit`

```euphoria
public function json_writer_depth_limit()
```

Return the maximum nesting depth enforced by the JSON writer.

Returns:
Positive integer depth limit (compiled default: `512`).

#### `json_clear_error`

```euphoria
public procedure json_clear_error()
```

Clear the calling thread's last error state (`_Thread_local`).

#### `json_last_error`

```euphoria
public function json_last_error()
```

Return the last error recorded on the calling thread (`_Thread_local`).

Returns:
A 4-element sequence `{code, msg, line, col}` where `code` is `0` when no error
occurred, `msg` is the diagnostic string, and `line`/`col` are 1-based positions (`0` if N/A).

#### `json_parse`

```euphoria
public function json_parse(sequence text, atom flags = 0)
```

Parse a UTF-8 JSON (or JSON5) string into an immutable document handle.

Supports embedded NUL bytes via explicit length passing. Caller must release
non-zero handles with `json_free()`.

Parameters:
- `text`: UTF-8 JSON input string.
- `flags`: optional `EUJSON_READ_*` bitmask (default `0`, strict RFC 8259).

Returns:
Document handle (`> 0`) on success, or `0` on failure (check `json_last_error()`).

#### `json_parse_file`

```euphoria
public function json_parse_file(sequence path, atom flags = 0)
```

Parse a JSON (or JSON5) file from disk into an immutable document handle.

On syntax errors, `json_last_error()` reports exact 1-based line and column.

Parameters:
- `path`: file path to read.
- `flags`: optional `EUJSON_READ_*` bitmask (default `0`).

Returns:
Document handle (`> 0`) on success, or `0` on failure (check `json_last_error()`).

#### `json_free`

```euphoria
public procedure json_free(atom doc)
```

Release an immutable document handle created by `json_parse()` or `json_parse_file()`.
Safe to call with `0`.

Parameters:
- `doc`: document handle to free.

#### `json_root`

```euphoria
public function json_root(atom doc)
```

Return the root value handle of an immutable document.

Parameters:
- `doc`: immutable document handle.

Returns:
Root value handle (`> 0`), or `0` if `doc` is `0`.

#### `json_read_size`

```euphoria
public function json_read_size(atom doc)
```

Return the number of input bytes consumed when parsing `doc`.
Useful with `EUJSON_READ_STOP_WHEN_DONE` for incremental NDJSON parsing.

Parameters:
- `doc`: immutable document handle.

Returns:
Byte offset consumed (`>= 0`).

#### `json_type`

```euphoria
public function json_type(atom val)
```

Return the `EUJSON_TYPE_*` constant describing value handle `val`.

#### `json_is_null`

```euphoria
public function json_is_null(atom val)
```

Return `1` if `val` is JSON `null`, else `0`.

#### `json_is_bool`

```euphoria
public function json_is_bool(atom val)
```

Return `1` if `val` is a JSON boolean, else `0`.

#### `json_is_true`

```euphoria
public function json_is_true(atom val)
```

Return `1` if `val` is JSON `true`, else `0`.

#### `json_is_false`

```euphoria
public function json_is_false(atom val)
```

Return `1` if `val` is JSON `false`, else `0`.

#### `json_is_int`

```euphoria
public function json_is_int(atom val)
```

Return `1` if `val` is an integer (`int64` or `uint64`), else `0`.

#### `json_is_sint`

```euphoria
public function json_is_sint(atom val)
```

Return `1` if `val` is stored as a signed integer (`int64`), else `0`.

#### `json_is_uint`

```euphoria
public function json_is_uint(atom val)
```

Return `1` if `val` is stored as an unsigned integer (`uint64`), else `0`.

#### `json_is_real`

```euphoria
public function json_is_real(atom val)
```

Return `1` if `val` is stored as a floating-point number (`double`), else `0`.

#### `json_is_num`

```euphoria
public function json_is_num(atom val)
```

Return `1` if `val` is any JSON number (integer or floating-point), else `0`.

#### `json_is_str`

```euphoria
public function json_is_str(atom val)
```

Return `1` if `val` is a JSON string, else `0`.

#### `json_is_arr`

```euphoria
public function json_is_arr(atom val)
```

Return `1` if `val` is a JSON array, else `0`.

#### `json_is_obj`

```euphoria
public function json_is_obj(atom val)
```

Return `1` if `val` is a JSON object, else `0`.

#### `json_is_raw`

```euphoria
public function json_is_raw(atom val)
```

Return `1` if `val` is a raw value (`EUJSON_READ_NUMBER_AS_RAW` / `BIGNUM_AS_RAW`), else `0`.

#### `json_val_bool`

```euphoria
public function json_val_bool(atom val)
```

Return `1` for `true` and `0` for `false` (or non-boolean / `0`).

#### `json_val_int`

```euphoria
public function json_val_int(atom val)
```

Return the signed 64-bit integer value of `val` (safe on `0` / type mismatch).

#### `json_val_uint`

```euphoria
public function json_val_uint(atom val)
```

Return the unsigned 64-bit integer value of `val` (safe on `0` / type mismatch).

#### `json_val_double`

```euphoria
public function json_val_double(atom val)
```

Return the IEEE 754 `double` value of `val`.

#### `json_val_num`

```euphoria
public function json_val_num(atom val)
```

Return any JSON number value converted to `double`.

#### `json_val_str`

```euphoria
public function json_val_str(atom val)
```

Return the UTF-8 string bytes of `val`, preserving embedded NUL bytes.

#### `json_val_raw`

```euphoria
public function json_val_raw(atom val)
```

Return the raw UTF-8 slice of a `EUJSON_TYPE_RAW` value.

#### `json_len`

```euphoria
public function json_len(atom val)
```

Return the element count (array/object) or byte length (string/raw) of `val`.

#### `json_arr_get`

```euphoria
public function json_arr_get(atom arr, atom idx)
```

Return the array element handle at 0-based index `idx` (matching JSON Pointer),
or `0` if out of bounds or not an array.

#### `json_obj_get`

```euphoria
public function json_obj_get(atom obj, sequence key)
```

Return the object member value handle for `key` (supports embedded NUL bytes),
or `0` if missing.

#### `json_ptr_get`

```euphoria
public function json_ptr_get(atom root, sequence pointer)
```

Resolve an RFC 6901 JSON Pointer against value handle `root`.

Parameters:
- `root`: root value handle (e.g. from `json_root(doc)`).
- `pointer`: JSON Pointer string (e.g. `"/users/0/name"`, `"/a~1b"`).

Returns:
Matched value handle, or `0` if not found.

#### `json_iter_new`

```euphoria
public function json_iter_new(atom container)
```

Create an O(n) iterator handle for an array or object value handle.
Caller must release the handle with `json_iter_free()`.

#### `json_iter_next`

```euphoria
public function json_iter_next(atom iter)
```

Advance iterator `iter` and return the next value handle, or `0` at the end.

#### `json_iter_key`

```euphoria
public function json_iter_key(atom iter)
```

Return the current member key (preserving embedded NUL bytes) for an object iterator.

#### `json_iter_free`

```euphoria
public procedure json_iter_free(atom iter)
```

Release an iterator handle created by `json_iter_new()`. Safe to call with `0`.

#### `json_get_str`

```euphoria
public function json_get_str(object text_or_doc, sequence pointer, object default = "", atom flags = 0)
```

Extract a string at `pointer` from either raw JSON text or a document handle.
Returns `default` if parsing fails, the path is missing, or the value is not a string.

#### `json_get_int`

```euphoria
public function json_get_int(object text_or_doc, sequence pointer, object default = 0, atom flags = 0)
```

Extract an integer (`int64` / `uint64`) at `pointer` from raw JSON text or a document handle.
Returns `default` if missing or not an integer.

#### `json_get_num`

```euphoria
public function json_get_num(object text_or_doc, sequence pointer, object default = 0, atom flags = 0)
```

Extract a number (as `double`) at `pointer` from raw JSON text or a document handle.
Returns `default` if missing or not numeric.

#### `json_get_bool`

```euphoria
public function json_get_bool(object text_or_doc, sequence pointer, object default = 0, atom flags = 0)
```

Extract a boolean (`1`/`0`) at `pointer` from raw JSON text or a document handle.
Returns `default` if missing or not a boolean.

#### `json_mut_new_doc`

```euphoria
public function json_mut_new_doc()
```

Allocate a new empty mutable document handle. Free with `json_mut_free()`.

#### `json_mut_from_doc`

```euphoria
public function json_mut_from_doc(atom doc)
```

Clone an immutable document into a new mutable document handle. Free with `json_mut_free()`.

#### `json_mut_free`

```euphoria
public procedure json_mut_free(atom mdoc)
```

Release a mutable document handle created by `json_mut_new_doc()`, `json_mut_from_doc()`,
`json_merge_patch()`, or `json_patch()`. Safe to call with `0`.

#### `json_mut_root`

```euphoria
public function json_mut_root(atom mdoc)
```

Return the root mutable value handle of `mdoc`.

#### `json_mut_set_root`

```euphoria
public procedure json_mut_set_root(atom mdoc, atom root)
```

Set the root value handle of mutable document `mdoc`.

#### `json_mut_obj`

```euphoria
public function json_mut_obj(atom mdoc)
```

Create a new empty mutable object value owned by `mdoc`.

#### `json_mut_arr`

```euphoria
public function json_mut_arr(atom mdoc)
```

Create a new empty mutable array value owned by `mdoc`.

#### `json_mut_null`

```euphoria
public function json_mut_null(atom mdoc)
```

Create a mutable `null` value owned by `mdoc`.

#### `json_mut_bool`

```euphoria
public function json_mut_bool(atom mdoc, integer val)
```

Create a mutable boolean value (`val != 0`) owned by `mdoc`.

#### `json_mut_int`

```euphoria
public function json_mut_int(atom mdoc, atom val)
```

Create a mutable signed 64-bit integer value owned by `mdoc`.

#### `json_mut_uint`

```euphoria
public function json_mut_uint(atom mdoc, atom val)
```

Create a mutable unsigned 64-bit integer value owned by `mdoc`.

#### `json_mut_num`

```euphoria
public function json_mut_num(atom mdoc, atom val)
```

Create a mutable IEEE 754 `double` value owned by `mdoc`.

#### `json_mut_str`

```euphoria
public function json_mut_str(atom mdoc, sequence s)
```

Create a mutable UTF-8 string value (copied into `mdoc`, embedded NUL safe).

#### `json_mut_obj_add_val`

```euphoria
public function json_mut_obj_add_val(atom mdoc, atom obj, sequence key, atom val)
```

Add a mutable value handle to object `obj` under `key`. Returns `1` on success, `0` on failure.

#### `json_mut_obj_add_null`

```euphoria
public function json_mut_obj_add_null(atom mdoc, atom obj, sequence key)
```

Add a `null` member to object `obj` under `key`. Returns `1` on success, `0` on failure.

#### `json_mut_obj_add_bool`

```euphoria
public function json_mut_obj_add_bool(atom mdoc, atom obj, sequence key, integer val)
```

Add a boolean member to object `obj` under `key`. Returns `1` on success, `0` on failure.

#### `json_mut_obj_add_int`

```euphoria
public function json_mut_obj_add_int(atom mdoc, atom obj, sequence key, atom val)
```

Add a signed 64-bit integer member to object `obj` under `key`. Returns `1` on success.

#### `json_mut_obj_add_uint`

```euphoria
public function json_mut_obj_add_uint(atom mdoc, atom obj, sequence key, atom val)
```

Add an unsigned 64-bit integer member to object `obj` under `key`. Returns `1` on success.

#### `json_mut_obj_add_num`

```euphoria
public function json_mut_obj_add_num(atom mdoc, atom obj, sequence key, atom val)
```

Add a `double` member to object `obj` under `key`. Returns `1` on success.

#### `json_mut_obj_add_str`

```euphoria
public function json_mut_obj_add_str(atom mdoc, atom obj, sequence key, sequence val)
```

Add a UTF-8 string member (copied into `mdoc`, embedded NUL safe) to `obj`. Returns `1` on success.

#### `json_mut_arr_append_val`

```euphoria
public function json_mut_arr_append_val(atom arr, atom val)
```

Append a mutable value handle to array `arr`. Returns `1` on success, `0` on failure.

#### `json_mut_arr_append_null`

```euphoria
public function json_mut_arr_append_null(atom mdoc, atom arr)
```

Append `null` to array `arr`. Returns `1` on success.

#### `json_mut_arr_append_bool`

```euphoria
public function json_mut_arr_append_bool(atom mdoc, atom arr, integer val)
```

Append a boolean value to array `arr`. Returns `1` on success.

#### `json_mut_arr_append_int`

```euphoria
public function json_mut_arr_append_int(atom mdoc, atom arr, atom val)
```

Append a signed 64-bit integer value to array `arr`. Returns `1` on success.

#### `json_mut_arr_append_uint`

```euphoria
public function json_mut_arr_append_uint(atom mdoc, atom arr, atom val)
```

Append an unsigned 64-bit integer value to array `arr`. Returns `1` on success.

#### `json_mut_arr_append_num`

```euphoria
public function json_mut_arr_append_num(atom mdoc, atom arr, atom val)
```

Append a `double` value to array `arr`. Returns `1` on success.

#### `json_mut_arr_append_str`

```euphoria
public function json_mut_arr_append_str(atom mdoc, atom arr, sequence val)
```

Append a UTF-8 string (copied into `mdoc`, embedded NUL safe) to array `arr`. Returns `1` on success.

#### `json_stringify`

```euphoria
public function json_stringify(atom doc, atom flags = 0)
```

Serialize an immutable document handle to a UTF-8 JSON string.

Parameters:
- `doc`: immutable document handle.
- `flags`: optional `EUJSON_WRITE_*` bitmask (default `0`, compact).

Returns:
Serialized JSON string, or `""` on error (check `json_last_error()`).

#### `json_val_stringify`

```euphoria
public function json_val_stringify(atom val, atom flags = 0)
```

Serialize a single immutable value handle to a UTF-8 JSON string.

#### `json_mut_stringify`

```euphoria
public function json_mut_stringify(atom mdoc, atom flags = 0)
```

Serialize a mutable document handle to a UTF-8 JSON string.

#### `json_merge_patch`

```euphoria
public function json_merge_patch(atom orig_doc, atom patch_doc)
```

Apply an RFC 7386 JSON Merge Patch to `orig_doc`.
Returns a new mutable document handle owned by the caller (free with `json_mut_free()`),
or `0` on failure (check `json_last_error()`).

#### `json_patch`

```euphoria
public function json_patch(atom orig_doc, atom patch_doc)
```

Apply an RFC 6902 JSON Patch array to `orig_doc`.
Returns a new mutable document handle owned by the caller (free with `json_mut_free()`),
or `0` on failure (check `json_last_error()`).

## `json_threaded.e`

### Routines

#### `json_parse_batch_parallel`

```euphoria
public function json_parse_batch_parallel(sequence texts, atom flags = 0, integer num_workers = 0)
```

Parse a batch of JSON strings in parallel using a chunked `std/thread.e` worker pool.

All workers decode into pure immutable typed sequences (`json_decode_val_typed()`),
never `std/map.e` handles. Results preserve the exact original order of `texts`.

Parameters:
- `texts`: sequence of UTF-8 JSON (or JSON5) strings.
- `flags`: optional `EUJSON_READ_*` bitmask (default `0`).
- `num_workers`: worker count (`0` uses `thread_cpu_count()`).

Returns:
Sequence where each item is `{1, typed_value}` on success or `{0, {code, msg, line, col}}` on error.

#### `json_parse_ndjson_parallel`

```euphoria
public function json_parse_ndjson_parallel(sequence text, atom flags = 0, integer num_workers = 0)
```

Split an NDJSON (newline-delimited JSON) buffer into non-empty lines (LF or CRLF)
and parse them in parallel using `json_parse_batch_parallel()`.

Parameters:
- `text`: UTF-8 NDJSON string.
- `flags`: optional `EUJSON_READ_*` bitmask (default `0`).
- `num_workers`: worker count (`0` uses `thread_cpu_count()`).

Returns:
Sequence of `{1, typed_value}` or `{0, {code, msg, line, col}}` matching each non-empty line.

#### `json_load_frozen`

```euphoria
public function json_load_frozen(sequence path, atom flags = 0)
```

Load a JSON (or JSON5) file, decode it into pure immutable typed sequences,
and freeze it via `shared_freeze()` for zero-copy concurrent reads across workers.

Parameters:
- `path`: path to the JSON (or JSON5) file.
- `flags`: optional `EUJSON_READ_*` bitmask (default `0`).

Returns:
Frozen handle (`> 0`) on success (release with `frozen_destroy()`), or `0` on error
(check `json_last_error()`).

## `loader.e`

### Constants

| Name | Description |
| :--- | :--- |
| `EU_C_SIZE_T` | Exact 64-bit unsigned `size_t` (`std/dll.e`'s `C_SIZE_T` is 32-bit on Windows x64). |
| `EU_C_UINT64` | Exact 64-bit unsigned integer (avoids missing `C_ULONGLONG` on older 4.2 installs). |
| `EU_SIZE_T_BYTES` | Byte width of `size_t`. |
| `EU_PTR_BYTES` | Byte width of a C pointer. |
| `EU_C_SIZE_T` | Exact 32-bit unsigned `size_t`. |
| `EU_C_UINT64` | 64-bit integer type on 32-bit platforms. |
| `EU_SIZE_T_BYTES` | Byte width of `size_t`. |
| `EU_PTR_BYTES` | Byte width of a C pointer. |

### Routines

#### `peek_size_t`

```euphoria
public function peek_size_t(atom ptr)
```

Read an unsigned `size_t` value from raw memory address `ptr`.

#### `poke_size_t`

```euphoria
public procedure poke_size_t(atom ptr, atom val)
```

Write an unsigned `size_t` value to raw memory address `ptr`.

#### `peek_ptr`

```euphoria
public function peek_ptr(atom ptr)
```

Read a pointer-width unsigned integer from raw memory address `ptr`.

#### `load_ext_library`

```euphoria
public function load_ext_library(sequence candidates, sequence display_name)
```

Locate and open a shared library using the canonical zero-config Bundle search order
(`<eu_root>/lib/`, `$EUDIR/lib/`, `./lib/`, then OS loader fallback).
Never calls `SetDllDirectoryW`.

#### `c_sym`

```euphoria
public function c_sym(sequence name)
```

Apply the `'+'` `cdecl` prefix automatically on Windows 32-bit builds.

#### `get_eujson_dll`

```euphoria
public function get_eujson_dll()
```

Lazily load and return the native `eu-json` shared library handle.
Aborts with a diagnostic message if the library cannot be found.

#### `eujson_bind_func`

```euphoria
public function eujson_bind_func(sequence name, sequence args, atom ret)
```

Bind a C function exported by `eujson` using portable `cdecl` naming.

#### `eujson_bind_proc`

```euphoria
public function eujson_bind_proc(sequence name, sequence args)
```

Bind a C procedure exported by `eujson` using portable `cdecl` naming.
