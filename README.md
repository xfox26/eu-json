# eu-json

High-speed, zero-dependency JSON / JSON5 library for [Threaded Euphoria](https://github.com/xfox26/threaded_euphoria), powered by **yyjson** (MIT).

> **Status:** Pilot workspace initialized — ready for Phase 1 (`c_src/CMakeLists.txt` + `yyjson` pin + `test_smoke.c`).

## Planned Layout (Bundle-compatible)

- `lib/` — `libeujson.so` (Linux) / `eujson.dll` (Windows, `-static-libgcc`)
- `include/ext/json/` — `json.e`, `doc.e`, `codec.e`, `json_threaded.e`, `loader.e`
- `demo/ext/json/` — progressive examples
- `tests/` — core, codec, and multithreaded test suites (`eui`, `euc`, TSan/ASan)
