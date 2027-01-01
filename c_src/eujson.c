#include "eujson.h"
#include "yyjson.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#if defined(_WIN32)
#  define WIN32_LEAN_AND_MEAN
#  include <windows.h>
#endif

#define EUJSON_ERR_BUF_SIZE 256

typedef struct eujson_err_state {
    int    code;
    size_t line;
    size_t col;
    char   msg[EUJSON_ERR_BUF_SIZE];
} eujson_err_state;

#if defined(_WIN32)
/* Use native Win32 TLS on Windows so MinGW posix builds (e.g. windows-latest)
   never pull libwinpthread-1.dll via emutls (see EINS-013). */
static DWORD     g_err_tls_index = TLS_OUT_OF_INDEXES;
static INIT_ONCE g_err_tls_once  = INIT_ONCE_STATIC_INIT;

static BOOL CALLBACK init_err_tls_cb(PINIT_ONCE once, PVOID param, PVOID *ctx) {
    (void)once;
    (void)param;
    (void)ctx;
    g_err_tls_index = TlsAlloc();
    return (g_err_tls_index != TLS_OUT_OF_INDEXES) ? TRUE : FALSE;
}

static eujson_err_state *get_err_state(int create) {
    eujson_err_state *st;
    if (!InitOnceExecuteOnce(&g_err_tls_once, init_err_tls_cb, NULL, NULL)) {
        return NULL;
    }
    if (g_err_tls_index == TLS_OUT_OF_INDEXES) {
        return NULL;
    }
    st = (eujson_err_state *)TlsGetValue(g_err_tls_index);
    if (st == NULL && create) {
        st = (eujson_err_state *)HeapAlloc(GetProcessHeap(), HEAP_ZERO_MEMORY, sizeof(*st));
        if (st != NULL) {
            if (!TlsSetValue(g_err_tls_index, st)) {
                HeapFree(GetProcessHeap(), 0, st);
                return NULL;
            }
        }
    }
    return st;
}

BOOL WINAPI DllMain(HINSTANCE hinst, DWORD reason, LPVOID reserved) {
    (void)hinst;
    if (reason == DLL_THREAD_DETACH) {
        if (g_err_tls_index != TLS_OUT_OF_INDEXES) {
            eujson_err_state *st = (eujson_err_state *)TlsGetValue(g_err_tls_index);
            if (st != NULL) {
                HeapFree(GetProcessHeap(), 0, st);
                TlsSetValue(g_err_tls_index, NULL);
            }
        }
    } else if (reason == DLL_PROCESS_DETACH && reserved == NULL) {
        if (g_err_tls_index != TLS_OUT_OF_INDEXES) {
            eujson_err_state *st = (eujson_err_state *)TlsGetValue(g_err_tls_index);
            if (st != NULL) {
                HeapFree(GetProcessHeap(), 0, st);
            }
            TlsFree(g_err_tls_index);
            g_err_tls_index = TLS_OUT_OF_INDEXES;
        }
    }
    return TRUE;
}

static void set_err(int code, size_t line, size_t col, const char *msg) {
    eujson_err_state *st = get_err_state(1);
    if (st == NULL) {
        return;
    }
    st->code = code;
    st->line = line;
    st->col  = col;
    if (msg != NULL) {
        size_t n = strlen(msg);
        if (n >= EUJSON_ERR_BUF_SIZE) {
            n = EUJSON_ERR_BUF_SIZE - 1;
        }
        memcpy(st->msg, msg, n);
        st->msg[n] = '\0';
    } else {
        st->msg[0] = '\0';
    }
}
#else
#  if defined(_MSC_VER)
#    define EUJSON_TLS __declspec(thread)
#  elif defined(__STDC_VERSION__) && __STDC_VERSION__ >= 201112L
#    define EUJSON_TLS _Thread_local
#  elif defined(__GNUC__) || defined(__clang__)
#    define EUJSON_TLS __thread
#  else
#    define EUJSON_TLS _Thread_local
#  endif

static EUJSON_TLS eujson_err_state g_err = {0, 0, 0, ""};

static eujson_err_state *get_err_state(int create) {
    (void)create;
    return &g_err;
}

