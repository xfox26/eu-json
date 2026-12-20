-- Shared-library loader for eu-json.
-- Adapted from /home/doug/eu-ecosystem/LOADER_TEMPLATE.e.
-- Search order:
--   1. <eu_root>/lib/<name>   (Bundle zero-config, relative to executable)
--   2. $EUDIR/lib/<name>      (if EUDIR is set)
--   3. ./lib/<name>           (local repo / development checkout)
--   4. <name>                 (OS standard library search path)
--
-- Thread-safety note: never calls SetDllDirectoryW (global mutable state).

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
		-- Byte width of `size_t`.
		EU_SIZE_T_BYTES = 8,
		-- Byte width of a C pointer.
		EU_PTR_BYTES = 8
elsedef
	public constant
		-- Exact 32-bit unsigned `size_t`.
		EU_C_SIZE_T = C_UINT,
		-- 64-bit integer type on 32-bit platforms.
		EU_C_UINT64 = C_LONGLONG,
		-- Byte width of `size_t`.
		EU_SIZE_T_BYTES = 4,
		-- Byte width of a C pointer.
		EU_PTR_BYTES = 4
end ifdef

--**
-- Read an unsigned `size_t` value from raw memory address `ptr`.
public function peek_size_t(atom ptr)
	ifdef BITS64 then
		return peek8u(ptr)
	elsedef
		return peek4u(ptr)
	end ifdef
end function

--**
-- Write an unsigned `size_t` value to raw memory address `ptr`.
public procedure poke_size_t(atom ptr, atom val)
	ifdef BITS64 then
		poke8(ptr, val)
	elsedef
		poke4(ptr, val)
	end ifdef
end procedure

--**
-- Read a pointer-width unsigned integer from raw memory address `ptr`.
public function peek_ptr(atom ptr)
	ifdef BITS64 then
		return peek8u(ptr)
	elsedef
		return peek4u(ptr)
	end ifdef
end function

function parent_dir(sequence path)
	integer n = length(path)
	while n > 0 and path[n] != '/' and path[n] != '\\' do
		n -= 1
	end while
	if n <= 1 then
		return ""
	end if
	return path[1 .. n - 1]
end function

function exe_eu_root()
	sequence cmd = command_line()
	if length(cmd) < 1 or length(cmd[1]) = 0 then
		return ""
	end if
	sequence bin_dir = parent_dir(cmd[1])
	if length(bin_dir) = 0 then
		return ""
	end if
	return parent_dir(bin_dir)
end function

function join_lib_path(sequence base, sequence lib_name)
	if length(base) = 0 then
		return lib_name
	end if
	if base[$] = '/' or base[$] = '\\' then
		return base & "lib" & SLASH & lib_name
	end if
	return base & SLASH & "lib" & SLASH & lib_name
end function

--**
-- Locate and open a shared library using the canonical zero-config Bundle search order
-- (`<eu_root>/lib/`, `$EUDIR/lib/`, `./lib/`, then OS loader fallback).
-- Never calls `SetDllDirectoryW`.
public function load_ext_library(sequence candidates, sequence display_name)
	sequence roots = {}
	sequence eu_root = exe_eu_root()
	object env_eudir = getenv("EUDIR")

	if length(eu_root) > 0 then
		roots = append(roots, eu_root)
	end if
	if atom(env_eudir) = 0 and length(env_eudir) > 0 then
		roots = append(roots, env_eudir)
	end if
	roots = append(roots, ".")

	-- 1) Explicit <root>/lib/<candidate> paths
	for r = 1 to length(roots) do
		for i = 1 to length(candidates) do
			sequence full_path = join_lib_path(roots[r], candidates[i])
			if file_exists(full_path) then
				atom lib = open_dll(full_path)
				if lib != 0 then
					return lib
				end if
			end if
		end for
	end for

	-- 2) OS standard loader fallback
	for i = 1 to length(candidates) do
		atom lib = open_dll(candidates[i])
		if lib != 0 then
			return lib
		end if
	end for

	return 0
end function

--**
-- Apply the `'+'` `cdecl` prefix automatically on Windows 32-bit builds.
public function c_sym(sequence name)
	ifdef WINDOWS then
		ifdef BITS32 then
			-- Required for cdecl exports on Windows 32-bit (EINS-002 / RISK-021)
			return "+" & name
		end ifdef
	end ifdef
	return name
end function

-- Cached native library handle (`libeujson.so` / `eujson.dll`).
public atom eujson_dll = 0

--**
-- Lazily load and return the native `eu-json` shared library handle.
-- Aborts with a diagnostic message if the library cannot be found.
public function get_eujson_dll()
	if eujson_dll != 0 then
		return eujson_dll
	end if
	sequence candidates
	ifdef WINDOWS then
		candidates = {"eujson.dll"}
	elsedef
		candidates = {"libeujson.so", "libeujson.so.0"}
	end ifdef
	eujson_dll = load_ext_library(candidates, "eu-json")
	if eujson_dll = 0 then
		puts(2, "ERROR [eu-json]: could not load shared library (expected lib/libeujson.so or lib/eujson.dll).\n")
		abort(1)
	end if
	return eujson_dll
end function

--**
-- Bind a C function exported by `eujson` using portable `cdecl` naming.
public function eujson_bind_func(sequence name, sequence args, atom ret)
	atom lib = get_eujson_dll()
	return define_c_func(lib, c_sym(name), args, ret)
end function

--**
-- Bind a C procedure exported by `eujson` using portable `cdecl` naming.
public function eujson_bind_proc(sequence name, sequence args)
	atom lib = get_eujson_dll()
	return define_c_proc(lib, c_sym(name), args)
end function
