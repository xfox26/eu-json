#include "eujson.h"
#include "yyjson.h"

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
