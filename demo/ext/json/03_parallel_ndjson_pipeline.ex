-- Demo 03: Parallel NDJSON Pipeline & Benchmark

include std/thread.e
include std/utils.e
include ext/json/json.e

constant LINE_COUNT = 20000

-- Generate a synthetic NDJSON payload
sequence parts = repeat(0, LINE_COUNT)
for i = 1 to LINE_COUNT do
	parts[i] = sprintf("{\"id\":%d,\"user\":\"user_%d\",\"score\":%.2f,\"active\":%s}\n", {
		i, i, i * 0.25, iff(remainder(i, 2) = 0, "true", "false")
	})
end for
sequence ndjson = ""
for i = 1 to LINE_COUNT do
	ndjson &= parts[i]
end for

integer workers = thread_cpu_count()
if workers < 2 then
	workers = 2
end if

-- 1. Sequential baseline (parse + decode typed per line)
atom t0 = time()
integer seq_ok = 0
integer start = 1
for i = 1 to length(ndjson) do
	if ndjson[i] = '\n' then
		sequence line = ndjson[start .. i - 1]
		object v = json_decode_typed(line)
		if is_json_object(v) then
			seq_ok += 1
		end if
		start = i + 1
	end if
end for
atom seq_ms = (time() - t0) * 1000.0

-- 2. Parallel NDJSON pipeline via pool_map()
atom t1 = time()
sequence results = json_parse_ndjson_parallel(ndjson, 0, workers)
atom par_ms = (time() - t1) * 1000.0

integer par_ok = 0
for i = 1 to length(results) do
	if results[i][1] = 1 and is_json_object(results[i][2]) then
		par_ok += 1
	end if
end for

printf(1, "NDJSON lines: %d (workers=%d)\n", {LINE_COUNT, workers})
printf(1, "Sequential:   %d ok in %.2f ms\n", {seq_ok, seq_ms})
printf(1, "Parallel:     %d ok in %.2f ms\n", {par_ok, par_ms})
