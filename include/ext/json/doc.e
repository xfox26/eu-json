--**
-- **Layer 2 — Complete Handle, JSON Pointer, JSON5, Patch & Mutable Builder API**
-- (`namespace json_doc`).
--
-- Direct, zero-copy access to the underlying `yyjson 0.13.0` C engine through
-- opaque handles:
-- - **Immutable reading:** `json_parse()`, `json_parse_file()`, `json_free()`, `json_root()`, `json_read_size()`.
-- - **Type inspection & accessors:** `json_type()`, `json_is_*()`, `json_val_*()`, `json_len()`, `json_arr_get()`, `json_obj_get()`.
-- - **RFC 6901 JSON Pointer:** `json_ptr_get()`, `json_get_str()`, `json_get_int()`, `json_get_num()`, `json_get_bool()`.
-- - **O(n) iterators:** `json_iter_new()`, `json_iter_next()`, `json_iter_key()`, `json_iter_free()`.
-- - **Mutable builder:** `json_mut_new_doc()`, `json_mut_from_doc()`, `json_mut_obj/arr/null/bool/int/uint/num/str()`, `json_mut_obj_add_*()`, `json_mut_arr_append_*()`.
-- - **Serialization & patching:** `json_stringify()`, `json_val_stringify()`, `json_mut_stringify()`, `json_merge_patch()` (RFC 7386), `json_patch()` (RFC 6902).
-- - **Errors (`_Thread_local`):** `json_last_error()`, `json_clear_error()`.
--
-- Ownership rule: every non-zero handle returned by `json_parse*()` must be freed
-- with `json_free()`, every `json_mut_*` document with `json_mut_free()`, and every
-- iterator with `json_iter_free()`.

namespace json_doc

include std/dll.e
include std/machine.e
include ext/json/loader.e

-- Value types returned by `json_type()`.
public constant
	-- No value / NULL pointer.
	EUJSON_TYPE_NONE   = 0,
	-- JSON `null`.
	EUJSON_TYPE_NULL   = 1,
	-- JSON boolean (`true` / `false`).
	EUJSON_TYPE_BOOL   = 2,
	-- Signed integer fitting in `int64_t`.
	EUJSON_TYPE_INT64  = 3,
	-- Unsigned integer greater than `INT64_MAX` (up to `UINT64_MAX`).
	EUJSON_TYPE_UINT64 = 4,
	-- IEEE 754 floating-point number (`double`).
	EUJSON_TYPE_DOUBLE = 5,
	-- UTF-8 string (may contain embedded NUL bytes).
	EUJSON_TYPE_STR    = 6,
	-- JSON array.
	EUJSON_TYPE_ARRAY  = 7,
	-- JSON object.
	EUJSON_TYPE_OBJECT = 8,
	-- Raw numeric/literal slice (when `EUJSON_READ_NUMBER_AS_RAW` or `EUJSON_READ_BIGNUM_AS_RAW` is used).
	EUJSON_TYPE_RAW    = 9

-- Read flags (aligned with `c_src/eujson.h` and `yyjson 0.13.0`).
public constant
	-- Strict RFC 8259 parsing.
	EUJSON_READ_NOFLAG                = 0,
	-- Stop after the first JSON value (useful for NDJSON streaming with `json_read_size()`).
	EUJSON_READ_STOP_WHEN_DONE        = #0002,
	-- Allow trailing commas in arrays and objects.
	EUJSON_READ_ALLOW_TRAILING_COMMAS = #0004,
	-- Allow C-style `//` and `/* ... */` comments.
	EUJSON_READ_ALLOW_COMMENTS        = #0008,
	-- Allow `Inf`, `Infinity`, and `NaN` literals.
	EUJSON_READ_ALLOW_INF_AND_NAN     = #0010,
	-- Read all numbers as raw strings (`EUJSON_TYPE_RAW`).
	EUJSON_READ_NUMBER_AS_RAW         = #0020,
	-- Allow invalid UTF-8 bytes in string values.
	EUJSON_READ_ALLOW_INVALID_UNICODE = #0040,
	-- Read integers/floats that overflow 64-bit/double as raw strings (`EUJSON_TYPE_RAW`).
	EUJSON_READ_BIGNUM_AS_RAW         = #0080,
	-- Skip a leading UTF-8 BOM if present.
	EUJSON_READ_ALLOW_BOM             = #0100,
	-- Allow hex numbers, leading/trailing dots, and leading `+`.
	EUJSON_READ_ALLOW_EXT_NUMBER      = #0200,
	-- Allow extended escape sequences (`\a`, `\v`, `\xNN`, etc.).
	EUJSON_READ_ALLOW_EXT_ESCAPE      = #0400,
	-- Allow extended Unicode whitespace characters.
	EUJSON_READ_ALLOW_EXT_WHITESPACE  = #0800,
	-- Allow single-quoted strings.
	EUJSON_READ_ALLOW_SINGLE_QUOTED   = #1000,
	-- Allow unquoted object keys.
	EUJSON_READ_ALLOW_UNQUOTED_KEY    = #2000,
	-- Full JSON5 compatibility bitmask (comments, trailing commas, single quotes, unquoted keys, ext numbers/escapes/whitespace, Inf/NaN).
	EUJSON_READ_JSON5                 = #3E1C

-- Write flags (aligned with `c_src/eujson.h` and `yyjson 0.13.0`).
public constant
	-- Compact output with no extra whitespace.
	EUJSON_WRITE_NOFLAG                = 0,
	-- Pretty-print with 4-space indentation.
	EUJSON_WRITE_PRETTY                = #0001,
	-- Escape non-ASCII characters as `\uXXXX`.
	EUJSON_WRITE_ESCAPE_UNICODE        = #0002,
	-- Escape forward slashes as `\/`.
	EUJSON_WRITE_ESCAPE_SLASHES        = #0004,
	-- Serialize `Inf` and `NaN` literals (non-standard).
	EUJSON_WRITE_ALLOW_INF_AND_NAN     = #0008,
	-- Serialize `Inf` and `NaN` as `null` (overrides `EUJSON_WRITE_ALLOW_INF_AND_NAN`).
	EUJSON_WRITE_INF_AND_NAN_AS_NULL   = #0010,
	-- Allow invalid UTF-8 bytes when serializing strings.
	EUJSON_WRITE_ALLOW_INVALID_UNICODE = #0020,
	-- Pretty-print with 2-space indentation (overrides `EUJSON_WRITE_PRETTY`).
	EUJSON_WRITE_PRETTY_TWO_SPACES     = #0040,
	-- Append a trailing `\n` (helpful for NDJSON).
	EUJSON_WRITE_NEWLINE_AT_END        = #0080,
	-- Use lowercase hex digits for `\uXXXX` escapes.
	EUJSON_WRITE_LOWERCASE_HEX         = #0100

