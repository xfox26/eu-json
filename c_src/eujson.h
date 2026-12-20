#ifndef EUJSON_H
#define EUJSON_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#if defined(_WIN32) || defined(__CYGWIN__)
#  if defined(EUJSON_EXPORTS)
#    define EUJSON_API __declspec(dllexport)
#  else
#    define EUJSON_API __declspec(dllimport)
#  endif
#elif defined(__GNUC__) && __GNUC__ >= 4
#  define EUJSON_API __attribute__((visibility("default")))
#else
#  define EUJSON_API
#endif

#define EUJSON_VERSION_STRING "0.1.1"

/* Opaque handle types (flat C ABI; no yyjson headers exposed). */
typedef struct yyjson_doc     eujson_doc;
typedef struct yyjson_val     eujson_val;
typedef struct yyjson_mut_doc eujson_mut_doc;
typedef struct yyjson_mut_val eujson_mut_val;
typedef struct eujson_iter    eujson_iter;

/* Value types returned by eujson_type(). */
enum {
    EUJSON_TYPE_NONE   = 0,
    EUJSON_TYPE_NULL   = 1,
    EUJSON_TYPE_BOOL   = 2,
    EUJSON_TYPE_INT64  = 3, /* Signed integer fitting in int64_t */
    EUJSON_TYPE_UINT64 = 4, /* Unsigned integer > INT64_MAX (up to UINT64_MAX) */
    EUJSON_TYPE_DOUBLE = 5,
    EUJSON_TYPE_STR    = 6,
    EUJSON_TYPE_ARRAY  = 7,
    EUJSON_TYPE_OBJECT = 8,
    EUJSON_TYPE_RAW    = 9
};

/* Read flags (aligned with yyjson 0.13.0; INSITU is ignored by eujson_parse). */
enum {
    EUJSON_READ_NOFLAG                = 0,
    EUJSON_READ_STOP_WHEN_DONE        = 1 << 1,
    EUJSON_READ_ALLOW_TRAILING_COMMAS = 1 << 2,
    EUJSON_READ_ALLOW_COMMENTS        = 1 << 3,
    EUJSON_READ_ALLOW_INF_AND_NAN     = 1 << 4,
    EUJSON_READ_NUMBER_AS_RAW         = 1 << 5,
    EUJSON_READ_ALLOW_INVALID_UNICODE = 1 << 6,
    EUJSON_READ_BIGNUM_AS_RAW         = 1 << 7,
    EUJSON_READ_ALLOW_BOM             = 1 << 8,
    EUJSON_READ_ALLOW_EXT_NUMBER      = 1 << 9,
    EUJSON_READ_ALLOW_EXT_ESCAPE      = 1 << 10,
    EUJSON_READ_ALLOW_EXT_WHITESPACE  = 1 << 11,
    EUJSON_READ_ALLOW_SINGLE_QUOTED   = 1 << 12,
    EUJSON_READ_ALLOW_UNQUOTED_KEY    = 1 << 13,
    EUJSON_READ_JSON5                 =
        (1 << 2)  | (1 << 3)  | (1 << 4)  |
        (1 << 9)  | (1 << 10) | (1 << 11) |
        (1 << 12) | (1 << 13)
};

/* Write flags (aligned with yyjson 0.13.0). */
enum {
    EUJSON_WRITE_NOFLAG                = 0,
    EUJSON_WRITE_PRETTY                = 1 << 0, /* 4-space indent */
    EUJSON_WRITE_ESCAPE_UNICODE        = 1 << 1,
    EUJSON_WRITE_ESCAPE_SLASHES        = 1 << 2,
    EUJSON_WRITE_ALLOW_INF_AND_NAN     = 1 << 3,
    EUJSON_WRITE_INF_AND_NAN_AS_NULL   = 1 << 4,
    EUJSON_WRITE_ALLOW_INVALID_UNICODE = 1 << 5,
    EUJSON_WRITE_PRETTY_TWO_SPACES     = 1 << 6, /* 2-space indent (overrides PRETTY) */
    EUJSON_WRITE_NEWLINE_AT_END        = 1 << 7,
    EUJSON_WRITE_LOWERCASE_HEX         = 1 << 8
};

/* --------------------------------------------------------------------------
 * Version & Build Info
 * -------------------------------------------------------------------------- */
EUJSON_API const char *eujson_version(void);
EUJSON_API const char *eujson_yyjson_version(void);
EUJSON_API int         eujson_reader_depth_limit(void);
EUJSON_API int         eujson_writer_depth_limit(void);

/* --------------------------------------------------------------------------
 * Thread-Local Error Reporting
 * -------------------------------------------------------------------------- */
