/* Self-contained iOS dylib demo: no libc headers, no SDK needed.
   libc symbols stay undefined and are resolved by the host process at load time. */
typedef long time_t;
typedef struct __sFILE FILE;
struct tm {
    int tm_sec, tm_min, tm_hour, tm_mday, tm_mon, tm_year;
    int tm_wday, tm_yday, tm_isdst;
    long tm_gmtoff;
    char *tm_zone;
};
extern FILE *fopen(const char *path, const char *mode);
extern int fprintf(FILE *fp, const char *fmt, ...);
extern int fclose(FILE *fp);
extern char *getenv(const char *name);
extern int getpid(void);
extern time_t time(time_t *t);
extern struct tm *localtime_r(const time_t *t, struct tm *out);
extern unsigned long strftime(char *buf, unsigned long max, const char *fmt, const struct tm *tm);

static void logline(const char *msg) {
    const char *path = getenv("HELLO_DYLIB_LOG");
    if (!path) path = "/tmp/hello_dylib.log";
    FILE *fp = fopen(path, "a");
    if (!fp) return;
    time_t t = time((time_t *)0);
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
