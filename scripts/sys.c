// sys — one macOS snapshot. Build and run with scripts/sys.
#include <CoreFoundation/CoreFoundation.h>
#include <IOKit/IOKitLib.h>
#include <IOKit/ps/IOPSKeys.h>
#include <IOKit/ps/IOPowerSources.h>
#include <IOKit/pwr_mgt/IOPM.h>
#include <IOKit/pwr_mgt/IOPMLib.h>
#include <SystemConfiguration/SystemConfiguration.h>
#include <arpa/inet.h>
#include <err.h>
#include <errno.h>
#include <ifaddrs.h>
#include <libproc.h>
#include <limits.h>
#include <locale.h>
#include <math.h>
#include <mach/mach.h>
#include <net/if.h>
#include <netdb.h>
#include <spawn.h>
#include <stdarg.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mount.h>
#include <sys/param.h>
#include <sys/proc_info.h>
#include <sys/stat.h>
#include <sys/sysctl.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>
#include <wchar.h>

extern char **environ;

#define COUNT(a) (sizeof(a) / sizeof(*(a)))
#define GIB 1073741824.0
#define MIB 1048576ULL

static const char *strong = "", *reset = "", *ink = "", *body = "", *dim = "";
static const char *accent = "", *track = "", *caution = "", *alert = "";
static char warnings[1024];
static size_t process_count, group_count;
static bool dashboard;
static int columns = INT_MAX, column, indent = 12;

static void display_init(void) {
    const char *term = getenv("TERM");
    dashboard = isatty(STDOUT_FILENO) && (!term || strcmp(term, "dumb"));
    if (!dashboard) return;
    struct winsize size;
    columns = ioctl(STDOUT_FILENO, TIOCGWINSZ, &size) == 0 && size.ws_col ? size.ws_col : 80;
    columns = MIN(columns, 116) - 2;
    indent = columns < 58 ? 8 : 12;
    if (getenv("NO_COLOR")) return;
    // Follow the terminal theme with one accent. Faint text is derived from the foreground,
    // since the theme's own greys can be unreadable. Yellow and red mean a problem.
    // Each color also clears bold and faint, so print strong after it.
    strong  = "\033[1m";
    reset   = "\033[0m";
    ink     = "\033[22;39m";
    body    = "\033[22;39m";
    dim     = "\033[22;39;2m";
    accent  = "\033[22;34m";
    track   = "\033[22;39;2m";
    caution = "\033[22;33m";
    alert   = "\033[22;31m";
}

// Names and arguments come from other processes and may contain terminal control
// sequences or a partial UTF-8 character at the end of a shortened label.
static char *printable(char *text) {
    mbstate_t state = {0};
    char *p = text;
    size_t left = strlen(text);
    while (left) {
        wchar_t wc;
        size_t n = mbrtowc(&wc, p, left, &state);
        if (n == (size_t)-2) { *p = 0; break; }
        if (n == (size_t)-1) {
            state = (mbstate_t){0};
            *p = '?';
            n = 1;
        } else if (wc < 32 || (wc >= 127 && wc <= 159)) {
            memset(p, '?', n);
        }
        p += n;
        left -= n;
    }
    return text;
}

static const char *severity(double value, double high, double critical) {
    return value >= critical ? alert : value >= high ? caution : body;
}

static void heading(const char *title) {
    if (!dashboard) printf("\n%s\n", title);
}

static void row(const char *name) {
    printf("  %s%-*s%s ", dim, indent - 3, name, reset);
    column = indent;
}

// Keep a value and its units together. Measure terminal cells, not UTF-8 bytes.
static int cells(const char *text) {
    wchar_t buf[PATH_MAX];
    size_t n = mbstowcs(buf, text, COUNT(buf));
    int width = n == (size_t)-1 ? -1 : wcswidth(buf, n);
    return width < 0 ? (int)strlen(text) : width;
}

// A clipped process name must not push the PID or the next column out of line.
static void padded(const char *text, int width) {
    if (width <= 0) return;
    int used = cells(text);
    if (used <= width) {
        printf("%s%*s", text, width - used, "");
        return;
    }
    wchar_t buf[PATH_MAX];
    size_t n = mbstowcs(buf, text, COUNT(buf));
    if (n == (size_t)-1) n = 0;
    used = 0;
    for (size_t i = 0; i < n; ++i) {
        int w = wcwidth(buf[i]);
        if (w < 0 || used + w >= width) break;
        printf("%lc", (wint_t)buf[i]);
        used += w;
    }
    printf("…%*s", width - used - 1, "");
}

static void warning(const char *format, ...) __attribute__((format(printf, 1, 2)));
static void warning(const char *format, ...) {
    char message[128];
    va_list args;
    va_start(args, format);
    vsnprintf(message, sizeof message, format, args);
    va_end(args);
    if (*warnings) strlcat(warnings, dashboard ? "\n" : " · ", sizeof warnings);
    strlcat(warnings, message, sizeof warnings);
}

static void room(int gap, int width) {
    if (column > indent && column + gap + width > columns) {
        printf("\n%*s", indent, "");
        column = indent;
    }
    if (column == indent) gap = 0;
    printf("%*s", gap, "");
    column += gap + width;
}

static void field(int gap, const char *style, const char *format, ...) __attribute__((format(printf, 3, 4)));
static void field(int gap, const char *style, const char *format, ...) {
    char text[PATH_MAX];
    va_list args;
    va_start(args, format);
    vsnprintf(text, sizeof text, format, args);
    va_end(args);
    room(gap, cells(text));
    fputs(style, stdout);
    if (dashboard && column > columns) padded(text, columns - indent);
    else fputs(text, stdout);
    fputs(reset, stdout);
}

static void plain_bar(int percent) {
    percent = MAX(0, MIN(100, percent));
    for (int i = 0; i < 20; ++i) fputs(i < (percent + 2) / 5 ? "█" : "░", stdout);
}

// Collect the readings first so every bar has the same width.
typedef struct {
    const char *name, *style;
    int pct;
    char value[80], detail[64];
} Metric;

static Metric metrics[4];
static int metric_count;
static double loads[3];
static bool has_load;

