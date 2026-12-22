# eu-json

Fast, tiny (~250 KB), zero-dependency, 100% reentrant JSON and JSON5 library for Threaded Euphoria, powered by **yyjson** `0.13.0` (MIT).

## Highlights

- Strict RFC 8259 parsing and optional JSON5 mode (`EUJSON_READ_JSON5`: comments, trailing commas, single-quoted strings, unquoted keys).
- Direct RFC 6901 JSON Pointer lookups (`json_get()`, `json_get_str()`, `json_get_int()`, `json_ptr_get()`).
- RFC 7386 Merge Patch (`json_merge_patch()`) and RFC 6902 JSON Patch (`json_patch()`).
- Thread-local error reporting (`json_last_error()`) with exact 1-based line and column.
- Self-contained binary in `lib/` (`libeujson.so` / `eujson.dll`, zero external runtime DLLs; exports only `eujson_*`).

## API Layers

Include `ext/json/json.e` once to access all three layers (or include any submodule directly):

| Layer | Module | Namespace | Use When | Key Routines |
| :--- | :--- | :--- | :--- | :--- |
| **1. Simple ("Euphoria style")** | `codec.e` | `json_codec` (re-exported by `json`) | Everyday JSON config reading & flat output without C handles or tags | `json_decode()`, `json_get()`, `json_encode()`, `json_encode_map()`, `is_json_null()` |
| **2. Complete (Handles & Strict Typed)** | `doc.e`, `codec.e` | `json_doc`, `json_codec` | Zero-copy queries, JSON5, Patch, mutable builder, or 100% lossless round-trip | `json_parse()`, `json_parse_file()`, `json_free()`, `json_ptr_get()`, `json_iter_*()`, `json_mut_*()`, `json_merge_patch()`, `json_patch()`, `json_decode_typed()`, `json_encode_typed()` |
| **3. Threaded (`std/thread.e`)** | `json_threaded.e` | `json_threaded` | Multi-worker parsing and zero-copy shared read-only config | `json_parse_batch_parallel()`, `json_parse_ndjson_parallel()`, `json_load_frozen()` |
| **Support (Native Loader)** | `loader.e` | `eujson_loader` | Internal zero-config DLL/SO discovery & portable C bindings | `get_eujson_dll()`, `eujson_dll`, `EU_C_SIZE_T`, `EU_C_UINT64` |

## Quick Start

### Layer 1 — Simple

```euphoria
include std/map.e
include ext/json/json.e

map:map cfg = json_decode(`{"host":"localhost","port":8080}`)
puts(1, map:get(cfg, "host") & "\n")
puts(1, json_get(`{"users":[{"name":"Alice"}]}`, "/users/0/name") & "\n")
puts(1, json_encode({1, 2, 3}) & "\n")
```

### Layer 2 — Strict Typed Round-Trip & Handles

```euphoria
include ext/json/json.e

object typed = json_decode_typed(`{"empty":"","arr":[],"obj":{},"nul":"a\u0000b"}`)
sequence out = json_encode_typed(typed)

atom doc = json_parse("{ // JSON5 comment\n  port: 9090, }", EUJSON_READ_JSON5)
printf(1, "port=%d\n", {json_get_int(doc, "/port")})
json_free(doc)
```

### Layer 3 — Threaded (`std/thread.e`)

```euphoria
include std/thread.e
include ext/json/json.e

atom fz = json_load_frozen("config.json")
-- Read zero-copy from multiple worker threads via frozen_at(fz, {2})
frozen_destroy(fz)
```

## Documentation

- [API Reference](./API.md) — Complete reference for all 3 layers (auto-generated from `include/ext/json/*.e`)
- [Threading & Concurrency Guide](./THREADING.md) — Safe usage with `std/thread.e`
- [Demos](../../../demo/ext/json/README.md) — Progressive runnable examples
