--**
-- **Low-level Native Library Loader** (`namespace eujson_loader`).
--
-- Adapted from `LOADER_TEMPLATE.e` with `[UP-IMP-006]` enhancements.
-- Locates `libeujson.so` (Linux) or `eujson.dll` (Windows) without calling
-- `SetDllDirectoryW` (thread-unsafe global state), in this exact order:
-- 1. `$EUJSON_LIB` (explicit absolute or relative path override, if set)
-- 2. `<exe_dir>/lib/<name>` (standalone app with `lib/` subfolder)
-- 3. `<exe_dir>/<name>` (standalone app with sibling `.so`/`.dll`)
-- 4. `<eu_root>/lib/<name>` (Bundle zero-config: `<exe_dir>/../lib/`)
-- 5. `$EUDIR/lib/<name>` (when `EUDIR` is set)
-- 6. `./lib/<name>` (local repository / development checkout)
-- 7. `<name>` (OS standard library search path)
--
-- Public state variables:
-- - `eujson_dll` (`public atom`, initial `0`): cached native DLL/SO handle returned by `get_eujson_dll()` / `try_get_eujson_dll()`.

namespace eujson_loader

include std/dll.e
include std/filesys.e
include std/machine.e
include std/os.e

-- Portable exact-width `size_t` and `uint64` across all 6 target architectures
-- and both Euphoria 4.1 / 4.2 `std/dll.e` versions.
ifdef BITS64 then
	public constant
		-- Exact 64-bit unsigned `size_t` (`std/dll.e`'s `C_SIZE_T` is 32-bit on Windows x64).
		EU_C_SIZE_T = C_POINTER,
		-- Exact 64-bit unsigned integer (avoids missing `C_ULONGLONG` on older 4.2 installs).
		EU_C_UINT64 = C_POINTER,
		-- Byte width of `size_t` (`8` on `BITS64`, `4` on `BITS32`).
		EU_SIZE_T_BYTES = 8,
		-- Byte width of a C pointer (`8` on `BITS64`, `4` on `BITS32`).
		EU_PTR_BYTES = 8
elsedef
	public constant
		-- Exact 32-bit unsigned `size_t`.
		EU_C_SIZE_T = C_UINT,
		-- 64-bit integer type on 32-bit platforms.
		EU_C_UINT64 = C_LONGLONG,
		-- Byte width of `size_t` (`4` on `BITS32`).
		EU_SIZE_T_BYTES = 4,
		-- Byte width of a C pointer (`4` on `BITS32`).
		EU_PTR_BYTES = 4
end ifdef

--**
-- Read an unsigned `size_t` value from raw memory address `ptr`.
--
-- Parameters:
-- - `ptr`: valid memory address pointing to a C `size_t` (`8` bytes on 64-bit, `4` bytes on 32-bit).
--
-- Returns:
-- Unsigned integer value read from `ptr`.
public function peek_size_t(atom ptr)
	ifdef BITS64 then
		return peek8u(ptr)
	elsedef
		return peek4u(ptr)
	end ifdef
end function

--**
-- Write an unsigned `size_t` value to raw memory address `ptr`.
--
-- Parameters:
-- - `ptr`: valid memory address with space for a C `size_t`.
-- - `val`: unsigned integer value to store.
public procedure poke_size_t(atom ptr, atom val)
	ifdef BITS64 then
		poke8(ptr, val)
	elsedef
		poke4(ptr, val)
	end ifdef
end procedure

--**
-- Read a pointer-width unsigned integer from raw memory address `ptr`.
--
-- Parameters:
-- - `ptr`: valid memory address pointing to a C pointer (`8` bytes on 64-bit, `4` bytes on 32-bit).
--
-- Returns:
-- Pointer value as an unsigned atom.
public function peek_ptr(atom ptr)
	ifdef BITS64 then
		return peek8u(ptr)
	elsedef
		return peek4u(ptr)
	end ifdef
end function

function has_path_sep(sequence path)
	return find('/', path) > 0 or find('\\', path) > 0
end function

function is_unc_path(sequence path)
	if length(path) >= 2 then
		if (path[1] = '\\' and path[2] = '\\') or (path[1] = '/' and path[2] = '/') then
			return 1
		end if
	end if
	return 0
end function

function parent_dir(sequence path)
	integer n = length(path)
	-- Trim trailing separators (except root "/" or "C:\")
	while n > 1 and (path[n] = '/' or path[n] = '\\') do
		if n = 3 and path[2] = ':' then
			exit
		end if
		n -= 1
	end while
	while n > 0 and path[n] != '/' and path[n] != '\\' do
		n -= 1
	end while
	if n = 0 then
		return ""
	end if
	if n = 1 then
		return path[1 .. 1]
	end if
	-- Preserve Windows drive root like "C:\"
	if n = 3 and path[2] = ':' then
		return path[1 .. 3]
	end if
	return path[1 .. n - 1]
end function

function resolve_exe_dir()
	sequence cmd = command_line()
	if length(cmd) < 1 or length(cmd[1]) = 0 then
		return ""
	end if
	sequence exe_p = cmd[1]
	if not has_path_sep(exe_p) then
		sequence located = locate_file(exe_p)
		if length(located) > 0 and has_path_sep(located) then
			exe_p = located
		end if
	end if
	if not is_unc_path(exe_p) and has_path_sep(exe_p) then
		sequence canon = canonical_path(exe_p)
		if length(canon) > 0 then
			exe_p = canon
		end if
	end if
	return parent_dir(exe_p)
end function

function join_dir_file(sequence dir, sequence name)
	if length(dir) = 0 then
		return name
	end if
	if dir[$] = '/' or dir[$] = '\\' then
		return dir & name
	end if
	return dir & SLASH & name
end function

function join_lib_path(sequence base, sequence lib_name)
	if length(base) = 0 then
		return lib_name
	end if
	return join_dir_file(join_dir_file(base, "lib"), lib_name)
end function

function append_unique(sequence list, sequence item)
	if length(item) = 0 then
		return list
	end if
	for i = 1 to length(list) do
		if equal(list[i], item) then
			return list
		end if
	end for
	return append(list, item)
end function

sequence g_last_load_error = ""

--**
-- Return the diagnostic message recorded by the most recent failed library load attempt.
--
-- Returns:
-- UTF-8 diagnostic string listing the searched paths, or `""` if no failure occurred.
public function eujson_loader_error()
	return g_last_load_error
end function

function format_paths(sequence paths)
	sequence out = ""
	for i = 1 to length(paths) do
		if i > 1 then
			out &= ", "
		end if
		out &= paths[i]
	end for
	return out
end function

--**
-- Locate and open a shared library using the extended zero-config search order
-- (`$EUJSON_LIB` when `display_name = "eu-json"`, `<exe_dir>/lib/`, `<exe_dir>/`,
-- `<eu_root>/lib/`, `$EUDIR/lib/`, `./lib/`, then OS loader fallback).
-- Never calls `SetDllDirectoryW`.
--
-- Parameters:
-- - `candidates`: sequence of library filenames to try (e.g. `{"libeujson.so", "libeujson.so.0"}`).
-- - `display_name`: human-readable extension name used in diagnostic messages.
--
-- Returns:
-- Non-zero DLL handle from `open_dll()` on success, or `0` if none could be loaded
-- (details available via `eujson_loader_error()`).
public function load_ext_library(sequence candidates, sequence display_name)
	sequence explicit_paths = {}
	g_last_load_error = ""

	-- 0) Explicit EUJSON_LIB environment variable override (highest priority)
	if equal(display_name, "eu-json") then
		object env_lib = getenv("EUJSON_LIB")
		if atom(env_lib) = 0 and length(env_lib) > 0 then
			explicit_paths = append_unique(explicit_paths, env_lib)
		end if
	end if

	sequence exe_dir = resolve_exe_dir()
	sequence eu_root = ""
	if length(exe_dir) > 0 then
		eu_root = parent_dir(exe_dir)
	end if
	object env_eudir = getenv("EUDIR")

	-- 1) Executable-local paths (<exe_dir>/lib/<name> then <exe_dir>/<name>)
	if length(exe_dir) > 0 then
		for i = 1 to length(candidates) do
			explicit_paths = append_unique(explicit_paths, join_lib_path(exe_dir, candidates[i]))
		end for
		for i = 1 to length(candidates) do
			explicit_paths = append_unique(explicit_paths, join_dir_file(exe_dir, candidates[i]))
		end for
	end if

	-- 2) Bundle zero-config (<eu_root>/lib/<name>), $EUDIR/lib/<name>, and ./lib/<name>
	sequence roots = {}
	if length(eu_root) > 0 then
		roots = append_unique(roots, eu_root)
	end if
	if atom(env_eudir) = 0 and length(env_eudir) > 0 then
		roots = append_unique(roots, env_eudir)
	end if
	roots = append_unique(roots, ".")

	for r = 1 to length(roots) do
		for i = 1 to length(candidates) do
			explicit_paths = append_unique(explicit_paths, join_lib_path(roots[r], candidates[i]))
		end for
	end for

	-- Try explicit filesystem paths first
	for i = 1 to length(explicit_paths) do
		sequence full_path = explicit_paths[i]
		if file_exists(full_path) then
			atom lib = open_dll(full_path)
			if lib != 0 then
				return lib
			end if
		end if
	end for

	-- 3) OS standard loader fallback
	for i = 1 to length(candidates) do
		atom lib = open_dll(candidates[i])
		if lib != 0 then
			return lib
		end if
	end for

	sequence searched = explicit_paths
	for i = 1 to length(candidates) do
		searched = append_unique(searched, candidates[i] & " (OS path)")
	end for
	g_last_load_error = "ERROR [" & display_name & "]: could not load shared library. Searched: " & format_paths(searched)
	return 0
