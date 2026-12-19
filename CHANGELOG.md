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
