/* ============================ 1. 容器扫描 ============================ */

static char g_name[MAX_ENTRIES][MAX_PATH];
static i64 g_size[MAX_ENTRIES];
static unsigned g_mtime[MAX_ENTRIES];
static unsigned char g_dir[MAX_ENTRIES];
static int g_count;
static int g_walkTruncated;   /* 路径超长/深度/条数上限被跳过的条目数,明示不静默 */
static char g_root[MAX_PATH];
static char g_exportsDir[MAX_PATH];
static char g_bundleID[160] = "unknown";

static void walk(id_t fm, const char *base, const char *rel, int depth) {
    if (!fm || !base || !base[0] || !rel) return;
    if (depth > 12 || g_count >= MAX_ENTRIES) { g_walkTruncated++; return; }
    char full[MAX_PATH];
    int fw = rel[0] ? snprintf(full, sizeof(full), "%s/%s", base, rel)
                    : snprintf(full, sizeof(full), "%s", base);
    if (fw < 0 || fw >= (int)sizeof(full)) { g_walkTruncated++; return; }

    id_t list = m2(fm, "contentsOfDirectoryAtPath:error:", ns(full), NULL);
    if (!list) return;
    unsigned long n = countOf(list);
    for (unsigned long i = 0; i < n && g_count < MAX_ENTRIES; i++) {
        const char *name = utf8(atIndex(list, i));
        if (!name[0]) continue;
        char childRel[MAX_PATH];
        int rw = rel[0] ? snprintf(childRel, sizeof(childRel), "%s/%s", rel, name)
                        : snprintf(childRel, sizeof(childRel), "%s", name);
        char childFull[MAX_PATH];
        int cw = snprintf(childFull, sizeof(childFull), "%s/%s", base, childRel);
        if (rw < 0 || rw >= (int)sizeof(childRel) ||
            cw < 0 || cw >= (int)sizeof(childFull)) {
            g_walkTruncated++;   /* 截断路径不记录不递归,防记错文件 */
            continue;
        }

        id_t attrs = m2(fm, "attributesOfItemAtPath:error:", ns(childFull), NULL);
        if (!attrs) continue;

        id_t type = m1(attrs, "objectForKey:", ns("NSFileType"));
        int isDir = (type && mBool(type, "isEqualToString:", ns("NSFileTypeDirectory"))) ? 1 : 0;

        id_t sizeNum = m1(attrs, "objectForKey:", ns("NSFileSize"));
        id_t dateObj = m1(attrs, "objectForKey:", ns("NSFileModificationDate"));

        if (snprintf(g_name[g_count], MAX_PATH, "%s", childRel) >= MAX_PATH) {
            g_walkTruncated++; continue;
        }
        g_size[g_count] = sizeNum ? mLL(sizeNum, "longLongValue") : 0;
        g_mtime[g_count] = dateObj ? (unsigned)mDouble(dateObj, "timeIntervalSince1970") : 0;
        g_dir[g_count] = (unsigned char)isDir;
        g_count++;

        if (isDir) walk(fm, base, childRel, depth + 1);
    }
}

