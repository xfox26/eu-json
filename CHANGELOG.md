# Changelog

All notable changes to **eu-json** are documented in this file.

## [0.1.4] - 2027-01-01

### Fixed
- Replaced `_Thread_local` on Windows with native Win32 TLS (`TlsAlloc`/`TlsGetValue`/`TlsSetValue` + `DllMain(DLL_THREAD_DETACH)` using `HeapAlloc`/`HeapFree`) so `eujson.dll` never depends on `libwinpthread-1.dll` under MinGW `posix` toolchains such as `windows-latest` (`[EINS-013]`).

### Added
- `[UP-IMP-006]` Extended `loader.e` search order with `$EUJSON_LIB` (highest priority), `<exe_dir>/lib/`, and `<exe_dir>/` sibling lookup, plus `resolve_exe_dir()` handling symlinks/relative paths/`PATH`-invoked binaries (while preserving UNC paths on Windows).
- Added non-aborting `try_get_eujson_dll()`, `eujson_loader_error()`, `json_available()`, and explicit `json_init()` warmup helper (automatically invoked by `json_parse_batch_parallel()` before `pool_create()`).
- Added isolated loader-path verification (`tests/t_loader_probe.e`).

### Changed
- Converted `doc.e` C bindings from eager module-load constants to lazy `ensure_loaded()` initialization so apps importing `ext/json/json.e` can execute `--version`/`--help` even when the shared library is missing.
- Updated `ci.yml` to `threaded_euphoria v4.2.0-threaded.11` (dropping legacy `-eudir`/`-lib`/`-extra-cflags -std=gnu17` flags) and added `libwinpthread` import checks to both `ci.yml` and `release.yml` (`[EINS-013]`).
- Bumped version to `0.1.4`.

## [0.1.3] - 2026-12-25

### Changed
- Dropped all 17 redundant `{} =` return-value discards across `codec.e`, demos `02`/`04`, tests `core`/`threaded`, and `docs/ext/json/THREADING.md` (Euphoria 4.2 / Threaded Euphoria allows ignoring function returns directly).
- Bumped version to `0.1.3`.

## [0.1.2] - 2026-12-21

### Fixed
- Aligned `Modules` anchor slugs in `docs/ext/json/API.md` with GFM / `build_bundle_docs.py` (0 broken links).
- Documented public variable `eujson_dll` (`atom`, default `0`) and deduplicated `ifdef BITS64`/`elsedef` loader constants in `API.md`.

### Changed
- Enriched `--**` docstrings across all 5 modules in `include/ext/json/` (99 routines, 44 constants, 1 variable — 0 empty descriptions).
- Added clear 3-layer API overview (Simple Layer 1, Complete Layer 2, Threaded Layer 3) in `json.e`, `docs/ext/json/API.md`, and `docs/ext/json/README.md`.
- Bumped version to `0.1.2`.

## [0.1.1] - 2026-12-19

### Fixed
- Replaced `_Thread_local` on Windows with native Win32 TLS (`TlsAlloc`/`TlsGetValue`/`TlsSetValue` + `DllMain(DLL_THREAD_DETACH)` using `HeapAlloc`/`HeapFree`) so `eujson.dll` never depends on `libwinpthread-1.dll` under MinGW `posix` toolchains such as `windows-latest` (`[EINS-013]`).

### Added
- Standardized Bundle documentation under `docs/ext/json/` (`README.md`, `THREADING.md`, and auto-generated `API.md` with 99 routines and 48 constants from clean Markdown `--**` docstrings via `~/eu-ecosystem/gen_ext_docs.py`).
- Updated `.github/workflows/release.yml` to include `docs/ext/json/` in all 6 platform archives per `SPEC_BUNDLE.md`.

### Changed
- Bumped `eu-json` version to `0.1.1` (`CMakeLists.txt`, `c_src/eujson.h`, `tests/t_json_core.e`, `README.md`).

## [0.1.0] - 2026-12-19

First official release — pilot extension for the **Threaded Euphoria Bundle**.

### Fixed
- Replaced `_Thread_local` on Windows with native Win32 TLS (`TlsAlloc`/`TlsGetValue`/`TlsSetValue` + `DllMain(DLL_THREAD_DETACH)` using `HeapAlloc`/`HeapFree`) so `eujson.dll` never depends on `libwinpthread-1.dll` under MinGW `posix` toolchains such as `windows-latest` (`[EINS-013]`).

### Added
- Bundle-compatible repository layout (`lib/`, `include/ext/json/`, `demo/ext/json/`, `tests/`, `eu.cfg`, `LICENSE`, `THIRD_PARTY_NOTICES.txt`).
- **Phase 1:** `c_src/CMakeLists.txt` pinning `yyjson` `0.13.0` (`SHA256: 34e0f62a2bc11ab20d601e8ca1cc2b2079503aa45119a19133d89d19b94a0fae`) with `YYJSON_READER_DEPTH_LIMIT=512` / `YYJSON_WRITER_DEPTH_LIMIT=512`, sanitizer options (`EUJSON_ENABLE_ASAN` / `EUJSON_ENABLE_TSAN`), and offline override (`EUJSON_YYJSON_DIR`).
- **Phase 2:** Full flat, 100% reentrant C ABI in `c_src/eujson.h` / `c_src/eujson.c` (83 exported `eujson_*` symbols; all `yyjson_*` symbols hidden), C11 `_Thread_local` error reporting with 1-based line/column (`yyjson_locate_pos()`), embedded `\0` string/key support, `int64`/`uint64`/`double`, JSON Pointer (RFC 6901), JSON5, NDJSON (`STOP_WHEN_DONE`), O(n) iterators, mutable builder, Merge Patch (RFC 7386), JSON Patch (RFC 6902), and 8-thread concurrent smoke tests (`c_src/test_smoke.c`).
- **Phase 3:** Idiomatic 2-layer Euphoria wrapper (`loader.e`, `doc.e`, `codec.e`, `json_threaded.e`, `json.e`) with cross-arch `EU_C_SIZE_T` / `EU_C_UINT64`, Windows 32-bit `cdecl` `'+'` support, `object env_eudir = getenv("EUDIR")` fix, `json_encode_map()` avoiding `std/map.e` handle collision, and strict lossless `json_decode_typed()` / `json_encode_typed()`.
- **Phase 4:** `demo/ext/json/` (`README.md` + 4 progressive demos), chunked `json_parse_batch_parallel()`, and test suites `t_json_core.e` (55), `t_json_codec.e` (38), and `t_json_threaded.e` (38) — 131/131 passing on Linux `eui`/`euc`, Windows x64 `eui.exe`, plus C ASan+UBSan and TSan.
- **Phase 5:** GitHub Actions CI (`.github/workflows/ci.yml`) and 6-architecture release automation (`.github/workflows/release.yml` for `linux-x64`, `linux-x86`, `linux-arm64`, `linux-arm`, `windows-x64`, `windows-x86` with `SHA256SUMS.txt`), plus finalized English `README.md`.
