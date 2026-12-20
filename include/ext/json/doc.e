-- Layer 2: Document handle, JSON Pointer (RFC 6901), JSON5, Patch & Mutable Builder API.

namespace json_doc

include std/dll.e
include std/machine.e
include ext/json/loader.e

-- Value types returned by json_type()
public constant
	EUJSON_TYPE_NONE   = 0,
	EUJSON_TYPE_NULL   = 1,
	EUJSON_TYPE_BOOL   = 2,
	EUJSON_TYPE_INT64  = 3,
	EUJSON_TYPE_UINT64 = 4,
	EUJSON_TYPE_DOUBLE = 5,
	EUJSON_TYPE_STR    = 6,
	EUJSON_TYPE_ARRAY  = 7,
	EUJSON_TYPE_OBJECT = 8,
	EUJSON_TYPE_RAW    = 9

-- Read flags (aligned with c_src/eujson.h and yyjson 0.13.0)
public constant
	EUJSON_READ_NOFLAG                = 0,
	EUJSON_READ_STOP_WHEN_DONE        = #0002,
	EUJSON_READ_ALLOW_TRAILING_COMMAS = #0004,
	EUJSON_READ_ALLOW_COMMENTS        = #0008,
	EUJSON_READ_ALLOW_INF_AND_NAN     = #0010,
	EUJSON_READ_NUMBER_AS_RAW         = #0020,
	EUJSON_READ_ALLOW_INVALID_UNICODE = #0040,
	EUJSON_READ_BIGNUM_AS_RAW         = #0080,
	EUJSON_READ_ALLOW_BOM             = #0100,
	EUJSON_READ_ALLOW_EXT_NUMBER      = #0200,
	EUJSON_READ_ALLOW_EXT_ESCAPE      = #0400,
	EUJSON_READ_ALLOW_EXT_WHITESPACE  = #0800,
	EUJSON_READ_ALLOW_SINGLE_QUOTED   = #1000,
	EUJSON_READ_ALLOW_UNQUOTED_KEY    = #2000,
	EUJSON_READ_JSON5                 = #3E1C

-- Write flags (aligned with c_src/eujson.h and yyjson 0.13.0)
public constant
	EUJSON_WRITE_NOFLAG                = 0,
	EUJSON_WRITE_PRETTY                = #0001, -- 4-space indent
	EUJSON_WRITE_ESCAPE_UNICODE        = #0002,
	EUJSON_WRITE_ESCAPE_SLASHES        = #0004,
	EUJSON_WRITE_ALLOW_INF_AND_NAN     = #0008,
	EUJSON_WRITE_INF_AND_NAN_AS_NULL   = #0010,
	EUJSON_WRITE_ALLOW_INVALID_UNICODE = #0020,
	EUJSON_WRITE_PRETTY_TWO_SPACES     = #0040, -- 2-space indent (overrides PRETTY)
	EUJSON_WRITE_NEWLINE_AT_END        = #0080,
	EUJSON_WRITE_LOWERCASE_HEX         = #0100