/* Returns last error code for the calling thread (0 = success).
   Copies up to buf_len-1 bytes + NUL into err_buf when non-NULL and buf_len > 0.
   Writes 1-based line and column to out_line/out_col when non-NULL (0 if N/A). */
EUJSON_API int  eujson_last_error(char *err_buf, size_t buf_len,
                                  size_t *out_line, size_t *out_col);
EUJSON_API void eujson_clear_error(void);

/* --------------------------------------------------------------------------
 * Reading / Immutable Document API
 * -------------------------------------------------------------------------- */
EUJSON_API eujson_doc       *eujson_parse(const char *str, size_t len, uint32_t flags);
EUJSON_API eujson_doc       *eujson_parse_file(const char *path, uint32_t flags);
EUJSON_API void              eujson_free(eujson_doc *doc);
EUJSON_API const eujson_val *eujson_root(const eujson_doc *doc);
/* Returns byte offset consumed when parsing (useful with EUJSON_READ_STOP_WHEN_DONE). */
EUJSON_API size_t            eujson_read_size(const eujson_doc *doc);

/* Type inspection */
EUJSON_API int eujson_type(const eujson_val *val);
EUJSON_API int eujson_is_null(const eujson_val *val);
EUJSON_API int eujson_is_bool(const eujson_val *val);
EUJSON_API int eujson_is_true(const eujson_val *val);
EUJSON_API int eujson_is_false(const eujson_val *val);
EUJSON_API int eujson_is_int(const eujson_val *val);
EUJSON_API int eujson_is_sint(const eujson_val *val);
EUJSON_API int eujson_is_uint(const eujson_val *val);
EUJSON_API int eujson_is_real(const eujson_val *val);
EUJSON_API int eujson_is_num(const eujson_val *val);
EUJSON_API int eujson_is_str(const eujson_val *val);
EUJSON_API int eujson_is_arr(const eujson_val *val);
EUJSON_API int eujson_is_obj(const eujson_val *val);
EUJSON_API int eujson_is_raw(const eujson_val *val);

/* Value accessors (safe on NULL / mismatched type) */
EUJSON_API int         eujson_get_bool(const eujson_val *val);
EUJSON_API int64_t     eujson_get_int64(const eujson_val *val);
EUJSON_API uint64_t    eujson_get_uint64(const eujson_val *val);
EUJSON_API double      eujson_get_double(const eujson_val *val);
EUJSON_API double      eujson_get_num(const eujson_val *val);
/* Returns pointer to UTF-8 string bytes (may contain embedded NULs); use eujson_get_str_len(). */
EUJSON_API const char *eujson_get_str(const eujson_val *val);
EUJSON_API size_t      eujson_get_str_len(const eujson_val *val);
EUJSON_API const char *eujson_get_raw(const eujson_val *val);
EUJSON_API size_t      eujson_get_raw_len(const eujson_val *val);

/* Container navigation */
EUJSON_API size_t            eujson_len(const eujson_val *val);
EUJSON_API const eujson_val *eujson_arr_get(const eujson_val *arr, size_t idx);
EUJSON_API const eujson_val *eujson_obj_get(const eujson_val *obj, const char *key);
EUJSON_API const eujson_val *eujson_obj_getn(const eujson_val *obj,
                                             const char *key, size_t key_len);

/* JSON Pointer (RFC 6901) */
EUJSON_API const eujson_val *eujson_ptr_get(const eujson_val *root, const char *ptr);
EUJSON_API const eujson_val *eujson_ptr_getn(const eujson_val *root,
                                             const char *ptr, size_t ptr_len);
/* Convenience typed JSON Pointer helpers: return 1 on match, 0 otherwise. */
EUJSON_API int eujson_ptr_get_bool(const eujson_val *root, const char *ptr, int *out);
EUJSON_API int eujson_ptr_get_int64(const eujson_val *root, const char *ptr, int64_t *out);
EUJSON_API int eujson_ptr_get_uint64(const eujson_val *root, const char *ptr, uint64_t *out);
EUJSON_API int eujson_ptr_get_double(const eujson_val *root, const char *ptr, double *out);
EUJSON_API int eujson_ptr_get_str(const eujson_val *root, const char *ptr,
                                  const char **out_str, size_t *out_len);

/* Lightweight O(n) iterator for both arrays and objects */
EUJSON_API eujson_iter      *eujson_iter_new(const eujson_val *container);
EUJSON_API const eujson_val *eujson_iter_next(eujson_iter *iter);
EUJSON_API const char       *eujson_iter_key(const eujson_iter *iter);
EUJSON_API size_t            eujson_iter_key_len(const eujson_iter *iter);
EUJSON_API void              eujson_iter_free(eujson_iter *iter);

/* --------------------------------------------------------------------------
 * Mutable Builder API (all strings are copied into doc pool)
 * -------------------------------------------------------------------------- */