end function

--**
-- Apply the `'+'` `cdecl` prefix automatically on Windows 32-bit builds.
--
-- Parameters:
-- - `name`: undecorated C export symbol name.
--
-- Returns:
-- `"+" & name` on 32-bit Windows, otherwise `name` unchanged.
public function c_sym(sequence name)
	ifdef WINDOWS then
		ifdef BITS32 then
			-- Required for cdecl exports on Windows 32-bit (EINS-002 / RISK-021)
			return "+" & name
		end ifdef
	end ifdef
	return name
end function

--**
-- Cached native library handle (`libeujson.so` / `eujson.dll`), lazily populated by `try_get_eujson_dll()` / `get_eujson_dll()`.
public atom eujson_dll = 0

function platform_candidates()
	ifdef WINDOWS then
		return {"eujson.dll"}
	elsedef
		return {"libeujson.so", "libeujson.so.0"}
	end ifdef
end function

--**
-- Attempt to lazily load and return the native `eu-json` shared library handle
-- without aborting if the library is missing.
--
-- Returns:
-- Non-zero handle from `open_dll()` on success, or `0` if unavailable
-- (inspect `eujson_loader_error()` for searched paths).
public function try_get_eujson_dll()
	if eujson_dll != 0 then
		return eujson_dll
	end if
	eujson_dll = load_ext_library(platform_candidates(), "eu-json")
	return eujson_dll
