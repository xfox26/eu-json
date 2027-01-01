--**
-- **Threaded Layer** — Parallel JSON / NDJSON helpers integrated with `std/thread.e`
-- (`namespace json_threaded`).
--
-- All parallel routines decode into pure immutable typed Euphoria sequences
-- (`json_decode_val_typed()`), never `std/map.e` handles, so values are 100% safe
-- to return across worker threads and store in `shared_freeze()`.
--
-- Routines:
-- - `json_parse_batch_parallel()` — chunked `pool_map()` batch parser preserving order.
-- - `json_parse_ndjson_parallel()` — splits LF/CRLF NDJSON lines and parses in parallel.
-- - `json_load_frozen()` — parses a file once and freezes it for zero-copy concurrent reads.

namespace json_threaded

include std/thread.e
include ext/json/doc.e
include ext/json/codec.e

function worker_parse_chunk(sequence chunk_spec)
	sequence chunk = chunk_spec[1]
	atom flags = chunk_spec[2]
	integer m = length(chunk)
	sequence out = repeat(0, m)
	for i = 1 to m do
		atom doc = json_parse(chunk[i], flags)
		if doc = 0 then
			out[i] = {0, json_last_error()}
		else
			object val = json_decode_val_typed(json_root(doc))
			json_free(doc)
			out[i] = {1, val}
		end if
	end for
	return out
end function

--**
-- Parse a batch of JSON strings in parallel using a chunked `std/thread.e` worker pool.
--
-- Input items are partitioned into worker-sized chunks (batches `< 16` items or
-- `num_workers = 1` execute inline to avoid thread spawn overhead). Results always
-- preserve the exact original order of `texts`.
--
-- Parameters:
-- - `texts`: sequence of UTF-8 JSON (or JSON5) strings.
-- - `flags`: optional `EUJSON_READ_*` bitmask (default `0`, strict RFC 8259).
-- - `num_workers`: worker count (`0` uses `thread_cpu_count()`).
--
-- Returns:
-- Sequence where each item is `{1, typed_value}` on success or `{0, {code, msg, line, col}}` on error.
public function json_parse_batch_parallel(sequence texts, atom flags = 0, integer num_workers = 0)
	integer n = length(texts)
	if n = 0 then
		return {}
	end if
	integer w = num_workers
	if w <= 0 then
		w = thread_cpu_count()
		if w < 1 then w = 1 end if
	end if
	if w > n then
		w = n
	end if
	-- Small batches run faster inline without spawning threads
	if w = 1 or n < 16 then
		return worker_parse_chunk({texts, flags})
	end if

	sequence chunks = repeat(0, w)
	integer base_size = floor(n / w)
	integer rem = remainder(n, w)
	integer pos = 1
	for c = 1 to w do
		integer sz = base_size
		if c <= rem then
			sz += 1
		end if
		chunks[c] = {texts[pos .. pos + sz - 1], flags}
		pos += sz
	end for

	-- Pre-bind native handles on the caller thread so workers inherit them cleanly
	json_init()
	sequence pool = pool_create(w)
	sequence chunk_results = pool_map(pool, routine_id("worker_parse_chunk"), chunks)
	pool_shutdown(pool)

	sequence results = repeat(0, n)
	integer out_idx = 1
	for c = 1 to w do
		sequence cr = chunk_results[c]
		for j = 1 to length(cr) do
			results[out_idx] = cr[j]
			out_idx += 1
		end for
	end for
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

--**
-- Split an NDJSON (newline-delimited JSON) buffer into non-empty lines (LF or CRLF)
-- and parse them in parallel using `json_parse_batch_parallel()`.
--
-- Parameters:
-- - `text`: UTF-8 NDJSON string (blank lines and `\r\n` endings are handled cleanly).
-- - `flags`: optional `EUJSON_READ_*` bitmask (default `0`).
-- - `num_workers`: worker count (`0` uses `thread_cpu_count()`).
--
-- Returns:
-- Sequence of `{1, typed_value}` or `{0, {code, msg, line, col}}` matching each non-empty line.
--
-- Example:
-- ```euphoria
-- sequence rows = json_parse_ndjson_parallel("{\"id\":1}\n{\"id\":2}\n", 0, 4)
-- ```
public function json_parse_ndjson_parallel(sequence text, atom flags = 0, integer num_workers = 0)
	sequence lines = split_nonempty_lines(text)
	return json_parse_batch_parallel(lines, flags, num_workers)
end function

--**
-- Load a JSON (or JSON5) file, decode it into pure immutable typed sequences,
-- and freeze it via `shared_freeze()` for zero-copy concurrent reads across workers.
--
-- Parameters:
-- - `path`: path to the JSON (or JSON5) file.
-- - `flags`: optional `EUJSON_READ_*` bitmask (default `0`).
--
-- Returns:
-- Frozen handle (`> 0`) on success (release with `frozen_destroy()`), or `0` on error
-- (check `json_last_error()`).
public function json_load_frozen(sequence path, atom flags = 0)
	atom doc = json_parse_file(path, flags)
	if doc = 0 then
		return 0
	end if
	object val = json_decode_val_typed(json_root(doc))
	json_free(doc)
	return shared_freeze(val)
end function