-- Lazy-bound C function handles (initialized on first use or via json_init()).
-- Keeping bindings out of module load lets apps run --version/--help without the DLL.
integer g_bound = 0
integer f_version = -1
integer f_yyjson_version = -1
integer f_reader_depth_limit = -1
integer f_writer_depth_limit = -1
integer f_last_error = -1
integer p_clear_error = -1
integer f_parse = -1
integer f_parse_file = -1
integer p_free = -1
integer f_root = -1
integer f_read_size = -1
integer f_type = -1
integer f_is_null = -1
integer f_is_bool = -1
integer f_is_true = -1
integer f_is_false = -1
integer f_is_int = -1
integer f_is_sint = -1
integer f_is_uint = -1
integer f_is_real = -1
integer f_is_num = -1
integer f_is_str = -1
integer f_is_arr = -1
integer f_is_obj = -1
integer f_is_raw = -1
integer f_get_bool = -1
integer f_get_int64 = -1
integer f_get_uint64 = -1
integer f_get_double = -1
integer f_get_num = -1
integer f_get_str = -1
integer f_get_str_len = -1
integer f_get_raw = -1
integer f_get_raw_len = -1
integer f_len = -1
integer f_arr_get = -1
integer f_obj_getn = -1
integer f_ptr_getn = -1
integer f_iter_new = -1
integer f_iter_next = -1
integer f_iter_key = -1
integer f_iter_key_len = -1
integer p_iter_free = -1
integer f_mut_new_doc = -1
integer f_mut_from_doc = -1
integer p_mut_free = -1
integer f_mut_root = -1
integer p_mut_set_root = -1
integer f_mut_obj = -1
integer f_mut_arr = -1
integer f_mut_null = -1
integer f_mut_bool = -1
integer f_mut_int64 = -1
integer f_mut_uint64 = -1
integer f_mut_double = -1
integer f_mut_str = -1
integer f_mut_obj_add_val = -1
integer f_mut_obj_add_null = -1
integer f_mut_obj_add_bool = -1
integer f_mut_obj_add_int64 = -1
integer f_mut_obj_add_uint64 = -1
integer f_mut_obj_add_double = -1
integer f_mut_obj_add_str = -1
integer f_mut_arr_append_val = -1
integer f_mut_arr_append_null = -1
integer f_mut_arr_append_bool = -1
integer f_mut_arr_append_int64 = -1
integer f_mut_arr_append_uint64 = -1
integer f_mut_arr_append_double = -1
integer f_mut_arr_append_str = -1
integer f_write = -1
integer f_val_write = -1
integer f_mut_write = -1
integer p_str_free = -1
integer f_merge_patch = -1
integer f_patch = -1

procedure ensure_loaded()
	if g_bound then
		return
	end if
	f_version = eujson_bind_func("eujson_version", {}, C_POINTER)
	f_yyjson_version = eujson_bind_func("eujson_yyjson_version", {}, C_POINTER)
	f_reader_depth_limit = eujson_bind_func("eujson_reader_depth_limit", {}, C_INT)
	f_writer_depth_limit = eujson_bind_func("eujson_writer_depth_limit", {}, C_INT)
	f_last_error = eujson_bind_func("eujson_last_error", {C_POINTER, EU_C_SIZE_T, C_POINTER, C_POINTER}, C_INT)
	p_clear_error = eujson_bind_proc("eujson_clear_error", {})

	f_parse = eujson_bind_func("eujson_parse", {C_POINTER, EU_C_SIZE_T, C_UINT}, C_POINTER)
	f_parse_file = eujson_bind_func("eujson_parse_file", {C_POINTER, C_UINT}, C_POINTER)
	p_free = eujson_bind_proc("eujson_free", {C_POINTER})
	f_root = eujson_bind_func("eujson_root", {C_POINTER}, C_POINTER)
	f_read_size = eujson_bind_func("eujson_read_size", {C_POINTER}, EU_C_SIZE_T)

	f_type = eujson_bind_func("eujson_type", {C_POINTER}, C_INT)
	f_is_null = eujson_bind_func("eujson_is_null", {C_POINTER}, C_INT)
	f_is_bool = eujson_bind_func("eujson_is_bool", {C_POINTER}, C_INT)
	f_is_true = eujson_bind_func("eujson_is_true", {C_POINTER}, C_INT)
	f_is_false = eujson_bind_func("eujson_is_false", {C_POINTER}, C_INT)
	f_is_int = eujson_bind_func("eujson_is_int", {C_POINTER}, C_INT)
	f_is_sint = eujson_bind_func("eujson_is_sint", {C_POINTER}, C_INT)
	f_is_uint = eujson_bind_func("eujson_is_uint", {C_POINTER}, C_INT)
	f_is_real = eujson_bind_func("eujson_is_real", {C_POINTER}, C_INT)
	f_is_num = eujson_bind_func("eujson_is_num", {C_POINTER}, C_INT)
	f_is_str = eujson_bind_func("eujson_is_str", {C_POINTER}, C_INT)
	f_is_arr = eujson_bind_func("eujson_is_arr", {C_POINTER}, C_INT)
	f_is_obj = eujson_bind_func("eujson_is_obj", {C_POINTER}, C_INT)
	f_is_raw = eujson_bind_func("eujson_is_raw", {C_POINTER}, C_INT)

	f_get_bool = eujson_bind_func("eujson_get_bool", {C_POINTER}, C_INT)
	f_get_int64 = eujson_bind_func("eujson_get_int64", {C_POINTER}, C_LONGLONG)
	f_get_uint64 = eujson_bind_func("eujson_get_uint64", {C_POINTER}, EU_C_UINT64)
	f_get_double = eujson_bind_func("eujson_get_double", {C_POINTER}, C_DOUBLE)
	f_get_num = eujson_bind_func("eujson_get_num", {C_POINTER}, C_DOUBLE)
	f_get_str = eujson_bind_func("eujson_get_str", {C_POINTER}, C_POINTER)
	f_get_str_len = eujson_bind_func("eujson_get_str_len", {C_POINTER}, EU_C_SIZE_T)
	f_get_raw = eujson_bind_func("eujson_get_raw", {C_POINTER}, C_POINTER)
	f_get_raw_len = eujson_bind_func("eujson_get_raw_len", {C_POINTER}, EU_C_SIZE_T)

	f_len = eujson_bind_func("eujson_len", {C_POINTER}, EU_C_SIZE_T)
	f_arr_get = eujson_bind_func("eujson_arr_get", {C_POINTER, EU_C_SIZE_T}, C_POINTER)
	f_obj_getn = eujson_bind_func("eujson_obj_getn", {C_POINTER, C_POINTER, EU_C_SIZE_T}, C_POINTER)
	f_ptr_getn = eujson_bind_func("eujson_ptr_getn", {C_POINTER, C_POINTER, EU_C_SIZE_T}, C_POINTER)

	f_iter_new = eujson_bind_func("eujson_iter_new", {C_POINTER}, C_POINTER)
	f_iter_next = eujson_bind_func("eujson_iter_next", {C_POINTER}, C_POINTER)
	f_iter_key = eujson_bind_func("eujson_iter_key", {C_POINTER}, C_POINTER)
	f_iter_key_len = eujson_bind_func("eujson_iter_key_len", {C_POINTER}, EU_C_SIZE_T)
	p_iter_free = eujson_bind_proc("eujson_iter_free", {C_POINTER})

	f_mut_new_doc = eujson_bind_func("eujson_mut_new_doc", {}, C_POINTER)
	f_mut_from_doc = eujson_bind_func("eujson_mut_from_doc", {C_POINTER}, C_POINTER)
	p_mut_free = eujson_bind_proc("eujson_mut_free", {C_POINTER})
	f_mut_root = eujson_bind_func("eujson_mut_root", {C_POINTER}, C_POINTER)
	p_mut_set_root = eujson_bind_proc("eujson_mut_set_root", {C_POINTER, C_POINTER})

	f_mut_obj = eujson_bind_func("eujson_mut_obj", {C_POINTER}, C_POINTER)
	f_mut_arr = eujson_bind_func("eujson_mut_arr", {C_POINTER}, C_POINTER)
	f_mut_null = eujson_bind_func("eujson_mut_null", {C_POINTER}, C_POINTER)
	f_mut_bool = eujson_bind_func("eujson_mut_bool", {C_POINTER, C_INT}, C_POINTER)
	f_mut_int64 = eujson_bind_func("eujson_mut_int64", {C_POINTER, C_LONGLONG}, C_POINTER)
	f_mut_uint64 = eujson_bind_func("eujson_mut_uint64", {C_POINTER, EU_C_UINT64}, C_POINTER)
	f_mut_double = eujson_bind_func("eujson_mut_double", {C_POINTER, C_DOUBLE}, C_POINTER)
	f_mut_str = eujson_bind_func("eujson_mut_str", {C_POINTER, C_POINTER, EU_C_SIZE_T}, C_POINTER)

	f_mut_obj_add_val = eujson_bind_func("eujson_mut_obj_add_val", {C_POINTER, C_POINTER, C_POINTER, EU_C_SIZE_T, C_POINTER}, C_INT)
	f_mut_obj_add_null = eujson_bind_func("eujson_mut_obj_add_null", {C_POINTER, C_POINTER, C_POINTER, EU_C_SIZE_T}, C_INT)
	f_mut_obj_add_bool = eujson_bind_func("eujson_mut_obj_add_bool", {C_POINTER, C_POINTER, C_POINTER, EU_C_SIZE_T, C_INT}, C_INT)
	f_mut_obj_add_int64 = eujson_bind_func("eujson_mut_obj_add_int64", {C_POINTER, C_POINTER, C_POINTER, EU_C_SIZE_T, C_LONGLONG}, C_INT)
	f_mut_obj_add_uint64 = eujson_bind_func("eujson_mut_obj_add_uint64", {C_POINTER, C_POINTER, C_POINTER, EU_C_SIZE_T, EU_C_UINT64}, C_INT)
	f_mut_obj_add_double = eujson_bind_func("eujson_mut_obj_add_double", {C_POINTER, C_POINTER, C_POINTER, EU_C_SIZE_T, C_DOUBLE}, C_INT)
	f_mut_obj_add_str = eujson_bind_func("eujson_mut_obj_add_str", {C_POINTER, C_POINTER, C_POINTER, EU_C_SIZE_T, C_POINTER, EU_C_SIZE_T}, C_INT)

	f_mut_arr_append_val = eujson_bind_func("eujson_mut_arr_append_val", {C_POINTER, C_POINTER}, C_INT)
	f_mut_arr_append_null = eujson_bind_func("eujson_mut_arr_append_null", {C_POINTER, C_POINTER}, C_INT)
	f_mut_arr_append_bool = eujson_bind_func("eujson_mut_arr_append_bool", {C_POINTER, C_POINTER, C_INT}, C_INT)
	f_mut_arr_append_int64 = eujson_bind_func("eujson_mut_arr_append_int64", {C_POINTER, C_POINTER, C_LONGLONG}, C_INT)
	f_mut_arr_append_uint64 = eujson_bind_func("eujson_mut_arr_append_uint64", {C_POINTER, C_POINTER, EU_C_UINT64}, C_INT)
	f_mut_arr_append_double = eujson_bind_func("eujson_mut_arr_append_double", {C_POINTER, C_POINTER, C_DOUBLE}, C_INT)
	f_mut_arr_append_str = eujson_bind_func("eujson_mut_arr_append_str", {C_POINTER, C_POINTER, C_POINTER, EU_C_SIZE_T}, C_INT)

	f_write = eujson_bind_func("eujson_write", {C_POINTER, C_UINT, C_POINTER}, C_POINTER)
	f_val_write = eujson_bind_func("eujson_val_write", {C_POINTER, C_UINT, C_POINTER}, C_POINTER)
	f_mut_write = eujson_bind_func("eujson_mut_write", {C_POINTER, C_UINT, C_POINTER}, C_POINTER)
	p_str_free = eujson_bind_proc("eujson_str_free", {C_POINTER})

	f_merge_patch = eujson_bind_func("eujson_merge_patch", {C_POINTER, C_POINTER}, C_POINTER)
	f_patch = eujson_bind_func("eujson_patch", {C_POINTER, C_POINTER}, C_POINTER)
	g_bound = 1