extern char *getenv(const char *);
static void preparePaths(void) {
    id_t fm = filesDefaultManager();
    id_t home = fm ? m0(fm, "homeDirectoryForCurrentUser") : NULL;
    id_t path = home ? m0(home, "path") : NULL;
    const char *hp = path ? utf8(path) : "";
    if (!hp[0]) hp = getenv("HOME") ? getenv("HOME") : "";
    /* 拿不到沙盒根绝不回退 "/":那会把导出/数据库写到系统根。
       留空,调用方以 g_root[0] 判不可用并明示。 */
    if (!hp[0] || !strcmp(hp, "/") ||
        snprintf(g_root, sizeof(g_root), "%s", hp) >= (int)sizeof(g_root)) {
        g_root[0] = 0; g_exportsDir[0] = 0;
        crumbLog("preparePaths 沙盒根不可用,路径留空不回退根目录");
        return;
    }
    if (snprintf(g_exportsDir, sizeof(g_exportsDir),
                 "%s/Documents/exports", g_root) >= (int)sizeof(g_exportsDir)) {
        g_root[0] = 0; g_exportsDir[0] = 0;
        crumbLog("preparePaths 导出路径超长,路径留空");
        return;
    }
    /* 下载路径看不到定案:muse-downloads旧版只在下载落盘时才建,
       下载全失败(TLS)时目录根本不存在,用户去文件App找不到。
       2026-12-25用户定路径:启动即建 Documents/muse-downloads 并放说明,
       文件App里 IDIconStudio→muse-downloads 恒可见,不再藏进 exports。
       旧目录( exports 下同名文件夹)已有文件启动时迁到新目录:
       新目录没有同名才 rename 搬过去,同名不覆盖不删旧件。 */
    { char d[MAX_PATH];
      snprintf(d, sizeof(d), "%s/Documents", g_root); mkdir(d, 0755);
      mkdir(g_exportsDir, 0755);
      snprintf(d, sizeof(d), "%s/Documents/muse-downloads", g_root);
      mkdir(d, 0755);
      { char oldDir[MAX_PATH];
        snprintf(oldDir, sizeof(oldDir), "%s/muse-downloads", g_exportsDir);
        id_t list = fm ? m2(fm, "contentsOfDirectoryAtPath:error:", ns(oldDir), NULL) : NULL;
        unsigned long n = list ? countOf(list) : 0;
        for (unsigned long i = 0; i < n; i++) {
            const char *nm = utf8(atIndex(list, i));
            if (!nm[0] || !strcmp(nm, "下载说明.txt")) continue;
            char src[MAX_PATH], dst[MAX_PATH];
            snprintf(src, sizeof(src), "%s/%s", oldDir, nm);
            snprintf(dst, sizeof(dst), "%s/%s", d, nm);
            if (access(dst, F_OK) != 0) rename(src, dst);
        } }
      char note[MAX_PATH];
      snprintf(note, sizeof(note), "%s/下载说明.txt", d);
      { FILE *fp = fopen(note, "wb");
        if (fp) {
            fputs("Chat 页下载的 zip、图片、视频都保存在这个文件夹。\n"
                  "路径：文件 App → 我的 iPhone → IDIconStudio → muse-downloads\n"
                  "点「跳转 IconPack」只是打开 IconPack，文件仍保存在这里，不会被删。\n", fp);
            fclose(fp);
        } } }

    id_t bundle = m0(K("NSBundle"), "mainBundle");
    id_t ident = bundle ? m0(bundle, "bundleIdentifier") : NULL;
    const char *s = ident ? utf8(ident) : "";
    snprintf(g_bundleID, sizeof(g_bundleID), "%s", s[0] ? s : "unknown");
}

static void scanContainer(void) {
    g_count = 0; g_walkTruncated = 0;
    if (!g_root[0]) preparePaths();
    if (!g_root[0]) return;
    walk(filesDefaultManager(), g_root, "", 0);
    if (g_walkTruncated > 0)
        crumbLog("scanContainer 跳过超长/超限条目 %d 个 count=%d",
                 g_walkTruncated, g_count);
}

/* ============================ 2. 格式化 ============================ */


/* 1970 秒 → DOS 日期/时间（纯算术换算，不依赖 gmtime） */
static void dosStamp(unsigned epoch, unsigned *dosDate, unsigned *dosTime) {
    unsigned long long days = (unsigned long long)epoch / 86400ULL;
    unsigned long long secs = (unsigned long long)epoch % 86400ULL;
    unsigned long long z = days + 719468ULL;
    unsigned long long era = z / 146097ULL;
    unsigned long long doe = z - era * 146097ULL;
    unsigned long long yoe = (doe - doe / 1460ULL + doe / 36524ULL - doe / 146096ULL) / 365ULL;
    unsigned long long y = yoe + era * 400ULL;
    unsigned long long doy = doe - (365ULL * yoe + yoe / 4ULL - yoe / 100ULL);
    unsigned long long mp = (5ULL * doy + 2ULL) / 153ULL;
    unsigned long long d = doy - (153ULL * mp + 2ULL) / 5ULL + 1ULL;
    unsigned long long m = mp < 10ULL ? mp + 3ULL : mp - 9ULL;
    if (m <= 2ULL) y += 1ULL;
    int year = (int)y;
    if (year < 1980) year = 1980;
    if (year > 2107) year = 2107;
    unsigned hh = (unsigned)(secs / 3600ULL);
    unsigned mm = (unsigned)((secs % 3600ULL) / 60ULL);
    unsigned ss = (unsigned)(secs % 60ULL);
    *dosTime = (unsigned)((hh << 11) | (mm << 5) | (ss / 2));
    *dosDate = (unsigned)(((unsigned)(year - 1980) << 9) | ((unsigned)m << 5) | (unsigned)d);
}

