--**
-- Public entrypoint for **eu-json** (Threaded Euphoria pilot extension, powered by `yyjson 0.13.0`).
--
-- Re-exports all three API layers from one include (`include ext/json/json.e`):
--
-- | Layer | Module | Purpose |
-- | :--- | :--- | :--- |
-- | **1. Simple ("Euphoria style")** | `codec.e` | Everyday JSON access: `json_decode()`, `json_get()`, `json_encode()`, `json_encode_map()`, `is_json_null()`. Zero C handles or tags required for common lookups. |
-- | **2. Complete (Handles & Strict Typed)** | `doc.e`, `codec.e` | Zero-copy document handles (`json_parse`, `json_parse_file`, `json_free`), RFC 6901 JSON Pointer (`json_ptr_get`, `json_get_*`), JSON5 (`EUJSON_READ_JSON5`), O(n) iterators, mutable builder (`json_mut_*`), RFC 7386 Merge Patch, RFC 6902 JSON Patch, `_Thread_local` errors (`json_last_error()`), and strict lossless round-trip (`json_decode_typed()` / `json_encode_typed()`). |
-- | **3. Threaded (`std/thread.e`)** | `json_threaded.e` | Chunked parallel batch/NDJSON parsing (`json_parse_batch_parallel()`, `json_parse_ndjson_parallel()`) and zero-copy shared configuration (`json_load_frozen()` via `shared_freeze()`). |
--
-- Support module: `loader.e` locates `lib/libeujson.so` or `lib/eujson.dll` automatically
-- (without `SetDllDirectoryW`) and binds the flat C ABI portably across all 6 architectures.
--
-- Quick start:
-- ```euphoria
-- include std/map.e
-- include ext/json/json.e
--
-- map:map cfg = json_decode(`{"host":"localhost","port":8080}`)
-- puts(1, map:get(cfg, "host") & "\n")
-- puts(1, json_get(`{"users":[{"name":"Alice"}]}`, "/users/0/name") & "\n")
-- ```

namespace json

public include ext/json/doc.e
public include ext/json/codec.e
public include ext/json/json_threaded.e
