-- Demo 02: JSON5, JSON Pointer (RFC 6901), Mutable Builder, Patch & Errors

include ext/json/json.e

-- 1. JSON5 configuration with comments, unquoted keys, single quotes, trailing commas
sequence cfg5 =
	"{\n" &
	"  // Server settings\n" &
	"  server: {\n" &
	"    host: '127.0.0.1',\n" &
	"    port: 9000,\n" &
	"  },\n" &
	"  /* Special JSON Pointer keys */\n" &
	"  routes: {\n" &
	"    'a/b': 'slash-route',\n" &
	"    'm~n': 'tilde-route',\n" &
	"  },\n" &
	"}\n"

atom doc = json_parse(cfg5, EUJSON_READ_JSON5)
if doc = 0 then
	sequence e = json_last_error()
	printf(2, "Parse failed at %d:%d: %s\n", {e[3], e[4], e[2]})
	abort(1)
end if

printf(1, "JSON5 host=%s port=%d\n", {
	json_get_str(doc, "/server/host"),
	json_get_int(doc, "/server/port")
})
printf(1, "Pointer escapes: a/b=%s, m~n=%s\n", {
	json_get_str(doc, "/routes/a~1b"),
	json_get_str(doc, "/routes/m~0n")
})

-- 2. RFC 7386 Merge Patch & RFC 6902 JSON Patch
atom merge_p = json_parse(`{"server":{"port":9090},"routes":null}`)
atom merged = json_merge_patch(doc, merge_p)
puts(1, "\nAfter Merge Patch:\n" & json_mut_stringify(merged, EUJSON_WRITE_PRETTY_TWO_SPACES) & "\n")

atom rfc_p = json_parse(`[{"op":"add","path":"/env","value":"production"},{"op":"replace","path":"/server/port","value":443}]`)
atom patched = json_patch(doc, rfc_p)
puts(1, "\nAfter RFC 6902 Patch:\n" & json_mut_stringify(patched, EUJSON_WRITE_PRETTY_TWO_SPACES) & "\n")

json_mut_free(merged)
json_mut_free(patched)
json_free(merge_p)
json_free(rfc_p)
json_free(doc)

-- 3. Mutable builder
atom mdoc = json_mut_new_doc()
atom root = json_mut_obj(mdoc)
{} = json_mut_obj_add_str(mdoc, root, "library", "eu-json")
{} = json_mut_obj_add_str(mdoc, root, "yyjson", json_yyjson_version())
atom items = json_mut_arr(mdoc)
{} = json_mut_arr_append_int(mdoc, items, 10)
{} = json_mut_arr_append_int(mdoc, items, 20)
{} = json_mut_arr_append_bool(mdoc, items, 1)
{} = json_mut_obj_add_val(mdoc, root, "items", items)
json_mut_set_root(mdoc, root)
puts(1, "\nBuilt document:\n" & json_mut_stringify(mdoc, EUJSON_WRITE_PRETTY_TWO_SPACES) & "\n")
json_mut_free(mdoc)

-- 4. Precise line/column error reporting
sequence bad = "{\n  \"ok\": true,\n  \"broken\": [1, 2, ]\n}\n"
if json_parse(bad) = 0 then
	sequence err = json_last_error()
	printf(1, "\nExpected syntax error -> code=%d line=%d col=%d msg=%s\n", {
		err[1], err[3], err[4], err[2]
	})
end if
