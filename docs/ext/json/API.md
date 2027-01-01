# eu-json — API Reference

> Auto-generated from `--**` docstrings in `include/ext/json/` by `gen_ext_docs.py`.

## Modules

| Module | Summary | Exports |
| :--- | :--- | :--- |
| [`json.e`](#jsone) | Public entrypoint for **eu-json** (Threaded Euphoria pilot extension, powered by `yyjson 0.13.0`). | entrypoint / re-exports |
| [`codec.e`](#codece) | **Layer 1 (Simple) & Layer 2 (Strict Typed) JSON Codec** (`namespace json_codec`). | 12 routines, 5 constants |
| [`doc.e`](#doce) | **Layer 2 — Complete Handle, JSON Pointer, JSON5, Patch & Mutable Builder API** | 78 routines, 35 constants |
| [`json_threaded.e`](#json_threadede) | **Threaded Layer** — Parallel JSON / NDJSON helpers integrated with `std/thread.e` | 3 routines, 0 constants |
| [`loader.e`](#loadere) | **Low-level Native Library Loader** (`namespace eujson_loader`). | 10 routines, 4 constants, 1 variable |

## `json.e`

Public entrypoint for **eu-json** (Threaded Euphoria pilot extension, powered by `yyjson 0.13.0`).

Re-exports all three API layers from one include (`include ext/json/json.e`):

| Layer | Module | Purpose |
| :--- | :--- | :--- |
| **1. Simple ("Euphoria style")** | `codec.e` | Everyday JSON access: `json_decode()`, `json_get()`, `json_encode()`, `json_encode_map()`, `is_json_null()`. Zero C handles or tags required for common lookups. |
| **2. Complete (Handles & Strict Typed)** | `doc.e`, `codec.e` | Zero-copy document handles (`json_parse`, `json_parse_file`, `json_free`), RFC 6901 JSON Pointer (`json_ptr_get`, `json_get_*`), JSON5 (`EUJSON_READ_JSON5`), O(n) iterators, mutable builder (`json_mut_*`), RFC 7386 Merge Patch, RFC 6902 JSON Patch, `_Thread_local` errors (`json_last_error()`), and strict lossless round-trip (`json_decode_typed()` / `json_encode_typed()`). |
| **3. Threaded (`std/thread.e`)** | `json_threaded.e` | Chunked parallel batch/NDJSON parsing (`json_parse_batch_parallel()`, `json_parse_ndjson_parallel()`) and zero-copy shared configuration (`json_load_frozen()` via `shared_freeze()`). |

Support module: `loader.e` locates `lib/libeujson.so` or `lib/eujson.dll` automatically
(without `SetDllDirectoryW`) and binds the flat C ABI portably across all 6 architectures.

Quick start:
```euphoria
include std/map.e
include ext/json/json.e

map:map cfg = json_decode(`{"host":"localhost","port":8080}`)
puts(1, map:get(cfg, "host") & "\n")
puts(1, json_get(`{"users":[{"name":"Alice"}]}`, "/users/0/name") & "\n")
```

## `codec.e`

**Layer 1 (Simple) & Layer 2 (Strict Typed) JSON Codec** (`namespace json_codec`).

- **Layer 1 — Simple ("Euphoria style"):**
  `json_decode()` maps JSON objects to `std/map.e` (`map:get`, `map:nested_get`),
  arrays to plain sequences, booleans to `1`/`0`, and `null` to `JSON_NULL`
  (checked via `is_json_null()`). Pair with `json_get()` for direct RFC 6901
  lookups, `json_encode()` for plain sequences/scalars/typed nodes, and
  `json_encode_map()` for flat `std/map.e` objects.
- **Layer 2 — Strict Typed (lossless & thread-safe):**
  `json_decode_typed()` and `json_encode_typed()` use pure Euphoria sequences
  with non-colliding sentinels (`JSON_NULL`, `JSON_TRUE`, `JSON_FALSE`,
  `JSON_OBJECT`, `JSON_ARRAY`). They distinguish `""`, `[]`, `{}`, control bytes,
  embedded `\0`, booleans, and `null` with 100% lossless round-tripping and can
  safely cross thread boundaries or enter `shared_freeze()`.

**Important `std/map.e` caveats:**
`std/map.e` handles are positive integers (`1, 2, 3, ...`) stored in
thread-local `eumem:ram_space`. Do **not** pass them across threads and do
**not** rely on recursive `map:map()` detection over integer values (the
number `1` collides with the first allocated map handle).

### Constants

| Name | Value | Description |
| :--- | :--- | :--- |
| `JSON_NULL` | `{-91234567, 0}` | Sentinel representing JSON `null` in both Layer 1 and Layer 2 (always test with `is_json_null(x)`). |
| `JSON_TRUE` | `{-91234567, 1}` | Sentinel representing JSON `true` in strict typed mode (`json_decode_typed()`). |
| `JSON_FALSE` | `{-91234567, 2}` | Sentinel representing JSON `false` in strict typed mode (`json_decode_typed()`). |
| `JSON_OBJECT` | `-91234568` | Tag for strict typed object nodes: `{JSON_OBJECT, {{key, val}, ...}}`. |
| `JSON_ARRAY` | `-91234569` | Tag for strict typed array nodes: `{JSON_ARRAY, {elem1, elem2, ...}}`. |

### Routines

#### `is_json_null`

```euphoria
public function is_json_null(object x)
```

Return `1` if `x` is the `JSON_NULL` sentinel, else `0`.

Parameters:
- `x`: any Euphoria object (safe on empty sequences, 1-byte sequences, strings like `"null"`, `0`, and atoms).

Returns:
`1` if `x` equals `JSON_NULL`, otherwise `0`.

#### `is_json_bool`

```euphoria
public function is_json_bool(object x)
```

Return `1` if `x` is either `JSON_TRUE` or `JSON_FALSE`, else `0`.

Parameters:
- `x`: any Euphoria object (safe on atoms and short sequences).

Returns:
`1` if `x` is a strict typed boolean sentinel, otherwise `0`.

#### `is_json_object`

```euphoria
public function is_json_object(object x)
```

Return `1` if `x` is a strict typed JSON object node `{JSON_OBJECT, pairs}`, else `0`.

Parameters:
- `x`: any Euphoria object.

Returns:
`1` if `x` is a 2-element sequence starting with `JSON_OBJECT` and followed by a pairs sequence, otherwise `0`.

#### `is_json_array`

```euphoria
public function is_json_array(object x)
```

Return `1` if `x` is a strict typed JSON array node `{JSON_ARRAY, items}`, else `0`.

Parameters:
- `x`: any Euphoria object.

Returns:
`1` if `x` is a 2-element sequence starting with `JSON_ARRAY` and followed by an items sequence, otherwise `0`.

#### `json_decode_val`

```euphoria
public function json_decode_val(atom val)
```

Recursively decode an immutable value handle using **Layer 1** simple representation:
`std/map.e` for objects, plain sequences for arrays, UTF-8 strings, numbers,
`1`/`0` booleans, and `JSON_NULL`.

Parameters:
- `val`: immutable value handle (e.g. from `json_root()` or `json_ptr_get()`).

Returns:
Decoded Euphoria value, or `JSON_NULL` if `val` is `0` or JSON `null`.

Note: `std/map.e` handles live in thread-local `eumem:ram_space` and must not
be shared across threads. Use `json_decode_val_typed()` for cross-thread sharing.

#### `json_decode`

```euphoria
public function json_decode(sequence text, atom flags = 0)
```

Decode a UTF-8 JSON (or JSON5) string into ergonomic **Layer 1** Euphoria values.

Objects become `std/map.e` maps (`map:get`, `map:nested_get`), arrays become plain
sequences, booleans become `1`/`0`, and `null` becomes `JSON_NULL`.

Parameters:
- `text`: UTF-8 JSON (or JSON5) input string.
- `flags`: optional `EUJSON_READ_*` bitmask (default `0`, strict RFC 8259).

Returns:
Decoded value, or `JSON_NULL` on parse error (check `json_last_error()` to
distinguish a syntax error from a valid JSON `null`).

Example:
```euphoria
map:map cfg = json_decode(`{"host":"localhost","port":8080}`)
puts(1, map:get(cfg, "host") & "\n")
```

#### `json_decode_val_typed`

```euphoria
public function json_decode_val_typed(atom val)
```

Recursively decode an immutable value handle using strict, lossless, thread-safe
**Layer 2** representation (`{JSON_OBJECT, pairs}`, `{JSON_ARRAY, items}`,
`JSON_TRUE`, `JSON_FALSE`, `JSON_NULL`, atoms, and plain UTF-8 strings).

Parameters:
- `val`: immutable value handle (e.g. from `json_root()` or `json_ptr_get()`).

Returns:
Pure Euphoria typed value tree, or `JSON_NULL` if `val` is `0` or JSON `null`.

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

Example:
```euphoria
object tree = json_decode_typed(`{"empty":"","arr":[],"nul":"a\u0000b"}`)
sequence out = json_encode_typed(tree)
```

#### `json_get`

```euphoria
public function json_get(object text_or_doc, sequence pointer, object default = JSON_NULL, atom flags = 0)
```

Resolve an RFC 6901 JSON Pointer on either raw JSON text or a document handle
and decode the matched value using simple **Layer 1** decoding.

Parameters:
- `text_or_doc`: UTF-8 JSON string or document handle from `json_parse()`.
- `pointer`: JSON Pointer path, e.g. `"/users/0/name"` (use `~0` for `~`, `~1` for `/`).
- `default`: returned when parsing fails or `pointer` does not exist (default `JSON_NULL`).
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

Encode plain Euphoria values or typed JSON nodes to a UTF-8 JSON string (**Layer 1**).

Bare `{}` encodes as `[]`. Never calls `map:map()` recursively on integer atoms
(avoiding `std/map.e` handle collisions with `1, 2, 3, ...`). Use `json_encode_map()`
for flat maps or `json_encode_typed()` for nested strict round-trips.

Parameters:
- `val`: Euphoria value or typed node to serialize.
- `pretty`: `0` (compact), `2` (2-space indent), `1`/`4` (4-space indent), or raw `EUJSON_WRITE_*` flags.

Returns:
Serialized JSON string, or `""` on allocation/serialization error.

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
Serialized JSON object string, or `""` on allocation/serialization error.

#### `json_encode_typed`

```euphoria
public function json_encode_typed(object val, atom pretty = 0)
```

Strictly encode a typed value tree produced by `json_decode_typed()` (**Layer 2**).
Every bare sequence (including `{}` and control bytes) is encoded as a UTF-8 string,
guaranteeing 100% lossless round-tripping.

Parameters:
- `val`: typed JSON value tree.
- `pretty`: `0` (compact), `2` (2-space indent), `1`/`4` (4-space indent), or raw `EUJSON_WRITE_*` flags.

Returns:
Serialized JSON string, or `""` on allocation/serialization error.

## `doc.e`

**Layer 2 — Complete Handle, JSON Pointer, JSON5, Patch & Mutable Builder API**
(`namespace json_doc`).

Direct, zero-copy access to the underlying `yyjson 0.13.0` C engine through
opaque handles:
- **Immutable reading:** `json_parse()`, `json_parse_file()`, `json_free()`, `json_root()`, `json_read_size()`.
- **Type inspection & accessors:** `json_type()`, `json_is_*()`, `json_val_*()`, `json_len()`, `json_arr_get()`, `json_obj_get()`.
- **RFC 6901 JSON Pointer:** `json_ptr_get()`, `json_get_str()`, `json_get_int()`, `json_get_num()`, `json_get_bool()`.
- **O(n) iterators:** `json_iter_new()`, `json_iter_next()`, `json_iter_key()`, `json_iter_free()`.
- **Mutable builder:** `json_mut_new_doc()`, `json_mut_from_doc()`, `json_mut_obj/arr/null/bool/int/uint/num/str()`, `json_mut_obj_add_*()`, `json_mut_arr_append_*()`.
- **Serialization & patching:** `json_stringify()`, `json_val_stringify()`, `json_mut_stringify()`, `json_merge_patch()` (RFC 7386), `json_patch()` (RFC 6902).
- **Errors (`_Thread_local`):** `json_last_error()`, `json_clear_error()`.

Ownership rule: every non-zero handle returned by `json_parse*()` must be freed
with `json_free()`, every `json_mut_*` document with `json_mut_free()`, and every
iterator with `json_iter_free()`.

### Constants

| Name | Value | Description |
| :--- | :--- | :--- |
| `EUJSON_TYPE_NONE` | `0` | No value / NULL pointer. |
| `EUJSON_TYPE_NULL` | `1` | JSON `null`. |
| `EUJSON_TYPE_BOOL` | `2` | JSON boolean (`true` / `false`). |
| `EUJSON_TYPE_INT64` | `3` | Signed integer fitting in `int64_t`. |
| `EUJSON_TYPE_UINT64` | `4` | Unsigned integer greater than `INT64_MAX` (up to `UINT64_MAX`). |
| `EUJSON_TYPE_DOUBLE` | `5` | IEEE 754 floating-point number (`double`). |
| `EUJSON_TYPE_STR` | `6` | UTF-8 string (may contain embedded NUL bytes). |
| `EUJSON_TYPE_ARRAY` | `7` | JSON array. |
| `EUJSON_TYPE_OBJECT` | `8` | JSON object. |
| `EUJSON_TYPE_RAW` | `9` | Raw numeric/literal slice (when `EUJSON_READ_NUMBER_AS_RAW` or `EUJSON_READ_BIGNUM_AS_RAW` is used). |
| `EUJSON_READ_NOFLAG` | `0` | Strict RFC 8259 parsing. |
| `EUJSON_READ_STOP_WHEN_DONE` | `#0002` | Stop after the first JSON value (useful for NDJSON streaming with `json_read_size()`). |
| `EUJSON_READ_ALLOW_TRAILING_COMMAS` | `#0004` | Allow trailing commas in arrays and objects. |
| `EUJSON_READ_ALLOW_COMMENTS` | `#0008` | Allow C-style `//` and `/* ... */` comments. |
| `EUJSON_READ_ALLOW_INF_AND_NAN` | `#0010` | Allow `Inf`, `Infinity`, and `NaN` literals. |
| `EUJSON_READ_NUMBER_AS_RAW` | `#0020` | Read all numbers as raw strings (`EUJSON_TYPE_RAW`). |
| `EUJSON_READ_ALLOW_INVALID_UNICODE` | `#0040` | Allow invalid UTF-8 bytes in string values. |
| `EUJSON_READ_BIGNUM_AS_RAW` | `#0080` | Read integers/floats that overflow 64-bit/double as raw strings (`EUJSON_TYPE_RAW`). |
| `EUJSON_READ_ALLOW_BOM` | `#0100` | Skip a leading UTF-8 BOM if present. |
| `EUJSON_READ_ALLOW_EXT_NUMBER` | `#0200` | Allow hex numbers, leading/trailing dots, and leading `+`. |
| `EUJSON_READ_ALLOW_EXT_ESCAPE` | `#0400` | Allow extended escape sequences (`\a`, `\v`, `\xNN`, etc.). |
| `EUJSON_READ_ALLOW_EXT_WHITESPACE` | `#0800` | Allow extended Unicode whitespace characters. |
| `EUJSON_READ_ALLOW_SINGLE_QUOTED` | `#1000` | Allow single-quoted strings. |
| `EUJSON_READ_ALLOW_UNQUOTED_KEY` | `#2000` | Allow unquoted object keys. |
| `EUJSON_READ_JSON5` | `#3E1C` | Full JSON5 compatibility bitmask (comments, trailing commas, single quotes, unquoted keys, ext numbers/escapes/whitespace, Inf/NaN). |
| `EUJSON_WRITE_NOFLAG` | `0` | Compact output with no extra whitespace. |
| `EUJSON_WRITE_PRETTY` | `#0001` | Pretty-print with 4-space indentation. |
| `EUJSON_WRITE_ESCAPE_UNICODE` | `#0002` | Escape non-ASCII characters as `\uXXXX`. |
| `EUJSON_WRITE_ESCAPE_SLASHES` | `#0004` | Escape forward slashes as `\/`. |
| `EUJSON_WRITE_ALLOW_INF_AND_NAN` | `#0008` | Serialize `Inf` and `NaN` literals (non-standard). |
| `EUJSON_WRITE_INF_AND_NAN_AS_NULL` | `#0010` | Serialize `Inf` and `NaN` as `null` (overrides `EUJSON_WRITE_ALLOW_INF_AND_NAN`). |
| `EUJSON_WRITE_ALLOW_INVALID_UNICODE` | `#0020` | Allow invalid UTF-8 bytes when serializing strings. |
| `EUJSON_WRITE_PRETTY_TWO_SPACES` | `#0040` | Pretty-print with 2-space indentation (overrides `EUJSON_WRITE_PRETTY`). |
| `EUJSON_WRITE_NEWLINE_AT_END` | `#0080` | Append a trailing `\n` (helpful for NDJSON). |
| `EUJSON_WRITE_LOWERCASE_HEX` | `#0100` | Use lowercase hex digits for `\uXXXX` escapes. |

### Routines

#### `json_available`

```euphoria
public function json_available()
```

Check whether the native `eu-json` shared library is loaded or can be loaded
without aborting the process.

Returns:
`1` if the native library is available (and ready to bind), otherwise `0`.

#### `json_init`

```euphoria
public procedure json_init()
```

Explicitly load the native `eu-json` shared library and bind all C entrypoints.
Recommended on the main thread before manually spawning worker threads via
`thread_create()` so workers inherit already-bound handles.

Aborts with searched paths on stderr if the library cannot be found.

#### `json_version`

```euphoria
public function json_version()
```

Return the `eu-json` shim version string (e.g. `"0.1.4"`).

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
non-zero handles with `json_free()`. `EUJSON_READ_INSITU` is intentionally
stripped in the C shim for memory safety.

Parameters:
- `text`: UTF-8 JSON (or JSON5) input string.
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

Parameters:
- `val`: immutable value handle (`0` safely yields `EUJSON_TYPE_NONE`).

Returns:
One of `EUJSON_TYPE_NONE`, `NULL`, `BOOL`, `INT64`, `UINT64`, `DOUBLE`, `STR`, `ARRAY`, `OBJECT`, or `RAW`.

#### `json_is_null`

```euphoria
public function json_is_null(atom val)
```

Test whether value handle `val` is JSON `null`.

Parameters:
- `val`: immutable value handle (`0` yields `0`).

Returns:
`1` if `val` is JSON `null`, else `0`.

#### `json_is_bool`

```euphoria
public function json_is_bool(atom val)
```

Test whether value handle `val` is a JSON boolean (`true` or `false`).

Parameters:
- `val`: immutable value handle (`0` yields `0`).

Returns:
`1` if boolean, else `0`.

#### `json_is_true`

```euphoria
public function json_is_true(atom val)
```

Test whether value handle `val` is JSON `true`.

Parameters:
- `val`: immutable value handle (`0` yields `0`).

Returns:
`1` if `true`, else `0`.

#### `json_is_false`

```euphoria
public function json_is_false(atom val)
```

Test whether value handle `val` is JSON `false`.

Parameters:
- `val`: immutable value handle (`0` yields `0`).

Returns:
`1` if `false`, else `0`.

#### `json_is_int`

```euphoria
public function json_is_int(atom val)
```

Test whether value handle `val` is an integer (`int64` or `uint64`).

Parameters:
- `val`: immutable value handle (`0` yields `0`).

Returns:
`1` if integer, else `0`.

#### `json_is_sint`

```euphoria
public function json_is_sint(atom val)
```

Test whether value handle `val` is stored internally as a signed integer (`int64`).

Parameters:
- `val`: immutable value handle (`0` yields `0`).

Returns:
`1` if signed integer, else `0`.

#### `json_is_uint`

```euphoria
public function json_is_uint(atom val)
```

Test whether value handle `val` is stored internally as an unsigned integer (`uint64`).

Parameters:
- `val`: immutable value handle (`0` yields `0`).

Returns:
`1` if unsigned integer, else `0`.

#### `json_is_real`

```euphoria
public function json_is_real(atom val)
```

Test whether value handle `val` is stored as a floating-point number (`double`).

Parameters:
- `val`: immutable value handle (`0` yields `0`).

Returns:
`1` if floating-point, else `0`.

#### `json_is_num`

```euphoria
public function json_is_num(atom val)
```

Test whether value handle `val` is any JSON number (integer or floating-point).

Parameters:
- `val`: immutable value handle (`0` yields `0`).

Returns:
`1` if numeric, else `0`.

#### `json_is_str`

```euphoria
public function json_is_str(atom val)
```

Test whether value handle `val` is a JSON string.

Parameters:
- `val`: immutable value handle (`0` yields `0`).

Returns:
`1` if string, else `0`.

#### `json_is_arr`

```euphoria
public function json_is_arr(atom val)
```

Test whether value handle `val` is a JSON array.

Parameters:
- `val`: immutable value handle (`0` yields `0`).

Returns:
`1` if array, else `0`.

#### `json_is_obj`

```euphoria
public function json_is_obj(atom val)
```

Test whether value handle `val` is a JSON object.

Parameters:
- `val`: immutable value handle (`0` yields `0`).

Returns:
`1` if object, else `0`.

#### `json_is_raw`

```euphoria
public function json_is_raw(atom val)
```

Test whether value handle `val` is a raw slice (`EUJSON_READ_NUMBER_AS_RAW` / `EUJSON_READ_BIGNUM_AS_RAW`).

Parameters:
- `val`: immutable value handle (`0` yields `0`).

Returns:
`1` if raw, else `0`.

#### `json_val_bool`

```euphoria
public function json_val_bool(atom val)
```

Read a boolean value from handle `val`.

Parameters:
- `val`: immutable value handle.

Returns:
`1` for JSON `true`, or `0` for `false` / non-boolean / `0`.

#### `json_val_int`

```euphoria
public function json_val_int(atom val)
```

Read a signed 64-bit integer value from handle `val`.

Parameters:
- `val`: immutable value handle.

Returns:
Integer value (or `0` on `0` / type mismatch).

#### `json_val_uint`

```euphoria
public function json_val_uint(atom val)
```

Read an unsigned 64-bit integer value from handle `val`.

Parameters:
- `val`: immutable value handle.

Returns:
Unsigned integer value as atom (or `0` on `0` / type mismatch).

#### `json_val_double`

```euphoria
public function json_val_double(atom val)
```

Read an IEEE 754 `double` value from handle `val`.

Parameters:
- `val`: immutable value handle.

Returns:
Floating-point value (or `0.0` on `0` / type mismatch).

#### `json_val_num`

```euphoria
public function json_val_num(atom val)
```

Read any numeric value (`int64`, `uint64`, or `double`) converted to `double`.

Parameters:
- `val`: immutable value handle.

Returns:
Numeric value as `double` (or `0.0` on `0` / non-numeric).

#### `json_val_str`

```euphoria
public function json_val_str(atom val)
```

Read a UTF-8 string value from handle `val`, preserving embedded NUL bytes.

Parameters:
- `val`: immutable value handle.

Returns:
String bytes, or `""` if `val` is `0` or not a string.

#### `json_val_raw`

```euphoria
public function json_val_raw(atom val)
```

Read the raw UTF-8 slice of an `EUJSON_TYPE_RAW` value handle.

Parameters:
- `val`: immutable value handle.

Returns:
Raw UTF-8 slice, or `""` if `val` is `0` or not raw.

#### `json_len`

```euphoria
public function json_len(atom val)
```

Return the element count (for arrays/objects) or byte length (for strings/raw) of `val`.

Parameters:
- `val`: immutable value handle.

Returns:
Length (`>= 0`), or `0` for scalars / `0`.

#### `json_arr_get`

```euphoria
public function json_arr_get(atom arr, atom idx)
```

Return the array element handle at 0-based index `idx` (matching JSON Pointer).

Note: prefer `json_iter_new()` / `json_iter_next()` for O(n) full array traversal.

Parameters:
- `arr`: array value handle.
- `idx`: 0-based element index.

Returns:
Element value handle, or `0` if out of bounds or not an array.

#### `json_obj_get`

```euphoria
public function json_obj_get(atom obj, sequence key)
```

Look up an object member value handle by key (supports embedded NUL bytes).

Parameters:
- `obj`: object value handle.
- `key`: member key string.

Returns:
Member value handle, or `0` if missing or `obj` is not an object.

#### `json_ptr_get`

```euphoria
public function json_ptr_get(atom root, sequence pointer)
```

Resolve an RFC 6901 JSON Pointer against value handle `root`.

Parameters:
- `root`: root value handle (e.g. from `json_root(doc)`).
- `pointer`: JSON Pointer string (e.g. `"/users/0/name"`, `"/a~1b"` for `a/b`, `"/m~0n"` for `m~n`).

Returns:
Matched value handle, or `0` if not found.

#### `json_iter_new`

```euphoria
public function json_iter_new(atom container)
```

Create an O(n) iterator handle for an array or object value handle.
Caller must release the handle with `json_iter_free()`.

Parameters:
- `container`: array or object value handle.

Returns:
Iterator handle (`> 0`), or `0` if `container` is `0` or not a container.

#### `json_iter_next`

```euphoria
public function json_iter_next(atom iter)
```

Advance iterator `iter` to the next element (array) or member value (object).

Parameters:
- `iter`: iterator handle from `json_iter_new()`.

Returns:
Next value handle, or `0` when iteration finishes.

#### `json_iter_key`

```euphoria
public function json_iter_key(atom iter)
```

Return the current member key (preserving embedded NUL bytes) for an object iterator.
Call immediately after `json_iter_next()` returns a non-zero value.

Parameters:
- `iter`: object iterator handle.

Returns:
Current key string, or `""` for array iterators / `0`.

#### `json_iter_free`

```euphoria
public procedure json_iter_free(atom iter)
```

Release an iterator handle created by `json_iter_new()`. Safe to call with `0`.

Parameters:
- `iter`: iterator handle to free.

#### `json_get_str`

```euphoria
public function json_get_str(object text_or_doc, sequence pointer, object default = "", atom flags = 0)
```

Extract a UTF-8 string at `pointer` from raw JSON text or a document handle.

Parameters:
- `text_or_doc`: UTF-8 JSON string or document handle.
- `pointer`: RFC 6901 JSON Pointer string.
- `default`: fallback value when missing or not a string (default `""`).
- `flags`: optional `EUJSON_READ_*` bitmask when passing raw text (default `0`).

Returns:
Matched string bytes, or `default`.

#### `json_get_int`

```euphoria
public function json_get_int(object text_or_doc, sequence pointer, object default = 0, atom flags = 0)
```

Extract an integer (`int64` / `uint64`) at `pointer` from raw JSON text or a document handle.

Parameters:
- `text_or_doc`: UTF-8 JSON string or document handle.
- `pointer`: RFC 6901 JSON Pointer string.
- `default`: fallback value when missing or not an integer (default `0`).
- `flags`: optional `EUJSON_READ_*` bitmask when passing raw text (default `0`).

Returns:
Matched integer value, or `default`.

#### `json_get_num`

```euphoria
public function json_get_num(object text_or_doc, sequence pointer, object default = 0, atom flags = 0)
```

Extract any number (converted to `double`) at `pointer` from raw JSON text or a document handle.

Parameters:
- `text_or_doc`: UTF-8 JSON string or document handle.
- `pointer`: RFC 6901 JSON Pointer string.
- `default`: fallback value when missing or not numeric (default `0`).
- `flags`: optional `EUJSON_READ_*` bitmask when passing raw text (default `0`).

Returns:
Matched number as `double`, or `default`.

#### `json_get_bool`

```euphoria
public function json_get_bool(object text_or_doc, sequence pointer, object default = 0, atom flags = 0)
```

Extract a boolean (`1` / `0`) at `pointer` from raw JSON text or a document handle.

Parameters:
- `text_or_doc`: UTF-8 JSON string or document handle.
- `pointer`: RFC 6901 JSON Pointer string.
- `default`: fallback value when missing or not a boolean (default `0`).
- `flags`: optional `EUJSON_READ_*` bitmask when passing raw text (default `0`).

Returns:
`1` (`true`), `0` (`false`), or `default`.

#### `json_mut_new_doc`

```euphoria
public function json_mut_new_doc()
```

Allocate a new empty mutable document handle. Free with `json_mut_free()`.

Returns:
Mutable document handle (`> 0`), or `0` on allocation failure.

#### `json_mut_from_doc`

```euphoria
public function json_mut_from_doc(atom doc)
```

Deep-copy an immutable document into a new mutable document handle.
Free with `json_mut_free()`.

Parameters:
- `doc`: source immutable document handle.

Returns:
New mutable document handle (`> 0`), or `0` on failure.

#### `json_mut_free`

```euphoria
public procedure json_mut_free(atom mdoc)
```

Release a mutable document handle created by `json_mut_new_doc()`, `json_mut_from_doc()`,
`json_merge_patch()`, or `json_patch()`. Safe to call with `0`.

Parameters:
- `mdoc`: mutable document handle to free.

#### `json_mut_root`

```euphoria
public function json_mut_root(atom mdoc)
```

Return the root mutable value handle of `mdoc`.

Parameters:
- `mdoc`: mutable document handle.

Returns:
Root mutable value handle, or `0` if unset or `mdoc` is `0`.

#### `json_mut_set_root`

```euphoria
public procedure json_mut_set_root(atom mdoc, atom root)
```

Set the root value handle of mutable document `mdoc`.

Parameters:
- `mdoc`: mutable document handle.
- `root`: mutable value handle owned by `mdoc`.

#### `json_mut_obj`

```euphoria
public function json_mut_obj(atom mdoc)
```

Create a new empty mutable object value owned by `mdoc`.

Parameters:
- `mdoc`: owning mutable document handle.

Returns:
Mutable object handle, or `0` on failure.

#### `json_mut_arr`

```euphoria
public function json_mut_arr(atom mdoc)
```

Create a new empty mutable array value owned by `mdoc`.

Parameters:
- `mdoc`: owning mutable document handle.

Returns:
Mutable array handle, or `0` on failure.

#### `json_mut_null`

```euphoria
public function json_mut_null(atom mdoc)
```

Create a mutable `null` value owned by `mdoc`.

Parameters:
- `mdoc`: owning mutable document handle.

Returns:
Mutable `null` value handle, or `0` on failure.

#### `json_mut_bool`

```euphoria
public function json_mut_bool(atom mdoc, integer val)
```

Create a mutable boolean value owned by `mdoc`.

Parameters:
- `mdoc`: owning mutable document handle.
- `val`: non-zero for `true`, `0` for `false`.

Returns:
Mutable boolean value handle, or `0` on failure.

#### `json_mut_int`

```euphoria
public function json_mut_int(atom mdoc, atom val)
```

Create a mutable signed 64-bit integer value owned by `mdoc`.

Parameters:
- `mdoc`: owning mutable document handle.
- `val`: signed integer value.

Returns:
Mutable integer value handle, or `0` on failure.

#### `json_mut_uint`

```euphoria
public function json_mut_uint(atom mdoc, atom val)
```

Create a mutable unsigned 64-bit integer value owned by `mdoc`.

Parameters:
- `mdoc`: owning mutable document handle.
- `val`: unsigned integer value.

Returns:
Mutable unsigned integer value handle, or `0` on failure.

#### `json_mut_num`

```euphoria
public function json_mut_num(atom mdoc, atom val)
```

Create a mutable IEEE 754 `double` value owned by `mdoc`.

Parameters:
- `mdoc`: owning mutable document handle.
- `val`: floating-point number.

Returns:
Mutable `double` value handle, or `0` on failure.

#### `json_mut_str`

```euphoria
public function json_mut_str(atom mdoc, sequence s)
```

Create a mutable UTF-8 string value (copied into `mdoc`'s memory pool, embedded NUL safe).

Parameters:
- `mdoc`: owning mutable document handle.
- `s`: UTF-8 string bytes.

Returns:
Mutable string value handle, or `0` on failure.

#### `json_mut_obj_add_val`

```euphoria
public function json_mut_obj_add_val(atom mdoc, atom obj, sequence key, atom val)
```

Add a mutable value handle to object `obj` under `key` (key is copied, embedded NUL safe).

Parameters:
- `mdoc`: owning mutable document handle.
- `obj`: target mutable object handle.
- `key`: member key string.
- `val`: mutable value handle owned by `mdoc`.

Returns:
`1` on success, `0` on failure.

#### `json_mut_obj_add_null`

```euphoria
public function json_mut_obj_add_null(atom mdoc, atom obj, sequence key)
```

Add a `null` member to object `obj` under `key`.

Parameters:
- `mdoc`: owning mutable document handle.
- `obj`: target mutable object handle.
- `key`: member key string.

Returns:
`1` on success, `0` on failure.

#### `json_mut_obj_add_bool`

```euphoria
public function json_mut_obj_add_bool(atom mdoc, atom obj, sequence key, integer val)
```

Add a boolean member to object `obj` under `key`.

Parameters:
- `mdoc`: owning mutable document handle.
- `obj`: target mutable object handle.
- `key`: member key string.
- `val`: non-zero for `true`, `0` for `false`.

Returns:
`1` on success, `0` on failure.

#### `json_mut_obj_add_int`

```euphoria
public function json_mut_obj_add_int(atom mdoc, atom obj, sequence key, atom val)
```

Add a signed 64-bit integer member to object `obj` under `key`.

Parameters:
- `mdoc`: owning mutable document handle.
- `obj`: target mutable object handle.
- `key`: member key string.
- `val`: signed integer value.

Returns:
`1` on success, `0` on failure.

#### `json_mut_obj_add_uint`

```euphoria
public function json_mut_obj_add_uint(atom mdoc, atom obj, sequence key, atom val)
```

Add an unsigned 64-bit integer member to object `obj` under `key`.

Parameters:
- `mdoc`: owning mutable document handle.
- `obj`: target mutable object handle.
- `key`: member key string.
- `val`: unsigned integer value.

Returns:
`1` on success, `0` on failure.

#### `json_mut_obj_add_num`

```euphoria
public function json_mut_obj_add_num(atom mdoc, atom obj, sequence key, atom val)
```

Add a `double` member to object `obj` under `key`.

Parameters:
- `mdoc`: owning mutable document handle.
- `obj`: target mutable object handle.
- `key`: member key string.
- `val`: floating-point value.

Returns:
`1` on success, `0` on failure.

#### `json_mut_obj_add_str`

```euphoria
public function json_mut_obj_add_str(atom mdoc, atom obj, sequence key, sequence val)
```

Add a UTF-8 string member (both key and value copied into `mdoc`, embedded NUL safe) to `obj`.

Parameters:
- `mdoc`: owning mutable document handle.
- `obj`: target mutable object handle.
- `key`: member key string.
- `val`: UTF-8 string bytes.

Returns:
`1` on success, `0` on failure.

#### `json_mut_arr_append_val`

```euphoria
public function json_mut_arr_append_val(atom arr, atom val)
```

Append a mutable value handle to array `arr`.

Parameters:
- `arr`: target mutable array handle.
- `val`: mutable value handle from the same document.

Returns:
`1` on success, `0` on failure.

#### `json_mut_arr_append_null`

```euphoria
public function json_mut_arr_append_null(atom mdoc, atom arr)
```

Append `null` to array `arr`.

Parameters:
- `mdoc`: owning mutable document handle.
- `arr`: target mutable array handle.

Returns:
`1` on success, `0` on failure.

#### `json_mut_arr_append_bool`

```euphoria
public function json_mut_arr_append_bool(atom mdoc, atom arr, integer val)
```

Append a boolean value to array `arr`.

Parameters:
- `mdoc`: owning mutable document handle.
- `arr`: target mutable array handle.
- `val`: non-zero for `true`, `0` for `false`.

Returns:
`1` on success, `0` on failure.

#### `json_mut_arr_append_int`

```euphoria
public function json_mut_arr_append_int(atom mdoc, atom arr, atom val)
```

Append a signed 64-bit integer value to array `arr`.

Parameters:
- `mdoc`: owning mutable document handle.
- `arr`: target mutable array handle.
- `val`: signed integer value.

Returns:
`1` on success, `0` on failure.

#### `json_mut_arr_append_uint`

```euphoria
public function json_mut_arr_append_uint(atom mdoc, atom arr, atom val)
```

Append an unsigned 64-bit integer value to array `arr`.

Parameters:
- `mdoc`: owning mutable document handle.
- `arr`: target mutable array handle.
- `val`: unsigned integer value.

Returns:
`1` on success, `0` on failure.

#### `json_mut_arr_append_num`

```euphoria
public function json_mut_arr_append_num(atom mdoc, atom arr, atom val)
```

Append a `double` value to array `arr`.

Parameters:
- `mdoc`: owning mutable document handle.
- `arr`: target mutable array handle.
- `val`: floating-point value.

Returns:
`1` on success, `0` on failure.

#### `json_mut_arr_append_str`

```euphoria
public function json_mut_arr_append_str(atom mdoc, atom arr, sequence val)
```

Append a UTF-8 string (copied into `mdoc`, embedded NUL safe) to array `arr`.

Parameters:
- `mdoc`: owning mutable document handle.
- `arr`: target mutable array handle.
- `val`: UTF-8 string bytes.

Returns:
`1` on success, `0` on failure.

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

Serialize a single immutable value handle (subtree) to a UTF-8 JSON string.

Parameters:
- `val`: immutable value handle.
- `flags`: optional `EUJSON_WRITE_*` bitmask (default `0`, compact).

Returns:
Serialized JSON string, or `""` on error (check `json_last_error()`).

#### `json_mut_stringify`

```euphoria
public function json_mut_stringify(atom mdoc, atom flags = 0)
```

Serialize a mutable document handle to a UTF-8 JSON string.

Parameters:
- `mdoc`: mutable document handle.
- `flags`: optional `EUJSON_WRITE_*` bitmask (default `0`, compact).

Returns:
Serialized JSON string, or `""` on error (check `json_last_error()`).

#### `json_merge_patch`

```euphoria
public function json_merge_patch(atom orig_doc, atom patch_doc)
```

Apply an RFC 7386 JSON Merge Patch to `orig_doc`.

Parameters:
- `orig_doc`: immutable original document handle.
- `patch_doc`: immutable merge-patch document handle.

Returns:
New mutable document handle owned by the caller (free with `json_mut_free()`),
or `0` on failure (check `json_last_error()`).

#### `json_patch`

```euphoria
public function json_patch(atom orig_doc, atom patch_doc)
```

Apply an RFC 6902 JSON Patch operation array to `orig_doc`.

Parameters:
- `orig_doc`: immutable original document handle.
- `patch_doc`: immutable JSON Patch array document handle (ops: `add`, `remove`, `replace`, `move`, `copy`, `test`).

Returns:
New mutable document handle owned by the caller (free with `json_mut_free()`),
or `0` on failure (check `json_last_error()`).

## `json_threaded.e`

**Threaded Layer** — Parallel JSON / NDJSON helpers integrated with `std/thread.e`
(`namespace json_threaded`).

All parallel routines decode into pure immutable typed Euphoria sequences
(`json_decode_val_typed()`), never `std/map.e` handles, so values are 100% safe
to return across worker threads and store in `shared_freeze()`.

Routines:
- `json_parse_batch_parallel()` — chunked `pool_map()` batch parser preserving order.
- `json_parse_ndjson_parallel()` — splits LF/CRLF NDJSON lines and parses in parallel.
- `json_load_frozen()` — parses a file once and freezes it for zero-copy concurrent reads.

### Routines

#### `json_parse_batch_parallel`

```euphoria
public function json_parse_batch_parallel(sequence texts, atom flags = 0, integer num_workers = 0)
```

Parse a batch of JSON strings in parallel using a chunked `std/thread.e` worker pool.

Input items are partitioned into worker-sized chunks (batches `< 16` items or
`num_workers = 1` execute inline to avoid thread spawn overhead). Results always
preserve the exact original order of `texts`.

Parameters:
- `texts`: sequence of UTF-8 JSON (or JSON5) strings.
- `flags`: optional `EUJSON_READ_*` bitmask (default `0`, strict RFC 8259).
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
- `text`: UTF-8 NDJSON string (blank lines and `\r\n` endings are handled cleanly).
- `flags`: optional `EUJSON_READ_*` bitmask (default `0`).
- `num_workers`: worker count (`0` uses `thread_cpu_count()`).

Returns:
Sequence of `{1, typed_value}` or `{0, {code, msg, line, col}}` matching each non-empty line.

Example:
```euphoria
sequence rows = json_parse_ndjson_parallel("{\"id\":1}\n{\"id\":2}\n", 0, 4)
```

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

**Low-level Native Library Loader** (`namespace eujson_loader`).

Adapted from `LOADER_TEMPLATE.e` with `[UP-IMP-006]` enhancements.
Locates `libeujson.so` (Linux) or `eujson.dll` (Windows) without calling
`SetDllDirectoryW` (thread-unsafe global state), in this exact order:
1. `$EUJSON_LIB` (explicit absolute or relative path override, if set)
2. `<exe_dir>/lib/<name>` (standalone app with `lib/` subfolder)
3. `<exe_dir>/<name>` (standalone app with sibling `.so`/`.dll`)
4. `<eu_root>/lib/<name>` (Bundle zero-config: `<exe_dir>/../lib/`)
5. `$EUDIR/lib/<name>` (when `EUDIR` is set)
6. `./lib/<name>` (local repository / development checkout)
7. `<name>` (OS standard library search path)

Public state variables:
- `eujson_dll` (`public atom`, initial `0`): cached native DLL/SO handle returned by `get_eujson_dll()` / `try_get_eujson_dll()`.

### Variables

| Name | Type | Default | Description |
| :--- | :--- | :--- | :--- |
| `eujson_dll` | `atom` | `0` | Cached native library handle (`libeujson.so` / `eujson.dll`), lazily populated by `try_get_eujson_dll()` / `get_eujson_dll()`. |

### Constants

| Name | Value | Description |
| :--- | :--- | :--- |
| `EU_C_SIZE_T` | `C_POINTER / C_UINT` | Exact 64-bit unsigned `size_t` (`std/dll.e`'s `C_SIZE_T` is 32-bit on Windows x64). Exact 32-bit unsigned `size_t`. |
| `EU_C_UINT64` | `C_POINTER / C_LONGLONG` | Exact 64-bit unsigned integer (avoids missing `C_ULONGLONG` on older 4.2 installs). 64-bit integer type on 32-bit platforms. |
| `EU_SIZE_T_BYTES` | `8 / 4` | Byte width of `size_t` (`8` on `BITS64`, `4` on `BITS32`). Byte width of `size_t` (`4` on `BITS32`). |
| `EU_PTR_BYTES` | `8 / 4` | Byte width of a C pointer (`8` on `BITS64`, `4` on `BITS32`). Byte width of a C pointer (`4` on `BITS32`). |

### Routines

#### `peek_size_t`

```euphoria
public function peek_size_t(atom ptr)
```

Read an unsigned `size_t` value from raw memory address `ptr`.

Parameters:
- `ptr`: valid memory address pointing to a C `size_t` (`8` bytes on 64-bit, `4` bytes on 32-bit).

Returns:
Unsigned integer value read from `ptr`.

#### `poke_size_t`

```euphoria
public procedure poke_size_t(atom ptr, atom val)
```

Write an unsigned `size_t` value to raw memory address `ptr`.

Parameters:
- `ptr`: valid memory address with space for a C `size_t`.
- `val`: unsigned integer value to store.

#### `peek_ptr`

```euphoria
public function peek_ptr(atom ptr)
```

Read a pointer-width unsigned integer from raw memory address `ptr`.

Parameters:
- `ptr`: valid memory address pointing to a C pointer (`8` bytes on 64-bit, `4` bytes on 32-bit).

Returns:
Pointer value as an unsigned atom.

#### `eujson_loader_error`

```euphoria
public function eujson_loader_error()
```

Return the diagnostic message recorded by the most recent failed library load attempt.

Returns:
UTF-8 diagnostic string listing the searched paths, or `""` if no failure occurred.

#### `load_ext_library`

```euphoria
public function load_ext_library(sequence candidates, sequence display_name)
```

Locate and open a shared library using the extended zero-config search order
(`$EUJSON_LIB` when `display_name = "eu-json"`, `<exe_dir>/lib/`, `<exe_dir>/`,
`<eu_root>/lib/`, `$EUDIR/lib/`, `./lib/`, then OS loader fallback).
Never calls `SetDllDirectoryW`.

Parameters:
- `candidates`: sequence of library filenames to try (e.g. `{"libeujson.so", "libeujson.so.0"}`).
- `display_name`: human-readable extension name used in diagnostic messages.

Returns:
Non-zero DLL handle from `open_dll()` on success, or `0` if none could be loaded
(details available via `eujson_loader_error()`).

#### `c_sym`

```euphoria
public function c_sym(sequence name)
```

Apply the `'+'` `cdecl` prefix automatically on Windows 32-bit builds.

Parameters:
- `name`: undecorated C export symbol name.

Returns:
`"+" & name` on 32-bit Windows, otherwise `name` unchanged.

#### `try_get_eujson_dll`

```euphoria
public function try_get_eujson_dll()
```

Attempt to lazily load and return the native `eu-json` shared library handle
without aborting if the library is missing.

Returns:
Non-zero handle from `open_dll()` on success, or `0` if unavailable
(inspect `eujson_loader_error()` for searched paths).

#### `get_eujson_dll`

```euphoria
public function get_eujson_dll()
```

Lazily load and return the native `eu-json` shared library handle (`eujson_dll`).
Aborts with a diagnostic message listing searched paths if the library cannot be found.

Returns:
Non-zero handle returned by `open_dll()`.

#### `eujson_bind_func`

```euphoria
public function eujson_bind_func(sequence name, sequence args, atom ret)
```

Bind a C function exported by `eujson` using portable `cdecl` naming.

Parameters:
- `name`: C symbol name (without Windows 32-bit `'+'` prefix).
- `args`: sequence of `std/dll.e` / `EU_C_*` argument type constants.
- `ret`: return type constant.

Returns:
Routine handle suitable for `c_func()`.

#### `eujson_bind_proc`

```euphoria
public function eujson_bind_proc(sequence name, sequence args)
```

Bind a C procedure (void function) exported by `eujson` using portable `cdecl` naming.

Parameters:
- `name`: C symbol name (without Windows 32-bit `'+'` prefix).
- `args`: sequence of `std/dll.e` / `EU_C_*` argument type constants.

Returns:
Routine handle suitable for `c_proc()`.