-- Bound C functions (initialized once at module load; safe to snapshot into workers)
constant
	f_version            = eujson_bind_func("eujson_version", {}, C_POINTER),
	f_yyjson_version     = eujson_bind_func("eujson_yyjson_version", {}, C_POINTER),
	f_reader_depth_limit = eujson_bind_func("eujson_reader_depth_limit", {}, C_INT),
	f_writer_depth_limit = eujson_bind_func("eujson_writer_depth_limit", {}, C_INT),
	f_last_error         = eujson_bind_func("eujson_last_error", {C_POINTER, EU_C_SIZE_T, C_POINTER, C_POINTER}, C_INT),
	p_clear_error        = eujson_bind_proc("eujson_clear_error", {}),

	f_parse              = eujson_bind_func("eujson_parse", {C_POINTER, EU_C_SIZE_T, C_UINT}, C_POINTER),
	f_parse_file         = eujson_bind_func("eujson_parse_file", {C_POINTER, C_UINT}, C_POINTER),
	p_free               = eujson_bind_proc("eujson_free", {C_POINTER}),
	f_root               = eujson_bind_func("eujson_root", {C_POINTER}, C_POINTER),
	f_read_size          = eujson_bind_func("eujson_read_size", {C_POINTER}, EU_C_SIZE_T),

	f_type               = eujson_bind_func("eujson_type", {C_POINTER}, C_INT),
	f_is_null            = eujson_bind_func("eujson_is_null", {C_POINTER}, C_INT),
	f_is_bool            = eujson_bind_func("eujson_is_bool", {C_POINTER}, C_INT),
	f_is_true            = eujson_bind_func("eujson_is_true", {C_POINTER}, C_INT),
	f_is_false           = eujson_bind_func("eujson_is_false", {C_POINTER}, C_INT),
	f_is_int             = eujson_bind_func("eujson_is_int", {C_POINTER}, C_INT),
	f_is_sint            = eujson_bind_func("eujson_is_sint", {C_POINTER}, C_INT),
	f_is_uint            = eujson_bind_func("eujson_is_uint", {C_POINTER}, C_INT),
	f_is_real            = eujson_bind_func("eujson_is_real", {C_POINTER}, C_INT),
	f_is_num             = eujson_bind_func("eujson_is_num", {C_POINTER}, C_INT),
	f_is_str             = eujson_bind_func("eujson_is_str", {C_POINTER}, C_INT),
	f_is_arr             = eujson_bind_func("eujson_is_arr", {C_POINTER}, C_INT),
	f_is_obj             = eujson_bind_func("eujson_is_obj", {C_POINTER}, C_INT),
	f_is_raw             = eujson_bind_func("eujson_is_raw", {C_POINTER}, C_INT),

	f_get_bool           = eujson_bind_func("eujson_get_bool", {C_POINTER}, C_INT),
	f_get_int64          = eujson_bind_func("eujson_get_int64", {C_POINTER}, C_LONGLONG),
	f_get_uint64         = eujson_bind_func("eujson_get_uint64", {C_POINTER}, EU_C_UINT64),
	f_get_double         = eujson_bind_func("eujson_get_double", {C_POINTER}, C_DOUBLE),
	f_get_num            = eujson_bind_func("eujson_get_num", {C_POINTER}, C_DOUBLE),
	f_get_str            = eujson_bind_func("eujson_get_str", {C_POINTER}, C_POINTER),
	f_get_str_len        = eujson_bind_func("eujson_get_str_len", {C_POINTER}, EU_C_SIZE_T),
	f_get_raw            = eujson_bind_func("eujson_get_raw", {C_POINTER}, C_POINTER),
	f_get_raw_len        = eujson_bind_func("eujson_get_raw_len", {C_POINTER}, EU_C_SIZE_T),

	f_len                = eujson_bind_func("eujson_len", {C_POINTER}, EU_C_SIZE_T),
	f_arr_get            = eujson_bind_func("eujson_arr_get", {C_POINTER, EU_C_SIZE_T}, C_POINTER),
	f_obj_getn           = eujson_bind_func("eujson_obj_getn", {C_POINTER, C_POINTER, EU_C_SIZE_T}, C_POINTER),
	f_ptr_getn           = eujson_bind_func("eujson_ptr_getn", {C_POINTER, C_POINTER, EU_C_SIZE_T}, C_POINTER),

	f_iter_new           = eujson_bind_func("eujson_iter_new", {C_POINTER}, C_POINTER),
	f_iter_next          = eujson_bind_func("eujson_iter_next", {C_POINTER}, C_POINTER),
	f_iter_key           = eujson_bind_func("eujson_iter_key", {C_POINTER}, C_POINTER),
	f_iter_key_len       = eujson_bind_func("eujson_iter_key_len", {C_POINTER}, EU_C_SIZE_T),
	p_iter_free          = eujson_bind_proc("eujson_iter_free", {C_POINTER}),

	f_mut_new_doc        = eujson_bind_func("eujson_mut_new_doc", {}, C_POINTER),
	f_mut_from_doc       = eujson_bind_func("eujson_mut_from_doc", {C_POINTER}, C_POINTER),
	p_mut_free           = eujson_bind_proc("eujson_mut_free", {C_POINTER}),
	f_mut_root           = eujson_bind_func("eujson_mut_root", {C_POINTER}, C_POINTER),
	p_mut_set_root       = eujson_bind_proc("eujson_mut_set_root", {C_POINTER, C_POINTER}),

	f_mut_obj            = eujson_bind_func("eujson_mut_obj", {C_POINTER}, C_POINTER),
	f_mut_arr            = eujson_bind_func("eujson_mut_arr", {C_POINTER}, C_POINTER),
	f_mut_null           = eujson_bind_func("eujson_mut_null", {C_POINTER}, C_POINTER),
	f_mut_bool           = eujson_bind_func("eujson_mut_bool", {C_POINTER, C_INT}, C_POINTER),
	f_mut_int64          = eujson_bind_func("eujson_mut_int64", {C_POINTER, C_LONGLONG}, C_POINTER),
	f_mut_uint64         = eujson_bind_func("eujson_mut_uint64", {C_POINTER, EU_C_UINT64}, C_POINTER),
	f_mut_double         = eujson_bind_func("eujson_mut_double", {C_POINTER, C_DOUBLE}, C_POINTER),
	f_mut_str            = eujson_bind_func("eujson_mut_str", {C_POINTER, C_POINTER, EU_C_SIZE_T}, C_POINTER),

	f_mut_obj_add_val    = eujson_bind_func("eujson_mut_obj_add_val", {C_POINTER, C_POINTER, C_POINTER, EU_C_SIZE_T, C_POINTER}, C_INT),
	f_mut_obj_add_null   = eujson_bind_func("eujson_mut_obj_add_null", {C_POINTER, C_POINTER, C_POINTER, EU_C_SIZE_T}, C_INT),
	f_mut_obj_add_bool   = eujson_bind_func("eujson_mut_obj_add_bool", {C_POINTER, C_POINTER, C_POINTER, EU_C_SIZE_T, C_INT}, C_INT),
	f_mut_obj_add_int64  = eujson_bind_func("eujson_mut_obj_add_int64", {C_POINTER, C_POINTER, C_POINTER, EU_C_SIZE_T, C_LONGLONG}, C_INT),
	f_mut_obj_add_uint64 = eujson_bind_func("eujson_mut_obj_add_uint64", {C_POINTER, C_POINTER, C_POINTER, EU_C_SIZE_T, EU_C_UINT64}, C_INT),
	f_mut_obj_add_double = eujson_bind_func("eujson_mut_obj_add_double", {C_POINTER, C_POINTER, C_POINTER, EU_C_SIZE_T, C_DOUBLE}, C_INT),
	f_mut_obj_add_str    = eujson_bind_func("eujson_mut_obj_add_str", {C_POINTER, C_POINTER, C_POINTER, EU_C_SIZE_T, C_POINTER, EU_C_SIZE_T}, C_INT),

	f_mut_arr_append_val    = eujson_bind_func("eujson_mut_arr_append_val", {C_POINTER, C_POINTER}, C_INT),
	f_mut_arr_append_null   = eujson_bind_func("eujson_mut_arr_append_null", {C_POINTER, C_POINTER}, C_INT),
	f_mut_arr_append_bool   = eujson_bind_func("eujson_mut_arr_append_bool", {C_POINTER, C_POINTER, C_INT}, C_INT),
	f_mut_arr_append_int64  = eujson_bind_func("eujson_mut_arr_append_int64", {C_POINTER, C_POINTER, C_LONGLONG}, C_INT),
	f_mut_arr_append_uint64 = eujson_bind_func("eujson_mut_arr_append_uint64", {C_POINTER, C_POINTER, EU_C_UINT64}, C_INT),
	f_mut_arr_append_double = eujson_bind_func("eujson_mut_arr_append_double", {C_POINTER, C_POINTER, C_DOUBLE}, C_INT),
	f_mut_arr_append_str    = eujson_bind_func("eujson_mut_arr_append_str", {C_POINTER, C_POINTER, C_POINTER, EU_C_SIZE_T}, C_INT),

	f_write              = eujson_bind_func("eujson_write", {C_POINTER, C_UINT, C_POINTER}, C_POINTER),
	f_val_write          = eujson_bind_func("eujson_val_write", {C_POINTER, C_UINT, C_POINTER}, C_POINTER),
	f_mut_write          = eujson_bind_func("eujson_mut_write", {C_POINTER, C_UINT, C_POINTER}, C_POINTER),
	p_str_free           = eujson_bind_proc("eujson_str_free", {C_POINTER}),

	f_merge_patch        = eujson_bind_func("eujson_merge_patch", {C_POINTER, C_POINTER}, C_POINTER),
	f_patch              = eujson_bind_func("eujson_patch", {C_POINTER, C_POINTER}, C_POINTER)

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
public function json_version()
	return peek_string(c_func(f_version, {}))
