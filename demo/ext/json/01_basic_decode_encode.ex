-- Demo 01: Basic decode, lookup, and encode (Layer 1 & Layer 2 strict round-trip)

include std/map.e
include ext/json/json.e

-- Layer 1: ergonomic decoding with std/map.e and JSON Pointer
sequence raw = `{"app":"eu-json","port":8080,"id":1,"debug":true,"note":null,"tags":["fast","tiny"]}`
map:map cfg = json_decode(raw)

printf(1, "app=%s port=%d id=%d debug=%d null?=%d\n", {
	map:get(cfg, "app"),
	map:get(cfg, "port"),
	map:get(cfg, "id"),
	map:get(cfg, "debug"),
	is_json_null(map:get(cfg, "note"))
})

-- Direct JSON Pointer lookup without decoding the entire document
printf(1, "first tag: %s\n", {json_get(raw, "/tags/0", "none")})
printf(1, "missing:   %s\n", {json_get(raw, "/tags/99", "fallback")})

-- Encode flat map (safe even when values include integers 1, 2, 3)
puts(1, "\nEncoded flat map (pretty=2):\n")
puts(1, json_encode_map(cfg, 2) & "\n")

-- Encode plain Euphoria sequences directly
puts(1, "\nPlain sequence: " & json_encode({1, 2, 3}) & "\n")

-- Layer 2: strict lossless round-trip (handles "", [], {}, embedded NUL, bool, null)
sequence edge = `{"empty_str":"","empty_arr":[],"empty_obj":{},"nul":"a\u0000b","t":true,"f":false,"n":null}`
object typed = json_decode_typed(edge)
sequence roundtrip = json_encode_typed(typed)
printf(1, "\nStrict round-trip exact match: %d\n", {equal(roundtrip, edge)})
