
/* ============== 图标包：扫描 / 自动匹配 / 手动绑定 ============== */

/* ID库无总上限:单批写入5000,多批累积动态扩容 */
#define MAX_ICONS 2000   /* 与zip导入2000对齐,930包不截断 */

static char (*g_dbBid)[160];        /* 数据库里的 Bundle ID */
static char (*g_dbName)[72];        /* 数据库里的 App 名 */
static char (*g_dbRegion)[8];
static int  g_dbN;
static int  *g_dbOrder;
static int  g_dbCap;          /* 已入库按名称 A-Z 排序后的原始下标 */
static char (*g_dbKey)[80];        /* 拼音排序键（中文转拼音，英文小写） */
static double g_grpY[27];               /* A-Z/# 分组在列表中的 y，索引条定位用 */
static id_t g_indexBar;                 /* 右侧 A-Z 快速定位条 */
static int g_chunkK, g_chunkTotal, g_chunkGrp, g_chunkGen, g_chunkCol;   /* 网格列游标:分块续建跨块保留 */
static double g_chunkY, g_chunkW;
static id_t g_spinBox;                  /* 容器内加载旋转圈（非弹窗） */
static int  *g_pendOrder;      /* 未确认排序后的原始下标 */
static char g_pendDelBid[160];         /* 已入库条目删除确认前暂存的 Bundle ID */
static char g_pendDelRegion[8];        /* 同上区服:只删该区一条,同 bid 异区保留 */
static id_t g_delMask;                 /* 删除确认弹窗遮罩 */

static char g_iconDir[MAX_PATH];

/* 图标包可以导入多个：Documents/图标包/<包名>/ 一个子目录就是一个包 */
#define MAX_PACK 32
static char g_packName[MAX_PACK][120];
static char g_packPath[MAX_PACK][MAX_PATH];
static char g_packRawPath[MAX_PACK][MAX_PATH];   /* A 带 ID 原始包目录 */
static char g_packCleanPath[MAX_PACK][MAX_PATH]; /* B 去 ID 副本目录（无 ID 包收纳到独立目录） */
static int  g_packUseRaw[MAX_PACK];              /* 1=已写入 ID，后台指向 A；0=用 B 副本 */
static int  g_packDisabled[MAX_PACK];            /* 1=内置素材被手动停用（占位行，目录已移除） */
static int  g_packIconN[MAX_PACK];
static int  g_writePackIdx = -1;                 /* 包级「写入/重写 ID」确认弹窗对应的包下标 */
static int  g_packN;
static int g_packOverflowN;   /* 超 MAX_PACK 未登记的包数(packsScan 现算,38 回 truncated 字段) */
static char g_cleanDir[MAX_PATH];                /* 无 ID 副本根目录 Documents/图标包_无ID */
static int  g_curPack = -1;      /* 当前选中的包 */
static int  g_scopeAll = 0;      /* 0 = 只用当前包，1 = 用全部包 */
static int  g_scopeLoaded = 0;   /* 范围已从 KV 载入才回写,防初值覆盖存档 */
/* 范围开关持久化(SQLite KV):重进记住上次范围,状态/列表/计数/导出同口径。
   旧版只存内存,重进默认只当前包,顶部摘要与按钮文案还对不上。 */
static void scopeLoad(void) {
    if (g_scopeLoaded) return;
    storeEnsureOpen();
    if (!storeReady()) return;   /* 仓储未就绪不标记已加载,下次重试(同 exclLoad) */
    long len = 0;
    char *v = storeKvGet("iconpack", "scope_all", &len);
    if (v && len > 0) g_scopeAll = (v[0] == '1') ? 1 : 0;
    free(v);
    g_scopeLoaded = 1;
}
static void scopePersist(void) {
    if (!g_scopeLoaded) return;
    storeEnsureOpen();
    if (!storeReady()) return;
    ids_kv_set(g_store, "iconpack", "scope_all",
               g_scopeAll ? "1" : "0", 1);
}
/* P3:g_unzipOut 全局已删,解压目标目录显式传参(后台导入不互踩) */
static int  g_mfSuppressed;      /* 本会话内「暂不写入」后抑制 manifest 清单兜底展示 */
static int  g_packView;          /* 图标页：0=图标列表 1=管理图标包 2=包内缩略图网格 */
#define BUILTIN_PACK_NAME "小八涂鸦素材"
static int builtinIsDisabled(void);
static void builtinSetDisabled(int on);
static int  g_innerPack = -1;    /* 包内网格当前展开的包下标（-1=未展开） */
static id_t g_packBtn;           /* 中间包选择下拉按钮（当前包名） */
static id_t g_backBtn;           /* 左侧「返回包列表」按钮（仅网格下显示） */
static id_t g_scopeBtn;          /* 「只当前包 / 全部包」切换 */
static id_t g_packDropCard;      /* 包名下拉选项卡片（内联展开，非全屏遮罩） */
static id_t g_packDropBg;        /* 下拉外部透明点击层（点空白收起） */
static int  g_packDropOpen;      /* 包名下拉是否展开 */
static id_t g_listBtn;           /* 「ID 清单 / 返回缩略图」顶部切换 */
static id_t g_packPickBtn, g_packMapBtn; /* pack.ui 导入/导出,搜索折叠时上移 */
 /* pack.ui 搜索只在ID显示视图占位 */
static char g_iconName[MAX_ICONS][160];  /* 图标文件名（去扩展名） */
static char g_iconPath[MAX_ICONS][MAX_PATH];
static int  g_iconN;
static int  g_iconGen;   /* 4.5 扫描代际，哈希索引失效判定 */
static int  g_skipScanOnce; /* 4.5 调用方刚扫过，rebuild 不重复扫 */

static int strEqNoCase(const char *a, const char *b) {
    for (; *a && *b; a++, b++) {
        char x = *a, y = *b;
        if (x >= 'A' && x <= 'Z') x += 32;
        if (y >= 'A' && y <= 'Z') y += 32;
        if (x != y) return 0;
    }
    return *a == 0 && *b == 0;
}

static int extIs(const char *nm, const char *ext) {
    const char *d = strrchr(nm, '.');
    if (!d) return 0;
    return strEqNoCase(d + 1, ext);
}

static void iconsDirPath(void) {
    if (!g_iconDir[0] && g_root[0]) {   /* g_root 未就绪不写 "/Documents/.." 毒化路径,下次重试 */
        snprintf(g_iconDir, sizeof(g_iconDir), "%s/Documents/图标包", g_root);
        mkdir(g_iconDir, 0755);
    }
}

static int isImgName(const char *s);          /* 定义在后面 */
static int isBidLike(const char *s);          /* 定义在后面 */
static int countImagesIn(const char *dir);    /* 定义在后面 */

/* 无 ID 副本根目录：Documents/图标包_无ID/，去 ID 副本统一收纳在这里，不散在根目录 */
static void cleanDirPath(void) {
    if (!g_cleanDir[0] && g_root[0]) {   /* 同 iconsDirPath:根未就绪不写不标记 */
        snprintf(g_cleanDir, sizeof(g_cleanDir), "%s/Documents/图标包_无ID", g_root);
        mkdir(g_cleanDir, 0755);
    }
}

/* 文件名里去掉像 Bundle ID 的段，保留其余文字；纯 ID 名去掉后为空则兜底保留原名 */
static void stripIdFromBase(const char *base, char *out, size_t cap) {
    char tok[128], acc[128];
    out[0] = 0; acc[0] = 0;
    size_t bi = 0;
    const char *p = base;
    for (;;) {
        size_t ti = 0;
        while (*p && *p != ' ' && *p != '_' && *p != '-' && *p != '\t') {
            if (ti < sizeof(tok) - 1) tok[ti++] = *p;
            p++;
        }
        tok[ti] = 0;
        if (ti > 0 && !isBidLike(tok)) {
            if (acc[0]) { snprintf(acc + strlen(acc), sizeof(acc) - strlen(acc), " %s", tok); }
            else snprintf(acc, sizeof(acc), "%s", tok);
        }
        if (!*p) break;
        p++;
    }
    if (!acc[0]) { snprintf(out, cap, "%s", base); return; }   /* 纯 ID 名：兜底保留原名 */
    snprintf(out, cap, "%s", acc);
    (void)bi;
}

/* 复制 A 目录里的图片到 B 目录，文件名去掉 Bundle ID 段；返回生成副本数 */
static int makeCleanCopy(const char *srcDir, const char *dstDir) {
    id_t fm = filesDefaultManager();
    id_t list = m2(fm, "contentsOfDirectoryAtPath:error:", ns(srcDir), NULL);
    if (!list) return 0;
    mkdir(dstDir, 0755);
    int n = 0;
    unsigned long sn = countOf(list);
    for (unsigned long k = 0; k < sn; k++) {
        const char *nm = utf8(atIndex(list, k));
        if (!nm || !nm[0] || nm[0] == '.' || !isImgName(nm)) continue;
        const char *dot = strrchr(nm, '.');
        char base[128], ext[32], clean[128];
        size_t bl = dot ? (size_t)(dot - nm) : strlen(nm);
        if (bl >= sizeof(base)) bl = sizeof(base) - 1;
        memcpy(base, nm, bl); base[bl] = 0;
        snprintf(ext, sizeof(ext), "%s", dot ? dot : "");
        stripIdFromBase(base, clean, sizeof(clean));
        char dst[MAX_PATH];
        snprintf(dst, sizeof(dst), "%s/%s%s", dstDir, clean, ext);
        for (int dup = 2; access(dst, F_OK) == 0 && dup < 200; dup++)
            snprintf(dst, sizeof(dst), "%s/%s_%d%s", dstDir, clean, dup, ext);
        if (access(dst, F_OK) == 0) continue;   /* 重名序号用尽不覆盖 */
        char src[MAX_PATH];
        snprintf(src, sizeof(src), "%s/%s", srcDir, nm);
        if (m3(fm, "copyItemAtPath:toPath:error:", ns(src), ns(dst), NULL)) n++;
    }
    return n;
}

static int dirExists(const char *p) {
    if (!p || !p[0]) return 0;
    return access(p, F_OK) == 0;   /* 2.3: 不再整目录列举判存在(500张包每次扫描被列多遍=卡死主因之一) */
}

static void writeLastPack(const char *name) {
    if (!name || !name[0]) return;
    iconsDirPath();
    char p[MAX_PATH];
    snprintf(p, sizeof(p), "%s/.last", g_iconDir);
    int fd = open(p, O_WRONLY | O_CREAT | O_TRUNC, 0644);
    if (fd >= 0) { write(fd, name, strlen(name)); close(fd); }
}

static void readLastPack(char *out, size_t cap) {
    out[0] = 0;
    iconsDirPath();
    char p[MAX_PATH];
    snprintf(p, sizeof(p), "%s/.last", g_iconDir);
    int fd = open(p, 0);
    if (fd < 0) return;
    long r = read(fd, out, cap - 1);
    close(fd);
    if (r <= 0) { out[0] = 0; return; }
    out[r] = 0;
    for (long i = 0; i < r; i++) if (out[i] == '\n' || out[i] == '\r') { out[i] = 0; break; }
}

static int fileOk(const char *path);
/* 扫 Documents/图标包 下的每个包（一个子目录 = 一个图标包） */
static int packRegisterCnt(const char *nm, const char *rawDir, const char *cleanDir, int knownCnt) {
    if (g_packN >= MAX_PACK) return -1;
    int i = g_packN;
    snprintf(g_packName[i], sizeof(g_packName[0]), "%s", nm);
    g_packRawPath[i][0] = 0; g_packCleanPath[i][0] = 0; g_packUseRaw[i] = 0; g_packDisabled[i] = 0;
    if (rawDir && rawDir[0]) snprintf(g_packRawPath[i], sizeof(g_packRawPath[0]), "%s", rawDir);
    if (cleanDir && cleanDir[0]) snprintf(g_packCleanPath[i], sizeof(g_packCleanPath[0]), "%s", cleanDir);
    if (g_packRawPath[i][0]) {   /* 已写入 ID 状态持久化：标记文件在原始包目录 */
        char mk[MAX_PATH];
        snprintf(mk, sizeof(mk), "%s/.idicon-written", g_packRawPath[i]);
        if (fileOk(mk)) g_packUseRaw[i] = 1;
    }
    const char *use = g_packUseRaw[i] && g_packRawPath[i][0] ? g_packRawPath[i]
                    : (g_packCleanPath[i][0] ? g_packCleanPath[i] : g_packRawPath[i]);
    if (!use || !use[0]) use = "";
    snprintf(g_packPath[i], sizeof(g_packPath[0]), "%s", use);
    g_packIconN[i] = (knownCnt >= 0) ? knownCnt : (use[0] ? countImagesIn(use) : 0);
    g_packN++;
    return i;
}

static int packNameKnown(const char *nm) {
    for (int i = 0; i < g_packN; i++)
        if (strEqNoCase(g_packName[i], nm)) return 1;
    return 0;
}