end function

public function json_yyjson_version()
	return peek_string(c_func(f_yyjson_version, {}))
end function

public function json_reader_depth_limit()
	return c_func(f_reader_depth_limit, {})
end function

public function json_writer_depth_limit()
	return c_func(f_writer_depth_limit, {})
end function

public procedure json_clear_error()
	c_proc(p_clear_error, {})
end procedure

-- Returns {code, msg, line, col} for the calling thread.
-- code = 0 when there is no error.
constant EUJSON_ERR_BUF_LEN = 256

public function json_last_error()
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
public function json_parse(sequence text, atom flags = 0)
	atom p = alloc_bytes(text)
	atom doc = c_func(f_parse, {p, length(text), flags})
	free(p)
	return doc
end function

public function json_parse_file(sequence path, atom flags = 0)
	atom p = alloc_bytes(path)
	atom doc = c_func(f_parse_file, {p, flags})
	free(p)
	return doc
end function

public procedure json_free(atom doc)
	if doc != 0 then
		c_proc(p_free, {doc})
	end if
end procedure

public function json_root(atom doc)
	if doc = 0 then
		return 0
	end if
	return c_func(f_root, {doc})
end function

public function json_read_size(atom doc)
	if doc = 0 then
		return 0
	end if
	return c_func(f_read_size, {doc})
