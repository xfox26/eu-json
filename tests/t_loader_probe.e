-- Isolated loader probe for [UP-IMP-006] verification.
-- Modes:
--   --version          prints version without calling any native json_*() routine
--   --check-available  prints "1" if native library can be loaded, "0" otherwise
--   --verify           loads library lazily, parses JSON, prints version and exits 0

include ext/json/json.e

sequence args = command_line()
sequence mode = "--verify"
if length(args) >= 3 then
	mode = args[3]
end if

if equal(mode, "--version") then
	puts(1, "probe-version 0.1.4\n")
elsif equal(mode, "--check-available") then
	printf(1, "%d\n", {json_available()})
else
	json_init()
	sequence ver = json_version()
	sequence name = json_get(`{"name":"eu-json"}`, "/name", "")
	if not equal(name, "eu-json") then
		printf(2, "FAIL: unexpected name=%s\n", {name})
		abort(1)
	end if
	printf(1, "OK version=%s\n", {ver})
end if
