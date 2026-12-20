cmake_minimum_required(VERSION 3.16)

project(eujson
    VERSION 0.1.1
    LANGUAGES C
)

set(CMAKE_C_STANDARD 99)
set(CMAKE_C_STANDARD_REQUIRED ON)
set(CMAKE_C_EXTENSIONS OFF)

# Safe recursion depth limits to protect against maliciously nested inputs
# across all 6 target architectures (including 32-bit linux-x86 / linux-arm / windows-x86).
set(EUJSON_READER_DEPTH_LIMIT 512 CACHE STRING "Maximum nesting depth for yyjson reader (0 = unlimited)")
set(EUJSON_WRITER_DEPTH_LIMIT 512 CACHE STRING "Maximum nesting depth for yyjson writer (0 = unlimited)")

# Pinned yyjson release (never track floating master; see RISK-030)
set(EUJSON_YYJSON_VERSION "0.13.0")
set(EUJSON_YYJSON_URL "https://github.com/ibireme/yyjson/archive/refs/tags/${EUJSON_YYJSON_VERSION}.tar.gz")
set(EUJSON_YYJSON_SHA256 "34e0f62a2bc11ab20d601e8ca1cc2b2079503aa45119a19133d89d19b94a0fae")
set(EUJSON_YYJSON_DIR "" CACHE PATH "Optional local path to an unpacked yyjson source directory for offline builds")

option(EUJSON_BUILD_TESTS "Build C smoke tests" ON)
option(EUJSON_ENABLE_ASAN "Enable AddressSanitizer and UndefinedBehaviorSanitizer" OFF)
option(EUJSON_ENABLE_TSAN "Enable ThreadSanitizer" OFF)

if(EUJSON_ENABLE_ASAN AND EUJSON_ENABLE_TSAN)
    message(FATAL_ERROR "EUJSON_ENABLE_ASAN and EUJSON_ENABLE_TSAN cannot be enabled simultaneously.")
endif()

if(EUJSON_YYJSON_DIR)
    if(NOT EXISTS "${EUJSON_YYJSON_DIR}/src/yyjson.c" OR NOT EXISTS "${EUJSON_YYJSON_DIR}/src/yyjson.h")
        message(FATAL_ERROR "EUJSON_YYJSON_DIR must contain src/yyjson.c and src/yyjson.h: ${EUJSON_YYJSON_DIR}")
    endif()
    set(YYJSON_SRC_DIR "${EUJSON_YYJSON_DIR}/src")
else()
    include(FetchContent)
    FetchContent_Declare(
        yyjson
        URL "${EUJSON_YYJSON_URL}"
        URL_HASH "SHA256=${EUJSON_YYJSON_SHA256}"
        DOWNLOAD_EXTRACT_TIMESTAMP TRUE
        SOURCE_SUBDIR eujson_skip_upstream_cmake
    )
    FetchContent_MakeAvailable(yyjson)
    set(YYJSON_SRC_DIR "${yyjson_SOURCE_DIR}/src")
endif()

# Shared sanitizer flags helper
set(EUJSON_SAN_FLAGS "")
if(EUJSON_ENABLE_ASAN)
    list(APPEND EUJSON_SAN_FLAGS -fsanitize=address,undefined -fno-omit-frame-pointer -g -O1)
elseif(EUJSON_ENABLE_TSAN)
    list(APPEND EUJSON_SAN_FLAGS -fsanitize=thread -fno-omit-frame-pointer -g -O1)
endif()

# Internal yyjson static object (hidden visibility so only EUJSON_API symbols are exported)
add_library(yyjson_internal STATIC
    "${YYJSON_SRC_DIR}/yyjson.c"
)
target_include_directories(yyjson_internal PUBLIC "${YYJSON_SRC_DIR}")
target_compile_definitions(yyjson_internal PUBLIC
    YYJSON_READER_DEPTH_LIMIT=${EUJSON_READER_DEPTH_LIMIT}
    YYJSON_WRITER_DEPTH_LIMIT=${EUJSON_WRITER_DEPTH_LIMIT}
)
if(NOT WIN32 AND NOT MSVC)
    # Keep all yyjson_* symbols internal to libeujson.so (export only EUJSON_API).
    target_compile_definitions(yyjson_internal PUBLIC
        "yyjson_api=__attribute__((visibility(\"hidden\")))"
    )
endif()
set_target_properties(yyjson_internal PROPERTIES
    POSITION_INDEPENDENT_CODE ON
    C_VISIBILITY_PRESET hidden
)

if(EUJSON_SAN_FLAGS)
    target_compile_options(yyjson_internal PRIVATE ${EUJSON_SAN_FLAGS})
endif()

if(MINGW)
    target_compile_definitions(yyjson_internal PUBLIC _WIN32_WINNT=0x0600)
endif()

# Self-contained shared library: libeujson.so (Linux) / eujson.dll (Windows)
add_library(eujson SHARED
    eujson.c
)
target_include_directories(eujson
    PUBLIC "${CMAKE_CURRENT_SOURCE_DIR}"
    PRIVATE "${YYJSON_SRC_DIR}"
)
target_compile_definitions(eujson PRIVATE EUJSON_EXPORTS)
target_link_libraries(eujson PRIVATE yyjson_internal)

set_target_properties(eujson PROPERTIES
    OUTPUT_NAME "eujson"
    PREFIX "${CMAKE_SHARED_LIBRARY_PREFIX}"
    C_STANDARD 11
    C_STANDARD_REQUIRED ON
    C_VISIBILITY_PRESET hidden
    VISIBILITY_INLINES_HIDDEN ON
    VERSION "${PROJECT_VERSION}"
    SOVERSION "${PROJECT_VERSION_MAJOR}"
)

if(MSVC)
    target_compile_options(eujson PRIVATE /W4)
else()
    target_compile_options(eujson PRIVATE -Wall -Wextra -Wpedantic)
endif()

if(WIN32)
    # Canonical bundle name is eujson.dll (no lib prefix on MinGW)
    set_target_properties(eujson PROPERTIES PREFIX "")
    if(MINGW)
        target_compile_definitions(eujson PRIVATE _WIN32_WINNT=0x0600)
        target_link_options(eujson PRIVATE -static-libgcc -Wl,--kill-at)
    endif()
else()
    target_compile_options(eujson PRIVATE -pthread)
    target_link_options(eujson PRIVATE -pthread)
endif()

if(EUJSON_SAN_FLAGS)
    target_compile_options(eujson PRIVATE ${EUJSON_SAN_FLAGS})
    target_link_options(eujson PRIVATE ${EUJSON_SAN_FLAGS})
endif()

if(EUJSON_BUILD_TESTS)
    enable_testing()
    add_executable(test_smoke test_smoke.c)
    target_include_directories(test_smoke PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}")
    target_link_libraries(test_smoke PRIVATE eujson)
    if(NOT MSVC)
        target_compile_options(test_smoke PRIVATE -Wall -Wextra -Wpedantic)
    endif()
    if(WIN32 AND MINGW)
        target_link_options(test_smoke PRIVATE -static-libgcc)
    elseif(NOT WIN32)
        target_compile_options(test_smoke PRIVATE -pthread)
        target_link_options(test_smoke PRIVATE -pthread)
    endif()
    if(EUJSON_SAN_FLAGS)
        target_compile_options(test_smoke PRIVATE ${EUJSON_SAN_FLAGS})
        target_link_options(test_smoke PRIVATE ${EUJSON_SAN_FLAGS})
    endif()
    add_test(NAME test_smoke COMMAND test_smoke)
endif()
