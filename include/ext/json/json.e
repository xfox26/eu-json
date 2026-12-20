-- Public entrypoint for eu-json (Threaded Euphoria Pilot Extension).
--
-- Quick start (Layer 1 — simple "Euphoria style"):
--   include ext/json/json.e
--   include std/map.e
--
--   object cfg = json_decode(`{"host":"localhost","port":8080}`)
--   puts(1, map:get(cfg, "host") & "\n")
--   puts(1, json_get(`{"users":[{"name":"Alice"}]}`, "/users/0/name") & "\n")
--   puts(1, json_encode(cfg, 2) & "\n")
--
-- Submodules (Layer 2 — full power):
--   ext/json/doc.e           (namespace json_doc)      — handles, JSON Pointer, JSON5, Patch, Builder
--   ext/json/codec.e         (namespace json_codec)    — json_decode_typed / json_encode_typed
--   ext/json/json_threaded.e (namespace json_threaded) — parallel batch/NDJSON & shared_freeze()

namespace json

public include ext/json/doc.e
public include ext/json/codec.e
public include ext/json/json_threaded.e