static void packsScan(void) {
    g_packN = 0;
    g_packOverflowN = 0;
    iconsDirPath();
    cleanDirPath();
    /* pack.loose-migrate 旧未分组根目录散图迁移成独立分组:保留原始包,
       计数正确,不再显未分组0张无原始包(2026-12-26真机) */
    { id_t fm0 = filesDefaultManager();
      id_t l0 = m2(fm0, "contentsOfDirectoryAtPath:error:", ns(g_iconDir), NULL);
      int looseN = 0;
      if (l0) for (unsigned long i = 0; i < countOf(l0); i++) {
          const char *nm = utf8(atIndex(l0, i));
          if (!nm || nm[0] == '.' || !isImgName(nm)) continue;
          char fp[MAX_PATH]; snprintf(fp, sizeof(fp), "%s/%s", g_iconDir, nm);
          if (!m2(fm0, "contentsOfDirectoryAtPath:error:", ns(fp), NULL)) looseN++;
      }
      if (looseN > 0) {
          char pk[120]; snprintf(pk, sizeof(pk), "导入图标包");
          char pkDir[MAX_PATH]; snprintf(pkDir, sizeof(pkDir), "%s/%s", g_iconDir, pk);
          int kk = 1;
          while (dirExists(pkDir) && kk < 200) {
              snprintf(pk, sizeof(pk), "导入图标包_%d", ++kk);
              snprintf(pkDir, sizeof(pkDir), "%s/%s", g_iconDir, pk);
          }
          mkdir(pkDir, 0755);
          int moved = 0;
          if (l0) for (unsigned long i = 0; i < countOf(l0); i++) {
              const char *nm = utf8(atIndex(l0, i));
              if (!nm || nm[0] == '.' || !isImgName(nm)) continue;
              char src[MAX_PATH], dst[MAX_PATH];
              snprintf(src, sizeof(src), "%s/%s", g_iconDir, nm);
              if (m2(fm0, "contentsOfDirectoryAtPath:error:", ns(src), NULL)) continue;
              snprintf(dst, sizeof(dst), "%s/%s", pkDir, nm);
              if (rename(src, dst) == 0) moved++;
          }
          if (moved > 0) {
              char bDir[MAX_PATH];
              snprintf(bDir, sizeof(bDir), "%s/%s", g_cleanDir, pk);
              makeCleanCopy(pkDir, bDir);
              char last0[140]; readLastPack(last0, sizeof(last0));
              if (!last0[0] || !strcmp(last0, "未分组")) writeLastPack(pk);
              crumbLog("旧未分组散图迁移 pack.loose-migrate moved=%d pack=%s", moved, pk);
          }
      }
    }
    id_t fm = filesDefaultManager();
    int loose = 0;
    id_t listA = m2(fm, "contentsOfDirectoryAtPath:error:", ns(g_iconDir), NULL);
    if (listA) {
        unsigned long n = countOf(listA);
        for (unsigned long i = 0; i < n; i++) {
            const char *nm = utf8(atIndex(listA, i));
            if (!nm || !nm[0] || nm[0] == '.') continue;
            char fullA[MAX_PATH];
            snprintf(fullA, sizeof(fullA), "%s/%s", g_iconDir, nm);
            id_t sub = m2(fm, "contentsOfDirectoryAtPath:error:", ns(fullA), NULL);
            if (!sub) { if (isImgName(nm)) loose = 1; continue; }
            int cnt = 0;
            unsigned long sn = countOf(sub);
            for (unsigned long k = 0; k < sn; k++) {
                const char *s2 = utf8(atIndex(sub, k));
                if (s2 && s2[0] && s2[0] != '.' && isImgName(s2)) cnt++;
            }
            if (cnt == 0) {   /* 只有 manifest 的包也登记,否则清单确认加载不到它 */
                char mfP[MAX_PATH];
                snprintf(mfP, sizeof(mfP), "%s/manifest.csv", fullA);
                int hasMf = fileOk(mfP);
                if (!hasMf) { snprintf(mfP, sizeof(mfP), "%s/manifest.json", fullA); hasMf = fileOk(mfP); }
                if (!hasMf) continue;
            }
            char fullB[MAX_PATH];
            snprintf(fullB, sizeof(fullB), "%s/%s", g_cleanDir, nm);
            const char *b = dirExists(fullB) ? fullB : NULL;
            if (packRegisterCnt(nm, fullA, b, b ? -1 : cnt) < 0)
                g_packOverflowN++;   /* 超 32 包未登记,明示不静默丢 */
        }
    }
    /* B 目录里 A 没收录的无 ID 副本，也补进来（rawPath 为空） */
    id_t listB = m2(fm, "contentsOfDirectoryAtPath:error:", ns(g_cleanDir), NULL);
    if (listB) {
        unsigned long n = countOf(listB);
        for (unsigned long i = 0; i < n; i++) {
            const char *nm = utf8(atIndex(listB, i));
            if (!nm || !nm[0] || nm[0] == '.' || packNameKnown(nm)) continue;
            char fullB[MAX_PATH];
            snprintf(fullB, sizeof(fullB), "%s/%s", g_cleanDir, nm);
            if (!dirExists(fullB)) continue;
            int bcnt = countImagesIn(fullB);
            if (bcnt == 0) continue;
            if (packRegisterCnt(nm, NULL, fullB, bcnt) < 0)
                g_packOverflowN++;
        }
    }
    if (loose && g_packN >= MAX_PACK) g_packOverflowN++;
    if (loose && g_packN < MAX_PACK) {
        snprintf(g_packName[g_packN], sizeof(g_packName[0]), "未分组");
        snprintf(g_packPath[g_packN], sizeof(g_packPath[0]), "%s", g_iconDir);
        g_packRawPath[g_packN][0] = 0; g_packCleanPath[g_packN][0] = 0; g_packUseRaw[g_packN] = 0;
        g_packIconN[g_packN] = countImagesIn(g_iconDir); /* pack.loose-migrate 残留散图计数不写0 */
        g_packN++;
    }
    if (g_packN > 0) {
        char last[140];
        readLastPack(last, sizeof(last));
        int found = -1;
        if (last[0])
            for (int i = 0; i < g_packN; i++)
                if (strEqNoCase(g_packName[i], last)) { found = i; break; }
        if (found >= 0) g_curPack = found;
        else if (g_curPack < 0 || g_curPack >= g_packN) g_curPack = g_packN - 1;  /* 默认最后导入的那个 */
    } else {
        g_curPack = -1;
    }
    /* 内置素材被手动停用：追加一条占位行，展示「恢复」入口，不再出现在实际素材里 */
    if (builtinIsDisabled() && g_packN < MAX_PACK && !packNameKnown(BUILTIN_PACK_NAME)) {
        int i = g_packN;
        snprintf(g_packName[i], sizeof(g_packName[0]), "%s", BUILTIN_PACK_NAME);
        g_packPath[i][0] = 0; g_packRawPath[i][0] = 0; g_packCleanPath[i][0] = 0;
        g_packUseRaw[i] = 0; g_packIconN[i] = 0; g_packDisabled[i] = 1;
        g_packN++;
    }
}

/* 这一列像不像 Bundle ID：只含字母数字 . - _，至少一个点，且有字母 */
static int bidColLooks(const char *v) {
    if (!v || !v[0]) return 0;
    size_t n = strlen(v);
    if (n < 5 || n > 150) return 0;
    int dots = 0, letters = 0;
    for (const char *q = v; *q; q++) {
        char c = *q;
        if (c == '.') { dots++; continue; }
        if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z')) { letters++; continue; }
        if ((c >= '0' && c <= '9') || c == '-' || c == '_') continue;
        return 0;
    }
    if (dots == 0 && strEqNoCase(v, "CtClient")) return 1;   /* 已知无点号ID白名单,猜列不静默丢 */
    return (dots >= 1 && letters >= 2) ? 1 : 0;
}
/* 无点号合法 ID(CtClient 类中国电信):字符集同 Bundle ID、无点也认。
   只用于已确定是 ID 的场合(DB 行/清单 bid/固定列),不用于猜列,
   防把单字英文 App 名误认成 ID。mf.nodot */
static int bidValidLoose(const char *v) {
    if (!v || !v[0]) return 0;
    size_t n = strlen(v);
    if (n < 3 || n > 150) return 0;
    if (v[0] == '.' || v[0] == '-' || v[n-1] == '.' || v[n-1] == '-') return 0;
    int letters = 0;
    for (size_t i = 0; i < n; i++) {
        char c = v[i];
        if (c == '.' && i + 1 < n && v[i+1] == '.') return 0;
        if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z')) { letters++; continue; }
        if ((c >= '0' && c <= '9') || c == '.' || c == '-' || c == '_') continue;
        return 0;
    }
    return letters >= 2 ? 1 : 0;
}

/* 这一列是不是纯数字（版本号 1.2.3、匹配度 95 这类，不能当 App 名） */
static int numColLooks(const char *v) {
    if (!v || !v[0]) return 0;
    int dot = 0;
    for (const char *q = v; *q; q++) {
        if (*q >= '0' && *q <= '9') continue;
        if (*q == '.' && !dot) { dot = 1; continue; }
        return 0;
    }
    return 1;
}

/* 解析数据库文件 → g_dbBid / g_dbName
   列顺序不固定（可能是 名称 ID ...，也可能是 序号 名称 ID ...），
   所以按"哪一列像 Bundle ID"去找，不再写死下标。 */
static int *g_dbHash; static int g_dbHashN;
static int dbEnsureCap(int need) {
    if (need <= g_dbCap) return 1;
    int cap = g_dbCap ? g_dbCap : 3200;
    while (cap < need) { if (cap > 1 << 29) return 0; cap *= 2; }
    void *a;
    a = realloc(g_dbBid, (size_t)cap * sizeof(*g_dbBid)); if (!a) return 0; g_dbBid = a;
    a = realloc(g_dbName, (size_t)cap * sizeof(*g_dbName)); if (!a) return 0; g_dbName = a;
    a = realloc(g_dbRegion, (size_t)cap * sizeof(*g_dbRegion)); if (!a) return 0; g_dbRegion = a;
    a = realloc(g_dbOrder, (size_t)cap * sizeof(int)); if (!a) return 0; g_dbOrder = a;
    a = realloc(g_dbKey, (size_t)cap * sizeof(*g_dbKey)); if (!a) return 0; g_dbKey = a;
    g_dbCap = cap;
    return 1;
}
static int dbHashEnsure(int entries) {   /* 哈希>条数*2防满表死循环,重建索引 */
    int n = 8192;
    while (n < entries * 2 + 16) n *= 2;
    if (n <= g_dbHashN && g_dbHash) { memset(g_dbHash, 0, (size_t)g_dbHashN * sizeof(int)); return 1; }
    int *nh = (int *)calloc((size_t)n, sizeof(int));
    if (!nh) return 0;
    free(g_dbHash); g_dbHash = nh; g_dbHashN = n;
    return 1;
}
/* 条目身份=Bundle ID+区服:同名不同 ID 并存,同 ID 不同区并存,绝不按名字合并 */
static unsigned dbHashOf(const char *bid, const char *region) {
    unsigned h = 5381;
    for (const unsigned char *q = (const unsigned char *)bid; *q; q++) {
        unsigned c = *q;
        if (c >= 'A' && c <= 'Z') c += 32;
        h = h * 33u + c;
    }
    h = h * 33u + '|';
    if (region) for (const unsigned char *q = (const unsigned char *)region; *q; q++) {
        unsigned c = *q;
        if (c >= 'A' && c <= 'Z') c += 32;
        h = h * 33u + c;
    }
    return h & (unsigned)(g_dbHashN - 1);
}
static int dbRegionEq(const char *a, const char *b) {
    if (!a) a = ""; if (!b) b = "";
    return strcasecmp(a, b) == 0;
}

