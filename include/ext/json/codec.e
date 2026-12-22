--**
-- **Layer 1 (Simple) & Layer 2 (Strict Typed) JSON Codec** (`namespace json_codec`).
--
-- - **Layer 1 — Simple ("Euphoria style"):**
--   `json_decode()` maps JSON objects to `std/map.e` (`map:get`, `map:nested_get`),
--   arrays to plain sequences, booleans to `1`/`0`, and `null` to `JSON_NULL`
--   (checked via `is_json_null()`). Pair with `json_get()` for direct RFC 6901
--   lookups, `json_encode()` for plain sequences/scalars/typed nodes, and
--   `json_encode_map()` for flat `std/map.e` objects.
-- - **Layer 2 — Strict Typed (lossless & thread-safe):**
--   `json_decode_typed()` and `json_encode_typed()` use pure Euphoria sequences
--   with non-colliding sentinels (`JSON_NULL`, `JSON_TRUE`, `JSON_FALSE`,
--   `JSON_OBJECT`, `JSON_ARRAY`). They distinguish `""`, `[]`, `{}`, control bytes,
--   embedded `\0`, booleans, and `null` with 100% lossless round-tripping and can
--   safely cross thread boundaries or enter `shared_freeze()`.
--
-- **Important `std/map.e` caveats:**
-- `std/map.e` handles are positive integers (`1, 2, 3, ...`) stored in
-- thread-local `eumem:ram_space`. Do **not** pass them across threads and do
-- **not** rely on recursive `map:map()` detection over integer values (the
-- number `1` collides with the first allocated map handle).

namespace json_codec

include std/map.e
include ext/json/doc.e

-- Non-colliding sentinels and tags for strict round-trip & null distinction.
public constant
	-- Sentinel representing JSON `null` in both Layer 1 and Layer 2 (always test with `is_json_null(x)`).
	JSON_NULL   = {-91234567, 0},
	-- Sentinel representing JSON `true` in strict typed mode (`json_decode_typed()`).
	JSON_TRUE   = {-91234567, 1},
	-- Sentinel representing JSON `false` in strict typed mode (`json_decode_typed()`).
	JSON_FALSE  = {-91234567, 2},
	-- Tag for strict typed object nodes: `{JSON_OBJECT, {{key, val}, ...}}`.
	JSON_OBJECT = -91234568,
	-- Tag for strict typed array nodes: `{JSON_ARRAY, {elem1, elem2, ...}}`.
	JSON_ARRAY  = -91234569

--**
-- Return `1` if `x` is the `JSON_NULL` sentinel, else `0`.
--
-- Parameters:
-- - `x`: any Euphoria object (safe on empty sequences, 1-byte sequences, strings like `"null"`, `0`, and atoms).
--
-- Returns:
-- `1` if `x` equals `JSON_NULL`, otherwise `0`.
public function is_json_null(object x)
	if sequence(x) and equal(x, JSON_NULL) then
		return 1
	end if
	return 0
end function

--**
-- Return `1` if `x` is either `JSON_TRUE` or `JSON_FALSE`, else `0`.
--
-- Parameters:
-- - `x`: any Euphoria object (safe on atoms and short sequences).
--
-- Returns:
-- `1` if `x` is a strict typed boolean sentinel, otherwise `0`.
public function is_json_bool(object x)
	if sequence(x) and (equal(x, JSON_TRUE) or equal(x, JSON_FALSE)) then
		return 1
	end if
	return 0
end function

--**
-- Return `1` if `x` is a strict typed JSON object node `{JSON_OBJECT, pairs}`, else `0`.
--
-- Parameters:
-- - `x`: any Euphoria object.
--
-- Returns:
-- `1` if `x` is a 2-element sequence starting with `JSON_OBJECT` and followed by a pairs sequence, otherwise `0`.
public function is_json_object(object x)
	if sequence(x) and length(x) = 2 and equal(x[1], JSON_OBJECT) and sequence(x[2]) then
		return 1
	end if
	return 0
end function

--**
-- Return `1` if `x` is a strict typed JSON array node `{JSON_ARRAY, items}`, else `0`.
--
-- Parameters:
-- - `x`: any Euphoria object.
--
-- Returns:
-- `1` if `x` is a 2-element sequence starting with `JSON_ARRAY` and followed by an items sequence, otherwise `0`.
public function is_json_array(object x)
	if sequence(x) and length(x) = 2 and equal(x[1], JSON_ARRAY) and sequence(x[2]) then
		return 1
	end if
	return 0
end function