static void meter(const char *name, int pct, const char *value, const char *detail) {
    Metric *m = &metrics[metric_count++];
    m->name = name;
    m->pct = MAX(0, MIN(100, pct));
    m->style = severity(pct, 90, 95);
    if (!strcmp(name, "Battery")) m->style = pct < 10 ? alert : pct < 20 ? caution : body;
    strlcpy(m->value, value, sizeof m->value);
    strlcpy(m->detail, detail, sizeof m->detail);
}

static void draw_meter(int pct, int width, const char *style) {
    // Half-cell tips preserve the difference between low activity and zero.
    int half = (width * 2 * pct + 50) / 100;
    fputs(style, stdout);
    for (int i = 0; i < half / 2; ++i) fputs("━", stdout);
    if (half % 2) fputs("╾", stdout);
    fputs(track, stdout);
    for (int i = (half + 1) / 2; i < width; ++i) fputs("─", stdout);
    fputs(reset, stdout);
}

static bool read_sysctl(const char *key, void *value, size_t size) {
    return sysctlbyname(key, value, &size, NULL, 0) == 0;
}

static int read_int(const char *key) {
    int value = 0;
    return read_sysctl(key, &value, sizeof value) ? value : -1;
}

static void overview(void) {
    int bar = MIN(24, columns - indent - 6), text = columns - indent - 6 - bar - 2, widest = 0;
    for (int i = 0; i < metric_count; ++i) widest = MAX(widest, cells(metrics[i].value));
    bool below = text < widest; // Too narrow to put the reading beside its bar.
    putchar('\n');
    for (int i = 0; i < metric_count; ++i) {
        const Metric *m = &metrics[i];
        bool narrow = indent < 12;
        row(narrow && !strcmp(m->name, "Memory") ? "Mem" : narrow && !strcmp(m->name, "Battery") ? "Batt" : m->name);
        printf("%s%3d%%%s  ", m->style, m->pct, reset);
        draw_meter(m->pct, MAX(1, bar), m->style == body ? accent : m->style);
        if (below) printf("\n%*s", indent, "");
        else printf("  ");
        int room = below ? columns - indent : text, used = cells(m->value);
        fputs(body, stdout);
        padded(m->value, MIN(used, room));
        int start = below ? used : widest;
        if (*m->detail && start + 3 + cells(m->detail) <= room)
            printf("%s%*s%s", dim, start - used + 3, "", m->detail);
        printf("%s\n", reset);
    }
    putchar('\n');
    if (has_load) {
        int cores = MAX(1, read_int("hw.ncpu"));
        row("Load");
        for (int i = 0; i < 3; ++i) {
            const char *const spans[] = {"1m", "5m", "15m"};
            field(3, i ? body : severity(loads[i] / cores, 1, 2), "%s %.2f", spans[i], loads[i]);
        }
        putchar('\n');
    }
}

static void masthead(const char *name, const char *model, const char *chip,
                     const char *os, const char *uptime) {
    char hardware[420], clock[32] = "";
    time_t now = time(NULL);
    strftime(clock, sizeof clock, "%H:%M:%S", localtime(&now));
    snprintf(hardware, sizeof hardware, "%s · %s · macOS %s", chip, model, os);
    int title = cells(name), info = cells(hardware);
    int right = cells(clock) + (*uptime ? 3 + cells(uptime) : 0);
    bool compact = 4 + MIN(title, 8) + right > columns;
    if (compact) right = cells(clock);
    bool split = 2 + title + 3 + info + 3 + right > columns;
    printf("\n  %s%s", ink, strong);
    int width = MAX(1, columns - 4 - right);
    padded(name, MIN(title, width));
    fputs(reset, stdout);
    int space = columns - 2 - MIN(title, width) - right;
    if (!split && !compact) {
        printf("   %s%s%s", dim, hardware, reset);
        space -= 3 + info;
    }
    printf("%*s", space, "");
    if (!compact && *uptime) printf("%s%s   ", dim, uptime);
    printf("%s%s%s\n", body, clock, reset);
    if (compact) {
        snprintf(hardware, sizeof hardware, "%s · %s", chip, model);
        printf("  %s", dim);
        padded(hardware, MIN(cells(hardware), columns - 2));
        printf("\n  macOS %s\n", os);
        if (*uptime) printf("  %s\n", uptime);
        fputs(reset, stdout);
    } else if (split) {
        printf("  %s", dim);
        padded(hardware, MIN(info, columns - 2));
        printf("%s\n", reset);
    }
}

static void host(void) {
    char name[256] = "?", chip[256] = "?", model[64] = "?", os[64] = "?";
    gethostname(name, sizeof name - 1);
    name[strcspn(name, ".")] = 0;
    read_sysctl("machdep.cpu.brand_string", chip, sizeof chip);
    read_sysctl("hw.model", model, sizeof model);
    read_sysctl("kern.osproductversion", os, sizeof os);
    char uptime[64] = "";
    struct timeval boot;
    if (read_sysctl("kern.boottime", &boot, sizeof boot)) {
        long up = time(NULL) - boot.tv_sec;
        snprintf(uptime, sizeof uptime, "up %ldd %ldh %ldm", up / 86400, up / 3600 % 24, up / 60 % 60);
    }
    printable(name);
    if (dashboard) masthead(name, model, chip, os, uptime);
    else printf("%s · %s · %s · macOS %s%s%s\n", name, model, chip, os, *uptime ? " · " : "", uptime);
}

static int number(CFTypeRef value) {
    int n;
    return value && CFGetTypeID(value) == CFNumberGetTypeID() &&
           CFNumberGetValue(value, kCFNumberIntType, &n) ? n : -1;
}