EUJSON_API eujson_mut_doc *eujson_mut_new_doc(void);
EUJSON_API eujson_mut_doc *eujson_mut_from_doc(const eujson_doc *doc);
EUJSON_API void            eujson_mut_free(eujson_mut_doc *doc);
EUJSON_API eujson_mut_val *eujson_mut_root(const eujson_mut_doc *doc);
EUJSON_API void            eujson_mut_set_root(eujson_mut_doc *doc, eujson_mut_val *root);

EUJSON_API eujson_mut_val *eujson_mut_obj(eujson_mut_doc *doc);
EUJSON_API eujson_mut_val *eujson_mut_arr(eujson_mut_doc *doc);
EUJSON_API eujson_mut_val *eujson_mut_null(eujson_mut_doc *doc);
EUJSON_API eujson_mut_val *eujson_mut_bool(eujson_mut_doc *doc, int val);
EUJSON_API eujson_mut_val *eujson_mut_int64(eujson_mut_doc *doc, int64_t val);
EUJSON_API eujson_mut_val *eujson_mut_uint64(eujson_mut_doc *doc, uint64_t val);
EUJSON_API eujson_mut_val *eujson_mut_double(eujson_mut_doc *doc, double val);
EUJSON_API eujson_mut_val *eujson_mut_str(eujson_mut_doc *doc,
                                          const char *str, size_t len);

/* Object builders: return 1 on success, 0 on failure. */
EUJSON_API int eujson_mut_obj_add_val(eujson_mut_doc *doc, eujson_mut_val *obj,
                                      const char *key, size_t key_len,
                                      eujson_mut_val *val);
EUJSON_API int eujson_mut_obj_add_null(eujson_mut_doc *doc, eujson_mut_val *obj,
                                       const char *key, size_t key_len);
EUJSON_API int eujson_mut_obj_add_bool(eujson_mut_doc *doc, eujson_mut_val *obj,
                                       const char *key, size_t key_len, int val);
EUJSON_API int eujson_mut_obj_add_int64(eujson_mut_doc *doc, eujson_mut_val *obj,
                                        const char *key, size_t key_len, int64_t val);
EUJSON_API int eujson_mut_obj_add_uint64(eujson_mut_doc *doc, eujson_mut_val *obj,
                                         const char *key, size_t key_len, uint64_t val);
EUJSON_API int eujson_mut_obj_add_double(eujson_mut_doc *doc, eujson_mut_val *obj,
                                         const char *key, size_t key_len, double val);
EUJSON_API int eujson_mut_obj_add_str(eujson_mut_doc *doc, eujson_mut_val *obj,
                                      const char *key, size_t key_len,
                                      const char *str, size_t str_len);

/* Array builders: return 1 on success, 0 on failure. */
EUJSON_API int eujson_mut_arr_append_val(eujson_mut_val *arr, eujson_mut_val *val);
EUJSON_API int eujson_mut_arr_append_null(eujson_mut_doc *doc, eujson_mut_val *arr);
EUJSON_API int eujson_mut_arr_append_bool(eujson_mut_doc *doc, eujson_mut_val *arr, int val);
EUJSON_API int eujson_mut_arr_append_int64(eujson_mut_doc *doc, eujson_mut_val *arr, int64_t val);
EUJSON_API int eujson_mut_arr_append_uint64(eujson_mut_doc *doc, eujson_mut_val *arr, uint64_t val);
EUJSON_API int eujson_mut_arr_append_double(eujson_mut_doc *doc, eujson_mut_val *arr, double val);
EUJSON_API int eujson_mut_arr_append_str(eujson_mut_doc *doc, eujson_mut_val *arr,
                                         const char *str, size_t str_len);

/* --------------------------------------------------------------------------
 * Serialization & Patching
 * -------------------------------------------------------------------------- */
/* Caller must release non-NULL return pointer via eujson_str_free(). */
EUJSON_API char *eujson_write(const eujson_doc *doc, uint32_t flags, size_t *out_len);
EUJSON_API char *eujson_val_write(const eujson_val *val, uint32_t flags, size_t *out_len);
EUJSON_API char *eujson_mut_write(const eujson_mut_doc *doc, uint32_t flags, size_t *out_len);
EUJSON_API void  eujson_str_free(char *str);

/* RFC 7386 JSON Merge Patch: returns a new mutable doc owned by caller. */
EUJSON_API eujson_mut_doc *eujson_merge_patch(const eujson_doc *orig_doc,
                                              const eujson_doc *patch_doc);

/* RFC 6902 JSON Patch: returns a new mutable doc owned by caller. */
EUJSON_API eujson_mut_doc *eujson_patch(const eujson_doc *orig_doc,
                                        const eujson_doc *patch_doc);

#ifdef __cplusplus
}
#endif

#endif /* EUJSON_H */
