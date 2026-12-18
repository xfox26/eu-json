# Changelog

All notable changes to **eu-json** are documented in this file.

## [Unreleased]

### Added
- Initial Bundle-compatible repository structure, `eu.cfg`, `LICENSE`, `THIRD_PARTY_NOTICES.txt`, `AGENTS.md`, `.gitignore`, and `README.md`.
- **Phase 1:** `c_src/CMakeLists.txt` pinning `yyjson` `0.13.0` (`SHA256: 34e0f62a2bc11ab20d601e8ca1cc2b2079503aa45119a19133d89d19b94a0fae`) with `YYJSON_READER_DEPTH_LIMIT=512` and `YYJSON_WRITER_DEPTH_LIMIT=512`, hidden symbol visibility, sanitizer options (`EUJSON_ENABLE_ASAN` / `EUJSON_ENABLE_TSAN`), and offline override (`EUJSON_YYJSON_DIR`).
- Minimal `c_src/eujson.h` and `c_src/eujson.c` shim skeleton (`eujson_version`, `eujson_yyjson_version`, `eujson_reader_depth_limit`, `eujson_writer_depth_limit`).
- `c_src/test_smoke.c` validating RFC 8259 parsing, JSON5 mode, JSON Pointer (RFC 6901), compact/pretty-2/pretty-4 serialization, `yyjson_locate_pos()` line/column errors, and depth limit enforcement.
- Verified on Linux x64 (Release, ASan+UBSan, TSan) and Windows x64 cross-compile (`eujson.dll`, `-static-libgcc`, zero extra compiler DLLs).