/* P2:ID 库内存装载走 SQLite;身份 bid+区服,同 bid 不同区内存并存各自计数 */
static int loadDbRowCb(void *ctx, const IDSIdEntry *r,
                       long long created, long long updated) {
    (void)ctx; (void)created; (void)updated;
    if (!dbEnsureCap(g_dbN + 1)) return 1;
    if ((g_dbN + 1) * 2 + 16 > g_dbHashN) {   /* 扩哈希并重建已有索引 */
        int oldN = g_dbN;
        if (!dbHashEnsure(oldN + 1)) return 1;
        for (int i = 0; i < oldN; i++) { unsigned hh = dbHashOf(g_dbBid[i], g_dbRegion[i]);
            while (g_dbHash[hh]) hh = (hh + 1) & (unsigned)(g_dbHashN - 1);
            g_dbHash[hh] = i + 1; }
    }
    if (!bidValidLoose(r->bundle_id)) return 0;   /* DB 行为准:无点号 ID 不再被装载过滤 mf.nodot */
    unsigned h = dbHashOf(r->bundle_id, r->region);
    while (g_dbHash[h]) {
        int ei = g_dbHash[h] - 1;
        if (strEqNoCase(g_dbBid[ei], r->bundle_id) &&
            dbRegionEq(g_dbRegion[ei], r->region)) return 0;
        h = (h + 1) & (unsigned)(g_dbHashN - 1);
    }
    const char *nmv = r->store_name;
    if (!nmv[0] || bidColLooks(nmv) || numColLooks(nmv) || strlen(nmv) <= 1)
        nmv = r->input_name;
    if (bidColLooks(nmv)) nmv = "";
    snprintf(g_dbBid[g_dbN], sizeof(g_dbBid[0]), "%s", r->bundle_id);
    snprintf(g_dbRegion[g_dbN], 8, "%s", r->region);
    snprintf(g_dbName[g_dbN], sizeof(g_dbName[0]), "%s",
             nmv[0] ? nmv : r->bundle_id);
    char *nm = g_dbName[g_dbN];
    if (strlen(nmv[0] ? nmv : r->bundle_id) >= sizeof(g_dbName[0])) {
        size_t nl = strlen(nm), k = nl;
        while (k > 0 && ((unsigned char)nm[k-1] & 0xC0) == 0x80) k--;
        if (k > 0 && (unsigned char)nm[k-1] >= 0xC0) {
            unsigned char lead = (unsigned char)nm[k-1];
            size_t need = lead >= 0xF0 ? 4 : (lead >= 0xE0 ? 3 : 2);
            if (nl - (k - 1) < need) nm[k-1] = 0;
        }
    }
    if (!nm[0]) snprintf(nm, sizeof(g_dbName[0]), "%s", r->bundle_id);
    h = dbHashOf(g_dbBid[g_dbN], g_dbRegion[g_dbN]);
    while (g_dbHash[h]) h = (h + 1) & (unsigned)(g_dbHashN - 1);
    g_dbHash[h] = g_dbN + 1;
    g_dbN++;
    return 0;
}
static double g_dbLoadAt;
static void loadDbEntries(void) {
    { id_t d = m0(K("NSDate"), "date");
      g_dbLoadAt = d ? ((double(*)(id_t, SEL_T))objc_msgSend)(d, S("timeIntervalSince1970")) : 0; }
    g_dbN = 0; if (!dbHashEnsure(0)) return;
    if (!g_exportsDir[0] || !g_root[0]) preparePaths();
    storeEnsureOpen();
    if (storeReady()) {
        ids_id_list(g_store, loadDbRowCb, NULL);
        { static int lastRows = -1;   /* 重复装载同条数不刷屏,条数变才记 */
          if (g_dbN != lastRows) { lastRows = g_dbN;
              traceNum("STEP db.load.rows=", g_dbN); } }
        if (g_dbN > 0) return;
        /* build327 库计数0卡死嫌疑:SQLite表空(迁移未完成/表名对不上)
           旧版直接return,计数恒0、发送只报空库且与txt快照实际条数
           不对齐。改表空时继续读txt快照回退,计数与实际库对齐;
           真空库下方读不到文件直接返回,菜单明示0条不卡不重试。 */
    }
    /* 降级:仓储不可用才读旧 txt 快照(只读) */
    char path[MAX_PATH];
    dbPath(path, sizeof(path));
    char *text = (char *)malloc(67108864);
    if (!text) return;
    int n = readFileBytes(path, text, 67108864 - 1);
    if (n <= 0) { traceNum("STEP db.load.bytes=", 0); free(text); return; }
    text[n] = 0;
    traceNum("STEP db.load.bytes=", n);
    const char *p = text;
    while (*p) {
        if (!dbEnsureCap(g_dbN + 1)) break;
        if ((g_dbN + 1) * 2 + 16 > g_dbHashN) { int oldN = g_dbN;
            if (!dbHashEnsure(oldN + 1)) break;
            for (int i = 0; i < oldN; i++) { unsigned hh = dbHashOf(g_dbBid[i], g_dbRegion[i]);
                while (g_dbHash[hh]) hh = (hh + 1) & (unsigned)(g_dbHashN - 1);
                g_dbHash[hh] = i + 1; } }
        const char *eol = strchr(p, '\n');
        const char *end = eol ? eol : p + strlen(p);
        if (end > p && *p != '#' && *p != '=' && *p != '-' && *p != '\r') {
            char line[600];
            size_t len = (size_t)(end - p);
            if (len >= sizeof(line)) len = sizeof(line) - 1;
            memcpy(line, p, len);
            line[len] = 0;
            while (len > 0 && (line[len-1] == '\r' || line[len-1] == ' ' || line[len-1] == '\t'))
                line[--len] = 0;   /* CRLF/尾空白不进字段（\r 曾污染区服与 bid） */
            char *f[10];
            int fc = 0;
            f[fc++] = line;
            for (char *q = line; *q && fc < 10; q++) {
                if (*q == '\t') { *q = 0; f[fc++] = q + 1; }
            }
            int bc = -1;
            for (int k = 0; k < fc; k++) {
                if (bidColLooks(f[k])) { bc = k; break; }
            }
            if (bc >= 0) {
                int nc = (bc > 0) ? bc - 1 : bc + 1;
                const char *nmv = (nc >= 0 && nc < fc) ? f[nc] : "";
                if (bidColLooks(nmv)) nmv = "";
                /* 模糊查询写进来的行是：查询词 \t Bundle ID \t 商店 App 名 \t 开发者 \t 版本 \t 匹配度
                   Bundle ID 后面那一列才是 App 真名；先用它，否则入库后会满屏显示成查询词（如「m」） */
                if (bc + 1 < fc) {
                    const char *sn = f[bc + 1];
                    if (sn && sn[0] && !bidColLooks(sn) && !numColLooks(sn) && strlen(sn) > 1)
                        nmv = sn;
                }
                snprintf(g_dbBid[g_dbN], sizeof(g_dbBid[0]), "%s", f[bc]);
                g_dbRegion[g_dbN][0] = 0;
                for (int k = 0; k < fc; k++) {
                    const char *rg = f[k];
                    if (!strcasecmp(rg,"cn")||!strcasecmp(rg,"us")||!strcasecmp(rg,"hk")||!strcasecmp(rg,"tw")||!strcasecmp(rg,"jp")) {
                        char lc[8]; int li2 = 0;
                        for (; rg[li2] && li2 < 7; li2++) { char ch = rg[li2]; lc[li2] = (ch >= 'A' && ch <= 'Z') ? ch + 32 : ch; }
                        lc[li2] = 0;
                        snprintf(g_dbRegion[g_dbN], 8, "%s", lc);
                    }
                }
                /* 同 bid+同区服重复行只留第一条;同 bid 不同区并存不合并 */
                int dup = 0;
                { unsigned h = dbHashOf(f[bc], g_dbRegion[g_dbN]);
                  while (g_dbHash[h]) {
                      int ei = g_dbHash[h] - 1;
                      if (strEqNoCase(g_dbBid[ei], f[bc]) &&
                          dbRegionEq(g_dbRegion[ei], g_dbRegion[g_dbN])) { dup = 1; break; }
                      h = (h + 1) & (unsigned)(g_dbHashN - 1);
                  } }
                if (dup) { /* 跳过重复行 */ }
                else {
                    snprintf(g_dbName[g_dbN], sizeof(g_dbName[0]), "%s", nmv[0] ? nmv : f[bc]);
                    /* 名字截断根治:旧回退无条件执行,中文名末字是3字节序列,
                       续字节+首字节被整字剥掉(电话->电/天气->天/备忘录->备忘,
                       英文名不受影响)。只在72字节真截断时才回退到完整字符边界:
                       找到末尾不完整序列的首字节,整段去掉;完整名字一个字节不动 */
                    char *nm = g_dbName[g_dbN];
                    if (strlen(nmv[0] ? nmv : f[bc]) >= sizeof(g_dbName[0])) {
                        size_t nl = strlen(nm);
                        size_t k = nl;
                        while (k > 0 && ((unsigned char)nm[k-1] & 0xC0) == 0x80) k--;
                        if (k > 0 && (unsigned char)nm[k-1] >= 0xC0) {
                            unsigned char lead = (unsigned char)nm[k-1];
                            size_t need = lead >= 0xF0 ? 4 : (lead >= 0xE0 ? 3 : 2);
                            if (nl - (k - 1) < need) nm[k-1] = 0;   /* 末字被截断才去掉 */
                        }
                    }
                    if (!nm[0]) snprintf(nm, sizeof(g_dbName[0]), "%s", f[bc]);
                    { unsigned h = dbHashOf(g_dbBid[g_dbN], g_dbRegion[g_dbN]);
                      while (g_dbHash[h]) h = (h + 1) & (unsigned)(g_dbHashN - 1);
                      g_dbHash[h] = g_dbN + 1; }
                    g_dbN++;
                }
            }
        }
        if (!eol) break;
        p = eol + 1;
    }
    { static int lastRows2 = -1;
      if (g_dbN != lastRows2) { lastRows2 = g_dbN;
          traceNum("STEP db.load.rows=", g_dbN); } }
    /* build331 回退读到条目但表仍空(快照在打开后才恢复/迁移期没赶上):
       一次性导入回表,之后计数/发送走DB与面板对齐;导入失败只记日志,
       本次内存条目照常可用,不每次装载重试堵主线程。截断快照不导入防半库。 */
    if (g_dbN > 0 && storeReady() && ids_id_count(g_store) == 0 &&
        n < 67108864 - 1) {
        static int healTried331;
        if (!healTried331) {
            healTried331 = 1;
            int hdistinct = 0;
            int hrows = storeImportIdText(text, "快照恢复", &hdistinct);
            crumbLog("build331 loadDbEntries回退自愈导入 rows=%d distinct=%d mem=%d",
                     hrows, hdistinct, g_dbN);
        }
    }
    free(text);
}

/* ID 库计数口径(2026-12-26 14:18 真机 1698 条评审):存储身份仍 bid+区服
   (同 ID 多区并存不删),但对外计数与发送清单按 Bundle ID 去重——
   五区服同 ID 只计一、只发一,防 1000 多条虚高。种子推荐集只展示不入库,
   不进此计数。dbFirstBidRow:该行是否为其 bid 的首行(发送去重用)。 */
static int dbFirstBidRow(int idx) {
    if (idx < 0 || idx >= g_dbN || !g_dbBid[idx][0]) return 0;
    for (int i = 0; i < idx; i++)
        if (strEqNoCase(g_dbBid[i], g_dbBid[idx])) return 0;
    return 1;
}
static int dbUniqueBidCount(void) {
    int n = 0;
    for (int i = 0; i < g_dbN; i++) if (dbFirstBidRow(i)) n++;
    return n;
}

/* 2.6切换卡顿优化:网格渲染/追加片不再每片全量读SQLite,
   0.8秒内复用已装载库(入库等写路径仍走loadDbEntries强刷)。 */
static void loadDbEntriesThrottled(void) {
    id_t d = m0(K("NSDate"), "date");
    double now = d ? ((double(*)(id_t, SEL_T))objc_msgSend)(d, S("timeIntervalSince1970")) : 0;
    if (g_dbN > 0 && now - g_dbLoadAt < 0.8) return;
    loadDbEntries();
}
/* 该 bid+区服是否已入库;旧条目区服为空视为未知区,任意区都算已在库防重复。
   同 bid 不同区不算重复,可分别加入/计数/勾选。 */
static int dbHasBidRegion(const char *bid, const char *region) {
    if (!bid || !bid[0] || g_dbN <= 0) return 0;
    if (!region) region = "";
    unsigned h = dbHashOf(bid, region);
    while (g_dbHash[h]) {
        int i = g_dbHash[h] - 1;
        if (i < g_dbN && strEqNoCase(g_dbBid[i], bid) &&
            (dbRegionEq(g_dbRegion[i], region) || !g_dbRegion[i][0])) return 1;
        h = (h + 1) & (unsigned)(g_dbHashN - 1);
    }
    if (region[0]) {   /* 空区服旧条目哈希在空区桶,补查一次 */
        h = dbHashOf(bid, "");
        while (g_dbHash[h]) {
            int i = g_dbHash[h] - 1;
            if (i < g_dbN && strEqNoCase(g_dbBid[i], bid) && !g_dbRegion[i][0]) return 1;
            h = (h + 1) & (unsigned)(g_dbHashN - 1);
        }
    }
    return 0;
}
/* 任意区服是否在库(仅显示/文件名判断用,加入判重一律走 dbHasBidRegion) */
static int dbHasBid(const char *bid) {
    if (!bid || !bid[0] || g_dbN <= 0) return 0;
    for (int i = 0; i < g_dbN; i++)
        if (strEqNoCase(g_dbBid[i], bid)) return 1;
    return 0;
}

/* 名字截断:按 Bundle ID 回查真名(库名优先,系统名录兜底),查不到返回 NULL。
   图标包手动绑定条目旧版把名字写成 Bundle ID 本身,行标题与副标题重复显 ID;
   显示/入库前用这里回查,电话/FaceTime 等显真名不再显 com.apple.xxx */
static const char *dbNameForBid(const char *bid) {
    if (!bid || !bid[0]) return NULL;
    for (int i = 0; i < g_dbN; i++)
        if (strEqNoCase(g_dbBid[i], bid) &&
            g_dbName[i][0] && !strEqNoCase(g_dbName[i], bid)) return g_dbName[i];
    for (int i = 0; i < SYS_APP_N; i++)
        if (strEqNoCase(kSystemApps[i].bid, bid)) return kSystemApps[i].cn;
    return NULL;
}
/* manifest 条目显示名:有真名用真名,空/等于 ID 时回查,仍无才显 ID */
static const char *mfRowName(const char *mfName, const char *bid) {
    if (mfName && mfName[0] && bid && !strEqNoCase(mfName, bid)) return mfName;
    const char *rn = dbNameForBid(bid);
    if (rn && rn[0]) return rn;
    return (mfName && mfName[0]) ? mfName : (bid ? bid : "");
}

static void addIconFile(const char *dir, const char *nm) {
    if (g_iconN >= MAX_ICONS) return;
    if (!extIs(nm, "png") && !extIs(nm, "jpg") && !extIs(nm, "jpeg") && !extIs(nm, "webp")) return;
    char full[MAX_PATH];
    snprintf(full, sizeof(full), "%s/%s", dir, nm);
    char base[160];
    snprintf(base, sizeof(base), "%s", nm);
    char *d = strrchr(base, '.');
    if (d) *d = 0;
    if (!base[0]) return;
    snprintf(g_iconPath[g_iconN], sizeof(g_iconPath[0]), "%s", full);
    snprintf(g_iconName[g_iconN], sizeof(g_iconName[0]), "%s", base);
    g_iconN++;
}

/* 2.3 进详情快扫: 只列当前包一个目录。旧路径点行一次在主线程连跑
   scanIcons+loadManifest+rebuild(内再 scan+manifest)=4遍 packsScan(每遍列全部包目录
   +逐包重计数)+2遍 manifest 解析(O(n^2)去重), 604张时主线程冻住数秒=卡死。 */
static void scanIconsGrid(void) {
    g_iconN = 0;
    if (g_innerPack < 0 || g_innerPack >= g_packN) { g_iconGen++; return; }   /* 早退也递增,防哈希索引 stale */
    id_t fm = filesDefaultManager();
    id_t sub = m2(fm, "contentsOfDirectoryAtPath:error:", ns(g_packPath[g_innerPack]), NULL);
    if (!sub) { g_iconGen++; return; }
    unsigned long sn = countOf(sub);
    for (unsigned long k = 0; k < sn && g_iconN < MAX_ICONS; k++) {
        const char *s2 = utf8(atIndex(sub, k));
        if (s2 && s2[0] && s2[0] != '.') addIconFile(g_packPath[g_innerPack], s2);
    }
    g_iconGen++;
}

/* 同名消歧(match.ambig):自动匹配的哈希索引(08)同名只认首个,首个是谁
   必须有明确规则不能靠文件系统列举顺序冒充。规则:①文件名=Bundle ID
   的精确匹配优先于 App 名匹配(08 iconForBid 既有顺序);②同名多候选
   按扫描顺序即包顺序(packsScan 的包序,当前包模式只有一包)取首个;
   ③同一目录同名不同扩展名按 png>jpg>jpeg>webp 取首个(把胜出文件
   换到首槽,落选文件仍留在列表里可手动绑定,不隐藏不删除)。
   manifest 同名不同 ID 的多义在 loadManifest 末尾清名留未匹配。
   本函数只调整首槽归属并记录,不改列表条数与显示顺序。 */
