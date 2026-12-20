-- Test suite: Multithreaded stress, _Thread_local error isolation, batch/NDJSON & shared_freeze()

include std/filesys.e
include std/text.e
include std/thread.e
include ext/json/json.e

integer g_pass = 0
integer g_fail = 0

procedure check(integer cond, sequence msg)
	if cond then
		g_pass += 1
	else
		g_fail += 1
		printf(2, "FAIL [threaded]: %s\n", {msg})
	end if
end procedure

procedure check_eq(object got, object expected, sequence msg)
	if equal(got, expected) then
		g_pass += 1
	else
		g_fail += 1
		printf(2, "FAIL [threaded]: %s\n  got:      %s\n  expected: %s\n", {
			msg, sprint(got), sprint(expected)
		})
	end if
end procedure

-- Worker: verifies _Thread_local json_last_error() line isolation and concurrent parse/encode
function worker_tls_stress(integer wid, integer iters)
	integer expected_line = 2 + remainder(wid, 5)
	sequence bad = "{" & repeat('\n', expected_line - 1) & `  "bad": [1, ]}`
	for i = 1 to iters do
		if json_parse(bad) != 0 then
			return {0, "expected parse error"}
		end if
		sequence err = json_last_error()
		if err[1] = 0 or err[3] != expected_line then
			return {0, sprintf("wrong line: got %d expected %d", {err[3], expected_line})}
		end if

		sequence good = sprintf(`{"w":%d,"i":%d,"ok":true}`, {wid, i})
		object v = json_decode_typed(good)
		sequence gerr = json_last_error()
		if gerr[1] != 0 then
			return {0, "error not cleared after valid parse"}
		end if
		if not is_json_object(v) then
			return {0, "decoded value not object"}
		end if
		sequence out = json_encode_typed(v)
		if not equal(out, good) then
			return {0, "round-trip mismatch"}
		end if
	end for
	return {1, iters}
end function

-- Worker: concurrent zero-copy reads from frozen config
function worker_frozen_reader(integer wid, atom fz, integer iters)
	for i = 1 to iters do
		object pairs = frozen_at(fz, {2})
		if length(pairs) != 3 then
			return {0, "unexpected pairs length"}
		end if
		if not equal(pairs[1], {"app", "eu-json"}) then
			return {0, "corrupted app key"}
		end if
	end for
	return {1, wid}
end function

-- 1. 8-thread TLS error isolation & parse/encode stress
constant NTHREADS = 8
constant ITERS = 100
sequence tids = repeat(0, NTHREADS)
for i = 1 to NTHREADS do
	tids[i] = thread_create(routine_id("worker_tls_stress"), {i, ITERS}, 1)
end for
for i = 1 to NTHREADS do
	sequence jr = thread_join(tids[i])
	check(jr[1] = JOIN_OK, sprintf("tls worker %d join ok", {i}))
	if jr[1] = JOIN_OK then
		check(jr[2][1] = 1, sprintf("tls worker %d result: %s", {i, sprint(jr[2])}))
	end if
end for

-- 2. json_parse_batch_parallel (mixed valid + invalid preserving exact order)
sequence batch = {
	`{"id":1}`,
	`{"broken":[1,]}`,
	`{"id":3,"arr":[true,false,null]}`,
	`[10,20,30]`
}
sequence bres = json_parse_batch_parallel(batch, 0, 2)
check_eq(length(bres), 4, "batch length")
check_eq(bres[1][1], 1, "batch[1] ok")
check_eq(bres[2][1], 0, "batch[2] error")
check(bres[2][2][1] != 0, "batch[2] error code != 0")
check_eq(bres[3][1], 1, "batch[3] ok")
check_eq(bres[4][1], 1, "batch[4] ok")
check_eq(is_json_array(bres[4][2]), 1, "batch[4] is array")

-- 2b. Larger chunked batch (>= 16 items triggers real multi-worker chunking)
sequence big_batch = repeat(0, 64)
for i = 1 to 64 do
	if i = 17 then
		big_batch[i] = `{"bad":[1,]}`
	else
		big_batch[i] = sprintf(`{"i":%d}`, {i})
	end if
end for
sequence bres2 = json_parse_batch_parallel(big_batch, 0, 4)
check_eq(length(bres2), 64, "chunked batch length 64")
check_eq(bres2[1][1], 1, "chunked batch[1] ok")
check_eq(bres2[17][1], 0, "chunked batch[17] error preserved in order")
check_eq(bres2[64][1], 1, "chunked batch[64] ok")

-- 3. json_parse_ndjson_parallel (ignores blank lines & CRLF)
sequence ndjson = "{\"n\":1}\r\n\r\n{\"n\":2}\n{\"n\":3}\n"
sequence nres = json_parse_ndjson_parallel(ndjson, 0, 2)
check_eq(length(nres), 3, "ndjson skips blanks & CRLF")
for i = 1 to 3 do
	check(nres[i][1] = 1 and is_json_object(nres[i][2]), sprintf("ndjson[%d] ok", {i}))
end for

-- 4. json_load_frozen + 4 concurrent readers
sequence tmp_cfg = "t_json_threaded_cfg.json"
integer fh = open(tmp_cfg, "w")
puts(fh, `{"app":"eu-json","version":"0.1.0","threads":4}`)
close(fh)
atom fz = json_load_frozen(tmp_cfg)
check(fz != 0, "json_load_frozen succeeded")

sequence rtids = repeat(0, 4)
for i = 1 to 4 do
	rtids[i] = thread_create(routine_id("worker_frozen_reader"), {i, fz, 200}, 1)
end for
for i = 1 to 4 do
	sequence jr = thread_join(rtids[i])
	check(jr[1] = JOIN_OK and jr[2][1] = 1, sprintf("frozen reader %d ok", {i}))
end for

frozen_destroy(fz)
{} = delete_file(tmp_cfg)

-- 5. json_load_frozen on missing file returns 0 cleanly
check_eq(json_load_frozen("definitely_missing_eujson_cfg.json"), 0, "frozen missing file returns 0")
sequence merr = json_last_error()
check(merr[1] != 0, "frozen missing file sets error")

printf(1, "t_json_threaded: %d passed, %d failed\n", {g_pass, g_fail})
if g_fail > 0 then
	abort(1)
end if
