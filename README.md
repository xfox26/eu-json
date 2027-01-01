# eu-json

[![CI](https://github.com/xfox26/eu-json/actions/workflows/ci.yml/badge.svg)](https://github.com/xfox26/eu-json/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/xfox26/eu-json?include_prereleases)](https://github.com/xfox26/eu-json/releases)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

Fast, tiny (~250 KB), zero-dependency, 100% reentrant JSON / JSON5 library for [Threaded Euphoria](https://github.com/xfox26/threaded_euphoria), powered by **yyjson** `0.13.0` (MIT).

`eu-json` is the official **pilot extension** for the Threaded Euphoria Bundle — validating `LOADER_TEMPLATE.e`, Bundle packaging, and 6-architecture CI/CD.

## Features

- **Single self-contained binary:** `libeujson.so` (Linux, `libc` only) / `eujson.dll` (Windows, `-static-libgcc`, `KERNEL32.dll` + `msvcrt.dll` only).
- **Clean flat C ABI:** 83 exported `eujson_*` symbols (zero leaked `yyjson_*` symbols), explicit length UTF-8 (embedded `\0` safe), `int64`/`uint64`, IEEE 754 doubles.
- **Modern JSON features:** strict RFC 8259, optional JSON5 (`EUJSON_READ_JSON5` — comments, trailing commas, unquoted keys, single quotes), JSON Pointer (RFC 6901), JSON Merge Patch (RFC 7386), JSON Patch (RFC 6902), compact / 2-space / 4-space pretty output.
- **Thread-safe by design:** `_Thread_local` error reporting with 1-based line and column (`yyjson_locate_pos()`), safe nesting depth limit (`512`), zero mutable global state.
- **2-layer "Euphoria style" API:** simple top-level helpers (`json_decode`, `json_get`, `json_encode`, `json_encode_map`, `json_load_frozen`) plus full submodules (`doc.e`, `codec.e`, `json_threaded.e`).

## Quick Start (5 Lines)

```euphoria
include std/map.e
include ext/json/json.e

map:map cfg = json_decode(`{"host":"localhost","port":8080}`)
puts(1, map:get(cfg, "host") & "\n")
puts(1, json_get(`{"users":[{"name":"Alice"}]}`, "/users/0/name") & "\n")
```

### JSON5 & Strict Round-Trip

```euphoria
-- JSON5
sequence host = json_get("{ // comment\n  host: '127.0.0.1', }", "/host", "", EUJSON_READ_JSON5)

-- Strict lossless round-trip (handles "", [], {}, embedded NUL, true/false/null)
object typed = json_decode_typed(`{"empty":"","arr":[],"obj":{},"nul":"a\u0000b"}`)
sequence out = json_encode_typed(typed)
```

> **Note on `std/map.e`:** Euphoria `std/map.e` handles are raw integers (`1, 2, 3, ...`) in thread-local `eumem:ram_space`. Use `json_encode_map()` for flat maps and `json_decode_typed()` / `json_encode_typed()` for nested lossless round-trips or cross-thread sharing (`shared_freeze()` / `pool_map()`).

## Supported Platforms (6 Canonical Targets)

| Platform | OS | Arch | Archive |
| :--- | :--- | :--- | :--- |
| `linux-x64` | Linux | x86_64 | `eu-json-<tag>-linux-x64.tar.gz` |
| `linux-x86` | Linux | i686 | `eu-json-<tag>-linux-x86.tar.gz` |
| `linux-arm64` | Linux | aarch64 | `eu-json-<tag>-linux-arm64.tar.gz` |
| `linux-arm` | Linux | armv7l (hf) | `eu-json-<tag>-linux-arm.tar.gz` |
| `windows-x64` | Windows | x86_64 | `eu-json-<tag>-windows-x64.zip` |
| `windows-x86` | Windows | i686 | `eu-json-<tag>-windows-x86.zip` |

## Benchmark (20,000 NDJSON Objects)

Measured via `demo/ext/json/03_parallel_ndjson_pipeline.ex` (8 workers):

| Runtime | Sequential | Parallel (`pool_map` returning full ASTs) |
| :--- | ---: | ---: |
| Linux x64 (`euc`) | **40 ms** (~500k docs/s) | 450 ms |
| Linux x64 (`eui`) | **80 ms** | 810 ms |
| Windows x64 (`eui.exe`) | **94 ms** | 649 ms |

> `yyjson` parses small objects so fast that cloning 20k full Euphoria sequence trees across threads outweighs parallel parsing. For maximum parallel speedup, filter or aggregate inside each worker and return compact summaries.

## Installation (Bundle)

Download the archive matching your platform from [GitHub Releases](https://github.com/xfox26/eu-json/releases), verify against `SHA256SUMS.txt`, and extract directly over your Threaded Euphoria root directory:

```bash
tar -xzf eu-json-v0.1.4-linux-x64.tar.gz -C /path/to/threaded-euphoria/
```

Archive layout:
- `lib/` — `libeujson.so` (Linux) / `eujson.dll` (Windows)
- `include/ext/json/` — `json.e`, `doc.e`, `codec.e`, `json_threaded.e`, `loader.e`
- `demo/ext/json/` — 4 progressive examples + `README.md`
- `docs/ext/json/` — `README.md`, `API.md` (auto-generated), `THREADING.md`
- `THIRD_PARTY_NOTICES.txt`

## Documentation

- [Extension Overview](docs/ext/json/README.md)
- [API Reference](docs/ext/json/API.md) — auto-generated from `--**` docstrings in `include/ext/json/*.e`
- [Threading & Concurrency Guide](docs/ext/json/THREADING.md)
- [Demos](demo/ext/json/README.md)

The loader automatically locates the native library lazily on first use (so `--version`/`--help` work even without the shared library) in this order: `$EUJSON_LIB`, `<exe_dir>/lib/`, `<exe_dir>/`, `<eu_root>/lib/`, `$EUDIR/lib/`, `./lib/`, or the OS search path — no `PATH` edits or `SetDllDirectoryW` required.

## Building from Source

Requires CMake >= 3.16, a C99/C11 compiler, and Ninja. `yyjson 0.13.0` is downloaded and SHA-256 verified automatically (pass `-DEUJSON_YYJSON_DIR=/path/to/yyjson-0.13.0` for offline builds).

```bash
# Release + C ABI tests (8 concurrent threads)
cmake -S c_src -B build/linux-x64 -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build build/linux-x64 -j2
ctest --test-dir build/linux-x64 --output-on-failure

# ASan + UBSan
cmake -S c_src -B build/linux-x64-asan -G Ninja -DCMAKE_BUILD_TYPE=Debug -DEUJSON_ENABLE_ASAN=ON
cmake --build build/linux-x64-asan -j2
ctest --test-dir build/linux-x64-asan --output-on-failure

# TSan (use `setarch x86_64 -R` on Linux 6.6+/WSL2 if ASLR conflicts)
cmake -S c_src -B build/linux-x64-tsan -G Ninja -DCMAKE_BUILD_TYPE=Debug -DEUJSON_ENABLE_TSAN=ON
cmake --build build/linux-x64-tsan -j2
setarch x86_64 -R ctest --test-dir build/linux-x64-tsan --output-on-failure
```

To run demos and Euphoria test suites from a clone (`eu.cfg` sets `-i include`):

```bash
cp -L build/linux-x64/libeujson.so lib/libeujson.so
eui -batch tests/t_json_core.e
eui -batch tests/t_json_codec.e
eui -batch tests/t_json_threaded.e
eui -batch demo/ext/json/01_basic_decode_encode.ex
```

## License

MIT License — see [LICENSE](LICENSE) and [THIRD_PARTY_NOTICES.txt](THIRD_PARTY_NOTICES.txt).