extern void qsort(void *, unsigned long, unsigned long, int (*)(const void *, const void *));
static int iconStemCmpIdx(const void *a, const void *b) {
    int ia = *(const int *)a, ib = *(const int *)b;
    int c = strcasecmp(g_iconName[ia], g_iconName[ib]);
    return c ? c : (ia < ib ? -1 : (ia > ib ? 1 : 0));
}
static int iconExtRank(const char *path) {
    if (extIs(path, "png")) return 0;
    if (extIs(path, "jpg")) return 1;
    if (extIs(path, "jpeg")) return 2;
    if (extIs(path, "webp")) return 3;
    return 4;
}
static void iconDupResolve(void) {
    if (g_iconN < 2) return;
    int *idx = (int *)malloc(sizeof(int) * (size_t)g_iconN);
    if (!idx) return;
    for (int i = 0; i < g_iconN; i++) idx[i] = i;
    qsort(idx, (unsigned long)g_iconN, sizeof(int), iconStemCmpIdx);
    int dupGroups = 0;
    unsigned sig = 2166136261u;
    static unsigned lastSig;   /* scanIcons 高频调用,同批多义只记一次不刷日志 */
    int logWin[5], logCnt[5], logN = 0;
    for (int s = 0; s < g_iconN;) {
        int e = s + 1;
        while (e < g_iconN && strEqNoCase(g_iconName[idx[e]], g_iconName[idx[s]])) e++;
        if (e - s > 1) {
            dupGroups++;
            int winner = idx[s];   /* 组内最小原下标=扫描/包顺序首个 */
            /* 同目录同名不同扩展:扩展优先级胜者换到首槽 */
            const char *wslash = strrchr(g_iconPath[winner], '/');
            size_t wdirLen = wslash ? (size_t)(wslash - g_iconPath[winner]) : 0;
            int best = winner;
            for (int k = s + 1; k < e; k++) {
                int cand = idx[k];
                const char *cslash = strrchr(g_iconPath[cand], '/');
                size_t cdirLen = cslash ? (size_t)(cslash - g_iconPath[cand]) : 0;
                if (cdirLen != wdirLen ||
                    strncmp(g_iconPath[cand], g_iconPath[winner], wdirLen) != 0) continue;
                if (iconExtRank(g_iconPath[cand]) < iconExtRank(g_iconPath[best])) best = cand;
            }
            if (best != winner) {
                char tn[160], tp[MAX_PATH];
                snprintf(tn, sizeof(tn), "%s", g_iconName[winner]);
                snprintf(tp, sizeof(tp), "%s", g_iconPath[winner]);
                snprintf(g_iconName[winner], sizeof(g_iconName[0]), "%s", g_iconName[best]);
                snprintf(g_iconPath[winner], sizeof(g_iconPath[0]), "%s", g_iconPath[best]);
                snprintf(g_iconName[best], sizeof(g_iconName[0]), "%s", tn);
                snprintf(g_iconPath[best], sizeof(g_iconPath[0]), "%s", tp);
            }
            for (const unsigned char *q = (const unsigned char *)g_iconPath[winner]; *q; q++)
                sig = (sig ^ *q) * 16777619u;
            sig = (sig ^ (unsigned)(e - s)) * 16777619u;
            if (logN < 5) { logWin[logN] = winner; logCnt[logN] = e - s; logN++; }
        }
        s = e;
    }
    if (dupGroups > 0 && sig != lastSig) {
        for (int k = 0; k < logN; k++)
            crumbLog("同名图标多候选 match.ambig name=%s 候选=%d 取包顺序首个=%s",
                     g_iconName[logWin[k]], logCnt[k], g_iconPath[logWin[k]]);
        if (dupGroups > 5) crumbLog("同名图标多候选 match.ambig 共%d组(仅记前5组)", dupGroups);
    }
    lastSig = sig;
    free(idx);
}

/* 扫描已导入的图标包：默认只用当前包，点「加载全部包」才扫所有包 */
static void scanIcons(void) {
    g_iconN = 0;
    iconsDirPath();
    packsScan();
    if (g_packN == 0) { g_iconGen++; return; }   /* 早退也递增,防哈希索引 stale */
    id_t fm = filesDefaultManager();
    for (int pi = 0; pi < g_packN && g_iconN < MAX_ICONS; pi++) {
        if (g_innerPack >= 0) { if (pi != g_innerPack) continue; }
        else if (!g_scopeAll && g_curPack >= 0 && pi != g_curPack) continue;
        id_t sub = m2(fm, "contentsOfDirectoryAtPath:error:", ns(g_packPath[pi]), NULL);
        if (!sub) continue;
        unsigned long sn = countOf(sub);
        for (unsigned long k = 0; k < sn && g_iconN < MAX_ICONS; k++) {
            const char *s2 = utf8(atIndex(sub, k));
            if (s2 && s2[0] && s2[0] != '.') addIconFile(g_packPath[pi], s2);
        }
    }
    iconDupResolve();   /* match.ambig 同名首槽规则,见上 */
    g_iconGen++;
}

/* 4.5 scanIcons 代际在函数内递增（见下） */
/* ---------- 从 zip 里直接解出图标 ---------- */
/* ZIPCORE-BEGIN:宿主机测试 tools/test_zip_quota.py 抽取本段编译验证,勿依赖 ObjC/Foundation */
extern int rmdir(const char *path);
/* 导入结果出参(替代旧全局 g_zipImportErr,后台导入与内置释放并发不串话):
   err 非空=有拦截/失败原因;rejected=被拒条目数;manifest=解出的清单数;
   written=实际写入字节累计(配额按此计,不信中央目录声明)。 */
typedef struct {
    char err[200];
    int rejected;
    int manifest;
    unsigned long long written;
} ZipImportResult;
#ifndef ZIP_MAX_ENTRIES
#define ZIP_MAX_ENTRIES 2000
#endif
#ifndef ZIP_MAX_ENTRY_USIZE
#define ZIP_MAX_ENTRY_USIZE (32u << 20)
#endif
#ifndef ZIP_MAX_TOTAL_USIZE
#define ZIP_MAX_TOTAL_USIZE (256ull << 20)
#endif
#ifndef ZIP_MAX_CSIZE
#define ZIP_MAX_CSIZE (64u << 20)
#endif
#define ZIP_MAX_SCAN 200000u   /* 中央目录/本地头扫描总条数上限(防垃圾条目耗 CPU) */

static unsigned zrd16(const unsigned char *p) { return (unsigned)p[0] | ((unsigned)p[1] << 8); }
static unsigned zrd32(const unsigned char *p) {
    return (unsigned)p[0] | ((unsigned)p[1] << 8) | ((unsigned)p[2] << 16) | ((unsigned)p[3] << 24);
}

/* 路径穿越检查在完整条目名上做(截断前):.. 组件/绝对路径/盘符一律拒;
   反斜杠当路径分隔符(Windows 打包的 zip 整包不再 0 张),穿越仍拒。 */
static int zipNameSafe(const char *name, size_t nlen) {
    if (!name || nlen == 0) return 0;
    if (name[0] == '/' || name[0] == '\\') return 0;
    if (nlen >= 2 && name[1] == ':' &&
        ((name[0] >= 'a' && name[0] <= 'z') || (name[0] >= 'A' && name[0] <= 'Z'))) return 0;
    size_t comp = 0;
    for (size_t i = 0; i <= nlen; i++) {
        char c = i < nlen ? name[i] : '/';
        if (c == 0) return 0;
        if (c == '/' || c == '\\') {
            size_t clen = i - comp;
            if (clen == 2 && name[comp] == '.' && name[comp + 1] == '.') return 0;
            comp = i + 1;
        }
    }
    return 1;
}
static const char *zipBaseName(const char *name, size_t nlen, size_t *blenOut) {
    const char *base = name;
    for (size_t i = 0; i < nlen; i++)
        if (name[i] == '/' || name[i] == '\\') base = name + i + 1;
    *blenOut = nlen - (size_t)(base - name);
    return base;
}
/* 条目分类:1=图标 2=manifest 0=跳过(目录/__MACOSX/点下划线文件/非图片) -2=被拒(穿越/超长名)。
   条数配额只计 1 类,__MACOSX 与目录条目不误伤。 */
static int zipClassify(const char *name, size_t nlen) {
    if (!name || nlen == 0) return 0;
    if (name[nlen - 1] == '/' || name[nlen - 1] == '\\') return 0;   /* 目录 */
    size_t comp = 0;
    for (size_t i = 0; i <= nlen; i++) {
        char c = i < nlen ? name[i] : '/';
        if (c == '/' || c == '\\') {
            if (i - comp == 8 && memcmp(name + comp, "__MACOSX", 8) == 0) return 0;
            comp = i + 1;
        }
    }
    size_t blen = 0;
    const char *base = zipBaseName(name, nlen, &blen);
    if (blen == 0) return 0;
    if (blen > 1 && base[0] == '.' && base[1] == '_') return 0;
    if (blen == 9 && memcmp(base, ".DS_Store", 9) == 0) return 0;
    if (!zipNameSafe(name, nlen)) return -2;
    char nm[200];
    if (blen >= sizeof(nm)) {
        /* 超长名:只对图片/manifest 候选计数被拒,无关长名文件静默跳过 */
        char tail[16];
        size_t tl = blen < 15 ? blen : 15;
        memcpy(tail, base + blen - tl, tl); tail[tl] = 0;
        return (extIs(tail, "png") || extIs(tail, "jpg") || extIs(tail, "jpeg") ||
                extIs(tail, "webp") || extIs(tail, "csv") || extIs(tail, "json")) ? -2 : 0;
    }
    memcpy(nm, base, blen); nm[blen] = 0;
    char low[200];
    size_t k = 0;
    for (; nm[k] && k < sizeof(low) - 1; k++) {
        char c = nm[k];
        low[k] = (c >= 'A' && c <= 'Z') ? c + 32 : c;
    }
    low[k] = 0;
    if (!strcmp(low, "manifest.csv") || !strcmp(low, "manifest.json")) return 2;
    if (extIs(nm, "png") || extIs(nm, "jpg") || extIs(nm, "jpeg") || extIs(nm, "webp")) return 1;
    return 0;
}
static int zipWriteAll(int fd, const unsigned char *buf, size_t len) {
    size_t off = 0;
    while (off < len) {
        long w = write(fd, buf + off, len - off);
        if (w < 0 && errno == 4) continue;
        if (w <= 0) return 0;
        off += (size_t)w;
    }
    return 1;
}
/* 解出一个条目写进 outDir(临时目录):1=图标 2=manifest 0=跳过
   -1=写/解压失败 -2=被拒(穿越/超长/stored 声明不等/超单条/不支持压缩)
   -3=实际写入将超总量配额(整包拦截)。配额按实际字节累计,不信声明 usize:
   stored 实际=csize 且须与 usize 相等;deflate 以 min(单条,总量剩余) 为
   输出上限,声明偏小则扩容重试,真超限才拒/拦。 */
static int extractOneIcon(const unsigned char *data, unsigned method,
                          unsigned csize, unsigned usize, const char *name,
                          size_t nlen, const char *outDir,
                          unsigned long long *ioWritten,
                          char *dstName, size_t dstCap) {
    int kind = zipClassify(name, nlen);
    if (kind <= 0) return kind;
    size_t blen = 0;
    const char *base = zipBaseName(name, nlen, &blen);
    char nm[200];
    memcpy(nm, base, blen); nm[blen] = 0;
    stripCRLF(nm);
    char finalName[200];
    if (kind == 2) snprintf(finalName, sizeof(finalName), "manifest.%s", extIs(nm, "csv") ? "csv" : "json");
    else snprintf(finalName, sizeof(finalName), "%s", nm);
    char dst[MAX_PATH];
    if (snprintf(dst, sizeof(dst), "%s/%s", outDir, finalName) >= (int)sizeof(dst)) return -2;
    if (access(dst, F_OK) == 0) return -2;   /* 扁平化同名冲突:计 rejected,不覆盖先到条目 */
    if (method == 0) {                       /* 存储（未压缩） */
        if (csize != usize) return -2;       /* 声明不等=伪造,实际写入不可信 */
        if (csize > ZIP_MAX_ENTRY_USIZE) return -2;
        if (*ioWritten + csize > ZIP_MAX_TOTAL_USIZE) return -3;
        int fd = open(dst, O_WRONLY | O_CREAT | O_TRUNC, 0644);
        if (fd < 0) return -1;
        int ok = zipWriteAll(fd, data, csize);
        if (close(fd) != 0) ok = 0;
        if (!ok) { unlink(dst); return -1; }
        *ioWritten += csize;
    } else if (method == 8) {                /* deflate */
        if (*ioWritten >= ZIP_MAX_TOTAL_USIZE) return -3;
        unsigned long long remain = ZIP_MAX_TOTAL_USIZE - *ioWritten;
        size_t limit = remain < ZIP_MAX_ENTRY_USIZE ? (size_t)remain : (size_t)ZIP_MAX_ENTRY_USIZE;
        unsigned long long hint = usize ? usize : (unsigned long long)csize * 4;
        size_t cap = hint > limit ? limit : (size_t)hint;
        if (cap < 4096) cap = limit < 4096 ? limit : 4096;
        unsigned char *out = NULL;
        size_t got = 0;
        for (;;) {
            unsigned char *nb = (unsigned char *)realloc(out, cap ? cap : 1);
            if (!nb) { free(out); return -1; }
            out = nb;
            int rc = ceInflate(data, csize, out, cap, &got);
            if (rc == 0) break;
            if (rc == -3 && cap < limit) {   /* 实际比声明大:扩容到上限重试 */
                cap = cap * 2 > limit ? limit : cap * 2;
                continue;
            }
            free(out);
            if (rc == -3) return remain <= ZIP_MAX_ENTRY_USIZE ? -3 : -2;
            return -1;
        }
        int fd = open(dst, O_WRONLY | O_CREAT | O_TRUNC, 0644);
        if (fd < 0) { free(out); return -1; }
        int ok = zipWriteAll(fd, out, got);
        if (close(fd) != 0) ok = 0;
        free(out);
        if (!ok) { unlink(dst); return -1; }
        *ioWritten += got;
    } else {
        return -2;                           /* 其它压缩方式（如 bzip2）不支持 */
    }
    if (dstName && dstCap) snprintf(dstName, dstCap, "%s", finalName);
    return kind;
}
static int zipReadFull(int fd, unsigned char *buf, size_t len) {
    size_t off = 0;
    while (off < len) {
        long r = read(fd, buf + off, len - off);
        if (r < 0 && errno == 4) continue;
        if (r <= 0) return 0;
        off += (size_t)r;
    }
    return 1;
}
/* 临时目录与目标包同父目录、点开头(packsScan 跳过):导入成功才提交,
   失败清理临时目录,已有包目录全程不碰,不留半成品被当正常包。 */
static int zipMakeTmpDir(const char *outDir, char *tmp, size_t cap) {
    static volatile int seq;
    const char *slash = strrchr(outDir, '/');
    for (int t = 0; t < 64; t++) {
        int s = __sync_fetch_and_add(&seq, 1);
        if (slash && slash != outDir)
            snprintf(tmp, cap, "%.*s/.%s.tmp-%lu-%d", (int)(slash - outDir), outDir,
                     slash + 1, (unsigned long)pthread_self(), s);
        else if (slash)
            snprintf(tmp, cap, "/.%s.tmp-%lu-%d", slash + 1, (unsigned long)pthread_self(), s);
        else
            snprintf(tmp, cap, ".%s.tmp-%lu-%d", outDir, (unsigned long)pthread_self(), s);
        if (mkdir(tmp, 0755) == 0) return 1;
        if (errno != 17) return 0;           /* 非 EEXIST:父目录不存在/无权限 */
    }
    return 0;
}
static void zipCleanupTmp(const char *tmp, char (*names)[200], int nNames) {
    char p[MAX_PATH];
    for (int i = 0; i < nNames; i++) {
        snprintf(p, sizeof(p), "%s/%s", tmp, names[i]);
        unlink(p);
    }
    rmdir(tmp);
}
/* 合并提交带回滚(zip.rollback):目标已有内容时先把将被覆盖的原文件
   整体改名进临时目录的 .rollback 备份区,全部新文件就位才删备份;
   任一步失败:撤下已就位新文件、原文件逐个改名恢复、空目录重建,
   原包回到合并前状态,不留半截覆盖。预检发现目标同名是非空目录等
   不可覆盖项时在动任何文件前中止。备份与目标同文件系统,改名原子。 */