/* epoch → 本地时间（之前直接用 UTC，文件名比手机时间慢 8 小时） */
static unsigned nowLocal(void) {
    unsigned base = (unsigned)mDouble(m0(K("NSDate"), "date"), "timeIntervalSince1970");
    id_t tz = K("NSTimeZone") ? m0(K("NSTimeZone"), "localTimeZone") : NULL;
    long off = tz ? (long)mLL(tz, "secondsFromGMT") : 0;
    if (off < -14 * 3600 || off > 14 * 3600) off = 0;
    return (unsigned)((long)base + off);
}
/* ---------- Core 日志(P4 结构化:分级+内存环+滚动文件+写入时脱敏) ----------
   级别:T 面包屑(函数跳转/传参摘要) I 信息 W 警告 E 错误。
   落盘 Documents/exports/app-log.txt 追加写、超 384KB 滚动截到最近约 256KB;
   内存环保留最近 1024 条供导出/崩溃定位。写入时即脱敏 cookie/token/密码/
   密钥/订阅节点链接的值,导出时再脱敏一遍(双保险),绝不落凭证原文。 */
#define CE_LOG_RING_N 1024 /* build321 环加大防Muse诊断被刷屏顶掉 */
static char g_logRing[CE_LOG_RING_N][512];
static volatile int g_logRingHead;   /* 下一写入位 */
/* 脱敏口径:authorization/cookie 的值可含空格与分号(Bearer xxx、a=1; b=2),
   掩到行尾或引号止;bearer 及其余关键字跳过 :/=/is 等连接词后掩一词。 */
