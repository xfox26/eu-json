#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "eujson.h"
#include "yyjson.h"

#define CHECK(cond)                                                          \
    do {                                                                     \
        if (!(cond)) {                                                       \
            fprintf(stderr, "CHECK failed at %s:%d: %s\n",                   \
                    __FILE__, __LINE__, #cond);                              \
            exit(1);                                                         \
        }                                                                    \
    } while (0)

static void test_versions_and_limits(void) {
    const char *ev = eujson_version();
    const char *yv = eujson_yyjson_version();
    CHECK(ev != NULL && strcmp(ev, EUJSON_VERSION_STRING) == 0);
    CHECK(yv != NULL && strcmp(yv, "0.13.0") == 0);
    CHECK(eujson_reader_depth_limit() > 0);
    CHECK(eujson_writer_depth_limit() > 0);
    printf("[ok] version eu-json=%s yyjson=%s depth_limit=%d/%d\n",
           ev, yv, eujson_reader_depth_limit(), eujson_writer_depth_limit());
}

static void test_rfc8259_and_pointer(void) {
    const char *json =
        "{\"name\":\"eu-json\",\"version\":1,\"users\":[{\"name\":\"Alice\"},{\"name\":\"Bob\"}],"
        "\"nested\":{\"a/b\":\"slash\",\"m~n\":\"tilde\"},\"pi\":3.141592653589793}";
    yyjson_read_err err;
    yyjson_doc *doc = yyjson_read_opts((char *)json, strlen(json), 0, NULL, &err);
    CHECK(doc != NULL);

    yyjson_val *root = yyjson_doc_get_root(doc);
    yyjson_val *u0 = yyjson_ptr_get(root, "/users/0/name");
    CHECK(u0 != NULL && yyjson_is_str(u0) && strcmp(yyjson_get_str(u0), "Alice") == 0);

    yyjson_val *slash = yyjson_ptr_get(root, "/nested/a~1b");
    CHECK(slash != NULL && strcmp(yyjson_get_str(slash), "slash") == 0);

    yyjson_val *tilde = yyjson_ptr_get(root, "/nested/m~0n");
    CHECK(tilde != NULL && strcmp(yyjson_get_str(tilde), "tilde") == 0);

    yyjson_val *pi = yyjson_ptr_get(root, "/pi");
    CHECK(pi != NULL && yyjson_is_real(pi));

    yyjson_val *missing = yyjson_ptr_get(root, "/users/99/name");
    CHECK(missing == NULL);

    yyjson_doc_free(doc);
    printf("[ok] RFC 8259 parse + JSON Pointer (RFC 6901)\n");
}

static void test_json5(void) {
    const char *json5 =
        "{\n"
        "  // line comment\n"
        "  app: 'eu-json',\n"
        "  /* block comment */\n"
        "  items: [1, 2, 3,],\n"
        "  enabled: true,\n"
        "}\n";
    yyjson_read_err err;

    /* Must fail in strict RFC 8259 mode */
    yyjson_doc *strict_doc = yyjson_read_opts((char *)json5, strlen(json5), 0, NULL, &err);
    CHECK(strict_doc == NULL);

    /* Must succeed in JSON5 mode */
    yyjson_doc *doc = yyjson_read_opts((char *)json5, strlen(json5), YYJSON_READ_JSON5, NULL, &err);
    CHECK(doc != NULL);

    yyjson_val *root = yyjson_doc_get_root(doc);
    yyjson_val *app = yyjson_obj_get(root, "app");
    CHECK(app != NULL && strcmp(yyjson_get_str(app), "eu-json") == 0);

    yyjson_val *items = yyjson_obj_get(root, "items");
    CHECK(items != NULL && yyjson_arr_size(items) == 3);

    yyjson_doc_free(doc);
    printf("[ok] JSON5 rejected in strict mode, accepted with YYJSON_READ_JSON5\n");
}

static void test_write_compact_and_pretty(void) {
    const char *json = "{\"a\":1,\"b\":[true,false,null]}";
    yyjson_doc *doc = yyjson_read(json, strlen(json), 0);
    CHECK(doc != NULL);

    size_t len = 0;
    char *compact = yyjson_write(doc, 0, &len);
    CHECK(compact != NULL && strcmp(compact, json) == 0);
    free(compact);

    char *pretty2 = yyjson_write(doc, YYJSON_WRITE_PRETTY_TWO_SPACES, &len);
    CHECK(pretty2 != NULL && strstr(pretty2, "\n  \"a\": 1") != NULL);
    free(pretty2);

    char *pretty4 = yyjson_write(doc, YYJSON_WRITE_PRETTY, &len);
    CHECK(pretty4 != NULL && strstr(pretty4, "\n    \"a\": 1") != NULL);
    free(pretty4);

    yyjson_doc_free(doc);
    printf("[ok] compact, pretty-2, and pretty-4 write\n");
}

static void test_error_line_col(void) {
    const char *bad = "{\n  \"ok\": true,\n  \"broken\": [1, 2, ]\n}\n";
    size_t bad_len = strlen(bad);
    yyjson_read_err err;
    yyjson_doc *doc = yyjson_read_opts((char *)bad, bad_len, 0, NULL, &err);
    CHECK(doc == NULL);
    CHECK(err.code != YYJSON_READ_SUCCESS);

    size_t line = 0, col = 0, chr = 0;
    bool located = yyjson_locate_pos(bad, bad_len, err.pos, &line, &col, &chr);
    CHECK(located);
    CHECK(line == 3);
    CHECK(col > 1);
    printf("[ok] error locate_pos line=%zu col=%zu msg=%s\n", line, col, err.msg);
}

static void test_depth_limit(void) {
    const size_t depth = (size_t)eujson_reader_depth_limit() + 16;
    char *deep = (char *)malloc(depth * 2 + 1);
    CHECK(deep != NULL);
    memset(deep, '[', depth);
    memset(deep + depth, ']', depth);
    deep[depth * 2] = '\0';

    yyjson_read_err err;
    yyjson_doc *doc = yyjson_read_opts(deep, depth * 2, 0, NULL, &err);
    CHECK(doc == NULL);
    CHECK(err.code != YYJSON_READ_SUCCESS);

    free(deep);
    printf("[ok] reader depth limit enforced at %d (%s)\n",
           eujson_reader_depth_limit(), err.msg);
}

int main(void) {
    test_versions_and_limits();
    test_rfc8259_and_pointer();
    test_json5();
    test_write_compact_and_pretty();
    test_error_line_col();
    test_depth_limit();
    printf("ALL PHASE 1 SMOKE TESTS PASSED\n");
    return 0;
}