static void cpu(double total) {
    int cores = MAX(1, read_int("hw.ncpu"));
    int p = read_int("hw.perflevel0.physicalcpu"), e = read_int("hw.perflevel1.physicalcpu");
    int usage = MIN(100, (int)(total / cores + 0.5));
    char core_info[48], tasks[48];
    if (p > 0 && e > 0) snprintf(core_info, sizeof core_info, "%dP + %dE cores", p, e);
    else snprintf(core_info, sizeof core_info, "%d cores", cores);
    if (!dashboard) {
        heading("CPU");
        row("usage");
        plain_bar(usage);
        printf(" %d%%  %s\n", usage, core_info);
    }
    has_load = getloadavg(loads, 3) == 3;
    if (has_load) {
        int percent = (int)(loads[0] * 100 / cores);
        if (!dashboard) {
            row("load");
            printf("%.2f %.2f %.2f  (1/5/15 min, %d cores)\n", loads[0], loads[1], loads[2], cores);
        }
        if (percent > 100) warning("load %.2f on %d cores", loads[0], cores);
    }
    if (dashboard) {
        snprintf(tasks, sizeof tasks, "%zu processes", process_count);
        meter("CPU", usage, core_info, tasks);
    }
    CFDictionaryRef status = NULL;
    if (IOPMCopyCPUPowerStatus(&status) == kIOReturnSuccess && status) {
        int limit = number(CFDictionaryGetValue(status, CFSTR(kIOPMCPUPowerLimitProcessorSpeedKey)));
        if (limit >= 0 && limit < 100) {
            if (!dashboard) {
                row("thermal");
                printf("CPU limited to %d%%\n", limit);
            }
            warning("CPU throttled to %d%%", limit);
        }
        CFRelease(status);
    }
}

typedef struct {
    char wired[32], compressed[32], cached[32], swap[32];
    int available;
} Memory;

static Memory memory(void) {
    heading("Memory");
    int available = read_int("kern.memorystatus_level");
    Memory stats = {.available = available};
    vm_statistics64_data_t vm;
    mach_msg_type_number_t count = HOST_VM_INFO64_COUNT;
    uint64_t total;
    if (read_sysctl("hw.memsize", &total, sizeof total) && total &&
        host_statistics64(mach_host_self(), HOST_VM_INFO64, (host_info64_t)&vm, &count) == KERN_SUCCESS) {
        double page = vm_kernel_page_size;
        double used = (vm.internal_page_count - (double)vm.purgeable_count +
                       vm.wire_count + vm.compressor_page_count) * page;
        char amount[80], pressure[64] = "";
        int pct = (int)(used * 100 / total);
        snprintf(amount, sizeof amount, "%.1f / %.1f GB", used / GIB, total / GIB);
        snprintf(stats.wired, sizeof stats.wired, "%.1f", vm.wire_count * page / GIB);
        snprintf(stats.compressed, sizeof stats.compressed, "%.1f", vm.compressor_page_count * page / GIB);
        snprintf(stats.cached, sizeof stats.cached, "%.1f", vm.external_page_count * page / GIB);
        if (dashboard) {
            if (available >= 0 && available <= 100)
                snprintf(pressure, sizeof pressure, "%d%% pressure", 100 - available);
            meter("Memory", pct, amount, pressure);
        } else {
            row("used");
            plain_bar(pct);
            printf(" %s  wired %s · compressed %s · cached %s\n", amount, stats.wired, stats.compressed, stats.cached);
        }
    } else {
        warning("memory statistics unavailable");
    }
    if (available >= 0 && available <= 100) {
        if (!dashboard) {
            row("pressure");
            printf("%d%% (system says %d%% free)\n", 100 - available, available);
        }
        if (available < 25) warning("memory pressure %d%%", 100 - available);
    }
    struct xsw_usage swap;
    if (read_sysctl("vm.swapusage", &swap, sizeof swap)) {
        snprintf(stats.swap, sizeof stats.swap, "%.1f", swap.xsu_used / GIB);
        if (!dashboard) {
            row("swap");
            printf("%s GB\n", stats.swap);
        }
        if (swap.xsu_used > 4 * GIB) warning("swap %.1f GB", swap.xsu_used / GIB);
    }
    return stats;
}

static void disk(void) {
    struct statfs fs;
    heading("Disk");
    if ((statfs("/System/Volumes/Data", &fs) && statfs("/", &fs)) || !fs.f_blocks) {
        warning("disk statistics unavailable");
        return;
    }
    double total = (double)fs.f_blocks * fs.f_bsize;
    double available = (double)fs.f_bavail * fs.f_bsize;
    int pct = (int)((total - available) * 100 / total);
    char amount[80], space[48];
    snprintf(amount, sizeof amount, "%.1f / %.1f GB", (total - available) / GIB, total / GIB);
    snprintf(space, sizeof space, "%.1f GB free", available / GIB);
    if (dashboard) meter("Disk", pct, amount, space);
    else {
        row("/");
        plain_bar(pct);
        printf(" %s  %s\n", amount, space);
    }
    if (available < 30 * GIB) warning("disk %.1f GB free", available / GIB);
}

static int battery_cycles(void) {
    io_service_t service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"));
    if (!service) return -1;
    CFTypeRef value = IORegistryEntryCreateCFProperty(service, CFSTR("CycleCount"), NULL, 0);
    int cycles = number(value);
    if (value) CFRelease(value);
    IOObjectRelease(service);
    return cycles;
}

