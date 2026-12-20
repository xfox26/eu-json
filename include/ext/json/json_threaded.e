-- Parallel JSON / NDJSON helpers integrated with std/thread.e.
--
-- Thread-safety note: all parallel helpers decode using json_decode_typed()
-- (pure Euphoria sequences, no std/map.e thread-local handles), so results
-- can be safely returned across worker threads and frozen via shared_freeze().

namespace json_threaded

include std/thread.e
include ext/json/doc.e
include ext/json/codec.e

function worker_parse_typed(sequence item)
	sequence text = item[1]
	atom flags = item[2]
	atom doc = json_parse(text, flags)
	if doc = 0 then
		return {0, json_last_error()}
	end if
	object val = json_decode_val_typed(json_root(doc))
	json_free(doc)
	return {1, val}
end function

-- Parse a batch of JSON strings in parallel using a worker pool.
-- Returns a sequence of {1, typed_value} or {0, {code, msg, line, col}} in original order.
public function json_parse_batch_parallel(sequence texts, atom flags = 0, integer num_workers = 0)
	integer n = length(texts)
	if n = 0 then
		return {}
	end if
	sequence items = repeat(0, n)
	for i = 1 to n do
		items[i] = {texts[i], flags}
	end for
	sequence pool = pool_create(num_workers)
	sequence results = pool_map(pool, routine_id("worker_parse_typed"), items)
	pool_shutdown(pool)
	return results
end function

function split_nonempty_lines(sequence text)
	sequence lines = {}
	integer n = length(text)
	integer start = 1
	integer i = 1
	while i <= n do
		if text[i] = '\n' or text[i] = '\r' then
			if i > start then
				lines = append(lines, text[start .. i - 1])
			end if
			if text[i] = '\r' and i < n and text[i + 1] = '\n' then
				i += 1
			end if
			start = i + 1
		end if
		i += 1
	end while
	if start <= n then
		lines = append(lines, text[start .. n])
	end if
	return lines
end function

-- Parse an NDJSON (newline-delimited JSON) buffer in parallel across worker threads.
-- Returns a sequence of {1, typed_value} or {0, {code, msg, line, col}} matching non-empty lines.
public function json_parse_ndjson_parallel(sequence text, atom flags = 0, integer num_workers = 0)
	sequence lines = split_nonempty_lines(text)
	return json_parse_batch_parallel(lines, flags, num_workers)
end function

-- Load a JSON/JSON5 file, decode into pure immutable typed sequences, and freeze
-- via std/thread.e shared_freeze() for zero-copy concurrent reads across workers.
-- Returns frozen handle (> 0) on success, or 0 on error (check json_last_error()).
public function json_load_frozen(sequence path, atom flags = 0)
	atom doc = json_parse_file(path, flags)
	if doc = 0 then
		return 0
	end if
	object val = json_decode_val_typed(json_root(doc))
	json_free(doc)
	return shared_freeze(val)
end function