static void set_err(int code, size_t line, size_t col, const char *msg) {
    g_err.code = code;
    g_err.line = line;
    g_err.col  = col;
    if (msg != NULL) {
        size_t n = strlen(msg);
        if (n >= EUJSON_ERR_BUF_SIZE) {
            n = EUJSON_ERR_BUF_SIZE - 1;
        }
        memcpy(g_err.msg, msg, n);
        g_err.msg[n] = '\0';
    } else {
        g_err.msg[0] = '\0';
    }
}
#endif

static void set_read_err(const char *buf, size_t len, const yyjson_read_err *err) {
    size_t line = 0, col = 0, chr = 0;
    if (buf != NULL && len > 0) {
        if (!yyjson_locate_pos(buf, len, err->pos, &line, &col, &chr)) {
            line = 0;
            col  = 0;
        }
    }
    set_err((int)err->code, line, col, err->msg);
}

static void set_write_err(const yyjson_write_err *err) {
    set_err((int)err->code, 0, 0, err->msg);
}

static void set_patch_err(const yyjson_patch_err *err) {
    set_err((int)err->code, 0, err->idx, err->msg);
}

/* --------------------------------------------------------------------------
 * Version & Build Info
 * -------------------------------------------------------------------------- */
const char *eujson_version(void) {
    return EUJSON_VERSION_STRING;
}

const char *eujson_yyjson_version(void) {
    return YYJSON_VERSION_STRING;
}

int eujson_reader_depth_limit(void) {
    return YYJSON_READER_DEPTH_LIMIT;
}

int eujson_writer_depth_limit(void) {
    return YYJSON_WRITER_DEPTH_LIMIT;
}

/* --------------------------------------------------------------------------
 * Thread-Local Error Reporting
 * -------------------------------------------------------------------------- */
void eujson_clear_error(void) {
    eujson_err_state *st = get_err_state(0);
    if (st == NULL) {
        return;
    }
    st->code   = 0;
    st->line   = 0;
    st->col    = 0;
    st->msg[0] = '\0';
}

int eujson_last_error(char *err_buf, size_t buf_len,
                      size_t *out_line, size_t *out_col) {
    eujson_err_state *st = get_err_state(0);
    if (st == NULL) {
        if (err_buf != NULL && buf_len > 0) {
            err_buf[0] = '\0';
        }
        if (out_line != NULL) {
            *out_line = 0;
        }
        if (out_col != NULL) {
            *out_col = 0;
        }
        return 0;
    }
    if (err_buf != NULL && buf_len > 0) {
        size_t n = strlen(st->msg);
        if (n >= buf_len) {
            n = buf_len - 1;
        }
        memcpy(err_buf, st->msg, n);
        err_buf[n] = '\0';
    }
    if (out_line != NULL) {
        *out_line = st->line;
    }
    if (out_col != NULL) {
        *out_col = st->col;
    }
    return st->code;
}

/* --------------------------------------------------------------------------
 * Reading / Immutable Document API
 * -------------------------------------------------------------------------- */
eujson_doc *eujson_parse(const char *str, size_t len, uint32_t flags) {
    yyjson_read_err err;
    uint32_t safe_flags;
    yyjson_doc *doc;

    eujson_clear_error();
    if (str == NULL) {
        set_err((int)YYJSON_READ_ERROR_INVALID_PARAMETER, 0, 0, "input buffer is NULL");
        return NULL;
    }

    /* Never allow INSITU on a const, unpadded caller buffer. */
    safe_flags = flags & ~((uint32_t)YYJSON_READ_INSITU);
    doc = yyjson_read_opts((char *)str, len, safe_flags, NULL, &err);
    if (doc == NULL) {
        set_read_err(str, len, &err);
    }
    return doc;
}

static char *read_file_bytes(const char *path, size_t *out_len) {
    FILE *fp = fopen(path, "rb");
    long sz;
    char *buf;
    size_t nread;

    if (fp == NULL) {
        return NULL;
    }
    if (fseek(fp, 0, SEEK_END) != 0) {
        fclose(fp);
        return NULL;
    }
    sz = ftell(fp);
    if (sz < 0) {
        fclose(fp);
        return NULL;
    }
    if (fseek(fp, 0, SEEK_SET) != 0) {
        fclose(fp);
        return NULL;
    }
    buf = (char *)malloc((size_t)sz + 1);
    if (buf == NULL) {
        fclose(fp);
        return NULL;
    }
    nread = (sz > 0) ? fread(buf, 1, (size_t)sz, fp) : 0;
    if (ferror(fp)) {
        free(buf);
        fclose(fp);
        return NULL;
    }
    buf[nread] = '\0';
    fclose(fp);
    *out_len = nread;
    return buf;
}

