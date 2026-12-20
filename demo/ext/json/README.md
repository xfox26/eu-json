# eu-json Demos

Progressive examples demonstrating **eu-json** in [Threaded Euphoria](https://github.com/xfox26/threaded_euphoria).

Run any demo from the repository root (where `eu.cfg` adds `-i include`):

```bash
eui demo/ext/json/01_basic_decode_encode.ex
eui demo/ext/json/02_json_pointer_and_json5.ex
eui demo/ext/json/03_parallel_ndjson_pipeline.ex
eui demo/ext/json/04_frozen_config_workers.ex
```

On Windows:

```bat
eui.exe -batch demo\ext\json\01_basic_decode_encode.ex
```

| Demo | Highlights |
| :--- | :--- |
| `01_basic_decode_encode.ex` | Layer 1 (`json_decode`, `map:get`, `json_get`, `json_encode`, `json_encode_map`) and Layer 2 strict typed round-trip (`json_decode_typed` / `json_encode_typed`). |
| `02_json_pointer_and_json5.ex` | JSON5 parsing (comments, trailing commas, unquoted keys), JSON Pointer (RFC 6901, `~0`/`~1` escapes), mutable builder, Merge Patch (RFC 7386), JSON Patch (RFC 6902), and line/column errors. |
| `03_parallel_ndjson_pipeline.ex` | Chunked parallel NDJSON parsing with `json_parse_ndjson_parallel()` plus a sequential vs. parallel benchmark (20,000 lines). |
| `04_frozen_config_workers.ex` | Loading JSON config once via `json_load_frozen()` and reading it zero-copy concurrently from multiple worker threads (`shared_freeze` / `frozen_at` / `frozen_get`). |

> **Benchmark note (`03_parallel_ndjson_pipeline.ex`):** Because `yyjson` parses small JSON objects at ~500k docs/sec in `euc` (40 ms for 20k lines on Linux x64), returning full decoded Euphoria sequence trees across worker thread boundaries (`pool_map`) is dominated by cross-thread sequence cloning (~450 ms). For maximum parallel speedup, filter or aggregate inside each worker and return compact summaries rather than full ASTs.