end procedure

--**
-- Check whether the native `eu-json` shared library is loaded or can be loaded
-- without aborting the process.
--
-- Returns:
-- `1` if the native library is available (and ready to bind), otherwise `0`.
public function json_available()
	if g_bound then
		return 1
	end if
	if try_get_eujson_dll() != 0 then
		return 1
	end if
	return 0
end function

--**
-- Explicitly load the native `eu-json` shared library and bind all C entrypoints.
-- Recommended on the main thread before manually spawning worker threads via
-- `thread_create()` so workers inherit already-bound handles.
--
-- Aborts with searched paths on stderr if the library cannot be found.
public procedure json_init()
	if not g_bound then
		ensure_loaded()
	end if
end procedure

-- Internal helper: allocate a raw byte buffer preserving embedded NULs.
function alloc_bytes(sequence s)
	integer n = length(s)
	atom p = allocate(n + 1)
	if n > 0 then
		poke(p, s)
	end if
	poke(p + n, 0)
	return p
end function

-- Internal helper: read bytes with explicit length (preserving embedded NULs).
function peek_bytes(atom p, atom len)
	if p = 0 or len = 0 then
		return ""
	end if
	return peek({p, len})
end function

-- --------------------------------------------------------------------------
-- Version & Thread-Local Error Reporting
-- --------------------------------------------------------------------------

--**
-- Return the `eu-json` shim version string (e.g. `"0.1.4"`).
--
-- Returns:
-- A UTF-8 string identifying the loaded `eu-json` library version.
public function json_version()
	if not g_bound then ensure_loaded() end if
	return peek_string(c_func(f_version, {}))
end function

--**
-- Return the embedded `yyjson` version string (e.g. `"0.13.0"`).
--
-- Returns:
-- A UTF-8 string identifying the compiled `yyjson` version.
public function json_yyjson_version()
	if not g_bound then ensure_loaded() end if
	return peek_string(c_func(f_yyjson_version, {}))
end function

--**
-- Return the maximum nesting depth enforced by the JSON reader.
--
-- Returns:
-- Positive integer depth limit (compiled default: `512`).
public function json_reader_depth_limit()
	if not g_bound then ensure_loaded() end if
	return c_func(f_reader_depth_limit, {})
end function

--**
-- Return the maximum nesting depth enforced by the JSON writer.
--
-- Returns:
-- Positive integer depth limit (compiled default: `512`).
public function json_writer_depth_limit()
	if not g_bound then ensure_loaded() end if
	return c_func(f_writer_depth_limit, {})
end function

--**
-- Clear the calling thread's last error state (`_Thread_local`).
public procedure json_clear_error()
	if not g_bound then ensure_loaded() end if
	c_proc(p_clear_error, {})
end procedure

constant EUJSON_ERR_BUF_LEN = 256