eujson_doc *eujson_parse_file(const char *path, uint32_t flags) {
    yyjson_read_err err;
    uint32_t safe_flags;
    yyjson_doc *doc;

    eujson_clear_error();
    if (path == NULL) {
        set_err((int)YYJSON_READ_ERROR_INVALID_PARAMETER, 0, 0, "file path is NULL");
        return NULL;
    }

    safe_flags = flags & ~((uint32_t)YYJSON_READ_INSITU);
    doc = yyjson_read_file(path, safe_flags, NULL, &err);
    if (doc == NULL) {
        if (err.code == YYJSON_READ_ERROR_FILE_OPEN ||
            err.code == YYJSON_READ_ERROR_FILE_READ ||
            err.code == YYJSON_READ_ERROR_MEMORY_ALLOCATION ||
            err.code == YYJSON_READ_ERROR_INVALID_PARAMETER) {
            set_err((int)err.code, 0, 0, err.msg);
        } else {
            size_t flen = 0;
            char *fbuf = read_file_bytes(path, &flen);
            set_read_err(fbuf, flen, &err);
            free(fbuf);
        }
    }
    return doc;
}

void eujson_free(eujson_doc *doc) {
    yyjson_doc_free(doc);
}

const eujson_val *eujson_root(const eujson_doc *doc) {
    return doc ? yyjson_doc_get_root((yyjson_doc *)doc) : NULL;
}

size_t eujson_read_size(const eujson_doc *doc) {
    return doc ? yyjson_doc_get_read_size((yyjson_doc *)doc) : 0;
}

/* Type inspection */
int eujson_type(const eujson_val *val) {
    yyjson_type t;
    yyjson_subtype st;

    if (val == NULL) {
        return EUJSON_TYPE_NONE;
    }
    t = yyjson_get_type((yyjson_val *)val);
    switch (t) {
        case YYJSON_TYPE_NULL: return EUJSON_TYPE_NULL;
        case YYJSON_TYPE_BOOL: return EUJSON_TYPE_BOOL;
        case YYJSON_TYPE_NUM:
            st = yyjson_get_subtype((yyjson_val *)val);
            if (st == YYJSON_SUBTYPE_REAL) {
                return EUJSON_TYPE_DOUBLE;
            }
            if (st == YYJSON_SUBTYPE_UINT) {
                return (yyjson_get_uint((yyjson_val *)val) > (uint64_t)INT64_MAX)
                    ? EUJSON_TYPE_UINT64
                    : EUJSON_TYPE_INT64;
            }
            return EUJSON_TYPE_INT64;
        case YYJSON_TYPE_STR:  return EUJSON_TYPE_STR;
        case YYJSON_TYPE_ARR:  return EUJSON_TYPE_ARRAY;
        case YYJSON_TYPE_OBJ:  return EUJSON_TYPE_OBJECT;
        case YYJSON_TYPE_RAW:  return EUJSON_TYPE_RAW;
        default:               return EUJSON_TYPE_NONE;
    }
}

int eujson_is_null(const eujson_val *val)  { return yyjson_is_null((yyjson_val *)val) ? 1 : 0; }
int eujson_is_bool(const eujson_val *val)  { return yyjson_is_bool((yyjson_val *)val) ? 1 : 0; }
int eujson_is_true(const eujson_val *val)  { return yyjson_is_true((yyjson_val *)val) ? 1 : 0; }
int eujson_is_false(const eujson_val *val) { return yyjson_is_false((yyjson_val *)val) ? 1 : 0; }
int eujson_is_int(const eujson_val *val)   { return yyjson_is_int((yyjson_val *)val) ? 1 : 0; }
int eujson_is_sint(const eujson_val *val)  { return yyjson_is_sint((yyjson_val *)val) ? 1 : 0; }
int eujson_is_uint(const eujson_val *val)  { return yyjson_is_uint((yyjson_val *)val) ? 1 : 0; }
int eujson_is_real(const eujson_val *val)  { return yyjson_is_real((yyjson_val *)val) ? 1 : 0; }
int eujson_is_num(const eujson_val *val)   { return yyjson_is_num((yyjson_val *)val) ? 1 : 0; }
int eujson_is_str(const eujson_val *val)   { return yyjson_is_str((yyjson_val *)val) ? 1 : 0; }
int eujson_is_arr(const eujson_val *val)   { return yyjson_is_arr((yyjson_val *)val) ? 1 : 0; }
int eujson_is_obj(const eujson_val *val)   { return yyjson_is_obj((yyjson_val *)val) ? 1 : 0; }
int eujson_is_raw(const eujson_val *val)   { return yyjson_is_raw((yyjson_val *)val) ? 1 : 0; }