static int zipCommitTmp(const char *tmp, const char *outDir, char (*names)[200], int nNames) {
    if (access(outDir, F_OK) != 0) return rename(tmp, outDir) == 0 ? 1 : 0;
    if (rmdir(outDir) == 0) {                /* 目标是空目录:整目录改名 */
        if (rename(tmp, outDir) == 0) return 1;
        mkdir(outDir, 0755);                 /* 改名失败恢复空目录,走合并 */
    }
    char bakDir[MAX_PATH];
    if (snprintf(bakDir, sizeof(bakDir), "%s/.rollback", tmp) >= (int)sizeof(bakDir)) return 0;
    /* state:0=目标原本不存在 1=原文件已备份 2=目标原为空目录(已移除) +4=新文件已就位 */
    unsigned char *state = (unsigned char *)calloc((size_t)(nNames > 0 ? nNames : 1), 1);
    if (!state) return 0;
    char src[MAX_PATH], dst[MAX_PATH], bak[MAX_PATH];
    int bad = 0;
    if (mkdir(bakDir, 0755) != 0) { free(state); return 0; }
    /* 预检+备份:先全部备份成功才开始覆盖,中途失败只恢复备份不动其余 */
    for (int i = 0; i < nNames && !bad; i++) {
        if (snprintf(dst, sizeof(dst), "%s/%s", outDir, names[i]) >= (int)sizeof(dst) ||
            snprintf(bak, sizeof(bak), "%s/%s", bakDir, names[i]) >= (int)sizeof(bak)) { bad = 1; break; }
        if (access(dst, F_OK) != 0) {
            /* 断链 access 也失败:readlink 认得出就同样备份,回滚不丢链 */
            extern long readlink(const char *, char *, unsigned long);
            char linkBuf[64];
            if (readlink(dst, linkBuf, sizeof(linkBuf)) < 0) { state[i] = 0; continue; }
            if (rename(dst, bak) != 0) { bad = 1; break; }
            state[i] = 1;
            continue;
        }
        if (rmdir(dst) == 0) { state[i] = 2; continue; }   /* 空目录:移除,回滚时重建 */
        if (errno != 20) { bad = 1; break; }               /* 非 ENOTDIR:非空目录等,不可覆盖 */
        if (rename(dst, bak) != 0) { bad = 1; break; }
        state[i] = 1;
    }
    for (int i = 0; i < nNames && !bad; i++) {
        if (snprintf(src, sizeof(src), "%s/%s", tmp, names[i]) >= (int)sizeof(src) ||
            snprintf(dst, sizeof(dst), "%s/%s", outDir, names[i]) >= (int)sizeof(dst)) { bad = 1; break; }
        if (rename(src, dst) != 0) { bad = 1; break; }
        state[i] |= 4;                                     /* 已就位标记(与备份状态叠加) */
    }
    if (!bad) {                                            /* 全成:删备份收尾 */
        for (int i = 0; i < nNames; i++) {
            if (state[i] & 1) {
                snprintf(bak, sizeof(bak), "%s/%s", bakDir, names[i]);
                unlink(bak);
            }
        }
        rmdir(bakDir);
        rmdir(tmp);
        free(state);
        return 1;
    }
    /* 回滚:撤新文件→恢复原文件/空目录→清备份区;临时目录源文件留给调用方清理 */
    for (int i = 0; i < nNames; i++) {
        snprintf(dst, sizeof(dst), "%s/%s", outDir, names[i]);
        snprintf(bak, sizeof(bak), "%s/%s", bakDir, names[i]);
        if (state[i] & 4) unlink(dst);                     /* 撤下已就位的新文件 */
        if (state[i] & 1) rename(bak, dst);                /* 原文件改名恢复 */
        else if ((state[i] & 3) == 2) mkdir(dst, 0755);    /* 原空目录重建 */
    }
    rmdir(bakDir);
    free(state);
    return 0;
}
static void zipTrackName(char (*names)[200], int *nNames, const char *nm) {
    if (!nm || !nm[0] || *nNames > ZIP_MAX_ENTRIES) return;
    for (int i = 0; i < *nNames; i++) if (strcmp(names[i], nm) == 0) return;
    snprintf(names[*nNames], 200, "%s", nm);
    (*nNames)++;
}
/* 流式解析 zip:只读尾部 EOCD+中央目录,逐条读压缩数据,整包不进内存;
   无中央目录时顺序扫本地头。先解到临时目录,成功提交到 outDir,失败清理。
   返回解出图标数(0=无图标但可能有 manifest,看 res),-1=整包失败(res->err)。 */
static int extractZipIconsTo(const char *zipPath, const char *outDir, ZipImportResult *resIn) {
    ZipImportResult localRes;
    ZipImportResult *res = resIn ? resIn : &localRes;
    memset(res, 0, sizeof(*res));
    int fd = open(zipPath, 0);
    if (fd < 0) { snprintf(res->err, sizeof(res->err), "zip 文件打不开"); return -1; }
    long fsz = lseek(fd, 0, SEEK_END);
    if (fsz < 22) {
        close(fd);
        snprintf(res->err, sizeof(res->err), "zip 文件损坏或为空");
        return -1;
    }
    if (fsz > (160L << 20)) {
        close(fd);
        snprintf(res->err, sizeof(res->err), "zip 超过 160MB 上限，已拦截");
        return -1;
    }
    /* 尾部找 EOCD:校验 comment 长度与剩余字节相等,注释里含签名时继续向前找 */
    long tailLen = fsz < 65557 ? fsz : 65557;
    unsigned char *tail = (unsigned char *)malloc((size_t)tailLen);
    if (!tail) { close(fd); snprintf(res->err, sizeof(res->err), "内存不足"); return -1; }
    long eocdOff = -1;
    if (lseek(fd, fsz - tailLen, SEEK_SET) >= 0 && zipReadFull(fd, tail, (size_t)tailLen)) {
        for (long i = tailLen - 22; i >= 0; i--) {
            if (!(tail[i] == 0x50 && tail[i+1] == 0x4B && tail[i+2] == 0x05 && tail[i+3] == 0x06)) continue;
            if ((long)zrd16(tail + i + 20) != tailLen - i - 22) continue;   /* 注释长度对不上=假签名 */
            unsigned cdSize0 = zrd32(tail + i + 12);
            unsigned cdOff0 = zrd32(tail + i + 16);
            long absOff = fsz - tailLen + i;
            if (cdSize0 != 0xFFFFFFFFu && cdOff0 != 0xFFFFFFFFu &&
                (unsigned long long)cdOff0 + cdSize0 > (unsigned long long)absOff) continue;
            eocdOff = absOff;
            break;
        }
    }
    char tmpDir[MAX_PATH];
    tmpDir[0] = 0;
    char (*names)[200] = (char (*)[200])malloc(sizeof(char[200]) * (ZIP_MAX_ENTRIES + 2));
    if (!names) {
        free(tail); close(fd);
        snprintf(res->err, sizeof(res->err), "内存不足");
        return -1;
    }
    int nNames = 0, saved = 0, fatal = 0;
    unsigned iconEntries = 0;
    if (!zipMakeTmpDir(outDir, tmpDir, sizeof(tmpDir))) {
        free(names); free(tail); close(fd);
        snprintf(res->err, sizeof(res->err), "导入目录创建失败");
        return -1;
    }
    if (eocdOff >= 0) {
        unsigned char *eocd = tail + (eocdOff - (fsz - tailLen));
        unsigned diskNo = zrd16(eocd + 4), cdDisk = zrd16(eocd + 6);
        unsigned totalDisk = zrd16(eocd + 8), total = zrd16(eocd + 10);
        unsigned cdSize = zrd32(eocd + 12);
        unsigned cdOff = zrd32(eocd + 16);
        int zip64 = total == 0xFFFF || totalDisk == 0xFFFF ||
                    cdSize == 0xFFFFFFFFu || cdOff == 0xFFFFFFFFu ||
                    (eocdOff >= 20 && eocd >= tail + 20 &&
                     eocd[-20] == 0x50 && eocd[-19] == 0x4B && eocd[-18] == 0x06 && eocd[-17] == 0x07);
        free(tail); tail = NULL;
        if (zip64) {
            snprintf(res->err, sizeof(res->err), "不支持 zip64 格式，请重新打包为普通 zip");
            fatal = 1;
        } else if (diskNo != 0 || cdDisk != 0 || totalDisk != total) {
            snprintf(res->err, sizeof(res->err), "不支持分卷 zip，请合并后重新打包");
            fatal = 1;
        } else if (total > ZIP_MAX_SCAN || cdSize > (16u << 20)) {
            snprintf(res->err, sizeof(res->err), "zip 条目过多或中央目录过大，已拦截");
            fatal = 1;
        } else {
            long long shift = (long long)eocdOff - ((long long)cdOff + cdSize);   /* 自解压前缀偏移 */
            unsigned char *cd = (unsigned char *)malloc(cdSize ? cdSize : 1);
            if (!cd) { snprintf(res->err, sizeof(res->err), "内存不足"); fatal = 1; }
            else if (lseek(fd, (long)(cdOff + shift), SEEK_SET) < 0 || !zipReadFull(fd, cd, cdSize)) {
                free(cd);
                snprintf(res->err, sizeof(res->err), "zip 中央目录损坏");
                fatal = 1;
            } else {
                size_t p = 0;
                for (unsigned e = 0; e < total && !fatal; e++) {
                    if (p + 46 > cdSize ||
                        !(cd[p] == 0x50 && cd[p+1] == 0x4B && cd[p+2] == 0x01 && cd[p+3] == 0x02)) {
                        snprintf(res->err, sizeof(res->err), "zip 中央目录损坏");
                        fatal = 1; break;
                    }
                    unsigned method = zrd16(cd + p + 10);
                    unsigned csize = zrd32(cd + p + 20);
                    unsigned usize = zrd32(cd + p + 24);
                    unsigned nlen = zrd16(cd + p + 28);
                    unsigned elen = zrd16(cd + p + 30);
                    unsigned clen = zrd16(cd + p + 32);
                    unsigned loff = zrd32(cd + p + 42);
                    if (p + 46 + nlen + elen + clen > cdSize) {
                        snprintf(res->err, sizeof(res->err), "zip 中央目录损坏");
                        fatal = 1; break;
                    }
                    const char *nm = (const char *)(cd + p + 46);
                    char *nmCopy = (char *)malloc(nlen + 1);
                    if (nmCopy) { memcpy(nmCopy, nm, nlen); nmCopy[nlen] = 0; }
                    p += 46 + nlen + elen + clen;
                    if (!nmCopy) { res->rejected++; continue; }
                    if (csize == 0xFFFFFFFFu || usize == 0xFFFFFFFFu || loff == 0xFFFFFFFFu) {
                        free(nmCopy);
                        snprintf(res->err, sizeof(res->err), "不支持 zip64 格式，请重新打包为普通 zip");
                        fatal = 1; break;
                    }
                    int kind = zipClassify(nmCopy, nlen);
                    if (kind == 0) { free(nmCopy); continue; }
                    if (kind < 0) { res->rejected++; free(nmCopy); continue; }
                    if (kind == 1 && ++iconEntries > ZIP_MAX_ENTRIES) {
                        free(nmCopy);
                        snprintf(res->err, sizeof(res->err),
                                 "zip 图标条目超过 %d 上限，已拦截（未写入图标包）", ZIP_MAX_ENTRIES);
                        fatal = 1; break;
                    }
                    if (csize > ZIP_MAX_CSIZE) { res->rejected++; free(nmCopy); continue; }
                    long long lhOff = (long long)loff + shift;
                    unsigned char lh[30];
                    if (lhOff < 0 || lhOff + 30 > fsz ||
                        lseek(fd, (long)lhOff, SEEK_SET) < 0 || !zipReadFull(fd, lh, 30) ||
                        !(lh[0] == 0x50 && lh[1] == 0x4B && lh[2] == 0x03 && lh[3] == 0x04)) {
                        res->rejected++; free(nmCopy); continue;
                    }
                    unsigned lnlen = zrd16(lh + 26);
                    unsigned lelen = zrd16(lh + 28);
                    long long dataOff = lhOff + 30 + lnlen + lelen;
                    if (dataOff + csize > fsz) { res->rejected++; free(nmCopy); continue; }
                    unsigned char *data = (unsigned char *)malloc(csize ? csize : 1);
                    if (!data) { res->rejected++; free(nmCopy); continue; }
                    char dstName[200] = "";
                    int rc = -1;
                    if (lseek(fd, (long)dataOff, SEEK_SET) >= 0 && zipReadFull(fd, data, csize))
                        rc = extractOneIcon(data, method, csize, usize, nmCopy, nlen,
                                            tmpDir, &res->written, dstName, sizeof(dstName));
                    free(data);
                    free(nmCopy);
                    if (rc == 1) { saved++; zipTrackName(names, &nNames, dstName); }
                    else if (rc == 2) { res->manifest++; zipTrackName(names, &nNames, dstName); }
                    else if (rc == -3) {
                        snprintf(res->err, sizeof(res->err),
                                 "zip 解压总量超过 %lluMB 配额，已拦截（未写入图标包）",
                                 ZIP_MAX_TOTAL_USIZE >> 20);
                        fatal = 1;
                    } else res->rejected++;
                }
                free(cd);
            }
        }
    } else {
        /* 无中央目录:顺序扫本地头,逐条读/跳压缩数据 */
        free(tail); tail = NULL;
        if (lseek(fd, 0, SEEK_SET) < 0) {
            snprintf(res->err, sizeof(res->err), "zip 文件读不了");
            fatal = 1;
        }
        unsigned scanned = 0;
        while (!fatal) {
            unsigned char lh[30];
            long r = read(fd, lh, 30);
            if (r < 30) break;
            if (!(lh[0] == 0x50 && lh[1] == 0x4B && lh[2] == 0x03 && lh[3] == 0x04)) break;
            unsigned flag = zrd16(lh + 6);
            unsigned method = zrd16(lh + 8);
            unsigned csize = zrd32(lh + 18);
            unsigned usize = zrd32(lh + 22);
            unsigned nlen = zrd16(lh + 26);
            unsigned elen = zrd16(lh + 28);
            if (++scanned > ZIP_MAX_SCAN) {
                snprintf(res->err, sizeof(res->err), "zip 条目过多，已拦截");
                fatal = 1; break;
            }
            if (csize == 0xFFFFFFFFu || usize == 0xFFFFFFFFu) {
                snprintf(res->err, sizeof(res->err), "不支持 zip64 格式，请重新打包为普通 zip");
                fatal = 1; break;
            }
            if (flag & 0x08) {               /* 数据描述符流式包:本地头无可靠 csize */
                snprintf(res->err, sizeof(res->err), "不支持流式 zip（数据描述符），请重新打包");
                fatal = 1; break;
            }
            if (nlen > 4096) {               /* 超长名:跳过整条并计数 */
                res->rejected++;
                if (lseek(fd, (long)nlen + elen + csize, SEEK_CUR) < 0) break;
                continue;
            }
            char *nmCopy = (char *)malloc(nlen + 1);
            if (!nmCopy) break;
            int ok = zipReadFull(fd, (unsigned char *)nmCopy, nlen);
            nmCopy[nlen] = 0;
            if (ok && elen) ok = lseek(fd, elen, SEEK_CUR) >= 0;
            if (!ok) { free(nmCopy); break; }
            int kind = zipClassify(nmCopy, nlen);
            if (kind <= 0) {
                if (kind < 0) res->rejected++;
                free(nmCopy);
                if (lseek(fd, csize, SEEK_CUR) < 0) break;
                continue;
            }
            if (kind == 1 && ++iconEntries > ZIP_MAX_ENTRIES) {
                free(nmCopy);
                snprintf(res->err, sizeof(res->err),
                         "zip 图标条目超过 %d 上限，已拦截（未写入图标包）", ZIP_MAX_ENTRIES);
                fatal = 1; break;
            }
            if (csize > ZIP_MAX_CSIZE) {
                res->rejected++;
                free(nmCopy);
                if (lseek(fd, csize, SEEK_CUR) < 0) break;
                continue;
            }
            unsigned char *data = (unsigned char *)malloc(csize ? csize : 1);
            if (!data) { free(nmCopy); break; }
            char dstName[200] = "";
            int rc = -1;
            if (zipReadFull(fd, data, csize))
                rc = extractOneIcon(data, method, csize, usize, nmCopy, nlen,
                                    tmpDir, &res->written, dstName, sizeof(dstName));
            else { free(data); free(nmCopy); res->rejected++; break; }
            free(data);
            free(nmCopy);
            if (rc == 1) { saved++; zipTrackName(names, &nNames, dstName); }
            else if (rc == 2) { res->manifest++; zipTrackName(names, &nNames, dstName); }
            else if (rc == -3) {
                snprintf(res->err, sizeof(res->err),
                         "zip 解压总量超过 %lluMB 配额，已拦截（未写入图标包）",
                         ZIP_MAX_TOTAL_USIZE >> 20);
                fatal = 1;
            } else res->rejected++;
        }
        if (!fatal && scanned == 0 && saved == 0 && res->manifest == 0 && res->rejected == 0) {
            snprintf(res->err, sizeof(res->err), "不是有效的 zip 文件");
            fatal = 1;
        }
    }
    close(fd);
    if (fatal) {
        zipCleanupTmp(tmpDir, names, nNames);
        free(names);
        traceNum("STEP icons.zip.rejected=", res->rejected);
        return -1;
    }
    if (saved == 0 && res->manifest == 0) {
        zipCleanupTmp(tmpDir, names, nNames);
        free(names);
        if (res->rejected > 0)
            snprintf(res->err, sizeof(res->err),
                     "zip 里 %d 个条目被拒（穿越/超长名/损坏/超单条配额等），没有可导入的图标",
                     res->rejected);
        else
            snprintf(res->err, sizeof(res->err), "zip 里没有可导入的图标（仅支持 png/jpg/webp）");
        return 0;
    }
    if (!zipCommitTmp(tmpDir, outDir, names, nNames)) {
        zipCleanupTmp(tmpDir, names, nNames);
        free(names);
        snprintf(res->err, sizeof(res->err), "导入目录写入失败");
        return -1;
    }
    free(names);
    if (res->rejected > 0 && !res->err[0])
        snprintf(res->err, sizeof(res->err),
                 "%d 个条目被拒（穿越/超长名/损坏/超单条配额等）", res->rejected);
    traceNum("STEP icons.zip.saved=", saved);
    traceNum("STEP icons.zip.rejected=", res->rejected);
    return saved;
}
/* ZIPCORE-END */