end function

--**
-- Lazily load and return the native `eu-json` shared library handle (`eujson_dll`).
-- Aborts with a diagnostic message listing searched paths if the library cannot be found.
--
-- Returns:
-- Non-zero handle returned by `open_dll()`.
public function get_eujson_dll()
	atom lib = try_get_eujson_dll()
	if lib = 0 then
		puts(2, g_last_load_error & "\n")
		abort(1)
	end if
	return lib
end function

--**
-- Bind a C function exported by `eujson` using portable `cdecl` naming.
--
-- Parameters:
-- - `name`: C symbol name (without Windows 32-bit `'+'` prefix).
-- - `args`: sequence of `std/dll.e` / `EU_C_*` argument type constants.
-- - `ret`: return type constant.
--
-- Returns:
-- Routine handle suitable for `c_func()`.
public function eujson_bind_func(sequence name, sequence args, atom ret)
	atom lib = get_eujson_dll()
	return define_c_func(lib, c_sym(name), args, ret)
end function

--**
-- Bind a C procedure (void function) exported by `eujson` using portable `cdecl` naming.
--
-- Parameters:
-- - `name`: C symbol name (without Windows 32-bit `'+'` prefix).
-- - `args`: sequence of `std/dll.e` / `EU_C_*` argument type constants.
--
-- Returns:
-- Routine handle suitable for `c_proc()`.
public function eujson_bind_proc(sequence name, sequence args)
	atom lib = get_eujson_dll()
	return define_c_proc(lib, c_sym(name), args)
end function