/* Value accessors */
int eujson_get_bool(const eujson_val *val) {
    return yyjson_get_bool((yyjson_val *)val) ? 1 : 0;
}

int64_t eujson_get_int64(const eujson_val *val) {
    return yyjson_get_sint((yyjson_val *)val);
}

uint64_t eujson_get_uint64(const eujson_val *val) {
    return yyjson_get_uint((yyjson_val *)val);
}

double eujson_get_double(const eujson_val *val) {
    return yyjson_get_real((yyjson_val *)val);
}

double eujson_get_num(const eujson_val *val) {
    return yyjson_get_num((yyjson_val *)val);
}

const char *eujson_get_str(const eujson_val *val) {
    return yyjson_get_str((yyjson_val *)val);
}

size_t eujson_get_str_len(const eujson_val *val) {
    return yyjson_get_len((yyjson_val *)val);
}

const char *eujson_get_raw(const eujson_val *val) {
    return yyjson_get_raw((yyjson_val *)val);
}

size_t eujson_get_raw_len(const eujson_val *val) {
    return yyjson_is_raw((yyjson_val *)val) ? yyjson_get_len((yyjson_val *)val) : 0;
}

/* Container navigation */
size_t eujson_len(const eujson_val *val) {
    return yyjson_get_len((yyjson_val *)val);
}

const eujson_val *eujson_arr_get(const eujson_val *arr, size_t idx) {
    return yyjson_arr_get((yyjson_val *)arr, idx);
}

const eujson_val *eujson_obj_get(const eujson_val *obj, const char *key) {
    return yyjson_obj_get((yyjson_val *)obj, key);
}

const eujson_val *eujson_obj_getn(const eujson_val *obj,
                                  const char *key, size_t key_len) {
    return yyjson_obj_getn((yyjson_val *)obj, key, key_len);
}

/* JSON Pointer (RFC 6901) */
const eujson_val *eujson_ptr_get(const eujson_val *root, const char *ptr) {
    return yyjson_ptr_get(root, ptr);
}

const eujson_val *eujson_ptr_getn(const eujson_val *root,
                                  const char *ptr, size_t ptr_len) {
    return yyjson_ptr_getn(root, ptr, ptr_len);
}

int eujson_ptr_get_bool(const eujson_val *root, const char *ptr, int *out) {
    const eujson_val *v = yyjson_ptr_get(root, ptr);
    if (!yyjson_is_bool((yyjson_val *)v)) {
        return 0;
    }
    if (out != NULL) {
        *out = yyjson_get_bool((yyjson_val *)v) ? 1 : 0;
    }
    return 1;
}

int eujson_ptr_get_int64(const eujson_val *root, const char *ptr, int64_t *out) {
    const eujson_val *v = yyjson_ptr_get(root, ptr);
    if (!yyjson_is_int((yyjson_val *)v)) {
        return 0;
    }
    if (yyjson_is_uint((yyjson_val *)v) &&
        yyjson_get_uint((yyjson_val *)v) > (uint64_t)INT64_MAX) {
        return 0;
    }
    if (out != NULL) {
        *out = yyjson_get_sint((yyjson_val *)v);
    }
    return 1;
}

int eujson_ptr_get_uint64(const eujson_val *root, const char *ptr, uint64_t *out) {
    const eujson_val *v = yyjson_ptr_get(root, ptr);
    if (!yyjson_is_uint((yyjson_val *)v)) {
        return 0;
    }
    if (out != NULL) {
        *out = yyjson_get_uint((yyjson_val *)v);
    }
    return 1;
}

int eujson_ptr_get_double(const eujson_val *root, const char *ptr, double *out) {
    const eujson_val *v = yyjson_ptr_get(root, ptr);
    if (!yyjson_is_num((yyjson_val *)v)) {
        return 0;
    }
    if (out != NULL) {
        *out = yyjson_get_num((yyjson_val *)v);
    }
    return 1;
}

