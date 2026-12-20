# eu-json

Fast, tiny (~250 KB), zero-dependency, 100% reentrant JSON and JSON5 library for Threaded Euphoria, powered by **yyjson** `0.13.0` (MIT).

## Highlights

- Strict RFC 8259 parsing and optional JSON5 mode (`EUJSON_READ_JSON5`: comments, trailing commas, single-quoted strings, unquoted keys).
- Direct RFC 6901 JSON Pointer lookups (`json_get()`, `json_get_str()`, `json_get_int()`, `json_ptr_get()`).
- RFC 7386 Merge Patch (`json_merge_patch()`) and RFC 6902 JSON Patch (`json_patch()`).
- Thread-local error reporting (`json_last_error()`) with exact 1-based line and column.
- Self-contained binary in `lib/` (`libeujson.so` / `eujson.dll`, zero external runtime DLLs; exports only `eujson_*`).
- Two-layer "Euphoria style" API: simple helpers at the top level plus full handles, mutable builder, strict round-trip codec, and `std/thread.e` integration.

## Quick Start

```euphoria
include std/map.e
include ext/json/json.e

map:map cfg = json_decode(`{"host":"localhost","port":8080}`)
puts(1, map:get(cfg, "host") & "\n")
puts(1, json_get(`{"users":[{"name":"Alice"}]}`, "/users/0/name") & "\n")
puts(1, json_encode({1, 2, 3}) & "\n")
```

For strict lossless round-trips (distinguishing `""`, `[]`, `{}`, control bytes, embedded `\0`, `true`/`false`, and `null`) or cross-thread data sharing:

```euphoria
object typed = json_decode_typed(`{"empty":"","arr":[],"obj":{},"nul":"a\u0000b"}`)
sequence out = json_encode_typed(typed)
```

## Documentation

- [API Reference](./API.md) — Simple Layer 1 + Full Layer 2 reference (auto-generated from `include/ext/json/*.e`)
- [Threading & Concurrency Guide](./THREADING.md) — Safe usage with `std/thread.e`
- [Demos](../../../demo/ext/json/README.md) — Progressive runnable examples
