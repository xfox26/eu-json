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

#define EUJSON_VERSION_STRING "0.1.0"

/* Returns the eu-json shim version string (static, never freed). */
EUJSON_API const char *eujson_version(void);

/* Returns the embedded yyjson version string (static, never freed). */
EUJSON_API const char *eujson_yyjson_version(void);

/* Returns the compiled reader/writer depth limits. */
EUJSON_API int eujson_reader_depth_limit(void);
EUJSON_API int eujson_writer_depth_limit(void);

#ifdef __cplusplus
}
#endif

#endif /* EUJSON_H */