int eujson_ptr_get_str(const eujson_val *root, const char *ptr,
                       const char **out_str, size_t *out_len) {
    const eujson_val *v = yyjson_ptr_get(root, ptr);
    if (!yyjson_is_str((yyjson_val *)v)) {
        return 0;
    }
    if (out_str != NULL) {
        *out_str = yyjson_get_str((yyjson_val *)v);
    }
    if (out_len != NULL) {
        *out_len = yyjson_get_len((yyjson_val *)v);
    }
    return 1;
}

/* Lightweight O(n) iterator */
struct eujson_iter {
    int is_obj;
    yyjson_val *cur_key;
    union {
        yyjson_arr_iter arr;
        yyjson_obj_iter obj;
    } u;
};

eujson_iter *eujson_iter_new(const eujson_val *container) {
    eujson_iter *it;
    if (container == NULL) {
        return NULL;
    }
    if (!yyjson_is_arr((yyjson_val *)container) &&
        !yyjson_is_obj((yyjson_val *)container)) {
        return NULL;
    }
    it = (eujson_iter *)calloc(1, sizeof(eujson_iter));
    if (it == NULL) {
        return NULL;
    }
    if (yyjson_is_obj((yyjson_val *)container)) {
        it->is_obj = 1;
        yyjson_obj_iter_init(container, &it->u.obj);
    } else {
        it->is_obj = 0;
        yyjson_arr_iter_init(container, &it->u.arr);
    }
    return it;
}

const eujson_val *eujson_iter_next(eujson_iter *iter) {
    if (iter == NULL) {
        return NULL;
    }
    if (iter->is_obj) {
        yyjson_val *key = yyjson_obj_iter_next(&iter->u.obj);
        if (key == NULL) {
            iter->cur_key = NULL;
            return NULL;
        }
        iter->cur_key = key;
        return yyjson_obj_iter_get_val(key);
    }
    iter->cur_key = NULL;
    return yyjson_arr_iter_next(&iter->u.arr);
}

const char *eujson_iter_key(const eujson_iter *iter) {
    if (iter == NULL || !iter->is_obj || iter->cur_key == NULL) {
        return NULL;
    }
    return yyjson_get_str(iter->cur_key);
}

size_t eujson_iter_key_len(const eujson_iter *iter) {
    if (iter == NULL || !iter->is_obj || iter->cur_key == NULL) {
        return 0;
    }
    return yyjson_get_len(iter->cur_key);
}

void eujson_iter_free(eujson_iter *iter) {
    free(iter);
}

/* --------------------------------------------------------------------------
 * Mutable Builder API
 * -------------------------------------------------------------------------- */
eujson_mut_doc *eujson_mut_new_doc(void) {
    return yyjson_mut_doc_new(NULL);
}

eujson_mut_doc *eujson_mut_from_doc(const eujson_doc *doc) {
    return doc ? yyjson_doc_mut_copy((yyjson_doc *)doc, NULL) : NULL;
}

void eujson_mut_free(eujson_mut_doc *doc) {
    yyjson_mut_doc_free(doc);
}

eujson_mut_val *eujson_mut_root(const eujson_mut_doc *doc) {
    return doc ? yyjson_mut_doc_get_root((yyjson_mut_doc *)doc) : NULL;
}

void eujson_mut_set_root(eujson_mut_doc *doc, eujson_mut_val *root) {
    yyjson_mut_doc_set_root(doc, root);
}

eujson_mut_val *eujson_mut_obj(eujson_mut_doc *doc) {
    return yyjson_mut_obj(doc);
}

eujson_mut_val *eujson_mut_arr(eujson_mut_doc *doc) {
    return yyjson_mut_arr(doc);
}

eujson_mut_val *eujson_mut_null(eujson_mut_doc *doc) {
    return yyjson_mut_null(doc);
}

eujson_mut_val *eujson_mut_bool(eujson_mut_doc *doc, int val) {
    return yyjson_mut_bool(doc, val != 0);
}

eujson_mut_val *eujson_mut_int64(eujson_mut_doc *doc, int64_t val) {
    return yyjson_mut_sint(doc, val);
}

eujson_mut_val *eujson_mut_uint64(eujson_mut_doc *doc, uint64_t val) {
    return yyjson_mut_uint(doc, val);
}

eujson_mut_val *eujson_mut_double(eujson_mut_doc *doc, double val) {
    return yyjson_mut_real(doc, val);
}

