# eu-json — Threading & Concurrency Guide

## Thread-Safety Contract

- **Safe to run concurrently across OS threads:**
  - `json_parse()`, `json_parse_file()`, `json_stringify()`, `json_merge_patch()`, `json_patch()`, `json_decode_typed()`, `json_encode_typed()`, and all `doc.e` builder routines operate with zero mutable global state.
  - Each thread keeps its own independent error buffer via C11 `_Thread_local` (`json_last_error()` / `json_clear_error()`).
  - Immutable document handles (`json_parse()`) may be read concurrently from multiple threads as long as `json_free()` is called only after all readers finish.
- **Must NOT be shared across OS threads:**
  - `std/map.e` handles returned by `json_decode()` live in thread-local `eumem:ram_space` and are plain integers (`1, 2, 3, ...`). Never return a `std/map.e` handle from a worker or pass it into `shared_freeze()`. Use `json_decode_typed()` instead.
  - Mutable document handles (`json_mut_new_doc()`, `json_mut_from_doc()`) and iterator handles (`json_iter_new()`) are single-owner; do not mutate or advance the same handle from two threads simultaneously.
- **Initialization & cleanup:**
  - Native library loading (`loader.e`) is **lazy** — `include ext/json/json.e` does not touch `open_dll()` at module load, allowing CLIs to run `--version` / `--help` even without the DLL/SO. Use `json_available()` to probe without aborting.
  - Search order (never calls `SetDllDirectoryW`): `$EUJSON_LIB`, `<exe_dir>/lib/`, `<exe_dir>/`, `<eu_root>/lib/`, `$EUDIR/lib/`, `./lib/`, then OS loader fallback.
  - Before manually spawning worker threads via `thread_create()`, call `json_init()` (or any `json_*()` function) on the main thread so workers inherit already-bound handles cleanly without registering duplicate `c_routine` slots. (`json_parse_batch_parallel()` and `json_parse_ndjson_parallel()` call `json_init()` automatically before `pool_create()`.)
  - No global cleanup routine exists; every worker simply frees the handles it creates (`json_free()`, `json_mut_free()`, `json_iter_free()`).

## Recommended Patterns with `std/thread.e`

### 1. Load Config Once, Read Zero-Copy in Workers (`shared_freeze()`)

```euphoria
include std/thread.e
include ext/json/json.e

function worker_read(atom fz)
    object pairs = frozen_at(fz, {2})
    return length(pairs)
end function

atom fz = json_load_frozen("config.json")
atom t1 = thread_create(routine_id("worker_read"), {fz}, 1)
atom t2 = thread_create(routine_id("worker_read"), {fz}, 1)
thread_join(t1)
thread_join(t2)
frozen_destroy(fz)
```

### 2. Chunked Parallel Batch / NDJSON Parsing (`pool_map()`)

`json_parse_batch_parallel()` and `json_parse_ndjson_parallel()` automatically partition input into worker-sized chunks and decode into pure typed sequences (never `std/map.e` handles), preserving exact input order:

```euphoria
sequence rows = json_parse_ndjson_parallel(ndjson_text, 0, 4)
-- Each element is {1, typed_value} or {0, {code, msg, line, col}}
```

> **Performance note:** `yyjson` parses small objects at ~500k docs/sec in `euc` (40 ms for 20,000 lines on Linux x64). Returning full decoded Euphoria sequence trees across worker threads via `pool_map()` is dominated by cross-thread sequence cloning (~450 ms). For maximum parallel speedup, filter or aggregate inside each worker and return compact summaries.

## Platform Notes

- **Linux (`linux-x64`, `linux-x86`, `linux-arm64`, `linux-arm`):** `libeujson.so` depends only on `libc`. Verified under ASan+UBSan and TSan with 8 concurrent threads (0 races, 0 leaks). On Linux 6.6+/WSL2, run TSan binaries under `setarch x86_64 -R`.
- **Windows (`windows-x64`, `windows-x86`):** `eujson.dll` is linked with `-static-libgcc` (depends only on `KERNEL32.dll` and `msvcrt.dll`). `loader.e` automatically uses `'+'` `cdecl` symbol prefixes on Windows 32-bit and uses `C_POINTER` for 64-bit `size_t`/`uint64`. Verified with 8 concurrent Win32 threads.