--**
-- Return the last error recorded on the calling thread (`_Thread_local`).
--
-- Returns:
-- A 4-element sequence `{code, msg, line, col}` where `code` is `0` when no error
-- occurred, `msg` is the diagnostic string, and `line`/`col` are 1-based positions (`0` if N/A).
public function json_last_error()
	if not g_bound then ensure_loaded() end if
	atom buf = allocate(EUJSON_ERR_BUF_LEN)
	atom line_p = allocate(EU_SIZE_T_BYTES)
	atom col_p = allocate(EU_SIZE_T_BYTES)
	poke_size_t(line_p, 0)
	poke_size_t(col_p, 0)
	integer code = c_func(f_last_error, {buf, EUJSON_ERR_BUF_LEN, line_p, col_p})
	sequence msg = peek_string(buf)
	atom line = peek_size_t(line_p)
	atom col = peek_size_t(col_p)
	free(buf)
	free(line_p)
	free(col_p)
	return {code, msg, line, col}
end function

-- --------------------------------------------------------------------------
-- Immutable Document API
-- --------------------------------------------------------------------------

--**
-- Parse a UTF-8 JSON (or JSON5) string into an immutable document handle.
--
-- Supports embedded NUL bytes via explicit length passing. Caller must release
-- non-zero handles with `json_free()`. `EUJSON_READ_INSITU` is intentionally
-- stripped in the C shim for memory safety.
--
-- Parameters:
-- - `text`: UTF-8 JSON (or JSON5) input string.
-- - `flags`: optional `EUJSON_READ_*` bitmask (default `0`, strict RFC 8259).
--
-- Returns:
-- Document handle (`> 0`) on success, or `0` on failure (check `json_last_error()`).
public function json_parse(sequence text, atom flags = 0)
	if not g_bound then ensure_loaded() end if
	atom p = alloc_bytes(text)
	atom doc = c_func(f_parse, {p, length(text), flags})
	free(p)
	return doc
end function

--**
-- Parse a JSON (or JSON5) file from disk into an immutable document handle.
--
-- On syntax errors, `json_last_error()` reports exact 1-based line and column.
--
-- Parameters:
-- - `path`: file path to read.
-- - `flags`: optional `EUJSON_READ_*` bitmask (default `0`).
--
-- Returns:
-- Document handle (`> 0`) on success, or `0` on failure (check `json_last_error()`).
public function json_parse_file(sequence path, atom flags = 0)
	if not g_bound then ensure_loaded() end if
	atom p = alloc_bytes(path)
	atom doc = c_func(f_parse_file, {p, flags})
	free(p)
	return doc
end function

--**
-- Release an immutable document handle created by `json_parse()` or `json_parse_file()`.
-- Safe to call with `0`.
--
-- Parameters:
-- - `doc`: document handle to free.
public procedure json_free(atom doc)
	if doc != 0 then
		if not g_bound then ensure_loaded() end if
		c_proc(p_free, {doc})
	end if
end procedure

--**
-- Return the root value handle of an immutable document.
--
-- Parameters:
-- - `doc`: immutable document handle.
--
-- Returns:
-- Root value handle (`> 0`), or `0` if `doc` is `0`.
public function json_root(atom doc)
	if doc = 0 then
		return 0
	end if
	if not g_bound then ensure_loaded() end if
	return c_func(f_root, {doc})
end function

--**
-- Return the number of input bytes consumed when parsing `doc`.
-- Useful with `EUJSON_READ_STOP_WHEN_DONE` for incremental NDJSON parsing.
--
-- Parameters:
-- - `doc`: immutable document handle.
--
-- Returns:
-- Byte offset consumed (`>= 0`).
public function json_read_size(atom doc)
	if doc = 0 then
		return 0
	end if
	if not g_bound then ensure_loaded() end if
	return c_func(f_read_size, {doc})
end function

--**
-- Return the `EUJSON_TYPE_*` constant describing value handle `val`.
--
-- Parameters:
-- - `val`: immutable value handle (`0` safely yields `EUJSON_TYPE_NONE`).
--
-- Returns:
-- One of `EUJSON_TYPE_NONE`, `NULL`, `BOOL`, `INT64`, `UINT64`, `DOUBLE`, `STR`, `ARRAY`, `OBJECT`, or `RAW`.
public function json_type(atom val)
	if not g_bound then ensure_loaded() end if
	return c_func(f_type, {val})
end function

--**
-- Test whether value handle `val` is JSON `null`.
--
-- Parameters:
-- - `val`: immutable value handle (`0` yields `0`).
--
-- Returns:
-- `1` if `val` is JSON `null`, else `0`.
public function json_is_null(atom val)
	if not g_bound then ensure_loaded() end if
	return c_func(f_is_null, {val})
end function

--**
-- Test whether value handle `val` is a JSON boolean (`true` or `false`).
--
-- Parameters:
-- - `val`: immutable value handle (`0` yields `0`).
--
-- Returns:
-- `1` if boolean, else `0`.
public function json_is_bool(atom val)
	if not g_bound then ensure_loaded() end if
	return c_func(f_is_bool, {val})
end function

--**
-- Test whether value handle `val` is JSON `true`.
--
-- Parameters:
-- - `val`: immutable value handle (`0` yields `0`).
--
-- Returns:
-- `1` if `true`, else `0`.
public function json_is_true(atom val)
	if not g_bound then ensure_loaded() end if
	return c_func(f_is_true, {val})
end function

--**
-- Test whether value handle `val` is JSON `false`.
--
-- Parameters:
-- - `val`: immutable value handle (`0` yields `0`).
--
-- Returns:
-- `1` if `false`, else `0`.
public function json_is_false(atom val)
	if not g_bound then ensure_loaded() end if
	return c_func(f_is_false, {val})
end function

--**
-- Test whether value handle `val` is an integer (`int64` or `uint64`).
--
-- Parameters:
-- - `val`: immutable value handle (`0` yields `0`).
--
-- Returns:
-- `1` if integer, else `0`.
public function json_is_int(atom val)
	if not g_bound then ensure_loaded() end if
	return c_func(f_is_int, {val})
end function

--**
-- Test whether value handle `val` is stored internally as a signed integer (`int64`).
--
-- Parameters:
-- - `val`: immutable value handle (`0` yields `0`).
--
-- Returns:
-- `1` if signed integer, else `0`.
public function json_is_sint(atom val)
	if not g_bound then ensure_loaded() end if
	return c_func(f_is_sint, {val})
end function

--**
-- Test whether value handle `val` is stored internally as an unsigned integer (`uint64`).
--
-- Parameters:
-- - `val`: immutable value handle (`0` yields `0`).
--
-- Returns:
-- `1` if unsigned integer, else `0`.
public function json_is_uint(atom val)
	if not g_bound then ensure_loaded() end if
	return c_func(f_is_uint, {val})
end function

--**
-- Test whether value handle `val` is stored as a floating-point number (`double`).
--
-- Parameters:
-- - `val`: immutable value handle (`0` yields `0`).
--
-- Returns:
-- `1` if floating-point, else `0`.
public function json_is_real(atom val)
	if not g_bound then ensure_loaded() end if
	return c_func(f_is_real, {val})
end function

--**
-- Test whether value handle `val` is any JSON number (integer or floating-point).
--
-- Parameters:
-- - `val`: immutable value handle (`0` yields `0`).
--
-- Returns:
-- `1` if numeric, else `0`.
public function json_is_num(atom val)
	if not g_bound then ensure_loaded() end if
	return c_func(f_is_num, {val})
end function

