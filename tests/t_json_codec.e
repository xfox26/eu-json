-- Test suite: Layer 1 (simple) and Layer 2 (strict typed round-trip) codec

include std/map.e
include std/text.e
include ext/json/json.e

integer g_pass = 0
integer g_fail = 0

procedure check(integer cond, sequence msg)
	if cond then
		g_pass += 1
	else
		g_fail += 1
		printf(2, "FAIL [codec]: %s\n", {msg})
	end if
end procedure

procedure check_eq(object got, object expected, sequence msg)
	if equal(got, expected) then
		g_pass += 1
	else
		g_fail += 1
		printf(2, "FAIL [codec]: %s\n  got:      %s\n  expected: %s\n", {
			msg, sprint(got), sprint(expected)
		})
	end if
end procedure

-- 1. Layer 1 simple json_decode + std/map.e
object cfg = json_decode(`{"host":"localhost","port":8080,"id":1,"ok":true,"off":false,"nil":null,"tags":["a","b"],"nested":{"k":"v"}}`)
check_eq(map:get(cfg, "host"), "localhost", "host")
check_eq(map:get(cfg, "port"), 8080, "port")
check_eq(map:get(cfg, "id"), 1, "id == 1")
check_eq(map:get(cfg, "ok"), 1, "ok == 1")
check_eq(map:get(cfg, "off"), 0, "off == 0")
check_eq(is_json_null(map:get(cfg, "nil")), 1, "nil is_json_null")
check_eq(is_json_null(map:get(cfg, "off")), 0, "false is NOT null")
check_eq(is_json_null("null"), 0, "string 'null' is NOT JSON_NULL")
check_eq(map:get(cfg, "tags"), {"a", "b"}, "tags")
check_eq(map:nested_get(cfg, {"nested", "k"}), "v", "nested_get")

-- 2. Predicate safety on empty and 1-byte sequences (no short-circuit bug)
check_eq(is_json_null(""), 0, "is_json_null('')")
check_eq(is_json_null("a"), 0, "is_json_null('a')")
check_eq(is_json_bool("a"), 0, "is_json_bool('a')")
check_eq(is_json_object("a"), 0, "is_json_object('a')")
check_eq(is_json_array("a"), 0, "is_json_array('a')")

-- 3. Layer 1 json_get() on text and handle
sequence j = `{"users":[{"name":"Alice","active":true},{"name":"Bob","active":false}]}`
check_eq(json_get(j, "/users/0/name"), "Alice", "json_get text str")
check_eq(json_get(j, "/users/1/active"), 0, "json_get text bool")
check_eq(json_get(j, "/users/5/name", "missing"), "missing", "json_get default")
atom h = json_parse(j)
check_eq(json_get(h, "/users/1/name"), "Bob", "json_get doc handle")
json_free(h)

-- 4. json_encode_map on flat map containing integers 1, 2, 3 (regression for RISK-032)
map:map fm = map:new()
map:put(fm, "a", 1)
map:put(fm, "b", 2)
map:put(fm, "c", 3)
map:put(fm, "name", "eu-json")
map:put(fm, "nil", JSON_NULL)
sequence fenc = json_encode_map(fm, 0)
check_eq(json_get(fenc, "/a"), 1, "encode_map a=1")
check_eq(json_get(fenc, "/b"), 2, "encode_map b=2")
check_eq(json_get(fenc, "/c"), 3, "encode_map c=3")
check_eq(json_get(fenc, "/name"), "eu-json", "encode_map name")
check_eq(is_json_null(json_get(fenc, "/nil")), 1, "encode_map nil")

-- 5. Pretty formatting (0, 2, 4)
sequence p0 = json_encode({1, 2, 3}, 0)
sequence p2 = json_encode({JSON_OBJECT, {{"a", 1}}}, 2)
sequence p4 = json_encode({JSON_OBJECT, {{"a", 1}}}, 4)
check_eq(p0, "[1,2,3]", "compact array")
check(match("\n  \"a\": 1", p2) > 0, "pretty 2 spaces")
check(match("\n    \"a\": 1", p4) > 0, "pretty 4 spaces")
check_eq(json_encode({}), "[]", "empty seq -> []")
check_eq(json_encode("caf" & {#C3, #A9}), "\"caf" & {#C3, #A9} & "\"", "utf8 string")
check_eq(json_encode(JSON_NULL), "null", "encode JSON_NULL")
check_eq(json_encode(JSON_TRUE), "true", "encode JSON_TRUE")
check_eq(json_encode(JSON_FALSE), "false", "encode JSON_FALSE")

-- 6. Strict typed round-trip (zero ambiguity for "", [], {}, control bytes, NUL, bool, null)
sequence src = `{"empty_str":"","empty_arr":[],"empty_obj":{},"ctrl":"\u0001\u0002","nul":"x\u0000y","t":true,"f":false,"n":null,"nums":[1,2,3],"nested":{"deep":[true,false,null,"caf` & {#C3, #A9} & `"]}}`
object typed = json_decode_typed(src)
check_eq(is_json_object(typed), 1, "typed root is object")
sequence rt = json_encode_typed(typed)
check_eq(rt, src, "strict typed exact round-trip")

-- 7. Parse error returns JSON_NULL and sets thread-local error
json_clear_error()
object valid_null = json_decode("null")
check_eq(is_json_null(valid_null), 1, "valid null")
sequence ok_err = json_last_error()
check_eq(ok_err[1], 0, "valid null has error code 0")

object bad = json_decode("{\n  \"x\": 1,\n  \"y\": [1,]\n}")
check_eq(is_json_null(bad), 1, "bad parse returns JSON_NULL")
sequence err = json_last_error()
check(err[1] != 0 and err[3] = 3, "bad parse reports line 3")

printf(1, "t_json_codec: %d passed, %d failed\n", {g_pass, g_fail})
if g_fail > 0 then
	abort(1)
end if
