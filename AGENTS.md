# AGENTS.md — `eu-json`

## Project Overview
- **Package:** `eu-json` (official pilot extension for the **Threaded Euphoria Bundle**)
- **Underlying C Library:** `yyjson` (MIT, ANSI C, zero dependencies)
- **Targets:** `linux-x64`, `linux-x86`, `linux-arm64`, `linux-arm`, `windows-x64`, `windows-x86`

## Shared Ecosystem Hub (READ FIRST)
Before starting any phase, read `/home/doug/eu-ecosystem/`:
- `SPEC_BUNDLE.md` — package layout (`lib/`, `include/ext/json/`, `demo/ext/json/`), archive naming, `linux-arm`
- `SPEC_API_STYLE.md` — mandatory **2-layer API** ("Euphoria style": simple top-level + full submodules)
- `LOADER_TEMPLATE.e` — canonical shared-library loader (no `SetDllDirectoryW`)
- `CI_MATRIX.md` & `INSIGHTS_SHARED.md` — MinGW `-static-libgcc`, TSan/ASan, WSL2 3.8 GiB RAM limit (`-j2`)
- `BUGS_AND_RISKS.md` — track `[RISK-030..031]`

## Rules
- Git identity: `Douglas Pereira <xfox26@gmail.com>`.
- Remote: `https://github.com/xfox26/eu-json` — push to `origin` on every commit.
- Execute one phase at a time following `/home/doug/eu-ecosystem/prompts/04_eu_json.md`.
- Always pass `-batch </dev/null` when running Windows `.exe` binaries under WSL2 interop.
- Update `/home/doug/eu-ecosystem/STATUS.md` and `ECOSYSTEM_STATE.json` after each milestone.