/* ---------- 内置素材包：首次启动从 App 包内释放到 Documents/图标包/ ---------- */

static int countImagesIn(const char *dir) {
    id_t l = m2(filesDefaultManager(), "contentsOfDirectoryAtPath:error:", ns(dir), NULL);
    if (!l) return 0;
    unsigned long n = countOf(l);
    int c = 0;
    for (unsigned long i = 0; i < n; i++) {
        const char *nm = utf8(atIndex(l, i));
        if (nm && nm[0] && nm[0] != '.' && isImgName(nm)) c++;
    }
    return c;
}

/* 取图标包封面：前最多 4 张图全路径，返回数量 */
static int packCoverPaths(int i, char out[4][MAX_PATH]) {
    int n = 0;
    if (i < 0 || i >= g_packN) return 0;
    id_t fm = filesDefaultManager();
    id_t list = m2(fm, "contentsOfDirectoryAtPath:error:", ns(g_packPath[i]), NULL);
    if (!list) return 0;
    unsigned long sn = countOf(list);
    for (unsigned long k = 0; k < sn && n < 4; k++) {
        const char *nm = utf8(atIndex(list, k));
        if (!nm || !nm[0] || nm[0] == '.' || !isImgName(nm)) continue;
        snprintf(out[n], MAX_PATH, "%s/%s", g_packPath[i], nm);
        n++;
    }
    return n;
}

static void builtinDisabledFlag(char *out, size_t cap) {
    if (!g_exportsDir[0]) preparePaths();
    snprintf(out, cap, "%s/builtin.disabled", g_exportsDir);
}
static int builtinIsDisabled(void) {
    char p[MAX_PATH]; builtinDisabledFlag(p, sizeof(p));
    return access(p, F_OK) == 0;
}
static void builtinSetDisabled(int on) {
    char p[MAX_PATH]; builtinDisabledFlag(p, sizeof(p));
    if (on) { int fd = open(p, O_CREAT | O_WRONLY, 0644); if (fd >= 0) close(fd); }
    else unlink(p);
}

/* 内置包自愈清单(builtin.heal):释放成功后把包内图片文件名清单记在
   exports 下(不进包目录,不被当图标/不进导出)。每次启动逐个核对:
   目录没了/被清空/任一清单文件缺失(部分丢失)都重新释放合并修复;
   用户自加的图不在清单里,增删都不触发(清单写入时已在包里的自加图
   会被记入,删掉后触发一次修复并重写清单,随后收敛不反复)。
   无清单的旧装机补释放一次并写清单。停用标记优先,停用永不复活。 */
static void builtinListPath(char *out, size_t cap) {
    if (!g_exportsDir[0]) preparePaths();
    snprintf(out, cap, "%s/builtin.files", g_exportsDir);
}
/* 返回清单条数,-1=无清单;missingOut=清单中当前缺失数 */
static int builtinListCheck(const char *dst, int *missingOut) {
    *missingOut = 0;
    char p[MAX_PATH]; builtinListPath(p, sizeof(p));
    int fd = open(p, 0);
    if (fd < 0) return -1;
    static char buf[65536];
    long got = 0, r;
    while (got < (long)sizeof(buf) - 1 && (r = read(fd, buf + got, sizeof(buf) - 1 - (size_t)got)) > 0)
        got += r;
    close(fd);
    if (got <= 0) return -1;
    buf[got] = 0;
    int total = 0;
    char *q = buf;
    while (*q) {
        char *eol = strchr(q, '\n');
        if (eol) *eol = 0;
        size_t ln = strlen(q);
        while (ln > 0 && q[ln - 1] == '\r') q[--ln] = 0;
        if (ln > 0 && !strchr(q, '/')) {   /* 清单只认纯文件名,防被改成路径 */
            total++;
            char fp[MAX_PATH];
            snprintf(fp, sizeof(fp), "%s/%s", dst, q);
            if (access(fp, F_OK) != 0) (*missingOut)++;
        }
        if (!eol) break;
        q = eol + 1;
    }
    return total > 0 ? total : -1;
}
static void builtinListWrite(const char *dst) {
    id_t list = m2(filesDefaultManager(), "contentsOfDirectoryAtPath:error:", ns(dst), NULL);
    if (!list) return;
    char p[MAX_PATH]; builtinListPath(p, sizeof(p));
    char tmp[MAX_PATH + 40];
    snprintf(tmp, sizeof(tmp), "%s.tmp%lu", p, (unsigned long)pthread_self());
    int fd = open(tmp, O_WRONLY | O_CREAT | O_TRUNC, 0644);
    if (fd < 0) return;
    int ok = 1, wrote = 0;
    unsigned long n = countOf(list);
    for (unsigned long i = 0; i < n && ok; i++) {
        const char *nm = utf8(atIndex(list, i));
        if (!nm || !nm[0] || nm[0] == '.' || !isImgName(nm)) continue;
        if (strchr(nm, '\n') || strchr(nm, '/')) continue;
        size_t ln = strlen(nm);
        if (write(fd, nm, ln) != (long)ln || write(fd, "\n", 1) != 1) ok = 0;
        else wrote++;
    }
    if (close(fd) != 0) ok = 0;
    if (!ok || wrote == 0 || rename(tmp, p) != 0) unlink(tmp);   /* 原子替换,读者不见半截清单 */
}

static void ensureBuiltinPack(void) {
    if (builtinIsDisabled()) return;                 /* 被用户手动停用：保持移除，不自动恢复 */
    iconsDirPath();
    char dst[MAX_PATH];
    snprintf(dst, sizeof(dst), "%s/%s", g_iconDir, BUILTIN_PACK_NAME);
    int have = dirExists(dst) ? countImagesIn(dst) : 0;
    int missing = 0;
    int listed = builtinListCheck(dst, &missing);
    traceNum("STEP builtin.have=", have);
    traceNum("STEP builtin.missing=", missing);
    if (have == 0 || listed < 0 || missing > 0) {
        /* 目录不存在/被清空/部分缺失/旧装机无清单:重新释放合并修复
           (合并只覆盖同名内置图,用户加的图保留;失败走 zip 回滚原包不动) */
        id_t b = m0(K("NSBundle"), "mainBundle");
        id_t p = b ? mOO(b, "pathForResource:ofType:", ns("builtin-icons"), ns("zip")) : NULL;
        if (p) {
            ZipImportResult zr;
            int n = extractZipIconsTo(utf8(p), dst, &zr);   /* 临时目录解压,成功才提交;失败不留半成品 */
            traceNum("STEP builtin.unzip=", n);
            traceNum("STEP builtin.unzip.rejected=", zr.rejected);
            if (n > 0) {
                builtinListWrite(dst);   /* 按修复后实际文件重写清单,拒收缺口不每启动重试 */
                if (missing > 0)
                    crumbLog("内置包部分缺失已自愈 builtin.heal missing=%d have=%d now=%d",
                             missing, have, countImagesIn(dst));
            }
        }
    }
    char last[140];
    readLastPack(last, sizeof(last));
    if (!last[0] && dirExists(dst)) writeLastPack(BUILTIN_PACK_NAME);   /* 全新安装默认选中它 */
}

/* ---------- 图标包自带的 manifest.csv / manifest.json ---------- */
#define MAX_MF 2000
static char g_mfBid[MAX_MF][160];
static char g_mfName[MAX_MF][72];
static char g_mfRegion[MAX_MF][8];
static char g_mfCurRegion[8];
static char g_mfFile[MAX_MF][160];
static int  g_mfN;
static int  g_mfGen;

static int isBidLike(const char *s) {
    if (!s || !s[0]) return 0;
    int dots = 0, n = 0;
    for (const char *p = s; *p; p++, n++) {
        char c = *p;
        if (c == '.') { dots++; continue; }
        if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ||
            (c >= '0' && c <= '9') || c == '-' || c == '_') continue;
        return 0;
    }
    if (dots < 1 || n < 5 || n > 150) return 0;
    if (s[0] == '.' || s[n - 1] == '.') return 0;
    return 1;
}

static int isImgName(const char *s) {
    return extIs(s, "png") || extIs(s, "jpg") || extIs(s, "jpeg") || extIs(s, "webp");
}

/* 去引号、去首尾空白 */
static void mfTrim(char *s) {
    int n = (int)strlen(s);
    while (n > 0 && (s[n - 1] == ' ' || s[n - 1] == '\t' || s[n - 1] == '\r' || s[n - 1] == '\n')) s[--n] = 0;
    int st = 0;
    while (s[st] == ' ' || s[st] == '\t' || s[st] == '"' || s[st] == 0x27) st++;
    if (st) { int k = 0; for (int i = st; s[i]; i++) s[k++] = s[i]; s[k] = 0; }
    n = (int)strlen(s);
    while (n > 0 && (s[n - 1] == '"' || s[n - 1] == 0x27)) s[--n] = 0;
}

/* 只取文件名（去目录、去扩展名） */
static void mfBaseName(const char *in, char *out, size_t cap) {
    const char *b = in;
    for (const char *p = in; *p; p++) if (*p == '/' || *p == '\\') b = p + 1;
    snprintf(out, cap, "%s", b);
    char *d = strrchr(out, '.');
    if (d && isImgName(out)) *d = 0;
}

/* manifest 字段种类:0未知 1=BundleID 2=名字 3=图标文件 4=区服。
   表头/JSON 键统一归一(小写,去空格/下划线/连字符)后认,中英文都认。 */
