-- Demo 04: Load JSON Config Once, Share Zero-Copy Across Worker Threads

include std/filesys.e
include std/thread.e
include ext/json/json.e

-- Worker reads immutable frozen typed JSON tree with zero full copies
function worker_read_config(integer wid, atom fz)
	-- Typed root is {JSON_OBJECT, { {key, val}, ... }}
	object pairs = frozen_at(fz, {2})
	sequence found_app = ""
	integer found_port = 0
	for i = 1 to length(pairs) do
		sequence kv = pairs[i]
		if equal(kv[1], "app") then
			found_app = kv[2]
		elsif equal(kv[1], "port") then
			found_port = kv[2]
		end if
	end for
	return {wid, found_app, found_port}
end function

-- Write a temporary config file
sequence cfg_path = "eujson_demo_config.json"
integer fh = open(cfg_path, "w")
puts(fh, `{"app":"eu-json-service","port":8080,"workers":4,"features":["json5","pointer","patch"]}`)
close(fh)

-- Load & freeze into shared immutable memory once
atom fz = json_load_frozen(cfg_path)
if fz = 0 then
	sequence err = json_last_error()
	printf(2, "Failed to load frozen config: %s\n", {err[2]})
	{} = delete_file(cfg_path)
	abort(1)
end if

constant NWORKERS = 4
sequence tids = repeat(0, NWORKERS)
for i = 1 to NWORKERS do
	tids[i] = thread_create(routine_id("worker_read_config"), {i, fz}, 1)
end for

for i = 1 to NWORKERS do
	sequence jr = thread_join(tids[i])
	if jr[1] = JOIN_OK then
		sequence info = jr[2]
		printf(1, "worker %d -> app=%s port=%d\n", info)
	else
		printf(2, "worker %d FAILED: %s\n", {i, jr[2]})
	end if
end for

frozen_destroy(fz)
{} = delete_file(cfg_path)
puts(1, "All workers read frozen config cleanly.\n")