static void power(void) {
    CFTypeRef info = IOPSCopyPowerSourcesInfo();
    CFArrayRef sources = info ? IOPSCopyPowerSourcesList(info) : NULL;
    for (CFIndex i = 0; sources && i < CFArrayGetCount(sources); ++i) {
        CFDictionaryRef d = IOPSGetPowerSourceDescription(info, CFArrayGetValueAtIndex(sources, i));
        if (!d) continue;
        CFStringRef type = CFDictionaryGetValue(d, CFSTR(kIOPSTypeKey));
        if (!type || !CFEqual(type, CFSTR(kIOPSInternalBatteryType))) continue;
        int level = number(CFDictionaryGetValue(d, CFSTR(kIOPSCurrentCapacityKey)));
        int max = number(CFDictionaryGetValue(d, CFSTR(kIOPSMaxCapacityKey)));
        if (level < 0 || max <= 0) continue;
        int pct = (int)(100.0 * level / max + 0.5);
        CFStringRef source = CFDictionaryGetValue(d, CFSTR(kIOPSPowerSourceStateKey));
        bool on_battery = source && CFEqual(source, CFSTR(kIOPSBatteryPowerValue));
        bool charging = CFDictionaryGetValue(d, CFSTR(kIOPSIsChargingKey)) == kCFBooleanTrue;
        bool full = CFDictionaryGetValue(d, CFSTR(kIOPSIsChargedKey)) == kCFBooleanTrue || pct == 100;
        const char *state = on_battery ? "discharging" : charging ? "charging" : full ? "charged" : "not charging";
        int minutes = number(CFDictionaryGetValue(d, charging ? CFSTR(kIOPSTimeToFullChargeKey)
                                                             : CFSTR(kIOPSTimeToEmptyKey)));
        char time_left[40] = "", life[80] = "";
        if (minutes > 0) snprintf(time_left, sizeof time_left, "%d:%02d remaining", minutes / 60, minutes % 60);
        int cycles = battery_cycles();
        const char *supply = on_battery ? "Battery Power" : "AC Power";
        if (dashboard) {
            char detail[48] = "";
            if (minutes > 0 && (charging || on_battery))
                snprintf(life, sizeof life, "%dh %02dm %s", minutes / 60, minutes % 60,
                         charging ? "to full" : "left");
            else if (on_battery) strlcpy(life, "On battery", sizeof life);
            else snprintf(life, sizeof life, "AC · %s", state);
            if (cycles >= 0) snprintf(detail, sizeof detail, "%d cycles", cycles);
            meter("Battery", pct, life, detail);
        } else {
            heading("Power");
            row("battery");
            plain_bar(pct);
            printf(" %d%%  %s%s%s · %s", pct, state, *time_left ? ", " : "", time_left, supply);
            if (cycles >= 0) printf(" · %d cycles", cycles);
            putchar('\n');
        }
        if (on_battery && pct < 20) warning("battery %d%%", pct);
        break;
    }
    if (sources) CFRelease(sources);
    if (info) CFRelease(info);
}

static void memory_detail(Memory stats) {
    if (dashboard && (*stats.wired || *stats.swap)) {
        row("RAM");
        if (*stats.wired) {
            field(0, body, "%sG wired", stats.wired);
            field(2, body, "%sG %s", stats.compressed, columns - indent < 16 ? "comp." : "compressed");
            field(2, body, "%sG cached", stats.cached);
        }
        if (*stats.swap) field(2, body, "%sG swap", stats.swap);
        if (stats.available >= 0 && stats.available <= 100)
            field(2, body, "%d%% free", stats.available);
        putchar('\n');
    }
}

// Read ps and ipconfig through a pipe. No shell or temporary snapshots.
typedef struct { FILE *out; pid_t pid; } Reader;

static Reader start(char *const argv[]) {
    int pipefd[2];
    if (pipe(pipefd)) err(1, "pipe");
    posix_spawn_file_actions_t actions;
    if (posix_spawn_file_actions_init(&actions) ||
        posix_spawn_file_actions_adddup2(&actions, pipefd[1], STDOUT_FILENO) ||
        posix_spawn_file_actions_addclose(&actions, pipefd[0]) ||
        posix_spawn_file_actions_addclose(&actions, pipefd[1])) errx(1, "cannot set up pipe");
    Reader r = {0};
    int error = posix_spawnp(&r.pid, argv[0], &actions, NULL, argv, environ);
    posix_spawn_file_actions_destroy(&actions);
    close(pipefd[1]);
    if (error) {
        close(pipefd[0]);
        warnx("%s: %s", argv[0], strerror(error));
        return (Reader){0};
    }
    r.out = fdopen(pipefd[0], "r");
    if (!r.out) err(1, "fdopen");
    return r;
}

static bool finish(Reader r) {
    if (!r.out) return false;
    bool ok = !ferror(r.out);
    fclose(r.out);
    int status;
    while (waitpid(r.pid, &status, 0) < 0) if (errno != EINTR) return false;
    return ok && WIFEXITED(status) && WEXITSTATUS(status) == 0;
}

// macOS hides the network name from apps without Location Services. ipconfig
// reports it once `sudo ipconfig setverbose 1` has been run.
static bool wifi_name(const char *iface, char *ssid, size_t size) {
    CFStringRef key = CFStringCreateWithFormat(NULL, NULL, CFSTR("State:/Network/Interface/%s/AirPort"), iface);
    CFPropertyListRef airport = key ? SCDynamicStoreCopyValue(NULL, key) : NULL;
    if (key) CFRelease(key);
    if (!airport) return false;
    CFRelease(airport);
    *ssid = 0;
    Reader r = start((char *[]){"/usr/sbin/ipconfig", "getsummary", (char *)iface, NULL});
    char *line = NULL;
    size_t cap = 0;
    while (r.out && getline(&line, &cap, r.out) >= 0) {
        char *text = line + strspn(line, " \t");
        if (strncmp(text, "SSID : ", 7)) continue;
        text[strcspn(text, "\r\n")] = 0;
        if (strcmp(text + 7, "<redacted>")) strlcpy(ssid, text + 7, size);
        printable(ssid);
        break;
    }
    free(line);
    finish(r);
    return true;
}

static void network_address(int gap, const char *iface, const char *ip, const char *tag) {
    int width = columns - indent;
    int pair = cells(iface) + 2 + cells(ip);
    if (*tag && pair + 1 + cells(tag) <= width) {
        field(gap, body, "%s  %s %s", iface, ip, tag);
        return;
    }
    if (pair <= width) field(gap, body, "%s  %s", iface, ip);
    else {
        field(gap, body, "%s", iface);
        field(2, body, "%s", ip);
    }
    if (*tag) field(1, dim, "%s", tag);
}