static char *ceLogMaskValue(char *v, int toEol) {
    while (*v == ' ' || *v == '\t' || *v == ':' || *v == '=' ||
           *v == '"' || *v == '\'') v++;
    if (!toEol && (v[0] == 'i' || v[0] == 'I') && (v[1] == 's' || v[1] == 'S') &&
        (v[2] == ' ' || v[2] == ':' || v[2] == '=')) {
        v += 2;   /* "password is xxx" 的连接词 is 不是值 */
        while (*v == ' ' || *v == '\t' || *v == ':' || *v == '=' ||
               *v == '"' || *v == '\'') v++;
    }
    while (*v && *v != '\n' && *v != '\r' && *v != '"' && *v != '\'' &&
           (toEol || (*v != ' ' && *v != '\t' && *v != ',' && *v != ';')))
        *v++ = '*';
    return v;
}
static void ceLogRedact(char *msg) {
    static const char *keys[] = { "authorization", "cookie", "bearer",
        "token", "password", "passwd", "secret", "api-key", "apikey", "api_key", "pwd", "session",
        "ss://", "vmess://", "vless://", "trojan://", "hysteria2://",
        "tuic://", NULL };
    for (int k = 0; keys[k]; k++) {
        size_t kl = strlen(keys[k]);
        int toEol = k < 2;   /* authorization / cookie */
        for (char *p = msg; *p; p++) {
            size_t i = 0;
            while (i < kl && p[i] &&
                   (p[i] >= 'A' && p[i] <= 'Z' ? p[i] + 32 : p[i]) == keys[k][i]) i++;
            if (i != kl) continue;
            char *v = ceLogMaskValue(p + kl, toEol);
            if (v > p + kl) p = v - 1;
        }
    }
}
static volatile int g_appLogLock;
static void ceLogRingPush(const char *line) {   /* 调用方持 g_appLogLock */
    int slot = g_logRingHead % CE_LOG_RING_N;
    snprintf(g_logRing[slot], sizeof(g_logRing[slot]), "%s", line);
    g_logRingHead++;
}
static void ceLogRingWrite(FILE *fp) {
    /* 持锁整环快照后放锁再写文件:防并发 ceLogWrite 撕裂行/槽位错位,
       也不在锁内做文件 IO 堵日志写入方。快照失败则逐行持锁拷贝。 */
    char (*snap)[512] = (char (*)[512])calloc(CE_LOG_RING_N, 512);
    int n = 0;
    if (snap) {
        while (!__sync_bool_compare_and_swap(&g_appLogLock, 0, 1)) usleep(200);
        int total = g_logRingHead;
        n = total < CE_LOG_RING_N ? total : CE_LOG_RING_N;
        for (int i = 0; i < n; i++)
            memcpy(snap[i], g_logRing[(total - n + i) % CE_LOG_RING_N], 512);
        __sync_lock_release(&g_appLogLock);
    }
    if (!snap) {
        while (!__sync_bool_compare_and_swap(&g_appLogLock, 0, 1)) usleep(200);
        int total = g_logRingHead;
        n = total < CE_LOG_RING_N ? total : CE_LOG_RING_N;
        __sync_lock_release(&g_appLogLock);
    }
    for (int i = 0; i < n; i++) {
        char line[512];
        if (snap) {
            memcpy(line, snap[i], sizeof(line));
            line[sizeof(line) - 1] = 0;
        } else {
            while (!__sync_bool_compare_and_swap(&g_appLogLock, 0, 1)) usleep(200);
            int total = g_logRingHead;
            int m = total < CE_LOG_RING_N ? total : CE_LOG_RING_N;
            int slot = m > 0 ? (total - m + (i < m ? i : m - 1)) % CE_LOG_RING_N : 0;
            snprintf(line, sizeof(line), "%s", m > 0 ? g_logRing[slot] : "");
            __sync_lock_release(&g_appLogLock);
            if (!line[0]) continue;
        }
        ceLogRedact(line);
        fwrite(line, 1, strlen(line), fp);
        if (!strchr(line, '\n')) fputs("\n", fp);
    }
    free(snap);
}
static void appLogPath(char *out, size_t cap) {
    snprintf(out, cap, "%s/Documents/exports/app-log.txt", g_root);
}
static int ceWriteAll(int fd, const char *buf, size_t n) {
    size_t off = 0;
    while (off < n) {
        long w = write(fd, buf + off, n - off);
        if (w < 0 && errno == 4) continue;   /* EINTR */
        if (w <= 0) return 0;
        off += (size_t)w;
    }
    return 1;
}
static volatile int g_appLogSeq;
static volatile int g_appLogIoLock;   /* 只串行文件写/滚动,不挡 ring 与格式化 */
static char g_logBuf[8192]; static int g_logBufN, g_logBufLines;
static void ceLogWriteEx(char level, int noBatch, const char *fmt, va_list_t ap0) {
    if (!g_root[0] || !fmt) return;
    /* 格式化/脱敏在锁外;自旋锁只护 ring 与攒批缓冲,文件 IO 走独立锁 */
    char msg[900];
    vsnprintf(msg, sizeof(msg), fmt, ap0);
    ceLogRedact(msg);
    /* build321 diag刷屏节流:同内容(前100字)2s内重复只计数不入环,
       防豆包diag/补偿刷屏顶掉Muse段;Muse诊断行永不节流。
       旧版只记上一条,两条不同diag交替(A/B/A/B)即可绕过节流全进
       1024环;改16槽表(key+时刻+dup计数),过期再来时在行尾附合并
       次数,被节流掉的条数不再静默丢失。表用独立自旋锁护(多线程
       调用),锁内只做表操作不做文件IO。 */
    { int isClaude321 = !strstr(msg, "doubao") && (strstr(msg, "Muse") ||
          strstr(msg, "build320门") || strstr(msg, "桥post") ||
          strstr(msg, "Muse提交") || strstr(msg, "build322 Muse")); /* build322 过滤只收Claude行,doubao收链不误入 */
      if (!isClaude321 && level == 'T') {
          static volatile int diagThrottleLock;
          static struct { char key[128]; unsigned at; int dup; } diagSlots[16];
          char key321[128]; snprintf(key321, sizeof(key321), "%.100s", msg);
          unsigned nowS321 = nowLocal();
          int throttled321 = 0, merged321 = 0;
          while (!__sync_bool_compare_and_swap(&diagThrottleLock, 0, 1)) usleep(200);
          { int hit = -1, empty = -1, oldest = -1, oldestNoDup = -1;
            for (int i = 0; i < 16; i++) {
                if (!diagSlots[i].key[0]) { if (empty < 0) empty = i; continue; }
                if (strcmp(key321, diagSlots[i].key) == 0) { hit = i; break; }
                if (oldest < 0 || diagSlots[i].at < diagSlots[oldest].at) oldest = i;
                if (!diagSlots[i].dup &&
                    (oldestNoDup < 0 || diagSlots[i].at < diagSlots[oldestNoDup].at))
                    oldestNoDup = i;
            }
            if (hit >= 0) {
                if (nowS321 >= diagSlots[hit].at &&
                    nowS321 - diagSlots[hit].at < 2) {
                    diagSlots[hit].dup++; throttled321 = 1;
                } else {
                    merged321 = diagSlots[hit].dup;
                    diagSlots[hit].dup = 0; diagSlots[hit].at = nowS321;
                }
            } else {
                /* 满表淘汰最旧槽(优先淘汰无待报dup的,少丢合并计数) */
                int idx = empty >= 0 ? empty
                        : (oldestNoDup >= 0 ? oldestNoDup : oldest);
                snprintf(diagSlots[idx].key, sizeof(diagSlots[idx].key),
                         "%s", key321);
                diagSlots[idx].at = nowS321; diagSlots[idx].dup = 0;
            } }
          __sync_lock_release(&diagThrottleLock);
          if (throttled321) return;
          if (merged321 > 0) {
              size_t ml = strlen(msg);
              if (ml < sizeof(msg))
                  snprintf(msg + ml, sizeof(msg) - ml,
                           " (2s内合并重复 %d 条)", merged321);
          }
      }
      /* build321 Muse诊断单独持久落盘,不被其他家刷掉。旧版每行
         fopen/fclose 在热路径;改静态 FILE* 常开+计数,每64行查一次
         大小轮转(超512KB改名 .1 重开),写后 fflush 保崩溃证据。
         独立锁只护 FILE*(与节流表锁分开,文件IO不堵节流判定)。 */
      if (isClaude321 && g_root[0]) {
          static volatile int claudeDiagLock;
          static FILE *claudeDiagFp;
          static char claudeDiagPath[MAX_PATH];
          static int claudeDiagLines;
          while (!__sync_bool_compare_and_swap(&claudeDiagLock, 0, 1)) usleep(200);
          if (!claudeDiagFp) {
              snprintf(claudeDiagPath, sizeof(claudeDiagPath),
                       "%s/Documents/exports/claude-diag.txt", g_root);
              claudeDiagFp = fopen(claudeDiagPath, "a");
              claudeDiagLines = 0;
              /* 上个会话遗留的超大文件开局先轮转,不等64行 */
              if (claudeDiagFp && fseek(claudeDiagFp, 0, SEEK_END) == 0 &&
                  ftell(claudeDiagFp) > 512L * 1024) {
                  char old321[MAX_PATH];
                  snprintf(old321, sizeof(old321), "%s.1", claudeDiagPath);
                  fclose(claudeDiagFp); unlink(old321);
                  rename(claudeDiagPath, old321);
                  claudeDiagFp = fopen(claudeDiagPath, "a");
              }
          }
          if (claudeDiagFp) {
              fprintf(claudeDiagFp, "%s\n", msg);
              fflush(claudeDiagFp);
              if ((++claudeDiagLines & 63) == 0 &&
                  fseek(claudeDiagFp, 0, SEEK_END) == 0 &&
                  ftell(claudeDiagFp) > 512L * 1024) {
                  char old321[MAX_PATH];
                  snprintf(old321, sizeof(old321), "%s.1", claudeDiagPath);
                  fclose(claudeDiagFp); unlink(old321);
                  rename(claudeDiagPath, old321);
                  claudeDiagFp = fopen(claudeDiagPath, "a");
              }
          }
          __sync_lock_release(&claudeDiagLock);
      } }
    unsigned now = nowLocal();
    unsigned dd = 0, dt = 0; dosStamp(now, &dd, &dt);
    char line[1024];
    int seq = __sync_add_and_fetch(&g_appLogSeq, 1);
    int n = snprintf(line, sizeof(line), "[%04u-%02u-%02u %02u:%02u:%02u #%d %c] %s\n",
        (unsigned)(dd >> 9) + 1980u, (unsigned)(dd >> 5) & 0x0Fu, (unsigned)dd & 0x1Fu,
        (unsigned)dt >> 11, ((unsigned)dt >> 5) & 0x3Fu, ((unsigned)dt & 0x1Fu) * 2u, seq, level, msg);
    if (n <= 0) return;
    int lineN = (int)((size_t)n < sizeof(line) ? (size_t)n : sizeof(line) - 1);
    char flush[8192]; int flushN = 0;
    while (!__sync_bool_compare_and_swap(&g_appLogLock, 0, 1)) usleep(200);
    ceLogRingPush(line);
    if (!noBatch && level == 'T' && g_logBufLines < 15 &&
        g_logBufN + lineN < (int)sizeof(g_logBuf)) {
        memcpy(g_logBuf + g_logBufN, line, (size_t)lineN);
        g_logBufN += lineN; g_logBufLines++;
        __sync_lock_release(&g_appLogLock); return;
    }
    if (g_logBufN > 0) {
        memcpy(flush, g_logBuf, (size_t)g_logBufN);
        flushN = g_logBufN; g_logBufN = 0; g_logBufLines = 0;
    }
    __sync_lock_release(&g_appLogLock);
    while (!__sync_bool_compare_and_swap(&g_appLogIoLock, 0, 1)) usleep(200);
    static int logDirReady = 0;
    if (!logDirReady) { char dir[MAX_PATH]; snprintf(dir, sizeof(dir), "%s/Documents/exports", g_root); mkdir(dir, 0755); logDirReady = 1; }
    char path[MAX_PATH]; appLogPath(path, sizeof(path));
    static int logFd = -1; static int logLines = 0;
    if (logFd < 0) logFd = open(path, O_WRONLY | O_CREAT | O_APPEND, 0644);
    if (logFd >= 0) {
        if (flushN > 0) ceWriteAll(logFd, flush, (size_t)flushN);
        ceWriteAll(logFd, line, (size_t)lineN);
        int fd = -1;
        if ((++logLines & 63) == 0) fd = open(path, 0);
        if (fd >= 0) {
            static char tail[262144];
            long r;
            long total = (long)lseek(fd, 0, SEEK_END);
            close(fd);
            if (total > 393216) {
                fd = open(path, 0);
                if (fd >= 0) {
                    long skip = total - 262144, got = 0;
                    char sink[8192];
                    while (skip > 0 && (r = read(fd, sink, skip > (long)sizeof(sink) ? sizeof(sink) : (size_t)skip)) > 0) skip -= r;
                    while (got < (long)sizeof(tail) && (r = read(fd, tail + got, sizeof(tail) - (size_t)got)) > 0) got += r;
                    close(fd);
                    long start = 0;
                    while (start < got && tail[start] != '\n') start++;
                    if (start < got) start++;
                    char tmpPath[MAX_PATH];
                    snprintf(tmpPath, sizeof(tmpPath), "%s.tmp", path);
                    fd = open(tmpPath, O_WRONLY | O_CREAT | O_TRUNC, 0644);
                    int rotOk = fd >= 0 &&
                        ceWriteAll(fd, tail + start, (size_t)(got - start));
                    if (fd >= 0 && close(fd) != 0) rotOk = 0;
                    if (rotOk) {
                        if (logFd >= 0) { close(logFd); logFd = -1; }
                        if (rename(tmpPath, path) != 0) unlink(tmpPath);
                        logFd = open(path, O_WRONLY | O_CREAT | O_APPEND, 0644);
                    } else unlink(tmpPath);
                }
            }
        }
    }
    __sync_lock_release(&g_appLogIoLock);
}
/* 面包屑：关键函数入口/出口、传参、切页、定时器、回调全记，同步落盘，
   崩前最后一条即定位点。只记函数名/计数/代次/状态，绝不记凭证/内容。 */