--**
-- Test whether value handle `val` is a JSON string.
--
-- Parameters:
-- - `val`: immutable value handle (`0` yields `0`).
--
-- Returns:
-- `1` if string, else `0`.
public function json_is_str(atom val)
	if not g_bound then ensure_loaded() end if
	return c_func(f_is_str, {val})
end function

--**
-- Test whether value handle `val` is a JSON array.
--
-- Parameters:
-- - `val`: immutable value handle (`0` yields `0`).
--
-- Returns:
-- `1` if array, else `0`.
public function json_is_arr(atom val)
	if not g_bound then ensure_loaded() end if
	return c_func(f_is_arr, {val})
end function

--**
-- Test whether value handle `val` is a JSON object.
--
-- Parameters:
-- - `val`: immutable value handle (`0` yields `0`).
--
-- Returns:
-- `1` if object, else `0`.
public function json_is_obj(atom val)
	if not g_bound then ensure_loaded() end if
	return c_func(f_is_obj, {val})
end function

--**
-- Test whether value handle `val` is a raw slice (`EUJSON_READ_NUMBER_AS_RAW` / `EUJSON_READ_BIGNUM_AS_RAW`).
--
-- Parameters:
-- - `val`: immutable value handle (`0` yields `0`).
--
-- Returns:
-- `1` if raw, else `0`.
public function json_is_raw(atom val)
	if not g_bound then ensure_loaded() end if
	return c_func(f_is_raw, {val})
end function

--**
-- Read a boolean value from handle `val`.
--
-- Parameters:
-- - `val`: immutable value handle.
--
-- Returns:
-- `1` for JSON `true`, or `0` for `false` / non-boolean / `0`.
public function json_val_bool(atom val)
	if not g_bound then ensure_loaded() end if
	return c_func(f_get_bool, {val})
end function

--**
-- Read a signed 64-bit integer value from handle `val`.
--
-- Parameters:
-- - `val`: immutable value handle.
--
-- Returns:
-- Integer value (or `0` on `0` / type mismatch).
public function json_val_int(atom val)
	if not g_bound then ensure_loaded() end if
	return c_func(f_get_int64, {val})
end function

--**
-- Read an unsigned 64-bit integer value from handle `val`.
--
-- Parameters:
-- - `val`: immutable value handle.
--
-- Returns:
-- Unsigned integer value as atom (or `0` on `0` / type mismatch).
public function json_val_uint(atom val)
	if not g_bound then ensure_loaded() end if
	return c_func(f_get_uint64, {val})
end function

--**
-- Read an IEEE 754 `double` value from handle `val`.
--
-- Parameters:
-- - `val`: immutable value handle.
--
-- Returns:
-- Floating-point value (or `0.0` on `0` / type mismatch).
public function json_val_double(atom val)
	if not g_bound then ensure_loaded() end if
	return c_func(f_get_double, {val})
end function

--**
-- Read any numeric value (`int64`, `uint64`, or `double`) converted to `double`.
--
-- Parameters:
-- - `val`: immutable value handle.
--
-- Returns:
-- Numeric value as `double` (or `0.0` on `0` / non-numeric).
public function json_val_num(atom val)
	if not g_bound then ensure_loaded() end if
	return c_func(f_get_num, {val})
end function

--**
-- Read a UTF-8 string value from handle `val`, preserving embedded NUL bytes.
--
-- Parameters:
-- - `val`: immutable value handle.
--
-- Returns:
-- String bytes, or `""` if `val` is `0` or not a string.
public function json_val_str(atom val)
	if not g_bound then ensure_loaded() end if
	atom p = c_func(f_get_str, {val})
	if p = 0 then
		return ""
	end if
	return peek_bytes(p, c_func(f_get_str_len, {val}))
end function

--**
-- Read the raw UTF-8 slice of an `EUJSON_TYPE_RAW` value handle.
--
-- Parameters:
-- - `val`: immutable value handle.
--
-- Returns:
-- Raw UTF-8 slice, or `""` if `val` is `0` or not raw.
public function json_val_raw(atom val)
	if not g_bound then ensure_loaded() end if
	atom p = c_func(f_get_raw, {val})
	if p = 0 then
		return ""
	end if
	return peek_bytes(p, c_func(f_get_raw_len, {val}))
end function

--**
-- Return the element count (for arrays/objects) or byte length (for strings/raw) of `val`.
--
-- Parameters:
-- - `val`: immutable value handle.
--
-- Returns:
-- Length (`>= 0`), or `0` for scalars / `0`.
public function json_len(atom val)
	if not g_bound then ensure_loaded() end if
	return c_func(f_len, {val})
end function

--**
-- Return the array element handle at 0-based index `idx` (matching JSON Pointer).
--
-- Note: prefer `json_iter_new()` / `json_iter_next()` for O(n) full array traversal.
--
-- Parameters:
-- - `arr`: array value handle.
-- - `idx`: 0-based element index.
--
-- Returns:
-- Element value handle, or `0` if out of bounds or not an array.
public function json_arr_get(atom arr, atom idx)
	if not g_bound then ensure_loaded() end if
	return c_func(f_arr_get, {arr, idx})
end function

--**
-- Look up an object member value handle by key (supports embedded NUL bytes).
--
-- Parameters:
-- - `obj`: object value handle.
-- - `key`: member key string.
--
-- Returns:
-- Member value handle, or `0` if missing or `obj` is not an object.
public function json_obj_get(atom obj, sequence key)
	if not g_bound then ensure_loaded() end if
	atom kp = alloc_bytes(key)
	atom v = c_func(f_obj_getn, {obj, kp, length(key)})
	free(kp)
	return v
end function

--**
-- Resolve an RFC 6901 JSON Pointer against value handle `root`.
--
-- Parameters:
-- - `root`: root value handle (e.g. from `json_root(doc)`).
-- - `pointer`: JSON Pointer string (e.g. `"/users/0/name"`, `"/a~1b"` for `a/b`, `"/m~0n"` for `m~n`).
--
-- Returns:
-- Matched value handle, or `0` if not found.
public function json_ptr_get(atom root, sequence pointer)
	if not g_bound then ensure_loaded() end if
	atom pp = alloc_bytes(pointer)
	atom v = c_func(f_ptr_getn, {root, pp, length(pointer)})
	free(pp)
	return v
end function

--**
-- Create an O(n) iterator handle for an array or object value handle.
-- Caller must release the handle with `json_iter_free()`.
--
-- Parameters:
-- - `container`: array or object value handle.
--
-- Returns:
-- Iterator handle (`> 0`), or `0` if `container` is `0` or not a container.
public function json_iter_new(atom container)
	if not g_bound then ensure_loaded() end if
	return c_func(f_iter_new, {container})
end function

--**
-- Advance iterator `iter` to the next element (array) or member value (object).
--
-- Parameters:
-- - `iter`: iterator handle from `json_iter_new()`.
--
-- Returns:
-- Next value handle, or `0` when iteration finishes.
public function json_iter_next(atom iter)
	if not g_bound then ensure_loaded() end if
	return c_func(f_iter_next, {iter})
end function

--**
-- Return the current member key (preserving embedded NUL bytes) for an object iterator.
-- Call immediately after `json_iter_next()` returns a non-zero value.
--
-- Parameters:
-- - `iter`: object iterator handle.
--
-- Returns:
-- Current key string, or `""` for array iterators / `0`.
public function json_iter_key(atom iter)
	if not g_bound then ensure_loaded() end if
	atom p = c_func(f_iter_key, {iter})
	if p = 0 then
		return ""
	end if
	return peek_bytes(p, c_func(f_iter_key_len, {iter}))