static void network(void) {
    heading("Network");
    char iface[IF_NAMESIZE] = "", gateway[INET6_ADDRSTRLEN] = "?", ip[INET6_ADDRSTRLEN] = "";
    CFDictionaryRef route = SCDynamicStoreCopyValue(NULL, CFSTR("State:/Network/Global/IPv4"));
    int family = AF_INET;
    if (!route) {
        route = SCDynamicStoreCopyValue(NULL, CFSTR("State:/Network/Global/IPv6"));
        family = AF_INET6;
    }
    if (route) {
        CFStringRef name = CFDictionaryGetValue(route, kSCDynamicStorePropNetPrimaryInterface);
        CFStringRef router = CFDictionaryGetValue(route, family == AF_INET ? kSCPropNetIPv4Router : kSCPropNetIPv6Router);
        if (name) CFStringGetCString(name, iface, sizeof iface, kCFStringEncodingUTF8);
        if (router) CFStringGetCString(router, gateway, sizeof gateway, kCFStringEncodingUTF8);
        CFRelease(route);
    }
    struct ifaddrs *addresses = NULL;
    if (getifaddrs(&addresses) != 0) warning("network addresses unavailable");
    for (struct ifaddrs *a = addresses; a; a = a->ifa_next) {
        if (!a->ifa_addr || a->ifa_addr->sa_family != family || strcmp(a->ifa_name, iface)) continue;
        if (family == AF_INET) {
            inet_ntop(family, &((struct sockaddr_in *)a->ifa_addr)->sin_addr, ip, sizeof ip);
        } else {
            struct in6_addr *addr = &((struct sockaddr_in6 *)a->ifa_addr)->sin6_addr;
            if (IN6_IS_ADDR_LINKLOCAL(addr)) continue;
            inet_ntop(family, addr, ip, sizeof ip);
        }
        break;
    }
    if (dashboard) row(indent < 12 ? "Net" : "Network");
    char ssid[256];
    bool wifi = *iface && wifi_name(iface, ssid, sizeof ssid);
    if (dashboard && *iface) {
        network_address(0, iface, *ip ? ip : "no address", "");
        field(1, dim, "→ %s", gateway);
        if (wifi && *ssid) field(3, body, "Wi-Fi %s", ssid);
        else if (wifi) field(3, dim, "Wi-Fi name hidden");
    } else if (*iface) {
        row(iface);
        printf("%s  %sgateway %s%s", *ip ? ip : "no address", dim, gateway, reset);
        if (wifi) printf("  Wi-Fi %s", *ssid ? ssid : "(name hidden)");
        putchar('\n');
    } else {
        if (dashboard) field(0, alert, "offline");
        else { row("status"); puts("offline"); }
        warning("offline");
    }
    for (struct ifaddrs *a = addresses; a; a = a->ifa_next) {
        if (!a->ifa_addr || a->ifa_addr->sa_family != AF_INET || strncmp(a->ifa_name, "utun", 4)) continue;
        struct in_addr addr = ((struct sockaddr_in *)a->ifa_addr)->sin_addr;
        if (!inet_ntop(AF_INET, &addr, ip, sizeof ip)) continue;
        bool tailnet = (ntohl(addr.s_addr) & 0xffc00000) == 0x64400000; // 100.64.0.0/10
        // MagicDNS answers reverse lookups for tailnet addresses with this machine's name.
        char name[NI_MAXHOST] = "";
        struct sockaddr_in sin = {.sin_len = sizeof sin, .sin_family = AF_INET, .sin_addr = addr};
        if (tailnet && !getnameinfo((struct sockaddr *)&sin, sizeof sin, name, sizeof name, NULL, 0, NI_NAMEREQD)) {
            size_t n = strlen(name);
            if (n && name[n - 1] == '.') name[n - 1] = 0;
            printable(name);
        }
        if (dashboard) {
            putchar('\n');
            row("");
            network_address(0, a->ifa_name, ip, *name ? name : tailnet ? "tailnet" : "VPN");
        }
        else {
            row(a->ifa_name);
            printf("%s  %s%s%s\n", ip, tailnet ? "tailnet" : "VPN", *name ? " " : "", name);
        }
    }
    if (dashboard) putchar('\n');
    if (addresses) freeifaddrs(addresses);
}

typedef struct {
    int pid, ppid;
    size_t count; // Processes in this row after group_processes().
    double cpu;
    uint64_t rss;
    char name[64], label[128];
} Process;
static Process *processes;

// Listening TCP sockets owned by your user, one entry per process and port.
typedef struct {
    int pid, port;
    bool exposed;
    char name[32], label[128];
} Port;
static Port *ports;
static size_t port_count;

// Reuse one buffer across PIDs. Processes and sockets can vanish mid-snapshot.
static struct proc_fdinfo *fds;
static int fd_bytes;

static bool loopback(const struct in_sockinfo *in) {
    if (in->insi_vflag & INI_IPV4) return ntohl(in->insi_laddr.ina_46.i46a_addr4.s_addr) >> 24 == 127;
    const struct in6_addr *addr = &in->insi_laddr.ina_6;
    return IN6_IS_ADDR_LOOPBACK(addr) || (IN6_IS_ADDR_V4MAPPED(addr) && addr->s6_addr[12] == 127);
}

// AirPlay, Handoff and other macOS services listen as your user too.
static bool system_binary(int pid) {
    char path[PROC_PIDPATHINFO_MAXSIZE];
    if (proc_pidpath(pid, path, sizeof path) <= 0) return false;
    return !strncmp(path, "/System/", 8) || !strncmp(path, "/usr/libexec/", 13) || !strncmp(path, "/usr/sbin/", 10);
}