static void ceLogWrite(char level, const char *fmt, va_list_t ap0) {
    ceLogWriteEx(level, 0, fmt, ap0);
}
void ceLogWriteFmt(char level, const char *fmt, ...) {
    va_list_t ap; __builtin_va_start(ap, fmt);
    ceLogWrite(level, fmt, ap);
    __builtin_va_end(ap);
}
/* Swift 音乐宿主无桥接头、调不了 C 变参:非变参导出供
   @_silgen_name 直连,歌词等宿主日志走同一 ceLog 落盘/导出
   (app-log.txt + 内存环),不再只打 NSLog 导出里看不见。
   msg 恒作 %s 实参,内容里的 % 不当格式串。 */
void ceLogCStr(char level, const char *msg) {
    if (msg && msg[0]) ceLogWriteFmt(level, "%s", msg);
}
static void ceLogWriteFmtDirect(char level, const char *fmt, ...) {
    va_list_t ap; __builtin_va_start(ap, fmt);
    ceLogWriteEx(level, 1, fmt, ap);   /* 面包屑直写不攒批:崩前最后一条必须已落盘 */
    __builtin_va_end(ap);
}
static void appLog(const char *fmt, ...) {
    va_list_t ap; __builtin_va_start(ap, fmt);
    ceLogWrite('I', fmt, ap);
    __builtin_va_end(ap);
}
/* 崩溃面包屑快照:signal handler 里只能 async-signal-safe 地 write,
   故最后一条面包屑/eval 代次/删除 stage 常驻定长缓冲+长度,崩时直写。 */