end function

-- Type inspection
public function json_type(atom val)      return c_func(f_type, {val}) end function
public function json_is_null(atom val)   return c_func(f_is_null, {val}) end function
public function json_is_bool(atom val)   return c_func(f_is_bool, {val}) end function
public function json_is_true(atom val)   return c_func(f_is_true, {val}) end function
public function json_is_false(atom val)  return c_func(f_is_false, {val}) end function
public function json_is_int(atom val)    return c_func(f_is_int, {val}) end function
public function json_is_sint(atom val)   return c_func(f_is_sint, {val}) end function
public function json_is_uint(atom val)   return c_func(f_is_uint, {val}) end function
public function json_is_real(atom val)   return c_func(f_is_real, {val}) end function
public function json_is_num(atom val)    return c_func(f_is_num, {val}) end function
public function json_is_str(atom val)    return c_func(f_is_str, {val}) end function
public function json_is_arr(atom val)    return c_func(f_is_arr, {val}) end function
public function json_is_obj(atom val)    return c_func(f_is_obj, {val}) end function
public function json_is_raw(atom val)    return c_func(f_is_raw, {val}) end function

-- Value accessors
public function json_val_bool(atom val)   return c_func(f_get_bool, {val}) end function
public function json_val_int(atom val)    return c_func(f_get_int64, {val}) end function
public function json_val_uint(atom val)   return c_func(f_get_uint64, {val}) end function
public function json_val_double(atom val) return c_func(f_get_double, {val}) end function
public function json_val_num(atom val)    return c_func(f_get_num, {val}) end function

public function json_val_str(atom val)
	atom p = c_func(f_get_str, {val})
	if p = 0 then
		return ""
	end if
	return peek_bytes(p, c_func(f_get_str_len, {val}))
end function

public function json_val_raw(atom val)
	atom p = c_func(f_get_raw, {val})
	if p = 0 then
		return ""
	end if
	return peek_bytes(p, c_func(f_get_raw_len, {val}))
end function

-- Container accessors
public function json_len(atom val)
	return c_func(f_len, {val})
end function

-- 0-based index (matching JSON Pointer and C API)
public function json_arr_get(atom arr, atom idx)
	return c_func(f_arr_get, {arr, idx})
end function

public function json_obj_get(atom obj, sequence key)
	atom kp = alloc_bytes(key)
	atom v = c_func(f_obj_getn, {obj, kp, length(key)})
	free(kp)
	return v
end function

public function json_ptr_get(atom root, sequence pointer)
	atom pp = alloc_bytes(pointer)
	atom v = c_func(f_ptr_getn, {root, pp, length(pointer)})
	free(pp)
	return v
end function

-- O(n) iterator API
public function json_iter_new(atom container)
	return c_func(f_iter_new, {container})
end function

public function json_iter_next(atom iter)
	return c_func(f_iter_next, {iter})
end function

public function json_iter_key(atom iter)
	atom p = c_func(f_iter_key, {iter})
	if p = 0 then
		return ""
	end if
	return peek_bytes(p, c_func(f_iter_key_len, {iter}))
end function

public procedure json_iter_free(atom iter)
	if iter != 0 then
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
public function json_mut_new_doc()
	return c_func(f_mut_new_doc, {})
end function

public function json_mut_from_doc(atom doc)
	return c_func(f_mut_from_doc, {doc})
end function

public procedure json_mut_free(atom mdoc)
	if mdoc != 0 then
		c_proc(p_mut_free, {mdoc})
	end if
end procedure

public function json_mut_root(atom mdoc)
	return c_func(f_mut_root, {mdoc})
end function

public procedure json_mut_set_root(atom mdoc, atom root)
	c_proc(p_mut_set_root, {mdoc, root})
end procedure