static void read_ports(int pid, const char *name) {
    int bytes = 0;
    do {
        if (bytes == fd_bytes) {
            if (fd_bytes > INT_MAX / 2) errx(1, "too many file descriptors");
            fd_bytes = fd_bytes ? 2 * fd_bytes : 256 * sizeof *fds;
            fds = realloc(fds, (size_t)fd_bytes);
            if (!fds) err(1, "file descriptors");
        }
        bytes = proc_pidinfo(pid, PROC_PIDLISTFDS, 0, fds, fd_bytes);
    } while (bytes == fd_bytes);
    int system = -1;
    for (int i = 0; i < bytes / (int)sizeof *fds; ++i) {
        if (fds[i].proc_fdtype != PROX_FDTYPE_SOCKET) continue;
        struct socket_fdinfo socket;
        if (proc_pidfdinfo(pid, fds[i].proc_fd, PROC_PIDFDSOCKETINFO, &socket, sizeof socket) != sizeof socket)
            continue;
        const struct tcp_sockinfo *tcp = &socket.psi.soi_proto.pri_tcp;
        if (socket.psi.soi_kind != SOCKINFO_TCP || tcp->tcpsi_state != TSI_S_LISTEN) continue;
        int port = ntohs((uint16_t)tcp->tcpsi_ini.insi_lport);
        // Apps pick ports in the dynamic range at random. Servers you start use lower ones.
        if (!port || port >= 49152) continue;
        if (system < 0) system = system_binary(pid);
        if (system) return;
        bool exposed = !loopback(&tcp->tcpsi_ini);
        size_t j = 0;
        while (j < port_count && (ports[j].pid != pid || ports[j].port != port)) ++j;
        if (j == port_count) {
            ports = realloc(ports, (port_count + 1) * sizeof *ports);
            if (!ports) err(1, "ports");
            ports[port_count] = (Port){.pid = pid, .port = port};
            // Servers such as redis and Next.js put an address or version in their title.
            char *short_name = ports[port_count].name;
            strlcpy(short_name, name, sizeof ports[port_count].name);
            for (char *s = strchr(short_name, ' '); s; s = strchr(s + 1, ' '))
                if (s[1] == '(' || (s[1] >= '0' && s[1] <= '9')) { *s = 0; break; }
            printable(ports[port_count++].name);
        }
        ports[j].exposed |= exposed;
    }
}

static bool interpreter(const char *name) {
    const char *const names[] = {"node", "bun", "deno", "ruby", "java", "bash", "zsh", "fish", "sh"};
    for (size_t i = 0; i < COUNT(names); ++i) if (!strcmp(name, names[i])) return true;
    // The macOS framework build is named "Python".
    return !strncasecmp(name, "python", 6) && !name[6 + strspn(name + 6, "0123456789.")];
}

static void append_arg(char *label, const char *arg) {
    const char *last = strrchr(arg, '/');
    if (last) {
        const char *parent = last;
        while (parent > arg && parent[-1] != '/') --parent;
        if (parent > arg && parent - 1 > arg) arg = parent;
    }
    strlcat(label, " ", 59);
    strlcat(label, arg, 59);
}

// Label interpreters with the script they run, so five "node" rows are distinguishable.
// KERN_PROCARGS2 returns argc, the executable path, padding, argv and the environment.
// Stop at argc. In particular, never use environment strings to label a process.
static void inspect_args(Process *p, const char *name, char *buf, size_t size) {
    if (!interpreter(name)) return;
    int mib[] = {CTL_KERN, KERN_PROCARGS2, p->pid};
    if (sysctl(mib, COUNT(mib), buf, &size, NULL, 0) || size <= sizeof(int)) return;
    int argc;
    memcpy(&argc, buf, sizeof argc);
    char *end = buf + size, *arg = memchr(buf + sizeof argc, 0, size - sizeof argc);
    if (!arg) return;
    while (arg < end && !*arg) ++arg;
    int labels = 2;
    for (int i = 0; i < argc && arg < end && labels; ++i) {
        char *next = memchr(arg, 0, (size_t)(end - arg));
        if (!next) break;
        if (i && (!strcmp(arg, "-c") || !strcmp(arg, "-lc") || !strcmp(arg, "-e") || !strcmp(arg, "--eval"))) break;
        if (i && *arg && *arg != '-') {
            append_arg(p->label, arg);
            --labels;
        }
        arg = next + 1;
    }
}

static double read_processes(Reader r) {
    if (!r.out) errx(1, "process list unavailable");
    int argmax = read_int("kern.argmax");
    if (argmax <= 0) errx(1, "invalid kern.argmax");
    char *args = malloc((size_t)argmax), *line = NULL;
    if (!args) err(1, "arguments");
    size_t cap = 0, allocated = 0;
    double total = 0;
    uid_t user = getuid();
    while (getline(&line, &cap, r.out) >= 0) {
        Process p = {.count = 1};
        unsigned uid;
        unsigned long long kb;
        int offset;
        if (sscanf(line, "%d %d %u %lf %llu %n", &p.pid, &p.ppid, &uid, &p.cpu, &kb, &offset) != 5) continue;
        char *name = line + offset;
        name[strcspn(name, "\r\n")] = 0;
        strlcpy(p.name, name, sizeof p.name);
        strlcpy(p.label, name, sizeof p.label);
        p.rss = kb * 1024;
        total += p.cpu;
        if (uid == user) {
            size_t first = port_count;
            read_ports(p.pid, name);
            inspect_args(&p, name, args, (size_t)argmax);
            for (size_t i = first; i < port_count; ++i)
                strlcpy(ports[i].label, strcmp(p.label, p.name) ? p.label : ports[i].name, sizeof ports[i].label);
        }
        if (process_count == allocated) {
            allocated = allocated ? allocated * 2 : 1024;
            processes = realloc(processes, allocated * sizeof *processes);
            if (!processes) err(1, "processes");
        }
        processes[process_count++] = p;
    }
    free(args);
    free(fds);
    free(line);
    if (!finish(r) || !process_count) errx(1, "process list unavailable");
    return total;
}

static void working_directory(int pid, char *dir, size_t size) {
    struct proc_vnodepathinfo info;
    *dir = 0;
    if (proc_pidinfo(pid, PROC_PIDVNODEPATHINFO, 0, &info, sizeof info) == sizeof info)
        strlcpy(dir, info.pvi_cdir.vip_path, size);
}

// Name the repository a process runs in, or its directory if there is no repository.
static void project_name(int pid, const char *label, char *name, size_t size) {
    char dir[MAXPATHLEN], marker[MAXPATHLEN + 8];
    const char *home = getenv("HOME");
    size_t base = home ? strlen(home) : 0;
    *name = 0;
    working_directory(pid, dir, sizeof dir);
    if (!base || strncmp(dir, home, base) || dir[base] != '/' || !strncmp(dir + base, "/Library/", 9)) return;
    strlcpy(name, strrchr(dir, '/') + 1, size);
    while (strlen(dir) > base) {
        struct stat info;
        char *last = strrchr(dir, '/');
        snprintf(marker, sizeof marker, "%s/.git", dir);
        if (!stat(marker, &info)) { strlcpy(name, last + 1, size); break; }
        *last = 0;
    }
    printable(name);
    if (!strcmp(name, label)) *name = 0;
}