static char g_ceLastCrumb[256];
static volatile int g_ceLastCrumbLen;
static volatile long g_ceEvalGenLast;
static char g_ceDelStage[64];
static volatile int g_ceDelStageLen;
static void ceCrumbSnapshot(const char *s) {
    if (!s) return;
    char tmp[256];   /* 快照会被 signal handler 直写,落快照前先脱敏 */
    int n = 0;
    while (s[n] && n < 240) { tmp[n] = s[n]; n++; }
    tmp[n] = 0;
    ceLogRedact(tmp);
    n = 0;
    while (tmp[n] && n < 240) { g_ceLastCrumb[n] = tmp[n]; n++; }
    g_ceLastCrumb[n] = 0;
    g_ceLastCrumbLen = n;
}
static void ceEvalGenSnapshot(long gen) { g_ceEvalGenLast = gen; }
/* 面包屑:T 级,函数入口/出口/传参摘要/回调进出全记,崩前最后一条即定位点 */
static void crumbLog(const char *fmt, ...) {
    char buf[700];
    va_list_t ap; __builtin_va_start(ap, fmt);
    vsnprintf(buf, sizeof(buf), fmt, ap);
    __builtin_va_end(ap);
    ceLogRedact(buf);   /* 快照与落盘同口径,先脱敏再快照 */
    ceCrumbSnapshot(buf);
    /* perf470 日志刷屏根治:同条面包屑2s内重复只记一次(崩溃快照
       上面已更新,不丢定位点),抑制数在下一条不同日志前汇总一行;
       同步落盘写文件本身占主线程,启动期同条百次直接放大卡顿 */
    { static char lastCrumb470[700]; static double lastCrumbAt470;
      static int crumbSuppressed470;
      double now470 = CACurrentMediaTime();
      if (!strcmp(buf, lastCrumb470) && now470 - lastCrumbAt470 < 2.0) {
          crumbSuppressed470++; lastCrumbAt470 = now470; return;
      }
      if (crumbSuppressed470 > 0)
          ceLogWriteFmtDirect('T', "面包屑: (上条重复抑制 x%d perf470)",
                              crumbSuppressed470);
      crumbSuppressed470 = 0; lastCrumbAt470 = now470;
      snprintf(lastCrumb470, sizeof(lastCrumb470), "%s", buf); }
    char full[760];
    snprintf(full, sizeof(full), "面包屑: %s", buf);
    ceLogWriteFmtDirect('T', "%s", full);
}

