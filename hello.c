// minimal demo dylib: logs a line on load, exports two functions
#include <stdio.h>
#include <stdlib.h>
#include <time.h>
#include <unistd.h>

static void logline(const char *msg) {
    const char *path = getenv("HELLO_DYLIB_LOG");
    if (!path) path = "/tmp/hello_dylib.log";
    FILE *fp = fopen(path, "a");
    if (!fp) return;
    time_t t = time(NULL);
    struct tm tmv;
    localtime_r(&t, &tmv);
    char ts[32];
    strftime(ts, sizeof(ts), "%Y-%m-%d %H:%M:%S", &tmv);
    fprintf(fp, "[%s] pid=%d %s\n", ts, getpid(), msg);
    fclose(fp);
}

__attribute__((constructor)) static void hello_dylib_init(void) { logline("dylib loaded"); }
__attribute__((destructor)) static void hello_dylib_fini(void) { logline("dylib unloaded"); }

int hello_answer(void) { logline("hello_answer() called"); return 42; }
const char *hello_version(void) { return "1.0.0"; }
