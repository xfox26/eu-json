#include <limits.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#ifdef _WIN32
#  define WIN32_LEAN_AND_MEAN
#  include <windows.h>
#else
#  include <pthread.h>
#endif

#include "eujson.h"

#define CHECK(cond)                                                          \
    do {                                                                     \
        if (!(cond)) {                                                       \
            fprintf(stderr, "CHECK failed at %s:%d: %s\n",                   \
                    __FILE__, __LINE__, #cond);                              \
            exit(1);                                                         \
        }                                                                    \
    } while (0)

static void test_versions_and_limits(void) {
    CHECK(strcmp(eujson_version(), EUJSON_VERSION_STRING) == 0);
    CHECK(strcmp(eujson_yyjson_version(), "0.13.0") == 0);
    CHECK(eujson_reader_depth_limit() == 512);
    CHECK(eujson_writer_depth_limit() == 512);
    printf("[ok] version eu-json=%s yyjson=%s depth_limit=%d/%d\n",
           eujson_version(), eujson_yyjson_version(),
           eujson_reader_depth_limit(), eujson_writer_depth_limit());
}

static void test_null_safety(void) {
    char buf[64];
    size_t line = 99, col = 99;

    CHECK(eujson_type(NULL) == EUJSON_TYPE_NONE);
    CHECK(eujson_is_null(NULL) == 0);
    CHECK(eujson_len(NULL) == 0);
    CHECK(eujson_root(NULL) == NULL);
    CHECK(eujson_get_str(NULL) == NULL);
    CHECK(eujson_get_str_len(NULL) == 0);
    CHECK(eujson_arr_get(NULL, 0) == NULL);
    CHECK(eujson_obj_get(NULL, "k") == NULL);
    CHECK(eujson_iter_new(NULL) == NULL);
    CHECK(eujson_iter_next(NULL) == NULL);
    eujson_iter_free(NULL);
    eujson_free(NULL);
    eujson_mut_free(NULL);
    eujson_str_free(NULL);

    CHECK(eujson_parse(NULL, 5, 0) == NULL);
    CHECK(eujson_last_error(buf, sizeof(buf), &line, &col) != 0);
    CHECK(buf[0] != '\0');

    eujson_clear_error();
    CHECK(eujson_last_error(buf, sizeof(buf), &line, &col) == 0);
    CHECK(buf[0] == '\0' && line == 0 && col == 0);
    printf("[ok] NULL safety & error clear\n");
}

static void test_rfc8259_pointer_and_types(void) {
    const char *json =
        "{\"name\":\"eu-json\",\"ok\":true,\"no\":false,\"nil\":null,"
        "\"i64_max\":9223372036854775807,\"i64_min\":-9223372036854775808,"
        "\"u64_max\":18446744073709551615,\"pi\":3.141592653589793,"
        "\"users\":[{\"name\":\"Alice\"},{\"name\":\"Bob\"}],"
        "\"nested\":{\"a/b\":\"slash\",\"m~n\":\"tilde\"},"
        "\"utf8\":\"caf\xC3\xA9 \xF0\x9F\x9A\x80\"}";

    eujson_doc *doc = eujson_parse(json, strlen(json), EUJSON_READ_NOFLAG);
    CHECK(doc != NULL);
    CHECK(eujson_read_size(doc) == strlen(json));

    const eujson_val *root = eujson_root(doc);
    CHECK(eujson_type(root) == EUJSON_TYPE_OBJECT);
    CHECK(eujson_is_obj(root) == 1);

    int b = -1;
    int64_t i64 = 0;
    uint64_t u64 = 0;
    double d = 0.0;
    const char *s = NULL;
    size_t slen = 0;

    CHECK(eujson_ptr_get_bool(root, "/ok", &b) == 1 && b == 1);
    CHECK(eujson_ptr_get_bool(root, "/no", &b) == 1 && b == 0);
    CHECK(eujson_is_null(eujson_ptr_get(root, "/nil")) == 1);

    CHECK(eujson_type(eujson_ptr_get(root, "/i64_max")) == EUJSON_TYPE_INT64);
    CHECK(eujson_ptr_get_int64(root, "/i64_max", &i64) == 1 && i64 == INT64_MAX);
    CHECK(eujson_type(eujson_ptr_get(root, "/i64_min")) == EUJSON_TYPE_INT64);
    CHECK(eujson_ptr_get_int64(root, "/i64_min", &i64) == 1 && i64 == INT64_MIN);

    CHECK(eujson_type(eujson_ptr_get(root, "/u64_max")) == EUJSON_TYPE_UINT64);
    CHECK(eujson_ptr_get_int64(root, "/u64_max", &i64) == 0); /* overflows int64 */
    CHECK(eujson_ptr_get_uint64(root, "/u64_max", &u64) == 1 && u64 == UINT64_MAX);

    CHECK(eujson_type(eujson_ptr_get(root, "/pi")) == EUJSON_TYPE_DOUBLE);
    CHECK(eujson_ptr_get_double(root, "/pi", &d) == 1);
    CHECK(d > 3.1415926535897 && d < 3.1415926535899);

    CHECK(eujson_ptr_get_str(root, "/users/0/name", &s, &slen) == 1);
    CHECK(slen == 5 && memcmp(s, "Alice", 5) == 0);
    CHECK(eujson_ptr_get_str(root, "/nested/a~1b", &s, &slen) == 1 && strcmp(s, "slash") == 0);
    CHECK(eujson_ptr_get_str(root, "/nested/m~0n", &s, &slen) == 1 && strcmp(s, "tilde") == 0);
    CHECK(eujson_ptr_get_str(root, "/utf8", &s, &slen) == 1 && slen == 10);
    CHECK(eujson_ptr_get(root, "/users/99/name") == NULL);

    /* Sub-value write */
    size_t sub_len = 0;
    char *sub_json = eujson_val_write(eujson_ptr_get(root, "/users/1"), 0, &sub_len);
    CHECK(sub_json != NULL && strcmp(sub_json, "{\"name\":\"Bob\"}") == 0);
    CHECK(sub_len == strlen(sub_json));
    eujson_str_free(sub_json);

    eujson_free(doc);
    printf("[ok] RFC 8259, int64/uint64/double, UTF-8, JSON Pointer\n");
}

static void test_embedded_nul_and_iterators(void) {
    /* Build object containing embedded NUL bytes in both key and value */
    eujson_mut_doc *mdoc = eujson_mut_new_doc();
    CHECK(mdoc != NULL);
    eujson_mut_val *obj = eujson_mut_obj(mdoc);
    const char key_nul[] = "k\0ey";
    const char val_nul[] = "a\0b\0c";
    CHECK(eujson_mut_obj_add_str(mdoc, obj, key_nul, 4, val_nul, 5) == 1);
    eujson_mut_val *arr = eujson_mut_arr(mdoc);
    CHECK(eujson_mut_arr_append_int64(mdoc, arr, 10) == 1);
    CHECK(eujson_mut_arr_append_uint64(mdoc, arr, UINT64_MAX) == 1);
    CHECK(eujson_mut_arr_append_double(mdoc, arr, 1.5) == 1);
    CHECK(eujson_mut_arr_append_bool(mdoc, arr, 1) == 1);
    CHECK(eujson_mut_arr_append_null(mdoc, arr) == 1);
    CHECK(eujson_mut_arr_append_str(mdoc, arr, val_nul, 5) == 1);
    CHECK(eujson_mut_obj_add_val(mdoc, obj, "arr", 3, arr) == 1);
    eujson_mut_set_root(mdoc, obj);

    size_t out_len = 0;
    char *json = eujson_mut_write(mdoc, 0, &out_len);
    CHECK(json != NULL && out_len > 0);
    eujson_mut_free(mdoc);

    /* Parse back and inspect via iterators */
    eujson_doc *doc = eujson_parse(json, out_len, 0);
    eujson_str_free(json);
    CHECK(doc != NULL);
    const eujson_val *root = eujson_root(doc);
    CHECK(eujson_len(root) == 2);

    const eujson_val *found = eujson_obj_getn(root, key_nul, 4);
    CHECK(found != NULL && eujson_is_str(found) == 1);
    CHECK(eujson_get_str_len(found) == 5);
    CHECK(memcmp(eujson_get_str(found), val_nul, 5) == 0);

    /* Object iterator */
    eujson_iter *oit = eujson_iter_new(root);
    CHECK(oit != NULL);
    const eujson_val *v = eujson_iter_next(oit);
    CHECK(v != NULL && eujson_iter_key_len(oit) == 4);
    CHECK(memcmp(eujson_iter_key(oit), key_nul, 4) == 0);
    v = eujson_iter_next(oit);
    CHECK(v != NULL && eujson_iter_key_len(oit) == 3);
    CHECK(memcmp(eujson_iter_key(oit), "arr", 3) == 0);
    CHECK(eujson_is_arr(v) == 1 && eujson_len(v) == 6);

    /* Array iterator */
    eujson_iter *ait = eujson_iter_new(v);
    CHECK(ait != NULL);
    size_t count = 0;
    while (eujson_iter_next(ait) != NULL) {
        count++;
    }
    CHECK(count == 6);
    eujson_iter_free(ait);

    CHECK(eujson_iter_next(oit) == NULL);
    eujson_iter_free(oit);

    eujson_free(doc);
    printf("[ok] embedded NUL keys/values, builder, and O(n) iterators\n");
}

static void test_json5_and_ndjson_stop(void) {
    const char *json5 = "{ // comment\n  app: 'eu-json', arr: [1, 2,], }";
    CHECK(eujson_parse(json5, strlen(json5), 0) == NULL);

    eujson_doc *doc = eujson_parse(json5, strlen(json5), EUJSON_READ_JSON5);
    CHECK(doc != NULL);
    const eujson_val *app = eujson_obj_get(eujson_root(doc), "app");
    CHECK(app != NULL && strcmp(eujson_get_str(app), "eu-json") == 0);
    eujson_free(doc);

    const char *ndjson = "{\"id\":1}\n{\"id\":2}\n";
    eujson_doc *d1 = eujson_parse(ndjson, strlen(ndjson), EUJSON_READ_STOP_WHEN_DONE);
    CHECK(d1 != NULL);
    size_t used = eujson_read_size(d1);
    CHECK(used > 0 && used < strlen(ndjson));
    eujson_doc *d2 = eujson_parse(ndjson + used, strlen(ndjson) - used, EUJSON_READ_STOP_WHEN_DONE);
    CHECK(d2 != NULL);
    int64_t id2 = 0;
    CHECK(eujson_ptr_get_int64(eujson_root(d2), "/id", &id2) == 1 && id2 == 2);
    eujson_free(d1);
    eujson_free(d2);
    printf("[ok] JSON5 & NDJSON STOP_WHEN_DONE\n");
}

static void test_write_and_patches(void) {
    const char *orig_s = "{\"a\":1,\"b\":\"old\",\"c\":true}";
    const char *merge_s = "{\"b\":\"new\",\"c\":null,\"d\":[1,2]}";
    const char *patch_s =
        "[{\"op\":\"replace\",\"path\":\"/a\",\"value\":42},"
        "{\"op\":\"add\",\"path\":\"/e\",\"value\":\"added\"}]";
    const char *bad_patch_s = "[{\"op\":\"remove\",\"path\":\"/does_not_exist\"}]";

    eujson_doc *orig = eujson_parse(orig_s, strlen(orig_s), 0);
    eujson_doc *merge_p = eujson_parse(merge_s, strlen(merge_s), 0);
    eujson_doc *rfc_p = eujson_parse(patch_s, strlen(patch_s), 0);
    eujson_doc *bad_p = eujson_parse(bad_patch_s, strlen(bad_patch_s), 0);
    CHECK(orig && merge_p && rfc_p && bad_p);

    /* Pretty 2 & 4 */
    size_t len = 0;
    char *p2 = eujson_write(orig, EUJSON_WRITE_PRETTY_TWO_SPACES, &len);
    CHECK(p2 != NULL && strstr(p2, "\n  \"a\": 1") != NULL);
    eujson_str_free(p2);

    char *p4 = eujson_write(orig, EUJSON_WRITE_PRETTY, &len);
    CHECK(p4 != NULL && strstr(p4, "\n    \"a\": 1") != NULL);
    eujson_str_free(p4);

    /* Merge patch (RFC 7386) */
    eujson_mut_doc *merged = eujson_merge_patch(orig, merge_p);
    CHECK(merged != NULL);
    char *ms = eujson_mut_write(merged, 0, &len);
    CHECK(ms != NULL && strcmp(ms, "{\"a\":1,\"b\":\"new\",\"d\":[1,2]}") == 0);
    eujson_str_free(ms);
    eujson_mut_free(merged);

    /* JSON Patch (RFC 6902) */
    eujson_mut_doc *patched = eujson_patch(orig, rfc_p);
    CHECK(patched != NULL);
    char *ps = eujson_mut_write(patched, 0, &len);
    CHECK(ps != NULL && strstr(ps, "\"a\":42") != NULL && strstr(ps, "\"e\":\"added\"") != NULL);
    eujson_str_free(ps);
    eujson_mut_free(patched);

    /* Invalid JSON Patch sets error */
    CHECK(eujson_patch(orig, bad_p) == NULL);
    char ebuf[128];
    CHECK(eujson_last_error(ebuf, sizeof(ebuf), NULL, NULL) != 0 && ebuf[0] != '\0');

    /* mut_from_doc clone */
    eujson_mut_doc *cloned = eujson_mut_from_doc(orig);
    CHECK(cloned != NULL);
    CHECK(eujson_mut_obj_add_int64(cloned, eujson_mut_root(cloned), "x", 1, 99) == 1);
    char *cs = eujson_mut_write(cloned, 0, &len);
    CHECK(cs != NULL && strstr(cs, "\"x\":99") != NULL);
    eujson_str_free(cs);
    eujson_mut_free(cloned);

    eujson_free(orig);
    eujson_free(merge_p);
    eujson_free(rfc_p);
    eujson_free(bad_p);
    printf("[ok] pretty write, merge_patch (RFC 7386), patch (RFC 6902), mut_from_doc\n");
}

static void test_parse_file_and_error(void) {
    const char *path_ok = "eujson_test_ok.json";
    const char *path_bad = "eujson_test_bad.json";
    const char *path_missing = "eujson_definitely_missing_file.json";
    FILE *fp;

    fp = fopen(path_ok, "wb");
    CHECK(fp != NULL);
    fputs("{\"hello\":\"file\"}", fp);
    fclose(fp);

    eujson_doc *doc = eujson_parse_file(path_ok, 0);
    CHECK(doc != NULL);
    const char *val = NULL;
    CHECK(eujson_ptr_get_str(eujson_root(doc), "/hello", &val, NULL) == 1);
    CHECK(strcmp(val, "file") == 0);
    eujson_free(doc);
    remove(path_ok);

    fp = fopen(path_bad, "wb");
    CHECK(fp != NULL);
    fputs("{\n  \"ok\": true,\n  \"broken\": [1, 2, ]\n}\n", fp);
    fclose(fp);

    CHECK(eujson_parse_file(path_bad, 0) == NULL);
    char ebuf[128];
    size_t line = 0, col = 0;
    CHECK(eujson_last_error(ebuf, sizeof(ebuf), &line, &col) != 0);
    CHECK(line == 3 && col > 1);
    remove(path_bad);

    CHECK(eujson_parse_file(path_missing, 0) == NULL);
    CHECK(eujson_last_error(ebuf, sizeof(ebuf), &line, &col) != 0);
    printf("[ok] parse_file valid, error line/col, and missing file\n");
}

static void test_depth_limit(void) {
    const size_t depth = (size_t)eujson_reader_depth_limit() + 16;
    char *deep = (char *)malloc(depth * 2 + 1);
    CHECK(deep != NULL);
    memset(deep, '[', depth);
    memset(deep + depth, ']', depth);
    deep[depth * 2] = '\0';

    CHECK(eujson_parse(deep, depth * 2, 0) == NULL);
    char ebuf[128];
    CHECK(eujson_last_error(ebuf, sizeof(ebuf), NULL, NULL) != 0);
    free(deep);
    printf("[ok] reader depth limit enforced at %d (%s)\n",
           eujson_reader_depth_limit(), ebuf);
}

typedef struct worker_arg {
    int id;
    int failed;
} worker_arg;

static void run_worker(worker_arg *arg) {
    char bad[128];
    char good[128];
    char ebuf[128];
    size_t line = 0, col = 0;
    int i;

    for (i = 0; i < 100; i++) {
        /* Place syntax error on a thread-specific line number (2 + (id % 5)) */
        int expected_line = 2 + (arg->id % 5);
        int pos = snprintf(bad, sizeof(bad), "{");
        int ln;
        for (ln = 1; ln < expected_line; ln++) {
            bad[pos++] = '\n';
        }
        pos += snprintf(bad + pos, sizeof(bad) - (size_t)pos, "  \"bad\": [1, ]\n}");

        if (eujson_parse(bad, (size_t)pos, 0) != NULL) {
            arg->failed = 1;
            return;
        }
        if (eujson_last_error(ebuf, sizeof(ebuf), &line, &col) == 0 ||
            line != (size_t)expected_line) {
            arg->failed = 2;
            return;
        }

        /* Valid parse + write should NOT disturb error logic if we verify error was cleared */
        int n = snprintf(good, sizeof(good), "{\"t\":%d,\"i\":%d}", arg->id, i);
        eujson_doc *doc = eujson_parse(good, (size_t)n, 0);
        if (doc == NULL) {
            arg->failed = 3;
            return;
        }
        if (eujson_last_error(ebuf, sizeof(ebuf), &line, &col) != 0) {
            eujson_free(doc);
            arg->failed = 4;
            return;
        }
        char *out = eujson_write(doc, 0, NULL);
        if (out == NULL) {
            eujson_free(doc);
            arg->failed = 5;
            return;
        }
        eujson_str_free(out);
        eujson_free(doc);
    }
}

#ifdef _WIN32
static DWORD WINAPI worker_proc(LPVOID p) {
    run_worker((worker_arg *)p);
    return 0;
}
#else
static void *worker_proc(void *p) {
    run_worker((worker_arg *)p);
    return NULL;
}
#endif

static void test_multithread_tls_errors(void) {
    enum { NTHREADS = 8 };
    worker_arg args[NTHREADS];
    int i;

    for (i = 0; i < NTHREADS; i++) {
        args[i].id = i;
        args[i].failed = 0;
    }

#ifdef _WIN32
    HANDLE threads[NTHREADS];
    for (i = 0; i < NTHREADS; i++) {
        threads[i] = CreateThread(NULL, 0, worker_proc, &args[i], 0, NULL);
        CHECK(threads[i] != NULL);
    }
    WaitForMultipleObjects(NTHREADS, threads, TRUE, INFINITE);
    for (i = 0; i < NTHREADS; i++) {
        CloseHandle(threads[i]);
        CHECK(args[i].failed == 0);
    }
#else
    pthread_t threads[NTHREADS];
    for (i = 0; i < NTHREADS; i++) {
        CHECK(pthread_create(&threads[i], NULL, worker_proc, &args[i]) == 0);
    }
    for (i = 0; i < NTHREADS; i++) {
        CHECK(pthread_join(threads[i], NULL) == 0);
        CHECK(args[i].failed == 0);
    }
#endif
    printf("[ok] %d-thread concurrent parse/write + _Thread_local error isolation\n", NTHREADS);
}

int main(void) {
    test_versions_and_limits();
    test_null_safety();
    test_rfc8259_pointer_and_types();
    test_embedded_nul_and_iterators();
    test_json5_and_ndjson_stop();
    test_write_and_patches();
    test_parse_file_and_error();
    test_depth_limit();
    test_multithread_tls_errors();
    printf("ALL PHASE 2 ABI TESTS PASSED\n");
    return 0;
}