/* ============================ 3. ZIP（STORE 流式） ============================ */

static unsigned g_crcTable[256];
static int g_crcReady;

static void crcInit(void) {
    for (unsigned i = 0; i < 256; i++) {
        unsigned c = i;
        for (int k = 0; k < 8; k++) c = (c & 1) ? (0xEDB88320u ^ (c >> 1)) : (c >> 1);
        g_crcTable[i] = c;
    }
    g_crcReady = 1;
}

static unsigned crcUpdate(unsigned crc, const unsigned char *buf, size_t len) {
    unsigned c = crc;
    for (size_t i = 0; i < len; i++) c = g_crcTable[(c ^ buf[i]) & 0xFF] ^ (c >> 8);
    return c;
}

static void put16(unsigned char *p, unsigned v) {
    p[0] = (unsigned char)(v & 0xFF);
    p[1] = (unsigned char)((v >> 8) & 0xFF);
}
static void put32(unsigned char *p, unsigned v) {
    p[0] = (unsigned char)(v & 0xFF);
    p[1] = (unsigned char)((v >> 8) & 0xFF);
    p[2] = (unsigned char)((v >> 16) & 0xFF);
    p[3] = (unsigned char)((v >> 24) & 0xFF);
}

/* writeZip/LAN HTTP 死代码已删除(全仓无调用方);g_ioBuf/CRC/put16/put32 为共享件保留 */
static unsigned char g_ioBuf[1 << 20];