function normalize_write_flags(atom pretty)
	if pretty = 0 then
		return EUJSON_WRITE_NOFLAG
	elsif pretty = 2 then
		return EUJSON_WRITE_PRETTY_TWO_SPACES
	elsif pretty = 1 or pretty = 4 then
		return EUJSON_WRITE_PRETTY
	end if
	return pretty
end function

-- --------------------------------------------------------------------------
-- Decoding (C yyjson_val -> Euphoria)
-- --------------------------------------------------------------------------

--**
-- Recursively decode an immutable value handle using **Layer 1** simple representation:
-- `std/map.e` for objects, plain sequences for arrays, UTF-8 strings, numbers,
-- `1`/`0` booleans, and `JSON_NULL`.
--
-- Parameters:
-- - `val`: immutable value handle (e.g. from `json_root()` or `json_ptr_get()`).
--
-- Returns:
-- Decoded Euphoria value, or `JSON_NULL` if `val` is `0` or JSON `null`.
--
-- Note: `std/map.e` handles live in thread-local `eumem:ram_space` and must not
-- be shared across threads. Use `json_decode_val_typed()` for cross-thread sharing.
public function json_decode_val(atom val)
	if val = 0 then
		return JSON_NULL
	end if
	integer t = json_type(val)
	switch t do
		case EUJSON_TYPE_NULL then
			return JSON_NULL
		case EUJSON_TYPE_BOOL then
			return json_val_bool(val)
		case EUJSON_TYPE_INT64 then
			return json_val_int(val)
		case EUJSON_TYPE_UINT64 then
			return json_val_uint(val)
		case EUJSON_TYPE_DOUBLE then
			return json_val_double(val)
		case EUJSON_TYPE_STR then
			return json_val_str(val)
		case EUJSON_TYPE_RAW then
			return json_val_raw(val)
		case EUJSON_TYPE_ARRAY then
			atom n = json_len(val)
			sequence res = repeat(0, n)
			atom it = json_iter_new(val)
			for i = 1 to n do
				atom elem = json_iter_next(it)
				if elem = 0 then
					res = res[1 .. i - 1]
					exit
				end if
				res[i] = json_decode_val(elem)
			end for
			json_iter_free(it)
			return res
		case EUJSON_TYPE_OBJECT then
			map:map m = map:new()
			atom it = json_iter_new(val)
			while 1 do
				atom elem = json_iter_next(it)
				if elem = 0 then
					exit
				end if
				sequence k = json_iter_key(it)
				map:put(m, k, json_decode_val(elem))
			end while
			json_iter_free(it)
			return m
		case else
			return JSON_NULL
	end switch
end function

--**
-- Decode a UTF-8 JSON (or JSON5) string into ergonomic **Layer 1** Euphoria values.
--
-- Objects become `std/map.e` maps (`map:get`, `map:nested_get`), arrays become plain
-- sequences, booleans become `1`/`0`, and `null` becomes `JSON_NULL`.
--
-- Parameters:
-- - `text`: UTF-8 JSON (or JSON5) input string.
-- - `flags`: optional `EUJSON_READ_*` bitmask (default `0`, strict RFC 8259).
--
-- Returns:
-- Decoded value, or `JSON_NULL` on parse error (check `json_last_error()` to
-- distinguish a syntax error from a valid JSON `null`).
--
-- Example:
-- ```euphoria
-- map:map cfg = json_decode(`{"host":"localhost","port":8080}`)
-- puts(1, map:get(cfg, "host") & "\n")
-- ```
public function json_decode(sequence text, atom flags = 0)
	atom doc = json_parse(text, flags)
	if doc = 0 then
		return JSON_NULL
	end if
	object res = json_decode_val(json_root(doc))
	json_free(doc)
	return res
end function