eujson_mut_val *eujson_mut_str(eujson_mut_doc *doc, const char *str, size_t len) {
    if (doc == NULL || (str == NULL && len > 0)) {
        return NULL;
    }
    return yyjson_mut_strncpy(doc, str ? str : "", len);
}

int eujson_mut_obj_add_val(eujson_mut_doc *doc, eujson_mut_val *obj,
                           const char *key, size_t key_len,
                           eujson_mut_val *val) {
    yyjson_mut_val *k;
    if (doc == NULL || obj == NULL || val == NULL || (key == NULL && key_len > 0)) {
        return 0;
    }
    k = yyjson_mut_strncpy(doc, key ? key : "", key_len);
    if (k == NULL) {
        return 0;
    }
    return yyjson_mut_obj_add(obj, k, val) ? 1 : 0;
}

int eujson_mut_obj_add_null(eujson_mut_doc *doc, eujson_mut_val *obj,
                            const char *key, size_t key_len) {
    return eujson_mut_obj_add_val(doc, obj, key, key_len, yyjson_mut_null(doc));
}

int eujson_mut_obj_add_bool(eujson_mut_doc *doc, eujson_mut_val *obj,
                            const char *key, size_t key_len, int val) {
    return eujson_mut_obj_add_val(doc, obj, key, key_len, yyjson_mut_bool(doc, val != 0));
}

int eujson_mut_obj_add_int64(eujson_mut_doc *doc, eujson_mut_val *obj,
                             const char *key, size_t key_len, int64_t val) {
    return eujson_mut_obj_add_val(doc, obj, key, key_len, yyjson_mut_sint(doc, val));
}

int eujson_mut_obj_add_uint64(eujson_mut_doc *doc, eujson_mut_val *obj,
                              const char *key, size_t key_len, uint64_t val) {
    return eujson_mut_obj_add_val(doc, obj, key, key_len, yyjson_mut_uint(doc, val));
}

int eujson_mut_obj_add_double(eujson_mut_doc *doc, eujson_mut_val *obj,
                              const char *key, size_t key_len, double val) {
    return eujson_mut_obj_add_val(doc, obj, key, key_len, yyjson_mut_real(doc, val));
}

int eujson_mut_obj_add_str(eujson_mut_doc *doc, eujson_mut_val *obj,
                           const char *key, size_t key_len,
                           const char *str, size_t str_len) {
    yyjson_mut_val *v;
    if (doc == NULL || (str == NULL && str_len > 0)) {
        return 0;
    }
    v = yyjson_mut_strncpy(doc, str ? str : "", str_len);
    return eujson_mut_obj_add_val(doc, obj, key, key_len, v);
}

int eujson_mut_arr_append_val(eujson_mut_val *arr, eujson_mut_val *val) {
    return yyjson_mut_arr_append(arr, val) ? 1 : 0;
}

int eujson_mut_arr_append_null(eujson_mut_doc *doc, eujson_mut_val *arr) {
    return yyjson_mut_arr_append(arr, yyjson_mut_null(doc)) ? 1 : 0;
}

int eujson_mut_arr_append_bool(eujson_mut_doc *doc, eujson_mut_val *arr, int val) {
    return yyjson_mut_arr_append(arr, yyjson_mut_bool(doc, val != 0)) ? 1 : 0;
}

int eujson_mut_arr_append_int64(eujson_mut_doc *doc, eujson_mut_val *arr, int64_t val) {
    return yyjson_mut_arr_append(arr, yyjson_mut_sint(doc, val)) ? 1 : 0;
}

int eujson_mut_arr_append_uint64(eujson_mut_doc *doc, eujson_mut_val *arr, uint64_t val) {
    return yyjson_mut_arr_append(arr, yyjson_mut_uint(doc, val)) ? 1 : 0;
}

int eujson_mut_arr_append_double(eujson_mut_doc *doc, eujson_mut_val *arr, double val) {
    return yyjson_mut_arr_append(arr, yyjson_mut_real(doc, val)) ? 1 : 0;
}

int eujson_mut_arr_append_str(eujson_mut_doc *doc, eujson_mut_val *arr,
                              const char *str, size_t str_len) {
    yyjson_mut_val *v;
    if (doc == NULL || (str == NULL && str_len > 0)) {
        return 0;
    }
    v = yyjson_mut_strncpy(doc, str ? str : "", str_len);
    return yyjson_mut_arr_append(arr, v) ? 1 : 0;
}

