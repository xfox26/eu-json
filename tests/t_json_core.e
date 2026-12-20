-- Test suite: Core C-backed document handle API, JSON5, Pointer, Patch, Builder & Errors

include std/filesys.e
include std/text.e
include ext/json/json.e

integer g_pass = 0
integer g_fail = 0

procedure check(integer cond, sequence msg)
	if cond then
		g_pass += 1
	else
		g_fail += 1
		printf(2, "FAIL [core]: %s\n", {msg})
	end if
end procedure

procedure check_eq(object got, object expected, sequence msg)
	if equal(got, expected) then
		g_pass += 1
	else
		g_fail += 1
		printf(2, "FAIL [core]: %s\n  got:      %s\n  expected: %s\n", {
			msg, sprint(got), sprint(expected)
		})
	end if
end procedure

-- 1. Versions & depth limits
check_eq(json_version(), "0.1.0", "eu-json version")
check_eq(json_yyjson_version(), "0.13.0", "yyjson version")
check(json_reader_depth_limit() = 512, "reader depth limit")
check(json_writer_depth_limit() = 512, "writer depth limit")

-- 2. Basic parse, root, types, predicates, int64/uint64/double, UTF-8
sequence sample =
	`{"s":"caf` & {#C3, #A9, ' ', #F0, #9F, #9A, #80} & `",` &
	`"t":true,"f":false,"n":null,` &
	`"i_pos":1152921504606846975,"i_neg":-1152921504606846975,` &
	`"i64_max":9223372036854775807,"i64_min":-9223372036854775808,` &
	`"u64_max":18446744073709551615,` &
	`"pi":3.141592653589793,` &
	`"arr":[10,20,30],` &
	`"esc":{"a/b":"slash","m~n":"tilde"}}`

atom doc = json_parse(sample)
check(doc != 0, "parse sample")
check_eq(json_read_size(doc), length(sample), "read_size == length")

atom root = json_root(doc)
check_eq(json_type(root), EUJSON_TYPE_OBJECT, "root type object")
check_eq(json_is_obj(root), 1, "root is_obj")
check_eq(json_is_arr(root), 0, "root not is_arr")

check_eq(json_is_true(json_ptr_get(root, "/t")), 1, "is_true")
check_eq(json_is_false(json_ptr_get(root, "/f")), 1, "is_false")
check_eq(json_is_null(json_ptr_get(root, "/n")), 1, "is_null")
check_eq(json_is_str(json_ptr_get(root, "/s")), 1, "is_str")
check_eq(json_get_str(doc, "/s"), "caf" & {#C3, #A9, ' ', #F0, #9F, #9A, #80}, "utf8 round-trip")
check_eq(json_get_bool(doc, "/t"), 1, "get_bool true")
check_eq(json_get_bool(doc, "/f"), 0, "get_bool false")
check_eq(json_get_int(doc, "/i_pos"), 1152921504606846975, "exact int pos")
check_eq(json_get_int(doc, "/i_neg"), -1152921504606846975, "exact int neg")

-- Full 64-bit integer type classification
check_eq(json_type(json_ptr_get(root, "/i64_max")), EUJSON_TYPE_INT64, "i64_max type")
check_eq(json_type(json_ptr_get(root, "/i64_min")), EUJSON_TYPE_INT64, "i64_min type")
check_eq(json_type(json_ptr_get(root, "/u64_max")), EUJSON_TYPE_UINT64, "u64_max type")
check(json_val_int(json_ptr_get(root, "/i64_min")) = -9223372036854775808.0, "i64_min exact double")
check(json_val_int(json_ptr_get(root, "/i64_max")) > 9.0e18, "i64_max magnitude")
check(json_val_uint(json_ptr_get(root, "/u64_max")) > 1.8e19, "u64_max magnitude")

atom pi = json_get_num(doc, "/pi")
check(pi > 3.1415926535897 and pi < 3.1415926535899, "IEEE 754 pi precision")

-- JSON Pointer RFC 6901 escapes & defaults
check_eq(json_get_str(doc, "/esc/a~1b"), "slash", "ptr escape ~1")
check_eq(json_get_str(doc, "/esc/m~0n"), "tilde", "ptr escape ~0")
check_eq(json_get_str(doc, "/missing", "def"), "def", "ptr missing str default")
check_eq(json_get_int(doc, "/missing", -1), -1, "ptr missing int default")

-- Array indexing (0-based) & O(n) iterator
atom arr = json_obj_get(root, "arr")
check_eq(json_len(arr), 3, "arr len")
check_eq(json_val_int(json_arr_get(arr, 1)), 20, "arr[1] == 20")

atom ait = json_iter_new(arr)
atom total = 0
while 1 do
	atom v = json_iter_next(ait)
	if v = 0 then exit end if
	total += json_val_int(v)
end while
json_iter_free(ait)
check_eq(total, 60, "arr iter sum == 60")

-- Sub-value stringify
check_eq(json_val_stringify(arr), "[10,20,30]", "val_stringify")
json_free(doc)

-- 3. Embedded NUL bytes in both key and string value (mutable builder -> parse -> read)
sequence key_nul = {'k', 0, 'e', 'y'}
sequence val_nul = {'a', 0, 'b', 0, 'c'}
atom mdoc = json_mut_new_doc()
atom mobj = json_mut_obj(mdoc)
check_eq(json_mut_obj_add_str(mdoc, mobj, key_nul, val_nul), 1, "add embedded NUL")
json_mut_set_root(mdoc, mobj)
sequence nul_json = json_mut_stringify(mdoc)
json_mut_free(mdoc)

atom ndoc = json_parse(nul_json)
check(ndoc != 0, "parse embedded NUL json")
atom nval = json_obj_get(json_root(ndoc), key_nul)
check(nval != 0 and json_is_str(nval) = 1, "obj_get embedded NUL key")
check_eq(json_val_str(nval), val_nul, "val_str embedded NUL bytes")
json_free(ndoc)

-- 4. JSON5 mode
sequence j5 = "{ // comment\n  unquoted: 'ok', trailing: [1, 2,], }"
check_eq(json_parse(j5, 0), 0, "JSON5 rejected in strict mode")
atom d5 = json_parse(j5, EUJSON_READ_JSON5)
check(d5 != 0, "JSON5 accepted with flag")
check_eq(json_get_str(d5, "/unquoted"), "ok", "JSON5 unquoted key")
check_eq(json_len(json_ptr_get(json_root(d5), "/trailing")), 2, "JSON5 trailing comma array")
json_free(d5)

-- 5. NDJSON STOP_WHEN_DONE
sequence nd = "{\"id\":1}\n{\"id\":2}\n"
atom d_a = json_parse(nd, EUJSON_READ_STOP_WHEN_DONE)
check(d_a != 0, "stop_when_done 1")
atom used = json_read_size(d_a)
check(used > 0 and used < length(nd), "stop_when_done offset")
atom d_b = json_parse(nd[used + 1 .. $], EUJSON_READ_STOP_WHEN_DONE)
check(d_b != 0, "stop_when_done 2")
check_eq(json_get_int(d_b, "/id"), 2, "stop_when_done second id")
json_free(d_a)
json_free(d_b)

-- 6. Merge Patch (RFC 7386) & JSON Patch (RFC 6902)
atom orig = json_parse(`{"a":1,"b":"old","c":true}`)
atom mp_doc = json_parse(`{"b":"new","c":null,"d":4}`)
atom merged = json_merge_patch(orig, mp_doc)
check_eq(json_mut_stringify(merged), `{"a":1,"b":"new","d":4}`, "RFC 7386 merge_patch")
json_mut_free(merged)
json_free(mp_doc)

atom jp_doc = json_parse(`[{"op":"replace","path":"/a","value":42},{"op":"add","path":"/x","value":"hi"}]`)
atom patched = json_patch(orig, jp_doc)
check(patched != 0, "RFC 6902 patch ok")
sequence ps = json_mut_stringify(patched)
check(match(`"a":42`, ps) > 0 and match(`"x":"hi"`, ps) > 0, "RFC 6902 patch result")
json_mut_free(patched)
json_free(jp_doc)
json_free(orig)

-- 7. File parse & precise line/col error
sequence tmp_ok = "t_json_core_ok.json"
sequence tmp_bad = "t_json_core_bad.json"
integer fh = open(tmp_ok, "w")
puts(fh, `{"file":true}`)
close(fh)
atom fd = json_parse_file(tmp_ok)
check(fd != 0 and json_get_bool(fd, "/file") = 1, "parse_file ok")
json_free(fd)
{} = delete_file(tmp_ok)

fh = open(tmp_bad, "w")
puts(fh, "{\n  \"ok\": true,\n  \"bad\": [1, 2, ]\n}\n")
close(fh)
check_eq(json_parse_file(tmp_bad), 0, "parse_file bad returns 0")
sequence ferr = json_last_error()
check(ferr[1] != 0, "parse_file err code != 0")
check_eq(ferr[3], 3, "parse_file err line == 3")
check(ferr[4] > 1, "parse_file err col > 1")
{} = delete_file(tmp_bad)

-- 8. Depth limit enforcement (512)
sequence deep = repeat('[', 530) & repeat(']', 530)
check_eq(json_parse(deep), 0, "depth limit rejects > 512 nesting")
sequence derr = json_last_error()
check(derr[1] != 0, "depth limit sets error")

printf(1, "t_json_core: %d passed, %d failed\n", {g_pass, g_fail})
if g_fail > 0 then
	abort(1)
end if
