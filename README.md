# eu-json

High-speed, zero-dependency, thread-safe JSON / JSON5 library for [Threaded Euphoria](https://github.com/xfox26/threaded_euphoria), powered by **yyjson** `0.13.0` (MIT).

> **Status:** Phase 4 complete (4 progressive demos, 3 Euphoria test suites with 131 assertions passing on Linux `eui`/`euc` and Windows x64 `eui.exe`, plus C ASan+UBSan and TSan). Ready for Phase 5 (6-arch CI/CD & releases).

## Quick Example (Layer 1)

```euphoria
include std/map.e
include ext/json/json.e

object cfg = json_decode(`{"host":"localhost","port":8080}`)
puts(1, map:get(cfg, "host") & "\n")
puts(1, json_get(`{"users":[{"name":"Alice"}]}`, "/users/0/name") & "\n")
```

## Building (Phase 3)

Requires CMake >= 3.16, a C99 compiler, and Ninja (or Make).

### Linux x64

```bash
cmake -S c_src -B build/linux-x64 -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build build/linux-x64 -j2
ctest --test-dir build/linux-x64 --output-on-failure
```

### Sanitizers (Linux)

```bash
# ASan + UBSan
cmake -S c_src -B build/linux-x64-asan -G Ninja -DCMAKE_BUILD_TYPE=Debug -DEUJSON_ENABLE_ASAN=ON
cmake --build build/linux-x64-asan -j2
ctest --test-dir build/linux-x64-asan --output-on-failure

# TSan (use `setarch x86_64 -R` on Linux 6.6+/WSL2 if ASLR conflicts)
cmake -S c_src -B build/linux-x64-tsan -G Ninja -DCMAKE_BUILD_TYPE=Debug -DEUJSON_ENABLE_TSAN=ON
cmake --build build/linux-x64-tsan -j2
setarch x86_64 -R ctest --test-dir build/linux-x64-tsan --output-on-failure
```

### Cross-Compile Windows x64 (MinGW)

```bash
cmake -S c_src -B build/windows-x64 -G Ninja \
  -DCMAKE_SYSTEM_NAME=Windows \
  -DCMAKE_C_COMPILER=x86_64-w64-mingw32-gcc \
  -DCMAKE_BUILD_TYPE=Release
cmake --build build/windows-x64 -j2
```

For offline builds, pass `-DEUJSON_YYJSON_DIR=/path/to/yyjson-0.13.0`.

## Planned Layout (Bundle-compatible)

- `lib/` — `libeujson.so` (Linux) / `eujson.dll` (Windows, `-static-libgcc`)
- `include/ext/json/` — `json.e`, `doc.e`, `codec.e`, `json_threaded.e`, `loader.e`
- `demo/ext/json/` — progressive examples
- `tests/` — core, codec, and multithreaded test suites (`eui`, `euc`, TSan/ASan)