end function

--**
-- Release an iterator handle created by `json_iter_new()`. Safe to call with `0`.
--
-- Parameters:
-- - `iter`: iterator handle to free.
public procedure json_iter_free(atom iter)
	if iter != 0 then
		if not g_bound then ensure_loaded() end if
		c_proc(p_iter_free, {iter})
	end if
end procedure

-- --------------------------------------------------------------------------
-- High-level JSON Pointer Getters (accept doc handle OR raw JSON text!)
-- --------------------------------------------------------------------------
function resolve_ptr_with_doc(object text_or_doc, sequence pointer, atom flags)
	atom doc = 0
	integer owns_doc = 0
	if sequence(text_or_doc) then
		doc = json_parse(text_or_doc, flags)
		owns_doc = 1
	else
		doc = text_or_doc
	end if
	if doc = 0 then
		return {0, 0, owns_doc}
	end if
	atom v = json_ptr_get(json_root(doc), pointer)
	return {doc, v, owns_doc}
end function

--**
-- Extract a UTF-8 string at `pointer` from raw JSON text or a document handle.
--
-- Parameters:
-- - `text_or_doc`: UTF-8 JSON string or document handle.
-- - `pointer`: RFC 6901 JSON Pointer string.
-- - `default`: fallback value when missing or not a string (default `""`).
-- - `flags`: optional `EUJSON_READ_*` bitmask when passing raw text (default `0`).
--
-- Returns:
-- Matched string bytes, or `default`.
public function json_get_str(object text_or_doc, sequence pointer, object default = "", atom flags = 0)
	sequence r = resolve_ptr_with_doc(text_or_doc, pointer, flags)
	atom doc = r[1], v = r[2]
	integer owns = r[3]
	object res = default
	if v != 0 and json_is_str(v) then
		res = json_val_str(v)
	end if
	if owns and doc != 0 then json_free(doc) end if
	return res
end function

--**
-- Extract an integer (`int64` / `uint64`) at `pointer` from raw JSON text or a document handle.
--
-- Parameters:
-- - `text_or_doc`: UTF-8 JSON string or document handle.
-- - `pointer`: RFC 6901 JSON Pointer string.
-- - `default`: fallback value when missing or not an integer (default `0`).
-- - `flags`: optional `EUJSON_READ_*` bitmask when passing raw text (default `0`).
--
-- Returns:
-- Matched integer value, or `default`.
public function json_get_int(object text_or_doc, sequence pointer, object default = 0, atom flags = 0)
	sequence r = resolve_ptr_with_doc(text_or_doc, pointer, flags)
	atom doc = r[1], v = r[2]
	integer owns = r[3]
	object res = default
	if v != 0 and json_is_int(v) then
		integer t = json_type(v)
		if t = EUJSON_TYPE_INT64 then
			res = json_val_int(v)
		else
			res = json_val_uint(v)
		end if
	end if
	if owns and doc != 0 then json_free(doc) end if
	return res
end function

--**
-- Extract any number (converted to `double`) at `pointer` from raw JSON text or a document handle.
--
-- Parameters:
-- - `text_or_doc`: UTF-8 JSON string or document handle.
-- - `pointer`: RFC 6901 JSON Pointer string.
-- - `default`: fallback value when missing or not numeric (default `0`).
-- - `flags`: optional `EUJSON_READ_*` bitmask when passing raw text (default `0`).
--
-- Returns:
-- Matched number as `double`, or `default`.
public function json_get_num(object text_or_doc, sequence pointer, object default = 0, atom flags = 0)
	sequence r = resolve_ptr_with_doc(text_or_doc, pointer, flags)
	atom doc = r[1], v = r[2]
	integer owns = r[3]
	object res = default
	if v != 0 and json_is_num(v) then
		res = json_val_num(v)
	end if
	if owns and doc != 0 then json_free(doc) end if
	return res
end function

--**
-- Extract a boolean (`1` / `0`) at `pointer` from raw JSON text or a document handle.
--
-- Parameters:
-- - `text_or_doc`: UTF-8 JSON string or document handle.
-- - `pointer`: RFC 6901 JSON Pointer string.
-- - `default`: fallback value when missing or not a boolean (default `0`).
-- - `flags`: optional `EUJSON_READ_*` bitmask when passing raw text (default `0`).
--
-- Returns:
-- `1` (`true`), `0` (`false`), or `default`.
public function json_get_bool(object text_or_doc, sequence pointer, object default = 0, atom flags = 0)
	sequence r = resolve_ptr_with_doc(text_or_doc, pointer, flags)
	atom doc = r[1], v = r[2]
	integer owns = r[3]
	object res = default
	if v != 0 and json_is_bool(v) then
		res = json_val_bool(v)
	end if
	if owns and doc != 0 then json_free(doc) end if
	return res
end function

-- --------------------------------------------------------------------------
-- Mutable Builder API
-- --------------------------------------------------------------------------

--**
-- Allocate a new empty mutable document handle. Free with `json_mut_free()`.
--
-- Returns:
-- Mutable document handle (`> 0`), or `0` on allocation failure.
public function json_mut_new_doc()
	if not g_bound then ensure_loaded() end if
	return c_func(f_mut_new_doc, {})
end function

--**
-- Deep-copy an immutable document into a new mutable document handle.
-- Free with `json_mut_free()`.
--
-- Parameters:
-- - `doc`: source immutable document handle.
--
-- Returns:
-- New mutable document handle (`> 0`), or `0` on failure.
public function json_mut_from_doc(atom doc)
	if not g_bound then ensure_loaded() end if
	return c_func(f_mut_from_doc, {doc})
end function

--**
-- Release a mutable document handle created by `json_mut_new_doc()`, `json_mut_from_doc()`,
-- `json_merge_patch()`, or `json_patch()`. Safe to call with `0`.
--
-- Parameters:
-- - `mdoc`: mutable document handle to free.
public procedure json_mut_free(atom mdoc)
	if mdoc != 0 then
		if not g_bound then ensure_loaded() end if
		c_proc(p_mut_free, {mdoc})
	end if
end procedure

--**
-- Return the root mutable value handle of `mdoc`.
--
-- Parameters:
-- - `mdoc`: mutable document handle.
--
-- Returns:
-- Root mutable value handle, or `0` if unset or `mdoc` is `0`.
public function json_mut_root(atom mdoc)
	if not g_bound then ensure_loaded() end if
	return c_func(f_mut_root, {mdoc})
end function

--**
-- Set the root value handle of mutable document `mdoc`.
--
-- Parameters:
-- - `mdoc`: mutable document handle.
-- - `root`: mutable value handle owned by `mdoc`.
public procedure json_mut_set_root(atom mdoc, atom root)
	if not g_bound then ensure_loaded() end if
	c_proc(p_mut_set_root, {mdoc, root})
end procedure

--**
-- Create a new empty mutable object value owned by `mdoc`.
--
-- Parameters:
-- - `mdoc`: owning mutable document handle.
--
-- Returns:
-- Mutable object handle, or `0` on failure.
public function json_mut_obj(atom mdoc)
	if not g_bound then ensure_loaded() end if
	return c_func(f_mut_obj, {mdoc})
end function