--**
-- Recursively decode an immutable value handle using strict, lossless, thread-safe
-- **Layer 2** representation (`{JSON_OBJECT, pairs}`, `{JSON_ARRAY, items}`,
-- `JSON_TRUE`, `JSON_FALSE`, `JSON_NULL`, atoms, and plain UTF-8 strings).
--
-- Parameters:
-- - `val`: immutable value handle (e.g. from `json_root()` or `json_ptr_get()`).
--
-- Returns:
-- Pure Euphoria typed value tree, or `JSON_NULL` if `val` is `0` or JSON `null`.
public function json_decode_val_typed(atom val)
	if val = 0 then
		return JSON_NULL
	end if
	integer t = json_type(val)
	switch t do
		case EUJSON_TYPE_NULL then
			return JSON_NULL
		case EUJSON_TYPE_BOOL then
			if json_val_bool(val) then
				return JSON_TRUE
			else
				return JSON_FALSE
			end if
		case EUJSON_TYPE_INT64 then
			return json_val_int(val)
		case EUJSON_TYPE_UINT64 then
			return json_val_uint(val)
		case EUJSON_TYPE_DOUBLE then
			return json_val_double(val)
		case EUJSON_TYPE_STR then
			return json_val_str(val)
		case EUJSON_TYPE_RAW then
			return json_val_raw(val)
		case EUJSON_TYPE_ARRAY then
			atom n = json_len(val)
			sequence items = repeat(0, n)
			atom it = json_iter_new(val)
			for i = 1 to n do
				atom elem = json_iter_next(it)
				if elem = 0 then
					items = items[1 .. i - 1]
					exit
				end if
				items[i] = json_decode_val_typed(elem)
			end for
			json_iter_free(it)
			return {JSON_ARRAY, items}
		case EUJSON_TYPE_OBJECT then
			atom n = json_len(val)
			sequence pairs = repeat(0, n)
			atom it = json_iter_new(val)
			for i = 1 to n do
				atom elem = json_iter_next(it)
				if elem = 0 then
					pairs = pairs[1 .. i - 1]
					exit
				end if
				pairs[i] = {json_iter_key(it), json_decode_val_typed(elem)}
			end for
			json_iter_free(it)
			return {JSON_OBJECT, pairs}
		case else
			return JSON_NULL
	end switch
end function

--**
-- Decode a UTF-8 JSON (or JSON5) string into strict typed pure Euphoria sequences
-- suitable for lossless round-tripping and cross-thread sharing (`shared_freeze()`).
--
-- Parameters:
-- - `text`: UTF-8 JSON (or JSON5) input string.
-- - `flags`: optional `EUJSON_READ_*` bitmask (default `0`).
--
-- Returns:
-- Typed value tree, or `JSON_NULL` on parse error (check `json_last_error()`).
--
-- Example:
-- ```euphoria
-- object tree = json_decode_typed(`{"empty":"","arr":[],"nul":"a\u0000b"}`)
-- sequence out = json_encode_typed(tree)
-- ```
public function json_decode_typed(sequence text, atom flags = 0)
	atom doc = json_parse(text, flags)
	if doc = 0 then
		return JSON_NULL
	end if
	object res = json_decode_val_typed(json_root(doc))
	json_free(doc)
	return res
end function

--**
-- Resolve an RFC 6901 JSON Pointer on either raw JSON text or a document handle
-- and decode the matched value using simple **Layer 1** decoding.
--
-- Parameters:
-- - `text_or_doc`: UTF-8 JSON string or document handle from `json_parse()`.
-- - `pointer`: JSON Pointer path, e.g. `"/users/0/name"` (use `~0` for `~`, `~1` for `/`).
-- - `default`: returned when parsing fails or `pointer` does not exist (default `JSON_NULL`).
-- - `flags`: optional `EUJSON_READ_*` bitmask when passing raw text (default `0`).
--
-- Returns:
-- Decoded value at `pointer`, or `default` if absent.
--
-- Example:
-- ```euphoria
-- sequence name = json_get(`{"users":[{"name":"Alice"}]}`, "/users/0/name", "anon")
-- ```
public function json_get(object text_or_doc, sequence pointer, object default = JSON_NULL, atom flags = 0)
	atom doc = 0
	integer owns = 0
	if sequence(text_or_doc) then
		doc = json_parse(text_or_doc, flags)
		owns = 1
	else
		doc = text_or_doc
	end if
	if doc = 0 then
		return default
	end if
	atom v = json_ptr_get(json_root(doc), pointer)
	object res = default
	if v != 0 then
		res = json_decode_val(v)
	end if
	if owns then
		json_free(doc)
	end if
	return res
end function

-- --------------------------------------------------------------------------
-- Encoding (Euphoria -> C mutable doc -> JSON string)
-- --------------------------------------------------------------------------
function is_likely_str(sequence s)
	integer n = length(s)
	if n = 0 then
		return 0 -- In Layer 1 json_encode(), bare {} encodes as []
	end if
	for i = 1 to n do
		object ch = s[i]
		if not integer(ch) or ch < 0 or ch > 255 then
			return 0
		end if
		if (ch >= 1 and ch <= 8) or ch = 11 or ch = 12 or (ch >= 14 and ch <= 31) then
			return 0
		end if
	end for
	return 1
end function