static int mfFieldKind(const char *raw) {
    char k[64]; int w = 0;
    for (const char *q = raw ? raw : ""; *q && w < 63; q++) {
        unsigned char c = (unsigned char)*q;
        if (c == ' ' || c == '\t' || c == '_' || c == '-') continue;
        k[w++] = (c >= 'A' && c <= 'Z') ? (char)(c + 32) : (char)c;
    }
    k[w] = 0;
    if (!strcmp(k, "bundleid") || !strcmp(k, "bundleidentifier") ||
        !strcmp(k, "id") || !strcmp(k, "identifier") || !strcmp(k, "appid") ||
        !strcmp(k, "应用id") || !strcmp(k, "程序id")) return 1;
    if (!strcmp(k, "name") || !strcmp(k, "appname") || !strcmp(k, "title") ||
        !strcmp(k, "label") || !strcmp(k, "displayname") ||
        !strcmp(k, "名称") || !strcmp(k, "应用名") || !strcmp(k, "应用名称") ||
        !strcmp(k, "名字")) return 2;
    if (!strcmp(k, "file") || !strcmp(k, "filename") || !strcmp(k, "icon") ||
        !strcmp(k, "iconfile") || !strcmp(k, "iconpath") || !strcmp(k, "image") ||
        !strcmp(k, "imagefile") || !strcmp(k, "path") || !strcmp(k, "src") ||
        !strcmp(k, "文件名") || !strcmp(k, "图标") || !strcmp(k, "图标文件") ||
        !strcmp(k, "图片")) return 3;
    if (!strcmp(k, "region") || !strcmp(k, "country") ||
        !strcmp(k, "区服") || !strcmp(k, "地区") || !strcmp(k, "国家")) return 4;
    return 0;
}
static int mfRegionCode(const char *v, char *out, size_t cap) {
    if (!v) return 0;
    if (strcasecmp(v, "cn") && strcasecmp(v, "us") && strcasecmp(v, "hk") &&
        strcasecmp(v, "tw") && strcasecmp(v, "jp")) return 0;
    char lc[8]; int i = 0;
    for (; v[i] && i < 7; i++) { char c = v[i]; lc[i] = (c >= 'A' && c <= 'Z') ? c + 32 : c; }
    lc[i] = 0;
    snprintf(out, cap, "%s", lc);
    return 1;
}

static void mfAdd(const char *bid, const char *nm, const char *file) {
    if (g_mfN >= MAX_MF) return;
    /* 入口严校验(mf.strict):不合法的 ID/文件不生成假条目。
       ID 须 bidValidLoose(无点号 CtClient 类合法);文件不认 URL;
       名字是表头词(name/bundleId 等)说明误认了表头,丢弃该名字。 */
    char bbuf[160] = "", fbuf[160] = "", nbuf[72] = "";
    if (bid) { snprintf(bbuf, sizeof(bbuf), "%s", bid); mfTrim(bbuf); }
    if (file) { snprintf(fbuf, sizeof(fbuf), "%s", file); mfTrim(fbuf); }
    if (nm) { snprintf(nbuf, sizeof(nbuf), "%s", nm); mfTrim(nbuf); nm = nbuf; }
    const char *b = (bbuf[0] && bidValidLoose(bbuf)) ? bbuf : NULL;
    const char *f = (fbuf[0] && !strstr(fbuf, "://")) ? fbuf : NULL;
    if (nm && mfFieldKind(nm) != 0) nm = NULL;
    if (!b && !f) return;
    for (int i = 0; i < g_mfN; i++) {          /* 去重键 bid+region;同 file 不同 bid 是两条,不合并 */
        if (b && g_mfBid[i][0] && strEqNoCase(g_mfBid[i], b) &&
            strEqNoCase(g_mfRegion[i], g_mfCurRegion)) {
            if (f && !g_mfFile[i][0]) snprintf(g_mfFile[i], sizeof(g_mfFile[0]), "%s", f);
            if (nm && nm[0] && !g_mfName[i][0]) snprintf(g_mfName[i], sizeof(g_mfName[0]), "%s", nm);
            if (g_mfCurRegion[0] && !g_mfRegion[i][0]) snprintf(g_mfRegion[i], 8, "%s", g_mfCurRegion);
            return;
        }
        if (f && g_mfFile[i][0] && strEqNoCase(g_mfFile[i], f) && !g_mfBid[i][0]) {
            if (b) snprintf(g_mfBid[i], sizeof(g_mfBid[0]), "%s", b);
            if (nm && nm[0] && !g_mfName[i][0]) snprintf(g_mfName[i], sizeof(g_mfName[0]), "%s", nm);
            if (g_mfCurRegion[0] && !g_mfRegion[i][0]) snprintf(g_mfRegion[i], 8, "%s", g_mfCurRegion);
            return;
        }
    }
    g_mfBid[g_mfN][0] = 0;
    g_mfName[g_mfN][0] = 0;
    g_mfFile[g_mfN][0] = 0;
    snprintf(g_mfRegion[g_mfN], 8, "%s", g_mfCurRegion);
    if (b) snprintf(g_mfBid[g_mfN], sizeof(g_mfBid[0]), "%s", b);
    if (nm && nm[0]) snprintf(g_mfName[g_mfN], sizeof(g_mfName[0]), "%s", nm);
    if (f) snprintf(g_mfFile[g_mfN], sizeof(g_mfFile[0]), "%s", f);
    g_mfN++;
}

/* CSV 一行字段 → 条目。colMap 非空=有表头按列严格取(列位由表头定,
   ID 列不合法不拿别列顶替);为空=无表头旧格式启发式认列(兼容)。
   返回 1=本行是表头(已填 colMap,调用方跳过本行)。 */
#define MF_MAX_FIELDS 12
static int parseMfFields(char (*fields)[256], int fc, int *colMap, int *hasMap) {
    if (fc <= 0) return 0;
    if (*hasMap < 0) {   /* 只认首行表头,中途同形数据行不切换列映射 */
        int kinds[MF_MAX_FIELDS], headerN = 0, dataLike = 0;
        for (int i = 0; i < fc; i++) {
            kinds[i] = mfFieldKind(fields[i]);
            if (kinds[i]) headerN++;
            if (isBidLike(fields[i]) || isImgName(fields[i])) dataLike = 1;
        }
        if (!dataLike && (headerN >= 2 || (headerN == 1 && fc == 1))) {
            for (int k = 0; k < 4; k++) colMap[k] = -1;
            for (int i = 0; i < fc; i++)
                if (kinds[i] && colMap[kinds[i] - 1] < 0) colMap[kinds[i] - 1] = i;
            *hasMap = 1;
            return 1;
        }
        *hasMap = 0;
    }
    char bid[160] = "", nm[72] = "", file[160] = "";
    g_mfCurRegion[0] = 0;
    if (*hasMap) {
        if (colMap[0] >= 0 && colMap[0] < fc && bidValidLoose(fields[colMap[0]]))
            snprintf(bid, sizeof(bid), "%s", fields[colMap[0]]);
        if (colMap[1] >= 0 && colMap[1] < fc)
            snprintf(nm, sizeof(nm), "%s", fields[colMap[1]]);
        if (colMap[2] >= 0 && colMap[2] < fc && fields[colMap[2]][0] &&
            !strstr(fields[colMap[2]], "://")) {
            char b2[160]; mfBaseName(fields[colMap[2]], b2, sizeof(b2));
            snprintf(file, sizeof(file), "%s", b2);
        }
        if (colMap[3] >= 0 && colMap[3] < fc)
            mfRegionCode(fields[colMap[3]], g_mfCurRegion, sizeof(g_mfCurRegion));
        mfAdd(bid, nm, file);
        return 0;
    }
    for (int i = 0; i < fc; i++) {
        /* 混用分隔符旧行(name;com.x,file.png):字段内再按 ;/Tab 拆认,
           名字里含分号的极少数情形让位于旧格式兼容 */
        char *seg = fields[i];
        for (;;) {
            char *cut = seg;
            while (*cut && *cut != ';' && *cut != '\t') cut++;
            char saved = *cut; *cut = 0;
            mfTrim(seg);
            if (seg[0] && mfFieldKind(seg) == 0) {        /* 表头词混在数据行不认 */
                if (bid[0] && mfRegionCode(seg, g_mfCurRegion, sizeof(g_mfCurRegion))) { /* 区服 */ }
                else if (isImgName(seg)) {
                    if (!file[0]) { char b2[160]; mfBaseName(seg, b2, sizeof(b2)); snprintf(file, sizeof(file), "%s", b2); }
                } else if (isBidLike(seg) || strEqNoCase(seg, "CtClient")) {
                    if (!bid[0]) snprintf(bid, sizeof(bid), "%s", seg);
                } else if (numColLooks(seg)) {
                    /* 版本号/匹配度不当名字 */
                } else if (!nm[0]) {
                    snprintf(nm, sizeof(nm), "%s", seg);
                }
            }
            if (!saved) break;
            seg = cut + 1;
        }
    }
    mfAdd(bid, nm, file);
    return 0;
}

/* CSV 全文(mf.strict):BOM 跳过;分隔符按首行引号外计数选 , ; Tab |
   中出现最多者(旧格式混用分隔符的单行仍可由启发式认列兜底的情形
   只剩首行定调,这是为防名字里的逗号被误切);引号字段内分隔符/换行
   不切行,"" 转义;字段超长截断但不拆行;空行与 # 注释行跳过。 */
static void parseMfCsv(const char *t, size_t len) {
    size_t i = 0;
    if (len >= 3 && (unsigned char)t[0] == 0xEF && (unsigned char)t[1] == 0xBB &&
        (unsigned char)t[2] == 0xBF) i = 3;               /* UTF-8 BOM */
    char delim = ',';
    {   int cnt[4] = {0, 0, 0, 0}; const char ds[4] = {',', ';', '\t', '|'};
        int inQ = 0;
        size_t k0 = i;   /* 跳过空行/注释行,用首个有效行定分隔符 */
        while (k0 < len) {
            size_t e0 = k0;
            while (e0 < len && t[e0] != '\n') e0++;
            size_t s0 = k0;
            while (s0 < e0 && (t[s0] == ' ' || t[s0] == '\t' || t[s0] == '\r')) s0++;
            if (s0 < e0 && t[s0] != '#') break;
            k0 = e0 + 1;
        }
        for (size_t k = k0; k < len && t[k] != '\n'; k++) {
            if (t[k] == '"') inQ = !inQ;
            else if (!inQ) for (int d = 0; d < 4; d++) if (t[k] == ds[d]) cnt[d]++;
        }
        int best = 0;
        for (int d = 1; d < 4; d++) if (cnt[d] > cnt[best]) best = d;
        delim = ds[best];
    }
    int colMap[4] = {-1, -1, -1, -1}, hasMap = -1;   /* -1=首行未定是否表头 */
    char fields[MF_MAX_FIELDS][256];
    int fc = 0;
    while (i < len) {
        /* 一行:逐字段状态机 */
        fc = 0;
        int rowHas = 0;
        while (i < len) {
            char *out = fc < MF_MAX_FIELDS ? fields[fc] : NULL;
            size_t w = 0;
            while (i < len && (t[i] == ' ' || t[i] == '\t') && delim != '\t') i++;
            if (i < len && t[i] == '"') {                 /* 引号字段 */
                i++;
                while (i < len) {
                    if (t[i] == '"') {
                        if (i + 1 < len && t[i + 1] == '"') {
                            if (out && w < 255) out[w++] = '"';
                            i += 2; continue;
                        }
                        i++; break;                       /* 闭引号 */
                    }
                    char c = t[i++];
                    if (c == '\n' || c == '\r') c = ' ';  /* 引号内换行不切行 */
                    if (out && w < 255) out[w++] = c;
                }
                while (i < len && t[i] != delim && t[i] != '\n' && t[i] != '\r') i++;
            } else {
                while (i < len && t[i] != delim && t[i] != '\n' && t[i] != '\r') {
                    if (out && w < 255) out[w++] = t[i];
                    i++;
                }
            }
            if (out) { out[w] = 0; mfTrim(out); if (out[0]) rowHas = 1; }
            if (fc < MF_MAX_FIELDS) fc++;
            if (i < len && t[i] == delim) { i++; continue; }
            break;
        }
        while (i < len && (t[i] == '\n' || t[i] == '\r')) i++;
        if (!rowHas || fc == 0) continue;
        if (fields[0][0] == '#') continue;                /* 注释行 */
        parseMfFields(fields, fc, colMap, &hasMap);
        if (g_mfN >= MAX_MF) break;
    }
}

/* JSON(mf.strict):顶层须是 [ 或 {,否则整文件不认(误命名/误认格式
   不生成假条目;loadManifest 按内容嗅探分发,扩展名写错也能正确解析)。
   对象栈逐层独立,嵌套对象不串外层条目;键按 mfFieldKind 严格认,
   未知键的值不当名字乱填,仅映射式 {"名字":"com.x"} / {"com.x":"图.png"}
   两种旧格式按值形态认。\uXXXX 正确解码 UTF-8(含代理对)。 */