--**
-- Create a new empty mutable array value owned by `mdoc`.
--
-- Parameters:
-- - `mdoc`: owning mutable document handle.
--
-- Returns:
-- Mutable array handle, or `0` on failure.
public function json_mut_arr(atom mdoc)
	if not g_bound then ensure_loaded() end if
	return c_func(f_mut_arr, {mdoc})
end function

--**
-- Create a mutable `null` value owned by `mdoc`.
--
-- Parameters:
-- - `mdoc`: owning mutable document handle.
--
-- Returns:
-- Mutable `null` value handle, or `0` on failure.
public function json_mut_null(atom mdoc)
	if not g_bound then ensure_loaded() end if
	return c_func(f_mut_null, {mdoc})
end function

--**
-- Create a mutable boolean value owned by `mdoc`.
--
-- Parameters:
-- - `mdoc`: owning mutable document handle.
-- - `val`: non-zero for `true`, `0` for `false`.
--
-- Returns:
-- Mutable boolean value handle, or `0` on failure.
public function json_mut_bool(atom mdoc, integer val)
	if not g_bound then ensure_loaded() end if
	return c_func(f_mut_bool, {mdoc, val})
end function

--**
-- Create a mutable signed 64-bit integer value owned by `mdoc`.
--
-- Parameters:
-- - `mdoc`: owning mutable document handle.
-- - `val`: signed integer value.
--
-- Returns:
-- Mutable integer value handle, or `0` on failure.
public function json_mut_int(atom mdoc, atom val)
	if not g_bound then ensure_loaded() end if
	return c_func(f_mut_int64, {mdoc, val})
end function

--**
-- Create a mutable unsigned 64-bit integer value owned by `mdoc`.
--
-- Parameters:
-- - `mdoc`: owning mutable document handle.
-- - `val`: unsigned integer value.
--
-- Returns:
-- Mutable unsigned integer value handle, or `0` on failure.
public function json_mut_uint(atom mdoc, atom val)
	if not g_bound then ensure_loaded() end if
	return c_func(f_mut_uint64, {mdoc, val})
end function

--**
-- Create a mutable IEEE 754 `double` value owned by `mdoc`.
--
-- Parameters:
-- - `mdoc`: owning mutable document handle.
-- - `val`: floating-point number.
--
-- Returns:
-- Mutable `double` value handle, or `0` on failure.
public function json_mut_num(atom mdoc, atom val)
	if not g_bound then ensure_loaded() end if
	return c_func(f_mut_double, {mdoc, val})
end function