function build_mut_val(atom mdoc, object val, integer strict_typed)
	if is_json_null(val) then
		return json_mut_null(mdoc)
	elsif equal(val, JSON_TRUE) then
		return json_mut_bool(mdoc, 1)
	elsif equal(val, JSON_FALSE) then
		return json_mut_bool(mdoc, 0)
	elsif atom(val) then
		if integer(val) then
			return json_mut_int(mdoc, val)
		else
			return json_mut_num(mdoc, val)
		end if
	elsif is_json_object(val) then
		atom obj = json_mut_obj(mdoc)
		sequence pairs = val[2]
		for i = 1 to length(pairs) do
			sequence kv = pairs[i]
			atom mv = build_mut_val(mdoc, kv[2], strict_typed)
			{} = json_mut_obj_add_val(mdoc, obj, kv[1], mv)
		end for
		return obj
	elsif is_json_array(val) then
		atom arr = json_mut_arr(mdoc)
		sequence items = val[2]
		for i = 1 to length(items) do
			atom mv = build_mut_val(mdoc, items[i], strict_typed)
			{} = json_mut_arr_append_val(arr, mv)
		end for
		return arr
	elsif strict_typed then
		-- Strict typed mode: every bare sequence (including {} and control bytes) is a UTF-8 string.
		return json_mut_str(mdoc, val)
	elsif is_likely_str(val) then
		return json_mut_str(mdoc, val)
	else
		atom arr = json_mut_arr(mdoc)
		for i = 1 to length(val) do
			atom mv = build_mut_val(mdoc, val[i], 0)
			{} = json_mut_arr_append_val(arr, mv)
		end for
		return arr
	end if
end function

--**
-- Encode plain Euphoria values or typed JSON nodes to a UTF-8 JSON string (**Layer 1**).
--
-- Bare `{}` encodes as `[]`. Never calls `map:map()` recursively on integer atoms
-- (avoiding `std/map.e` handle collisions with `1, 2, 3, ...`). Use `json_encode_map()`
-- for flat maps or `json_encode_typed()` for nested strict round-trips.
--
-- Parameters:
-- - `val`: Euphoria value or typed node to serialize.
-- - `pretty`: `0` (compact), `2` (2-space indent), `1`/`4` (4-space indent), or raw `EUJSON_WRITE_*` flags.
--
-- Returns:
-- Serialized JSON string, or `""` on allocation/serialization error.
public function json_encode(object val, atom pretty = 0)
	atom mdoc = json_mut_new_doc()
	if mdoc = 0 then
		return ""
	end if
	atom root = build_mut_val(mdoc, val, 0)
	json_mut_set_root(mdoc, root)
	sequence res = json_mut_stringify(mdoc, normalize_write_flags(pretty))
	json_mut_free(mdoc)
	return res
end function

--**
-- Encode a flat `std/map.e` object safely without ambiguous recursive `map:map()` checks.
-- Values may be scalars, strings, arrays, `JSON_NULL`/`TRUE`/`FALSE`, or typed nodes.
--
-- Parameters:
-- - `m`: `std/map.e` map handle.
-- - `pretty`: `0` (compact), `2` (2-space indent), `1`/`4` (4-space indent), or raw `EUJSON_WRITE_*` flags.
--
-- Returns:
-- Serialized JSON object string, or `""` on allocation/serialization error.
public function json_encode_map(map:map m, atom pretty = 0)
	atom mdoc = json_mut_new_doc()
	if mdoc = 0 then
		return ""
	end if
	atom obj = json_mut_obj(mdoc)
	sequence pairs = map:pairs(m)
	for i = 1 to length(pairs) do
		sequence kv = pairs[i]
		atom mv = build_mut_val(mdoc, kv[2], 0)
		{} = json_mut_obj_add_val(mdoc, obj, kv[1], mv)
	end for
	json_mut_set_root(mdoc, obj)
	sequence res = json_mut_stringify(mdoc, normalize_write_flags(pretty))
	json_mut_free(mdoc)
	return res
end function

--**
-- Strictly encode a typed value tree produced by `json_decode_typed()` (**Layer 2**).
-- Every bare sequence (including `{}` and control bytes) is encoded as a UTF-8 string,
-- guaranteeing 100% lossless round-tripping.
--
-- Parameters:
-- - `val`: typed JSON value tree.
-- - `pretty`: `0` (compact), `2` (2-space indent), `1`/`4` (4-space indent), or raw `EUJSON_WRITE_*` flags.
--
-- Returns:
-- Serialized JSON string, or `""` on allocation/serialization error.
public function json_encode_typed(object val, atom pretty = 0)
	atom mdoc = json_mut_new_doc()
	if mdoc = 0 then
		return ""
	end if
	atom root = build_mut_val(mdoc, val, 1)
	json_mut_set_root(mdoc, root)
	sequence res = json_mut_stringify(mdoc, normalize_write_flags(pretty))
	json_mut_free(mdoc)
	return res
end function