public function json_mut_obj(atom mdoc)  return c_func(f_mut_obj, {mdoc}) end function
public function json_mut_arr(atom mdoc)  return c_func(f_mut_arr, {mdoc}) end function
public function json_mut_null(atom mdoc) return c_func(f_mut_null, {mdoc}) end function
public function json_mut_bool(atom mdoc, integer val) return c_func(f_mut_bool, {mdoc, val}) end function
public function json_mut_int(atom mdoc, atom val)     return c_func(f_mut_int64, {mdoc, val}) end function
public function json_mut_uint(atom mdoc, atom val)    return c_func(f_mut_uint64, {mdoc, val}) end function
public function json_mut_num(atom mdoc, atom val)     return c_func(f_mut_double, {mdoc, val}) end function

public function json_mut_str(atom mdoc, sequence s)
	atom p = alloc_bytes(s)
	atom v = c_func(f_mut_str, {mdoc, p, length(s)})
	free(p)
	return v
end function

public function json_mut_obj_add_val(atom mdoc, atom obj, sequence key, atom val)
	atom kp = alloc_bytes(key)
	integer ok = c_func(f_mut_obj_add_val, {mdoc, obj, kp, length(key), val})
	free(kp)
	return ok
end function

public function json_mut_obj_add_null(atom mdoc, atom obj, sequence key)
	atom kp = alloc_bytes(key)
	integer ok = c_func(f_mut_obj_add_null, {mdoc, obj, kp, length(key)})
	free(kp)
	return ok
end function

public function json_mut_obj_add_bool(atom mdoc, atom obj, sequence key, integer val)
	atom kp = alloc_bytes(key)
	integer ok = c_func(f_mut_obj_add_bool, {mdoc, obj, kp, length(key), val})
	free(kp)
	return ok
end function

public function json_mut_obj_add_int(atom mdoc, atom obj, sequence key, atom val)
	atom kp = alloc_bytes(key)
	integer ok = c_func(f_mut_obj_add_int64, {mdoc, obj, kp, length(key), val})
	free(kp)
	return ok
end function

public function json_mut_obj_add_uint(atom mdoc, atom obj, sequence key, atom val)
	atom kp = alloc_bytes(key)
	integer ok = c_func(f_mut_obj_add_uint64, {mdoc, obj, kp, length(key), val})
	free(kp)
	return ok
end function

public function json_mut_obj_add_num(atom mdoc, atom obj, sequence key, atom val)
	atom kp = alloc_bytes(key)
	integer ok = c_func(f_mut_obj_add_double, {mdoc, obj, kp, length(key), val})
	free(kp)
	return ok
end function

public function json_mut_obj_add_str(atom mdoc, atom obj, sequence key, sequence val)
	atom kp = alloc_bytes(key)
	atom vp = alloc_bytes(val)
	integer ok = c_func(f_mut_obj_add_str, {mdoc, obj, kp, length(key), vp, length(val)})
	free(kp)
	free(vp)
	return ok
end function

public function json_mut_arr_append_val(atom arr, atom val)
	return c_func(f_mut_arr_append_val, {arr, val})
end function

public function json_mut_arr_append_null(atom mdoc, atom arr)
	return c_func(f_mut_arr_append_null, {mdoc, arr})
end function

public function json_mut_arr_append_bool(atom mdoc, atom arr, integer val)
	return c_func(f_mut_arr_append_bool, {mdoc, arr, val})
end function

public function json_mut_arr_append_int(atom mdoc, atom arr, atom val)
	return c_func(f_mut_arr_append_int64, {mdoc, arr, val})
end function

public function json_mut_arr_append_uint(atom mdoc, atom arr, atom val)
	return c_func(f_mut_arr_append_uint64, {mdoc, arr, val})
end function

public function json_mut_arr_append_num(atom mdoc, atom arr, atom val)
	return c_func(f_mut_arr_append_double, {mdoc, arr, val})
end function

public function json_mut_arr_append_str(atom mdoc, atom arr, sequence val)
	atom vp = alloc_bytes(val)
	integer ok = c_func(f_mut_arr_append_str, {mdoc, arr, vp, length(val)})
	free(vp)
	return ok
end function

-- --------------------------------------------------------------------------
-- Serialization & Patching
-- --------------------------------------------------------------------------
public function json_stringify(atom doc, atom flags = 0)
	if doc = 0 then
		return ""
	end if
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

public function json_val_stringify(atom val, atom flags = 0)
	if val = 0 then
		return ""
	end if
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

public function json_mut_stringify(atom mdoc, atom flags = 0)
	if mdoc = 0 then
		return ""
	end if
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

public function json_merge_patch(atom orig_doc, atom patch_doc)
	return c_func(f_merge_patch, {orig_doc, patch_doc})
end function

public function json_patch(atom orig_doc, atom patch_doc)
	return c_func(f_patch, {orig_doc, patch_doc})
end function