--**
-- Create a mutable UTF-8 string value (copied into `mdoc`'s memory pool, embedded NUL safe).
--
-- Parameters:
-- - `mdoc`: owning mutable document handle.
-- - `s`: UTF-8 string bytes.
--
-- Returns:
-- Mutable string value handle, or `0` on failure.
public function json_mut_str(atom mdoc, sequence s)
	if not g_bound then ensure_loaded() end if
	atom p = alloc_bytes(s)
	atom v = c_func(f_mut_str, {mdoc, p, length(s)})
	free(p)
	return v
end function

--**
-- Add a mutable value handle to object `obj` under `key` (key is copied, embedded NUL safe).
--
-- Parameters:
-- - `mdoc`: owning mutable document handle.
-- - `obj`: target mutable object handle.
-- - `key`: member key string.
-- - `val`: mutable value handle owned by `mdoc`.
--
-- Returns:
-- `1` on success, `0` on failure.
public function json_mut_obj_add_val(atom mdoc, atom obj, sequence key, atom val)
	if not g_bound then ensure_loaded() end if
	atom kp = alloc_bytes(key)
	integer ok = c_func(f_mut_obj_add_val, {mdoc, obj, kp, length(key), val})
	free(kp)
	return ok
end function

--**
-- Add a `null` member to object `obj` under `key`.
--
-- Parameters:
-- - `mdoc`: owning mutable document handle.
-- - `obj`: target mutable object handle.
-- - `key`: member key string.
--
-- Returns:
-- `1` on success, `0` on failure.
public function json_mut_obj_add_null(atom mdoc, atom obj, sequence key)
	if not g_bound then ensure_loaded() end if
	atom kp = alloc_bytes(key)
	integer ok = c_func(f_mut_obj_add_null, {mdoc, obj, kp, length(key)})
	free(kp)
	return ok
end function

--**
-- Add a boolean member to object `obj` under `key`.
--
-- Parameters:
-- - `mdoc`: owning mutable document handle.
-- - `obj`: target mutable object handle.
-- - `key`: member key string.
-- - `val`: non-zero for `true`, `0` for `false`.
--
-- Returns:
-- `1` on success, `0` on failure.
public function json_mut_obj_add_bool(atom mdoc, atom obj, sequence key, integer val)
	if not g_bound then ensure_loaded() end if
	atom kp = alloc_bytes(key)
	integer ok = c_func(f_mut_obj_add_bool, {mdoc, obj, kp, length(key), val})
	free(kp)
	return ok
end function

--**
-- Add a signed 64-bit integer member to object `obj` under `key`.
--
-- Parameters:
-- - `mdoc`: owning mutable document handle.
-- - `obj`: target mutable object handle.
-- - `key`: member key string.
-- - `val`: signed integer value.
--
-- Returns:
-- `1` on success, `0` on failure.
public function json_mut_obj_add_int(atom mdoc, atom obj, sequence key, atom val)
	if not g_bound then ensure_loaded() end if
	atom kp = alloc_bytes(key)
	integer ok = c_func(f_mut_obj_add_int64, {mdoc, obj, kp, length(key), val})
	free(kp)
	return ok
end function

--**
-- Add an unsigned 64-bit integer member to object `obj` under `key`.
--
-- Parameters:
-- - `mdoc`: owning mutable document handle.
-- - `obj`: target mutable object handle.
-- - `key`: member key string.
-- - `val`: unsigned integer value.
--
-- Returns:
-- `1` on success, `0` on failure.
public function json_mut_obj_add_uint(atom mdoc, atom obj, sequence key, atom val)
	if not g_bound then ensure_loaded() end if
	atom kp = alloc_bytes(key)
	integer ok = c_func(f_mut_obj_add_uint64, {mdoc, obj, kp, length(key), val})
	free(kp)
	return ok
end function

--**
-- Add a `double` member to object `obj` under `key`.
--
-- Parameters:
-- - `mdoc`: owning mutable document handle.
-- - `obj`: target mutable object handle.
-- - `key`: member key string.
-- - `val`: floating-point value.
--
-- Returns:
-- `1` on success, `0` on failure.
public function json_mut_obj_add_num(atom mdoc, atom obj, sequence key, atom val)
	if not g_bound then ensure_loaded() end if
	atom kp = alloc_bytes(key)
	integer ok = c_func(f_mut_obj_add_double, {mdoc, obj, kp, length(key), val})
	free(kp)
	return ok
end function

--**
-- Add a UTF-8 string member (both key and value copied into `mdoc`, embedded NUL safe) to `obj`.
--
-- Parameters:
-- - `mdoc`: owning mutable document handle.
-- - `obj`: target mutable object handle.
-- - `key`: member key string.
-- - `val`: UTF-8 string bytes.
--
-- Returns:
-- `1` on success, `0` on failure.
public function json_mut_obj_add_str(atom mdoc, atom obj, sequence key, sequence val)
	if not g_bound then ensure_loaded() end if
	atom kp = alloc_bytes(key)
	atom vp = alloc_bytes(val)
	integer ok = c_func(f_mut_obj_add_str, {mdoc, obj, kp, length(key), vp, length(val)})
	free(kp)
	free(vp)
	return ok
end function

--**
-- Append a mutable value handle to array `arr`.
--
-- Parameters:
-- - `arr`: target mutable array handle.
-- - `val`: mutable value handle from the same document.
--
-- Returns:
-- `1` on success, `0` on failure.
public function json_mut_arr_append_val(atom arr, atom val)
	if not g_bound then ensure_loaded() end if
	return c_func(f_mut_arr_append_val, {arr, val})
end function

--**
-- Append `null` to array `arr`.
--
-- Parameters:
-- - `mdoc`: owning mutable document handle.
-- - `arr`: target mutable array handle.
--
-- Returns:
-- `1` on success, `0` on failure.
public function json_mut_arr_append_null(atom mdoc, atom arr)
	if not g_bound then ensure_loaded() end if
	return c_func(f_mut_arr_append_null, {mdoc, arr})
end function

--**
-- Append a boolean value to array `arr`.
--
-- Parameters:
-- - `mdoc`: owning mutable document handle.
-- - `arr`: target mutable array handle.
-- - `val`: non-zero for `true`, `0` for `false`.
--
-- Returns:
-- `1` on success, `0` on failure.
public function json_mut_arr_append_bool(atom mdoc, atom arr, integer val)
	if not g_bound then ensure_loaded() end if
	return c_func(f_mut_arr_append_bool, {mdoc, arr, val})
end function

--**
-- Append a signed 64-bit integer value to array `arr`.
--
-- Parameters:
-- - `mdoc`: owning mutable document handle.
-- - `arr`: target mutable array handle.
-- - `val`: signed integer value.
--
-- Returns:
-- `1` on success, `0` on failure.
public function json_mut_arr_append_int(atom mdoc, atom arr, atom val)
	if not g_bound then ensure_loaded() end if
	return c_func(f_mut_arr_append_int64, {mdoc, arr, val})
end function

--**
-- Append an unsigned 64-bit integer value to array `arr`.
--
-- Parameters:
-- - `mdoc`: owning mutable document handle.
-- - `arr`: target mutable array handle.
-- - `val`: unsigned integer value.
--
-- Returns:
-- `1` on success, `0` on failure.
public function json_mut_arr_append_uint(atom mdoc, atom arr, atom val)
	if not g_bound then ensure_loaded() end if
	return c_func(f_mut_arr_append_uint64, {mdoc, arr, val})
end function

--**
-- Append a `double` value to array `arr`.
--
-- Parameters:
-- - `mdoc`: owning mutable document handle.
-- - `arr`: target mutable array handle.
-- - `val`: floating-point value.
--
-- Returns:
-- `1` on success, `0` on failure.
public function json_mut_arr_append_num(atom mdoc, atom arr, atom val)
	if not g_bound then ensure_loaded() end if
	return c_func(f_mut_arr_append_double, {mdoc, arr, val})
end function

--**
-- Append a UTF-8 string (copied into `mdoc`, embedded NUL safe) to array `arr`.
--
-- Parameters:
-- - `mdoc`: owning mutable document handle.
-- - `arr`: target mutable array handle.
-- - `val`: UTF-8 string bytes.
--
-- Returns:
-- `1` on success, `0` on failure.
public function json_mut_arr_append_str(atom mdoc, atom arr, sequence val)
	if not g_bound then ensure_loaded() end if
	atom vp = alloc_bytes(val)
	integer ok = c_func(f_mut_arr_append_str, {mdoc, arr, vp, length(val)})
	free(vp)
	return ok
end function

-- --------------------------------------------------------------------------
-- Serialization & Patching
-- --------------------------------------------------------------------------

--**
-- Serialize an immutable document handle to a UTF-8 JSON string.
--
-- Parameters:
-- - `doc`: immutable document handle.
-- - `flags`: optional `EUJSON_WRITE_*` bitmask (default `0`, compact).
--
-- Returns:
-- Serialized JSON string, or `""` on error (check `json_last_error()`).
public function json_stringify(atom doc, atom flags = 0)
	if doc = 0 then
		return ""
	end if
	if not g_bound then ensure_loaded() end if
	atom len_p = allocate(EU_SIZE_T_BYTES)
	poke_size_t(len_p, 0)
	atom p = c_func(f_write, {doc, flags, len_p})
	atom n = peek_size_t(len_p)
	free(len_p)
	if p = 0 then
		return ""
	end if
	sequence res = peek_bytes(p, n)
	c_proc(p_str_free, {p})
	return res
end function

--**
-- Serialize a single immutable value handle (subtree) to a UTF-8 JSON string.
--
-- Parameters:
-- - `val`: immutable value handle.
-- - `flags`: optional `EUJSON_WRITE_*` bitmask (default `0`, compact).
--
-- Returns:
-- Serialized JSON string, or `""` on error (check `json_last_error()`).
public function json_val_stringify(atom val, atom flags = 0)
	if val = 0 then
		return ""
	end if
	if not g_bound then ensure_loaded() end if
	atom len_p = allocate(EU_SIZE_T_BYTES)
	poke_size_t(len_p, 0)
	atom p = c_func(f_val_write, {val, flags, len_p})
	atom n = peek_size_t(len_p)
	free(len_p)
	if p = 0 then
		return ""
	end if
	sequence res = peek_bytes(p, n)
	c_proc(p_str_free, {p})
	return res
end function

--**
-- Serialize a mutable document handle to a UTF-8 JSON string.
--
-- Parameters:
-- - `mdoc`: mutable document handle.
-- - `flags`: optional `EUJSON_WRITE_*` bitmask (default `0`, compact).
--
-- Returns:
-- Serialized JSON string, or `""` on error (check `json_last_error()`).
public function json_mut_stringify(atom mdoc, atom flags = 0)
	if mdoc = 0 then
		return ""
	end if
	if not g_bound then ensure_loaded() end if
	atom len_p = allocate(EU_SIZE_T_BYTES)
	poke_size_t(len_p, 0)
	atom p = c_func(f_mut_write, {mdoc, flags, len_p})
	atom n = peek_size_t(len_p)
	free(len_p)
	if p = 0 then
		return ""
	end if
	sequence res = peek_bytes(p, n)
	c_proc(p_str_free, {p})
	return res
end function

--**
-- Apply an RFC 7386 JSON Merge Patch to `orig_doc`.
--
-- Parameters:
-- - `orig_doc`: immutable original document handle.
-- - `patch_doc`: immutable merge-patch document handle.
--
-- Returns:
-- New mutable document handle owned by the caller (free with `json_mut_free()`),
-- or `0` on failure (check `json_last_error()`).
public function json_merge_patch(atom orig_doc, atom patch_doc)
	if not g_bound then ensure_loaded() end if
	return c_func(f_merge_patch, {orig_doc, patch_doc})
end function

--**
-- Apply an RFC 6902 JSON Patch operation array to `orig_doc`.
--
-- Parameters:
-- - `orig_doc`: immutable original document handle.
-- - `patch_doc`: immutable JSON Patch array document handle (ops: `add`, `remove`, `replace`, `move`, `copy`, `test`).
--
-- Returns:
-- New mutable document handle owned by the caller (free with `json_mut_free()`),
-- or `0` on failure (check `json_last_error()`).
public function json_patch(atom orig_doc, atom patch_doc)
	if not g_bound then ensure_loaded() end if
	return c_func(f_patch, {orig_doc, patch_doc})
end function