static bool same_directory(int left, int right) {
    char a[MAXPATHLEN], b[MAXPATHLEN];
    working_directory(left, a, sizeof a);
    working_directory(right, b, sizeof b);
    return !strcmp(a, b);
}

// Combine worker pools into one row. Workers join a parent with the same name if they
// run the same script or, like Python's multiprocessing, do not name one. That row keeps
// the parent's PID. Identical siblings also combine, under the PID of the busiest one.
static void group_processes(void) {
    size_t n = process_count;
    size_t *owner = malloc(n * sizeof *owner);
    double *peak = malloc(n * sizeof *peak);
    if (!owner || !peak) err(1, "process groups");
    for (size_t i = 0; i < n; ++i) {
        const Process *p = &processes[i];
        owner[i] = i;
        peak[i] = p->cpu;
        for (size_t j = 0; p->ppid > 1 && j < n; ++j) {
            const Process *q = &processes[j];
            if (q->pid != p->ppid) continue;
            if (j != i && !strcmp(p->name, q->name) &&
                (!strcmp(p->label, q->label) || !strcmp(p->label, p->name))) owner[i] = j;
            break;
        }
    }
    // PIDs can be reused while ps runs, so bound the walk to the top of each pool.
    for (size_t i = 0; i < n; ++i) {
        size_t top = i, steps = 0;
        while (owner[top] != top && steps++ < n) top = owner[top];
        owner[i] = owner[top] == top ? top : i;
    }
    for (size_t i = 0; i < n; ++i) {
        const Process *p = &processes[i];
        if (owner[i] != i || p->ppid < 1) continue;
        for (size_t j = 0; j < i; ++j) {
            const Process *q = &processes[j];
            if (owner[j] != j || q->ppid != p->ppid || strcmp(p->label, q->label) ||
                !same_directory(p->pid, q->pid)) continue;
            owner[i] = j;
            break;
        }
    }
    for (size_t i = 0; i < n; ++i) {
        size_t top = owner[i];
        while (owner[top] != top) top = owner[top];
        if (top == i) continue;
        Process *p = &processes[i], *head = &processes[top];
        head->cpu += p->cpu;
        head->rss += p->rss;
        ++head->count;
        if (owner[i] == top && p->ppid == head->ppid && peak[i] > peak[top]) {
            peak[top] = peak[i];
            head->pid = p->pid;
        }
    }
    for (size_t i = 0; i < n; ++i) if (owner[i] == i) processes[group_count++] = processes[i];
    free(owner);
    free(peak);
}

static int by_port(const void *left, const void *right) {
    const Port *a = left, *b = right;
    return a->port != b->port ? a->port - b->port : a->pid - b->pid;
}

static bool ends_with(const char *s, const char *suffix) {
    size_t len = strlen(s), end = strlen(suffix);
    return len >= end && !strcmp(s + len - end, suffix);
}

static void shorten_label(char *name, size_t size, int width) {
    printable(name);
    if (!strncmp(name, "com.apple.", 10) && cells(name) > width)
        memmove(name, strrchr(name, '.') + 1, strlen(strrchr(name, '.')));
    if (cells(name) <= width) return;
    // The script's own name says more than its directory or its interpreter.
    char *slash = strchr(name, '/');
    if (slash) {
        char *word = slash;
        while (word > name && word[-1] != ' ') --word;
        memmove(word, slash + 1, strlen(slash));
        if (cells(name) > width) memmove(name, word, strlen(word) + 1);
        return;
    }
    // Keep the distinguishing part of long browser and Electron helper names.
    if (!strncmp(name, "Google Chrome", 13)) memmove(name, name + 7, strlen(name + 7) + 1);
    if (!strcmp(name, "Chrome for Testing")) strlcpy(name, "Chrome Testing", size);
    const char *helper = strstr(name, " Helper (");
    const char *role = strrchr(name, ' ');
    if (helper && role && ends_with(name, ")")) {
        ++role;
        if (*role == '(') ++role;
        char short_name[160];
        int app_length = !strncmp(name, "Chrome ", 7) ? 6 : (int)(helper - name);
        snprintf(short_name, sizeof short_name, "%.*s %.*s", app_length, name,
                 (int)strlen(role) - 1, role);
        strlcpy(name, short_name, size);
    }
}

// The process and port tables share a width, so their projects and PIDs line up.
static int table_width(void) { return MIN(columns - 2, 92); }
static int project_width(void) { return table_width() >= 64 ? 18 : 0; }

static void table_heading(const char *title, int width) {
    int project = project_width();
    printf("%s%s", ink, strong);
    padded(title, width - project);
    printf("%s%s", reset, dim);
    if (project) padded("PROJECT", project);
}

// Clip the name before its note, such as a worker count.
static void table_name(int pid, const char *label, const char *note, const char *style, int width) {
    char name[128], project[64];
    int column_width = project_width(), space = width - column_width - 2 - cells(note);
    strlcpy(name, label, sizeof name);
    shorten_label(name, sizeof name, space);
    int used = MAX(0, MIN(cells(name), space));
    fputs(body, stdout);
    padded(name, used);
    printf("%s%s%*s", style, note, space - used + 2, "");
    if (!column_width) return;
    project_name(pid, "", project, sizeof project);
    fputs(dim, stdout);
    padded(project, column_width - 2);
    printf("  ");
}

// Ports marked LAN accept connections from the network. The others are bound to localhost.
static void port_table(void) {
    int width = table_width() - 15;
    if (width < 10) width = 10;
    printf("\n  ");
    table_heading("Ports", width);
    printf("%7s%8s%s\n", "PORT", "PID", reset);
    if (!port_count) printf("  %snone%s\n", dim, reset);
    for (size_t i = 0; i < port_count; ++i) {
        const Port *p = &ports[i];
        printf("  ");
        table_name(p->pid, p->label, p->exposed ? " LAN" : "", caution, width);
        printf("%s%7d%s%8d%s\n", body, p->port, dim, p->pid, reset);
    }
}