/* --------------------------------------------------------------------------
 * Serialization & Patching
 * -------------------------------------------------------------------------- */
char *eujson_write(const eujson_doc *doc, uint32_t flags, size_t *out_len) {
    yyjson_write_err err;
    char *res;

    eujson_clear_error();
    if (out_len != NULL) {
        *out_len = 0;
    }
    if (doc == NULL) {
        set_err((int)YYJSON_WRITE_ERROR_INVALID_VALUE_TYPE, 0, 0, "document is NULL");
        return NULL;
    }
    res = yyjson_write_opts(doc, flags, NULL, out_len, &err);
    if (res == NULL) {
        set_write_err(&err);
    }
    return res;
}

char *eujson_val_write(const eujson_val *val, uint32_t flags, size_t *out_len) {
    yyjson_write_err err;
    char *res;

    eujson_clear_error();
    if (out_len != NULL) {
        *out_len = 0;
    }
    if (val == NULL) {
        set_err((int)YYJSON_WRITE_ERROR_INVALID_VALUE_TYPE, 0, 0, "value is NULL");
        return NULL;
    }
    res = yyjson_val_write_opts(val, flags, NULL, out_len, &err);
    if (res == NULL) {
        set_write_err(&err);
    }
    return res;
}

char *eujson_mut_write(const eujson_mut_doc *doc, uint32_t flags, size_t *out_len) {
    yyjson_write_err err;
    char *res;

    eujson_clear_error();
    if (out_len != NULL) {
        *out_len = 0;
    }
    if (doc == NULL) {
        set_err((int)YYJSON_WRITE_ERROR_INVALID_VALUE_TYPE, 0, 0, "mutable document is NULL");
        return NULL;
    }
    res = yyjson_mut_write_opts(doc, flags, NULL, out_len, &err);
    if (res == NULL) {
        set_write_err(&err);
    }
    return res;
}

void eujson_str_free(char *str) {
    free(str);
}

eujson_mut_doc *eujson_merge_patch(const eujson_doc *orig_doc,
                                   const eujson_doc *patch_doc) {
    yyjson_mut_doc *out;
    yyjson_mut_val *res;

    eujson_clear_error();
    if (orig_doc == NULL || patch_doc == NULL) {
        set_err((int)YYJSON_PATCH_ERROR_INVALID_PARAMETER, 0, 0,
                "orig_doc or patch_doc is NULL");
        return NULL;
    }
    out = yyjson_mut_doc_new(NULL);
    if (out == NULL) {
        set_err((int)YYJSON_PATCH_ERROR_MEMORY_ALLOCATION, 0, 0,
                "failed to allocate output document");
        return NULL;
    }
    res = yyjson_merge_patch(out,
                             yyjson_doc_get_root((yyjson_doc *)orig_doc),
                             yyjson_doc_get_root((yyjson_doc *)patch_doc));
    if (res == NULL) {
        yyjson_mut_doc_free(out);
        set_err((int)YYJSON_PATCH_ERROR_MEMORY_ALLOCATION, 0, 0, "merge patch failed");
        return NULL;
    }
    yyjson_mut_doc_set_root(out, res);
    return out;
}

eujson_mut_doc *eujson_patch(const eujson_doc *orig_doc,
                             const eujson_doc *patch_doc) {
    yyjson_mut_doc *out;
    yyjson_mut_val *res;
    yyjson_patch_err err;

    eujson_clear_error();
    if (orig_doc == NULL || patch_doc == NULL) {
        set_err((int)YYJSON_PATCH_ERROR_INVALID_PARAMETER, 0, 0,
                "orig_doc or patch_doc is NULL");
        return NULL;
    }
    out = yyjson_mut_doc_new(NULL);
    if (out == NULL) {
        set_err((int)YYJSON_PATCH_ERROR_MEMORY_ALLOCATION, 0, 0,
                "failed to allocate output document");
        return NULL;
    }
    res = yyjson_patch(out,
                       yyjson_doc_get_root((yyjson_doc *)orig_doc),
                       yyjson_doc_get_root((yyjson_doc *)patch_doc),
                       &err);
    if (res == NULL) {
        yyjson_mut_doc_free(out);
        set_patch_err(&err);
        return NULL;
    }
    yyjson_mut_doc_set_root(out, res);
    return out;
}