typedef struct {
    char bid[160], nm[72], file[160], region[8], key[160];
} MfFrame;
static int mfHex4(const char *t, size_t len, size_t i, unsigned *out) {
    if (i + 4 > len) return 0;
    unsigned v = 0;
    for (int k = 0; k < 4; k++) {
        char c = t[i + k]; v <<= 4;
        if (c >= '0' && c <= '9') v |= (unsigned)(c - '0');
        else if (c >= 'a' && c <= 'f') v |= (unsigned)(c - 'a' + 10);
        else if (c >= 'A' && c <= 'F') v |= (unsigned)(c - 'A' + 10);
        else return 0;
    }
    *out = v;
    return 1;
}
static void mfUtf8Append(char *buf, size_t cap, size_t *w, unsigned cp) {
    char enc[4]; int n;
    if (cp < 0x80) { enc[0] = (char)cp; n = 1; }
    else if (cp < 0x800) { enc[0] = (char)(0xC0 | (cp >> 6)); enc[1] = (char)(0x80 | (cp & 0x3F)); n = 2; }
    else if (cp < 0x10000) { enc[0] = (char)(0xE0 | (cp >> 12)); enc[1] = (char)(0x80 | ((cp >> 6) & 0x3F)); enc[2] = (char)(0x80 | (cp & 0x3F)); n = 3; }
    else { enc[0] = (char)(0xF0 | (cp >> 18)); enc[1] = (char)(0x80 | ((cp >> 12) & 0x3F)); enc[2] = (char)(0x80 | ((cp >> 6) & 0x3F)); enc[3] = (char)(0x80 | (cp & 0x3F)); n = 4; }
    for (int k = 0; k < n; k++) if (*w < cap - 1) buf[(*w)++] = enc[k];
}
static void parseMfJson(const char *t, size_t len) {
    size_t i = 0;
    if (len >= 3 && (unsigned char)t[0] == 0xEF && (unsigned char)t[1] == 0xBB &&
        (unsigned char)t[2] == 0xBF) i = 3;
    while (i < len && (t[i] == ' ' || t[i] == '\t' || t[i] == '\n' || t[i] == '\r')) i++;
    if (i >= len || (t[i] != '[' && t[i] != '{')) return;   /* 顶层结构不符:整文件不认 */
    MfFrame stack[16];
    int sp = 0, overflow = 0;
    memset(stack, 0, sizeof(stack));
    while (i < len) {
        char c = t[i];
        if (c == '{') {
            if (sp < 16) { memset(&stack[sp], 0, sizeof(MfFrame)); sp++; }
            else overflow++;
            i++; continue;
        }
        if (c == '}') {
            if (overflow > 0) overflow--;
            else if (sp > 0) {
                sp--;
                snprintf(g_mfCurRegion, sizeof(g_mfCurRegion), "%s", stack[sp].region);
                mfAdd(stack[sp].bid, stack[sp].nm, stack[sp].file);
            }
            i++; continue;
        }
        if (c != '"') { i++; continue; }
        char buf[300]; size_t bl = 0;
        i++;
        int closed = 0;
        while (i < len) {
            if (t[i] == '"') { closed = 1; i++; break; }
            if (t[i] == '\\' && i + 1 < len) {
                char e = t[i + 1];
                if (e == 'u') {
                    unsigned cp;
                    if (mfHex4(t, len, i + 2, &cp)) {
                        i += 6;
                        if (cp >= 0xD800 && cp <= 0xDBFF && i + 6 <= len &&
                            t[i] == '\\' && t[i + 1] == 'u') {
                            unsigned lo;
                            if (mfHex4(t, len, i + 2, &lo) && lo >= 0xDC00 && lo <= 0xDFFF) {
                                cp = 0x10000 + ((cp - 0xD800) << 10) + (lo - 0xDC00);
                                i += 6;
                            }
                        }
                        if (cp) mfUtf8Append(buf, sizeof(buf), &bl, cp);
                        continue;
                    }
                    i += 2; continue;                     /* 坏 \u 转义丢弃,不拼假字 */
                }
                char m = e == 'n' || e == 't' || e == 'r' ? ' ' :
                         e == 'b' || e == 'f' ? ' ' : e;
                if (bl < sizeof(buf) - 1) buf[bl++] = m;
                i += 2; continue;
            }
            if (bl < sizeof(buf) - 1) buf[bl++] = t[i];
            i++;
        }
        buf[bl] = 0;
        if (!closed) break;                               /* 截断字符串不认 */
        size_t j = i;
        while (j < len && (t[j] == ' ' || t[j] == '\t' || t[j] == '\n' || t[j] == '\r')) j++;
        if (overflow > 0) continue;
        if (j < len && t[j] == ':') {                     /* 键 */
            if (sp > 0) snprintf(stack[sp - 1].key, sizeof(stack[0].key), "%s", buf);
            i = j + 1;
            continue;
        }
        /* 值 */
        if (sp == 0) {                                    /* 顶层字符串数组旧格式 */
            g_mfCurRegion[0] = 0;
            if (isImgName(buf)) { char b2[160]; mfBaseName(buf, b2, sizeof(b2)); mfAdd(NULL, NULL, b2); }
            else if (isBidLike(buf)) mfAdd(buf, NULL, NULL);
            continue;
        }
        MfFrame *fr = &stack[sp - 1];
        int kind = mfFieldKind(fr->key);
        if (kind == 1) {
            if (!fr->bid[0] && bidValidLoose(buf)) snprintf(fr->bid, sizeof(fr->bid), "%s", buf);
        } else if (kind == 2) {
            if (!fr->nm[0] && buf[0] && !isBidLike(buf) && !isImgName(buf))
                snprintf(fr->nm, sizeof(fr->nm), "%s", buf);
        } else if (kind == 3) {
            if (!fr->file[0] && buf[0] && !strstr(buf, "://")) {
                char b2[160]; mfBaseName(buf, b2, sizeof(b2));
                if (b2[0]) snprintf(fr->file, sizeof(fr->file), "%s", b2);
            }
        } else if (kind == 4) {
            mfRegionCode(buf, fr->region, sizeof(fr->region));
        } else if (isBidLike(fr->key)) {                  /* {"com.x":"图.png"/"名字"} */
            if (!fr->bid[0]) snprintf(fr->bid, sizeof(fr->bid), "%s", fr->key);
            if (isImgName(buf)) {
                if (!fr->file[0]) { char b2[160]; mfBaseName(buf, b2, sizeof(b2)); snprintf(fr->file, sizeof(fr->file), "%s", b2); }
            } else if (!fr->nm[0] && buf[0]) snprintf(fr->nm, sizeof(fr->nm), "%s", buf);
        } else if (isBidLike(buf)) {                      /* {"名字":"com.x"} 映射式 */
            if (!fr->bid[0]) snprintf(fr->bid, sizeof(fr->bid), "%s", buf);
            if (!fr->nm[0] && fr->key[0] && mfFieldKind(fr->key) == 0 && !numColLooks(fr->key))
                snprintf(fr->nm, sizeof(fr->nm), "%s", fr->key);
        } else if (isImgName(buf)) {                      /* {"名字":"图.png"} */
            if (!fr->file[0]) { char b2[160]; mfBaseName(buf, b2, sizeof(b2)); snprintf(fr->file, sizeof(fr->file), "%s", b2); }
            if (!fr->nm[0] && fr->key[0] && mfFieldKind(fr->key) == 0 && !numColLooks(fr->key))
                snprintf(fr->nm, sizeof(fr->nm), "%s", fr->key);
        }
        /* 其余未知键值一律忽略,不拿版本号/作者等冒充名字 */
        fr->key[0] = 0;
    }
    while (sp > 0) {                                      /* 截断文件:已完整字段的条目仍可用 */
        sp--;
        snprintf(g_mfCurRegion, sizeof(g_mfCurRegion), "%s", stack[sp].region);
        mfAdd(stack[sp].bid, stack[sp].nm, stack[sp].file);
    }
    g_mfCurRegion[0] = 0;
}

#define MAX_MAP_FWD 2000
static char g_mapBid[MAX_MAP_FWD][160];
static char g_mapPath[MAX_MAP_FWD][MAX_PATH];
static int  g_mapN;
static void mapLoad(void);
static void loadManifest(int onlyPack) {
    g_mfN = 0;
    g_mfCurRegion[0] = 0;
    iconsDirPath();
    packsScan();
    if (onlyPack >= g_packN) { g_mfGen++; return; }   /* 重扫后包数变少:指定包越界不读旧下标 */
    char paths[MAX_PACK + 1][MAX_PATH];
    int np = 0;
    const char *cands[] = { "manifest.csv", "manifest.json", "Manifest.csv", "Manifest.json", NULL };
    for (int i = 0; i < g_packN && np < MAX_PACK; i++) {
        if (onlyPack >= 0) { if (i != onlyPack) continue; }          /* 指定包：只加载这一包，不串其它包 */
        else if (!g_scopeAll && g_curPack >= 0 && i != g_curPack) continue;
        /* manifest 始终从 A 带 ID 原始包读；A 缺失时回退当前目录 */
        const char *mfDir = g_packRawPath[i][0] ? g_packRawPath[i] : g_packPath[i];
        if (strEqNoCase(mfDir, g_iconDir)) continue;   /* 根目录最后单独加 */
        snprintf(paths[np++], MAX_PATH, "%s", mfDir);
    }
    /* 指定包模式只认该包目录，不追加根目录，避免根目录 manifest 串进别的包 */
    if (onlyPack < 0 && (g_scopeAll || g_curPack < 0) && np < MAX_PACK + 1) snprintf(paths[np++], MAX_PATH, "%s", g_iconDir);
    for (int d = 0; d < np && g_mfN < MAX_MF; d++) {
        for (int c = 0; cands[c] && g_mfN < MAX_MF; c++) {
            char fp[MAX_PATH];
            snprintf(fp, sizeof(fp), "%s/%s", paths[d], cands[c]);
            int fd = open(fp, 0);
            if (fd < 0) continue;
            size_t cap = 1u << 16, got = 0;
            char *buf = (char *)malloc(cap);
            if (!buf) { close(fd); continue; }
            for (;;) {
                if (got + 4096 > cap) {
                    if (cap >= (24u << 20)) break;
                    size_t ncap = cap * 2;
                    char *nb = (char *)malloc(ncap);
                    if (!nb) break;
                    memcpy(nb, buf, got);
                    free(buf);
                    buf = nb;
                    cap = ncap;
                }
                long r = read(fd, buf + got, cap - got - 1);
                if (r <= 0) break;
                got += (size_t)r;
            }
            close(fd);
            if (got == 0) { free(buf); continue; }
            buf[got] = 0;
            /* 按内容嗅探不按扩展名(mf.strict):manifest.csv 里装 JSON
               或反之都能正确解析,不误认生成假条目。JSON 须以 { 或
               [后跟 {/"/] 开头,CSV 名字以 [ 开头不误判。 */
            { size_t si = 0;
              if (got >= 3 && (unsigned char)buf[0] == 0xEF &&
                  (unsigned char)buf[1] == 0xBB && (unsigned char)buf[2] == 0xBF) si = 3;
              while (si < (size_t)got && (buf[si] == ' ' || buf[si] == '\t' ||
                     buf[si] == '\n' || buf[si] == '\r')) si++;
              int looksJson = 0;
              if (si < (size_t)got && buf[si] == '{') looksJson = 1;
              else if (si < (size_t)got && buf[si] == '[') {
                  size_t sj = si + 1;
                  while (sj < (size_t)got && (buf[sj] == ' ' || buf[sj] == '\t' ||
                         buf[sj] == '\n' || buf[sj] == '\r')) sj++;
                  if (sj < (size_t)got && (buf[sj] == '{' || buf[sj] == '"' || buf[sj] == ']'))
                      looksJson = 1;
              }
              if (looksJson) parseMfJson(buf, (size_t)got);
              else parseMfCsv(buf, (size_t)got);
            }
            free(buf);
        }
    }
    /* 手动绑定的 ID 也算当前包的 ID：绑定记录在映射文件里，不在包清单里，
       不并进来就会出现「刚绑定成功，打开 ID 显示却说当前包没有 ID」 */
    mapLoad();
    for (int i = 0; i < g_mapN && g_mfN < MAX_MF; i++) {
        if (!g_mapBid[i][0]) continue;
        if (onlyPack >= 0 || (!g_scopeAll && g_curPack >= 0)) {
            int pi = onlyPack >= 0 ? onlyPack : g_curPack;
            if (pi < 0 || pi >= g_packN) continue;
            const char *pd = g_packPath[pi][0] ? g_packPath[pi] : g_packRawPath[pi];
            const char *rd = g_packRawPath[pi];
            size_t pdLen = strlen(pd), rdLen = strlen(rd);
            int inPack = pd[0] && strncmp(g_mapPath[i], pd, pdLen) == 0 &&
                         (g_mapPath[i][pdLen] == '/' || g_mapPath[i][pdLen] == 0);
            if (!inPack && rd[0] && strncmp(g_mapPath[i], rd, rdLen) == 0 &&
                (g_mapPath[i][rdLen] == '/' || g_mapPath[i][rdLen] == 0)) inPack = 1;
            if (!inPack) {
                /* 重签覆盖后容器路径变:只认图标文件名对上,不做包名子串兜底(串包) */
                {
                    const char *mb = strrchr(g_mapPath[i], '/');
                    mb = mb ? mb + 1 : g_mapPath[i];
                    char stem[200]; snprintf(stem, sizeof(stem), "%s", mb);
                    char *dot = strrchr(stem, '.'); if (dot) *dot = 0;
                    for (int k = 0; k < g_iconN; k++)
                        if (strEqNoCase(g_iconName[k], stem)) { inPack = 1; break; }
                }
            }
            if (!inPack) continue;   /* 绑定的图标不在当前包内，不列 */
        }
        int dup = 0;
        for (int j = 0; j < g_mfN; j++) if (strEqNoCase(g_mfBid[j], g_mapBid[i])) { dup = 1; break; }
        if (dup) continue;
        snprintf(g_mfBid[g_mfN], sizeof(g_mfBid[0]), "%s", g_mapBid[i]);
        g_mfFile[g_mfN][0] = 0;
        g_mfRegion[g_mfN][0] = 0;
        { const char *rn = dbNameForBid(g_mapBid[i]);   /* 名字截断:绑定条目回查真名,不再把 ID 当名字 */
          snprintf(g_mfName[g_mfN], sizeof(g_mfName[0]), "%s", rn ? rn : g_mapBid[i]); }
        g_mfN++;
    }
    /* 同名多义消歧(match.ambig):manifest 同名对应不同 Bundle ID/文件时,
       按名字自动匹配必然冒充其中一个。清掉这些条目的名字,名字匹配
       留未匹配;Bundle ID 精确匹配与手动绑定不受影响,显示名由
       mfRowName 回查 ID 库真名。同 ID 不同区服同名不算多义。 */
    { static unsigned char ambig[MAX_MF];
      memset(ambig, 0, sizeof(ambig));
      int ambigN = 0;
      for (int i = 0; i < g_mfN; i++) {
          if (!g_mfName[i][0]) continue;
          for (int j = i + 1; j < g_mfN; j++) {
              if (!g_mfName[j][0] || !strEqNoCase(g_mfName[i], g_mfName[j])) continue;
              int diff = 0;
              if (g_mfBid[i][0] && g_mfBid[j][0])
                  diff = !strEqNoCase(g_mfBid[i], g_mfBid[j]);
              else if (g_mfFile[i][0] && g_mfFile[j][0])
                  diff = !strEqNoCase(g_mfFile[i], g_mfFile[j]);
              else diff = 1;   /* 一边有 ID 一边只有文件/名字,身份不可判同 */
              if (diff) { ambig[i] = 1; ambig[j] = 1; }
          }
      }
      for (int i = 0; i < g_mfN; i++)
          if (ambig[i]) { g_mfName[i][0] = 0; ambigN++; }
      if (ambigN > 0) {
          static int lastAmbigN = -1;
          if (ambigN != lastAmbigN) {
              lastAmbigN = ambigN;
              crumbLog("manifest同名多义清名 match.ambig 条数=%d 名字匹配留未匹配,ID精确匹配不受影响", ambigN);
          }
      }
    }
    g_mfGen++;
    if (g_mfSuppressed) g_mfN = 0;   /* 选过「暂不写入」：本会话不再用 manifest 兜底列出清单 */
    traceNum("STEP icons.manifest=", g_mfN);
}