static void open_ports(void) {
    heading("Ports");
    qsort(ports, port_count, sizeof *ports, by_port);
    if (dashboard) { port_table(); return; }
    if (!port_count) {
        row("");
        printf("%snone%s\n", dim, reset);
        return;
    }
    bool *done = calloc(port_count, sizeof *done);
    if (!done) err(1, "ports");
    for (size_t i = 0; i < port_count; ++i) {
        if (done[i]) continue;
        const Port *first = &ports[i];
        row(first->name);
        for (size_t j = i; j < port_count; ++j) {
            if (ports[j].pid != first->pid) continue;
            done[j] = true;
            printf("%s:%d ", ports[j].exposed ? "*" : "localhost", ports[j].port);
        }
        printf("(%d)\n", first->pid);
    }
    free(done);
}

static int by_cpu(const void *left, const void *right) {
    const Process *a = left, *b = right;
    if (a->cpu != b->cpu) return a->cpu < b->cpu ? 1 : -1;
    if (a->rss != b->rss) return a->rss < b->rss ? 1 : -1;
    return a->pid - b->pid;
}

static int by_rss(const void *left, const void *right) {
    const Process *a = left, *b = right;
    return a->rss == b->rss ? by_cpu(a, b) : a->rss < b->rss ? 1 : -1;
}

static void process_table(bool memory, size_t n) {
    int total = table_width();
    bool compact = total < 44; // Keep only the PID and the column being ranked.
    int width = total - (compact ? 16 : 24);
    printf("\n  ");
    table_heading(memory ? compact ? "Memory" : "Top memory" : compact ? "CPU" : "Top CPU", width);
    printf("%7s", "PID");
    // printf pads by bytes, so align these by hand.
    if (!compact || !memory) fputs(memory ? "      CPU" : "    CPU ↓", stdout);
    if (!compact || memory) fputs(compact ? "    MEM ↓" : memory ? "   MEM ↓" : "     MEM", stdout);
    printf("%s\n", reset);
    uint64_t installed = 0;
    if (!read_sysctl("hw.memsize", &installed, sizeof installed) || !installed) installed = UINT64_MAX;
    for (size_t i = 0; i < n; ++i) {
        const Process *p = &processes[i];
        char count[24] = "", size[24];
        if (p->count > 1) snprintf(count, sizeof count, " ×%zu", p->count);
        if (p->rss >= GIB) snprintf(size, sizeof size, "%.1f GB", p->rss / GIB);
        else snprintf(size, sizeof size, "%llu MB", p->rss / MIB);
        printf("  ");
        table_name(p->pid, p->label, count, dim, width);
        printf("%s%7d", dim, p->pid);
        if (!compact || !memory) printf("%s%8.1f%%", memory ? dim : severity(p->cpu, 100, INFINITY), p->cpu);
        if (!compact || memory) printf("%s%*s", !memory ? dim : severity((double)p->rss / installed, 0.15, INFINITY), compact ? 9 : 8, size);
        printf("%s\n", reset);
    }
}

static void rankings(size_t limit) {
    size_t n = MIN(limit, group_count);
    if (dashboard && !n) return;
    for (int memory = 0; memory <= 1; ++memory) {
        qsort(processes, group_count, sizeof *processes, memory ? by_rss : by_cpu);
        if (dashboard) {
            process_table(memory, n);
            continue;
        }
        if (memory) heading("Top memory");
        else printf("\nTop CPU (%zu processes)\n", process_count);
        for (size_t i = 0; i < n; ++i) {
            Process *p = &processes[i];
            char project[64];
            project_name(p->pid, p->label, project, sizeof project);
            printf("  %5.1f%%  %6llu MB  %s", p->cpu, p->rss / MIB, printable(p->label));
            if (p->count > 1) printf(" ×%zu", p->count);
            printf("%s%s (%d)\n", *project ? " · " : "", project, p->pid);
        }
    }
}

static void usage(FILE *out) {
    fputs("sys - brief summary of the whole system (macOS)\n"
          "Usage: sys [-n N]   N = rows in the top-process lists (default 5)\n", out);
}

int main(int argc, char **argv) {
    size_t limit = 5;
    if (argc == 2 && (!strcmp(argv[1], "-h") || !strcmp(argv[1], "--help"))) {
        usage(stdout);
        return 0;
    }
    if (argc != 1) {
        if (argc != 3 || strcmp(argv[1], "-n") || !*argv[2] || argv[2][strspn(argv[2], "0123456789")]) {
            usage(stderr);
            return 2;
        }
        errno = 0;
        limit = strtoul(argv[2], NULL, 10);
        if (errno) { usage(stderr); return 2; }
    }
    display_init();

    // ps localizes its decimal separator. Parse its numbers consistently, retaining UTF-8 names.
    if (setenv("LC_ALL", "en_US.UTF-8", 1)) err(1, "LC_ALL");
    setlocale(LC_CTYPE, "");
    // ps can report other users' CPU and RSS, which unprivileged libproc callers cannot.
    Reader ps = start((char *[]){"/bin/ps", "-Acww", "-o", "pid=,ppid=,uid=,%cpu=,rss=,comm=", NULL});
    double total = read_processes(ps);
    group_processes();

    host();
    cpu(total);
    Memory stats = memory();
    disk();
    power();
    if (dashboard) overview();
    memory_detail(stats);
    network();
    open_ports();
    rankings(limit);
    if (dashboard) {
        printf("\n  %s%s%s%s\n", *warnings ? caution : ink, strong,
               *warnings ? "Needs attention" : "Nothing needs attention", reset);
        char *rest = warnings, *line;
        while (*warnings && (line = strsep(&rest, "\n"))) {
            printf("  %s", body);
            padded(line, MIN(cells(line), columns - 2));
            printf("%s\n", reset);
        }
    } else if (*warnings) printf("\n⚠ %s\n", warnings);
    else puts("\n✓ nothing needs attention");

    free(ports);
    free(processes);
    return 0;
}
