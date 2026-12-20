# Changelog

All notable changes to **eu-json** are documented in this file.

## [Unreleased]

### Added
- Initial Bundle-compatible repository structure, `eu.cfg`, `LICENSE`, `THIRD_PARTY_NOTICES.txt`, `AGENTS.md`, `.gitignore`, and `README.md`.
- **Phase 1:** `c_src/CMakeLists.txt` pinning `yyjson` `0.13.0` (`SHA256: 34e0f62a2bc11ab20d601e8ca1cc2b2079503aa45119a19133d89d19b94a0fae`) with `YYJSON_READER_DEPTH_LIMIT=512` and `YYJSON_WRITER_DEPTH_LIMIT=512`, hidden symbol visibility, sanitizer options (`EUJSON_ENABLE_ASAN` / `EUJSON_ENABLE_TSAN`), and offline override (`EUJSON_YYJSON_DIR`).
- Minimal `c_src/eujson.h` and `c_src/eujson.c` shim skeleton (`eujson_version`, `eujson_yyjson_version`, `eujson_reader_depth_limit`, `eujson_writer_depth_limit`).
- `c_src/test_smoke.c` validating RFC 8259 parsing, JSON5 mode, JSON Pointer (RFC 6901), compact/pretty-2/pretty-4 serialization, `yyjson_locate_pos()` line/column errors, and depth limit enforcement.
- Verified on Linux x64 (Release, ASan+UBSan, TSan) and Windows x64 cross-compile (`eujson.dll`, `-static-libgcc`, zero extra compiler DLLs).
- **Phase 2:** Full flat, 100% reentrant C ABI in `c_src/eujson.h` and `c_src/eujson.c` (83 exported `eujson_*` symbols; all `yyjson_*` symbols hidden via `yyjson_api` visibility override):
  - Reading: `eujson_parse` (strips `INSITU` for safety), `eujson_parse_file` (with line/column errors), `eujson_free`, `eujson_root`, `eujson_read_size`, type/predicate helpers, `int64`/`uint64`/`double`/`str`+`len` (embedded `\0` safe), container accessors, JSON Pointer (`eujson_ptr_get*`), and O(n) `eujson_iter_*` iterators.
  - Thread-local error state: `eujson_last_error` and `eujson_clear_error` using C11 `_Thread_local` (`eujson` target built as C11; `yyjson_internal` stays C99).
  - Mutable builder & patching: `eujson_mut_new_doc`, `eujson_mut_from_doc`, `eujson_mut_free`, typed value/object/array builders (copying strings into doc pool with explicit lengths), `eujson_write` / `eujson_val_write` / `eujson_mut_write` + `eujson_str_free`, `eujson_merge_patch` (RFC 7386), and `eujson_patch` (RFC 6902).
  - Expanded `c_src/test_smoke.c` to link strictly against `eujson` and added 8-thread concurrent `pthread`/Win32 tests verifying `_Thread_local` error isolation across Linux (Release, ASan+UBSan, TSan) and Windows x64 (`eujson.dll`, WSL2 interop).
- **Phase 3:** Idiomatic 2-layer Euphoria wrapper under `include/ext/json/`:
  - `loader.e` — adapted from `~/eu-ecosystem/LOADER_TEMPLATE.e` (fixed `object env_eudir = getenv("EUDIR")` for unset env vars, added `EU_C_SIZE_T` / `EU_C_UINT64` portable across all 6 archs and Euphoria 4.1/4.2, and `'+'` prefix helper for Windows 32-bit `cdecl`).
  - `doc.e` (`json_doc`) — full handle API, `EUJSON_*` flags/types, `_Thread_local` `json_last_error()`, JSON Pointer getters accepting text or doc handle, O(n) iterators, mutable builder, `json_stringify`/`val_stringify`/`mut_stringify`, `json_merge_patch`, and `json_patch`.
  - `codec.e` (`json_codec`) — Layer 1 `json_decode()` (`std/map.e` + plain sequences), `json_get()`, `json_encode()`, `json_encode_map()` (avoids `std/map.e` integer-handle collision with `1`), and Layer 2 strict lossless `json_decode_typed()` / `json_encode_typed()` with `JSON_NULL`/`JSON_TRUE`/`JSON_FALSE`/`JSON_OBJECT`/`JSON_ARRAY` sentinels and `is_json_*` predicates.
  - `json_threaded.e` (`json_threaded`) — `json_parse_batch_parallel`, `json_parse_ndjson_parallel`, and `json_load_frozen` (pure typed sequences safe across `pool_map` and `shared_freeze()`).
  - `json.e` (`json`) — unified entrypoint re-exporting all submodules.
  - Verified on Threaded Euphoria Linux x64 (`eui`, `euc`) and Windows x64 (`eui.exe -batch </dev/null`).
- **Phase 4:** Progressive demos, chunked parallel batch parsing, and full test suites:
  - Added `demo/ext/json/README.md` and 4 demos (`01_basic_decode_encode.ex`, `02_json_pointer_and_json5.ex`, `03_parallel_ndjson_pipeline.ex`, `04_frozen_config_workers.ex`).
  - Optimized `json_parse_batch_parallel()` to partition items into worker-sized chunks (avoids per-item future overhead).
  - Added `tests/t_json_core.e` (55 assertions), `tests/t_json_codec.e` (38 assertions), and `tests/t_json_threaded.e` (38 assertions) — **131/131 passed** on Linux `eui`, Linux `euc`, and Windows x64 `eui.exe`, plus C `test_smoke` under ASan+UBSan and TSan (0 leaks, 0 races).
