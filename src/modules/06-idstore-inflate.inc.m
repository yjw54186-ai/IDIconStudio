
/* 从 Documents 下找第一个 .txt 当名单（用户可用「文件」App 放进来） */
static char g_namesPath[MAX_PATH];

/* ============== 数据库：追加 / 加载 / 清空 ============== */

static void dbPath(char *out, size_t cap) {
    snprintf(out, cap, "%s/bundleid清单.txt", g_exportsDir);
}

static const char kDbHead[] =
    "=== App 名称 -> Bundle ID 清单（累计） ===\n"
    "数据来源：Apple iTunes Search API（公开接口）+ 内置对照表\n"
    "说明：每次手动确认后追加到下面，不覆盖历史；同一名字不重复写入\n"
    "#\t输入名称\tBundle ID\t商店 App 名\t开发者\t版本\t匹配度\n"
    "------------------------------------------------------------\n";

/* 数据库里的有效记录行数:P2 走 SQLite COUNT(*),不再整文件读 2MB 数行;
   仓储不可用时降级读旧 txt 快照只读计数。
   口径注(2026-12-26):对外计数按 Bundle ID 去重,同 bid 多区服只计一,
   与发送 ID 库菜单/发送清单同口径;存储行数 ids_id_count 仅内部核对用。 */
static int dbEntryCount(const char *path) {
    if (storeReady()) {
        long c = ids_id_unique_count(g_store);
        if (c < 0) {   /* 查询失败返回 -1,调用方不得当空库 */
            appLog("dbEntryCount: ids_id_count 失败 %s",
                   ids_store_last_error(g_store));
            return -1;
        }
        return (int)c;
    }
    long flen = 0; int missing = 0;
    char *tmp = storeReadWhole(path, &flen, &missing);
    if (!tmp) return missing ? 0 : -1;
    /* 降级口径与 DB 一致:按 Bundle ID 去重(同 bid 多区只计一) */
    int cap = 1024, c = 0;
    char (*seen)[160] = (char (*)[160])malloc(sizeof(char[160]) * (size_t)cap);
    if (!seen) { free(tmp); return -1; }
    const char *p = tmp;
    while (*p) {
        const char *eol = strchr(p, '\n');
        const char *end = eol ? eol : p + strlen(p);
        if (end > p && *p != '#' && *p != '=' && *p != '-' && *p != '\r') {
            char bid[160];
            bidFromRow(p, (size_t)(end - p), bid, sizeof(bid));
            if (bid[0]) {
                int dup = 0;
                for (int i = 0; i < c; i++)
                    if (strEqNoCase(seen[i], bid)) { dup = 1; break; }
                if (!dup) {
                    if (c >= cap) {
                        cap *= 2;
                        char (*ns2)[160] = (char (*)[160])realloc(
                            seen, sizeof(char[160]) * (size_t)cap);
                        if (!ns2) { free(seen); free(tmp); return -1; }
                        seen = ns2;
                    }
                    ceCopyUtf8(seen[c], 160, bid);
                    c++;
                }
            }
        }
        if (!eol) break;
        p = eol + 1;
    }
    free(seen); free(tmp);
    return c;
}

/* 手动确认：把本次查询结果写进数据库（查询本身从不落盘） */
static void showNotice(const char *title, const char *sub, int kind); /* 0失败1成功2警告3信息 */
static void pendSelReset(void);
static void closeDelConfirm(void);
static void showDelConfirm(void);
/* 最近一次入库终态(38 pendingCommit 回 __onNativePendingCommit 用):
   added=新入库 distinct 数,fail=真失败(kind2)数,dup=已存在(kind1)数,
   rolledBack=已回滚回未确认的失败行数,valid=本次真跑完入库流程。 */
static int g_commitLastValid, g_commitLastAdded, g_commitLastFail;
static int g_commitLastDup, g_commitLastSel, g_commitLastRolledBack;
static void onCommitDb(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    dismissKeyboard();
    trace("STEP db.commit.enter");
    if (g_queryState == 1) {
        logSet("正在查询中，等这批出结果再确认\n");
        return;
    }
    if (g_pendingCount <= 0 || g_pendingLen == 0) {
        logSet(
            "没有待追加的结果。\n\n"
            "流程：上方输入名字点「查询」→ 看结果 → 点这个按钮写入数据库\n");
        if (g_statusLabel) v1(g_statusLabel, "setText:", ns("无待追加内容 · 数据库未改动"));
        showNotice("没有可添加的应用", "请先在搜索页签输入 App 名字或 Bundle ID 查询，查到结果并勾选后，再添加到 ID 库。", 2);
        return;
    }
    g_commitLastValid = 0; g_commitLastAdded = 0; g_commitLastFail = 0;
    g_commitLastDup = 0; g_commitLastSel = 0; g_commitLastRolledBack = 0;
    int selDroppedTotal = 0;
    if (g_pendN == 0) { g_remainLen = 0; g_remainN = 0; if (g_remainBuf) g_remainBuf[0] = 0; failClear(); }
    /* 只把勾选的候选写进去：模糊搜索会给一串结果，用户挑哪些才入库 */
    if (g_pendN > 0) {
        int selN = pendSelCount();
        if (selN <= 0) {
            logSet(
                "还没有勾选任何应用。\n\n"
                "点未确认行左侧的圆圈选中（可以多选），再点这个按钮入库。\n");
            if (g_statusLabel) v1(g_statusLabel, "setText:", ns("未勾选 · 数据库未改动"));
            showNotice("还未勾选应用", "在未确认列表里勾选想要的应用，再点「添加到 ID 库」。", 2);
            return;
        }
        failClear();
        /* 未选中的先存下来，入库后恢复回未确认列表，剩下的不关闭 */
        char *remain = (char *)malloc(g_batchCap + 1024); if (!remain) return;
        size_t remainCap = g_batchCap + 1024;
        size_t rpos = 0; int remainN = 0, remainDropped = 0;
        for (int i = 0; i < g_pendN; i++) {
            if (g_pendSel[i]) continue;
            const char *r = g_pendRow[i];
            if (!r[0]) continue;
            size_t len = strlen(r);
            if (rpos + len + 2 >= remainCap) {
                remainDropped++; failAdd(r, 2); continue;
            }
            memcpy(remain + rpos, r, len); rpos += len;
            if (remain[rpos - 1] != '\n') remain[rpos++] = '\n';
            remainN++;
        }
        remain[rpos] = 0;
        g_remainLen = rpos; g_remainN = remainN;
        if (!remainEnsure(rpos + 1)) { free(remain); return; }
        memcpy(g_remainBuf, remain, rpos + 1); free(remain);
        size_t pos = 0;
        int cnt2 = 0, selDropped = 0;
        for (int i = 0; i < g_pendN; i++) {
            if (!g_pendSel[i]) continue;
            const char *r = g_pendRow[i];
            if (!r[0]) continue;
            size_t len = strlen(r);
            if (!batchEnsure(pos + len + 2)) {
                selDropped++; failAdd(r, 2); continue;
            }
            memcpy(g_batch + pos, r, len);
            pos += len;
            if (g_batch[pos - 1] != '\n') g_batch[pos++] = '\n';
            cnt2++;
        }
        g_batch[pos] = 0;
        traceNum("STEP db.selected=", cnt2);
        selDroppedTotal = selDropped;
        if (remainDropped || selDropped)
            crumbLog("提交缓冲溢出 remainDropped=%d selDropped=%d",
                     remainDropped, selDropped);
        if (cnt2 == 0) {
            /* 不提前清 g_pendingCount/Len:清了下次点击在入口被挡死,
               未确认列表还在却再也提交不了;保留原状态可改选重试 */
            logSet("勾选的条目没有可用内容，数据库未改动。\n");
            return;
        }
        g_pendingLen = pos;
        g_pendingCount = cnt2;
    }

    char path[MAX_PATH];
    dbPath(path, sizeof(path));
    trace("STEP db.write.begin");

    /* 先按 Bundle ID 去重：已经在库里的不再重复写入；被剔除的进失败清单 */
    char *keep = (char *)malloc(g_batchCap + 1024);
    if (!keep) return;
    size_t keepLen = 0;
    int dupN = 0;
    char sameOne[220];
    int keepRows = filterDupPending(keep, g_batchCap + 1024, &keepLen, &dupN, sameOne, sizeof(sameOne));
    traceNum("STEP db.dup.skipped=", dupN);

    int selN = g_pendingCount + selDroppedTotal;
    int added = 0, importRows = 0, mergedDup = 0;

    /* P2 入库:事务批量 upsert 进 SQLite(bind 参数,tab/换行注入天然免疫;
       每行结果都查,失败整批回滚并逐行进失败清单,不再假报 added)。 */
    if (keepRows > 0) {
        int distinct = 0;
        int rows = storeReady() ? storeImportIdText(keep, "查询", &distinct) : -1;
        if (rows < 0) {
            const char *k = keep;
            while (*k) {
                const char *eol = strchr(k, '\n');
                size_t ll = eol ? (size_t)(eol - k) : strlen(k);
                char rowClean[460];
                size_t rl = ll < sizeof(rowClean) - 1 ? ll : sizeof(rowClean) - 1;
                memcpy(rowClean, k, rl); rowClean[rl] = 0;
                failAdd(rowClean, 6);   /* 写入失败 */
                if (!eol) break;
                k = eol + 1;
            }
            if (g_storeErr[0]) logSet(g_storeErr);
        } else {
            added = distinct;
            importRows = rows;
            for (int si = 0; si < g_importSkipN; si++)
                failAdd(g_importSkipRow[si], 5);   /* 解析失败逐行 */
            mergedDup = rows > distinct ? rows - distinct : 0;
            storeExportIdSnapshot();
        }
    }
    free(keep);
    traceNum("STEP db.written=", added);

    int failN = g_failN;
    int total = dbEntryCount(path); if (total < 0) total = 0;   /* 仅文案钳制 */
    /* 入库的移走，没选中的留在未确认里继续挑，不关闭。
       真失败行(kind2:写盘/解析/溢出)回滚回未确认尾部可重勾重试,
       不再只进失败清单就从未确认消失(旧文案称未确认可见实则已删);
       已存在(kind1)不回滚,回滚只会每次入库再报一遍重复。 */
    if (!batchEnsure(g_remainLen + 1)) return;
    memcpy(g_batch, g_remainBuf, g_remainLen + 1);
    g_pendingCount = g_remainN;
    g_pendingLen = g_remainLen;
    {
        int rolled = 0, dupKind = 0, failKind = 0;
        for (int i = 0; i < g_failN; i++) {
            if (g_failKind[i] == 1) { dupKind++; continue; }
            failKind++;
            const char *r = g_failRow[i];
            if (!r[0]) continue;
            size_t rl = strlen(r);
            if (!batchEnsure(g_pendingLen + rl + 2)) continue;
            memcpy(g_batch + g_pendingLen, r, rl);
            g_pendingLen += rl;
            if (g_batch[g_pendingLen - 1] != '\n')
                g_batch[g_pendingLen++] = '\n';
            g_batch[g_pendingLen] = 0;
            g_pendingCount++;
            rolled++;
        }
        g_commitLastValid = 1;
        g_commitLastAdded = added;
        g_commitLastFail = failKind;
        g_commitLastDup = dupKind;
        g_commitLastSel = selN;
        g_commitLastRolledBack = rolled;
        if (rolled > 0)
            crumbLog("入库失败行回滚回未确认 rolled=%d fail=%d dup=%d pend.commit",
                     rolled, failKind, dupKind);
    }
    g_remainLen = 0; g_remainN = 0; if (g_remainBuf) g_remainBuf[0] = 0;
    pendPersist();   /* 入库后剩余未确认同步落盘(空则清存档) */
    pendSelReset();
    rebuildHomeList();

    /* 汇总：已选 N / 成功 N / 失败 N；失败条目单列名字 + Bundle ID */
    char msg[1400];
    int ml = snprintf(msg, sizeof(msg),
                      "已选择 %d 个 · 成功添加 %d 个 · 失败 %d 个"
                      "（其中已存在 %d · 解析跳过 %d · 同批合并 %d）\n"
                      "数据库现有：%d 条\n",
                      selN, added, failN, dupN,
                      g_storeImportSkipped + g_filterSkipped,
                      mergedDup, total);
    if (g_failDropped > 0)
        ml += snprintf(msg + (ml < (int)sizeof(msg) ? ml : (int)sizeof(msg) - 1),
                       sizeof(msg) - (size_t)(ml < (int)sizeof(msg) ? ml : (int)sizeof(msg) - 1),
                       "失败清单已满，另有 %d 条未列出\n", g_failDropped);
    if (failN > 0) {
        ml += snprintf(msg + (ml < (int)sizeof(msg) ? ml : (int)sizeof(msg) - 1), sizeof(msg) - (size_t)(ml < (int)sizeof(msg) ? ml : (int)sizeof(msg) - 1), "\n以下应用添加到 ID 库失败：\n");
        int show = failN > 12 ? 12 : failN;
        for (int i = 0; i < show && ml < (int)sizeof(msg) - 120; i++) {
            char nm[120], bid[160];
            bidFromRow(g_failRow[i], strlen(g_failRow[i]), bid, sizeof(bid));
            nameOfRow(g_failRow[i], strlen(g_failRow[i]), nm, sizeof(nm));
            ml += snprintf(msg + (ml < (int)sizeof(msg) ? ml : (int)sizeof(msg) - 1), sizeof(msg) - (size_t)(ml < (int)sizeof(msg) ? ml : (int)sizeof(msg) - 1), "· %s  %s\n",
                           nm[0] ? nm : "(未命名)", bid[0] ? bid : g_failRow[i]);
        }
        if (failN > show) ml += snprintf(msg + (ml < (int)sizeof(msg) ? ml : (int)sizeof(msg) - 1), sizeof(msg) - (size_t)(ml < (int)sizeof(msg) ? ml : (int)sizeof(msg) - 1), "… 其余 %d 条从未确认里可见\n", failN - show);
        ml += snprintf(msg + (ml < (int)sizeof(msg) ? ml : (int)sizeof(msg) - 1), sizeof(msg) - (size_t)(ml < (int)sizeof(msg) ? ml : (int)sizeof(msg) - 1),
                       "\n可在未确认里重新勾选后再点「添加到 ID 库」；已存在的不会重复写入。\n");
    } else {
        ml += snprintf(msg + (ml < (int)sizeof(msg) ? ml : (int)sizeof(msg) - 1), sizeof(msg) - (size_t)(ml < (int)sizeof(msg) ? ml : (int)sizeof(msg) - 1), "\n选中的已入库，没选中的还留在未确认里。\n");
    }
    logSet(msg);
    if (g_statusLabel) {
        char t[160];
        snprintf(t, sizeof(t), "已入库 %d 个 · 失败 %d 个 · 共 %d 条", added, failN, total);
        v1(g_statusLabel, "setText:", ns(t));
    }
    /* 入库结果弹窗：有新增走成功绿勾，全部未新增/失败走失败提示 */
    {
        int dupKind2 = 0, failKind2 = 0;
        for (int i = 0; i < g_failN; i++)
            if (g_failKind[i] == 1) dupKind2++; else failKind2++;
        char sub[220];
        if (added > 0) {
            snprintf(sub, sizeof(sub),
                     "成功 %d 个 · 已存在 %d 个 · 失败 %d 个 · 共 %d 条",
                     added, dupKind2, failKind2, total);
            showNotice("添加成功", sub, 1);
        } else if (failKind2 == 0 && dupKind2 > 0) {
            snprintf(sub, sizeof(sub),
                     "%d 个已在 ID 库里，已从未确认移除", dupKind2);
            showNotice("已存在", sub, 3);
        } else {
            const char *why = "写入失败";
            for (int i = 0; i < g_failN; i++) if (g_failKind[i] != 1) {
                why = g_failKind[i] == 3 ? "Bundle ID 无效"
                    : g_failKind[i] == 4 ? "缓冲溢出"
                    : g_failKind[i] == 5 ? "条目解析失败" : "写入失败";
                break;
            }
            snprintf(sub, sizeof(sub), "成功 0 个 · 已存在 %d 个 · 失败 %d 个（%s）",
                     dupKind2, failKind2, why);
            showNotice("添加失败", sub, 0);
        }
    }
}

/* 手动追加：把失败清单里的条目直接强制写入数据库 txt（不再去重） */
static void onForceCommit(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    if (g_queryState == 1) { logSet("正在查询中，等这批出结果再确认\n"); return; }
    if (g_failN <= 0) {
        logSet("当前没有需要手动追加的条目。\n");
        return;
    }
    char path[MAX_PATH];
    dbPath(path, sizeof(path));
    if (!storeReady()) {
        logSet(g_storeErr[0] ? g_storeErr : "本地数据库不可用，未能手动追加。\n");
        return;
    }
    /* P2:强制追加也走事务 upsert(同 bid+区服覆盖字段,不再重复堆行)。
       动态扩容拼全部行:旧 256KB 定长缓冲装不下满额失败清单
       (1024 行 x 460B),截断尾部曾被静默丢弃又 failClear 全清。
       解析不出 Bundle ID 的行不进导入文本,成功后仍留在失败清单。 */
    size_t fcap = 65536, fpos = 0;
    char *forceBuf = (char *)malloc(fcap);
    if (!forceBuf) {
        logSet("写入失败：内存不足，未能手动追加，失败清单保留。\n");
        return;
    }
    int parseBad = 0;
    for (int i = 0; i < g_failN; i++) {
        if (!g_failRow[i][0]) continue;
        StoreRow probe;
        if (!storeParseIdLine(g_failRow[i], &probe)) { parseBad++; continue; }
        size_t ll = strlen(g_failRow[i]);
        if (fpos + ll + 2 > fcap) {
            size_t nc = fcap;
            while (nc < fpos + ll + 2) nc *= 2;
            char *nb = (char *)realloc(forceBuf, nc);
            if (!nb) {
                free(forceBuf);
                logSet("写入失败：内存不足，未能手动追加，失败清单保留。\n");
                return;
            }
            forceBuf = nb; fcap = nc;
        }
        memcpy(forceBuf + fpos, g_failRow[i], ll); fpos += ll;
        if (forceBuf[fpos - 1] != '\n') forceBuf[fpos++] = '\n';
    }
    forceBuf[fpos] = 0;
    int distinct = 0;
    int appended = fpos ? storeImportIdText(forceBuf, "手动追加", &distinct) : 0;
    free(forceBuf);
    if (appended < 0) {   /* 事务回滚:失败清单原样保留,不清 */
        logSet("写入失败：数据库事务未提交，未能手动追加，失败清单保留。\n");
        return;
    }
    appended = distinct;
    storeExportIdSnapshot();
    /* 只移走已追加的行;解析失败的行压缩保留在失败清单,不假报全清 */
    int keepN = 0;
    for (int i = 0; i < g_failN; i++) {
        if (!g_failRow[i][0]) continue;
        StoreRow probe;
        if (storeParseIdLine(g_failRow[i], &probe)) continue;
        if (keepN != i) {
            snprintf(g_failRow[keepN], sizeof(g_failRow[0]), "%s", g_failRow[i]);
            g_failKind[keepN] = g_failKind[i];
        }
        keepN++;
    }
    g_failN = keepN;
    int total = dbEntryCount(path); if (total < 0) total = 0;   /* 仅文案钳制 */
    char msg[500];
    if (parseBad > 0)
        snprintf(msg, sizeof(msg),
                 "已手动追加 %d 个到 ID 库，%d 条解析不出 Bundle ID 仍留在失败清单\n"
                 "数据库现有：%d 条\n", appended, parseBad, total);
    else
        snprintf(msg, sizeof(msg),
                 "已手动追加 %d 个到 ID 库\n数据库现有：%d 条\n", appended, total);
    logSet(msg);
    rebuildHomeList();
}


/* 加载：把数据库读回界面 */
/* 清空：清内存 + 未确认区 + 保存清单；先全部备份再重置，避免误删找不回。
   真机定案(03:04截图):旧版只清 bundleid清单.txt,保存清单在
   Documents/saved-id-selections/ 没动,全部 ID 库已 0 条,发送菜单重读
   index.tsv 仍显「测试 1」「2」两份,且无任何入口能删保存清单。
   现口径:清空 ID 库 = 主库+未确认+保存清单一并清,备份同批成功才清。 */
static int g_clearDbBackedUp = -1;   /* -1未跑 0备份失败未清空 1已备份并清空 2本来为空 */
static int g_clearDbSavedN;          /* 本次清空的保存清单份数(结果提示用) */
static void clearSavedDir(char *out, size_t cap) {
    snprintf(out, cap, "%s/Documents/saved-id-selections", g_root);
}
static int clearSavedListCount(void) {   /* index.tsv 有效行数=发送菜单显示份数 */
    char dir[MAX_PATH], path[MAX_PATH]; clearSavedDir(dir, sizeof(dir));
    snprintf(path, sizeof(path), "%s/index.tsv", dir);
    FILE *fp = fopen(path, "rb"); if (!fp) return 0;
    int n = 0; char line[512];
    while (fgets(line, sizeof(line), fp)) if (line[0] && strchr(line, '\t')) n++;
    fclose(fp); return n;
}
static int clearSavedFileCount(void) {   /* 含 index 损坏时的孤儿 sel 文件,也要备份后清 */
    char dir[MAX_PATH]; clearSavedDir(dir, sizeof(dir));
    id_t list = m2(filesDefaultManager(), "contentsOfDirectoryAtPath:error:", ns(dir), NULL);
    return list ? (int)countOf(list) : 0;
}
static int clearCopyFile(const char *src, const char *dst) {
    if (!src || !dst || access(dst, F_OK) == 0) return 0; /* 不覆盖已有备份 */
    int in = open(src, 0); if (in < 0) return 0;
    int out = open(dst, O_WRONLY | O_CREAT | O_TRUNC, 0644);
    if (out < 0) { close(in); return 0; }
    unsigned char *buf = (unsigned char *)malloc(262144);
    if (!buf) { close(in); close(out); unlink(dst); return 0; }
    int ok = 1; long got = 0;
    while ((got = read(in, buf, 262144)) > 0)
        if (!ceWriteAll(out, (const char *)buf, (size_t)got)) { ok = 0; break; }
    if (got < 0) ok = 0;
    free(buf);
    close(in); if (close(out) != 0) ok = 0;
    if (!ok) unlink(dst);
    return ok;
}
/* 保存清单整目录备份到 exports/saved-id-selections_备份_<stamp>/,只拷不删;
   无文件返回 1 且 *outFiles=0;任一文件拷失败返回 0(调用方取消清空)。 */
static int clearSavedBackup(const char *stamp, int *outFiles, char *bakDir, size_t bakCap) {
    char dir[MAX_PATH]; clearSavedDir(dir, sizeof(dir));
    id_t list = m2(filesDefaultManager(), "contentsOfDirectoryAtPath:error:", ns(dir), NULL);
    unsigned long cnt = list ? countOf(list) : 0;
    *outFiles = 0; if (bakDir && bakCap) bakDir[0] = 0;
    if (cnt == 0) return 1;
    for (int tries = 0; tries < 100; tries++) {
        if (tries == 0)
            snprintf(bakDir, bakCap, "%s/saved-id-selections_备份_%s", g_exportsDir, stamp);
        else
            snprintf(bakDir, bakCap, "%s/saved-id-selections_备份_%s-%d", g_exportsDir, stamp, tries + 1);
        if (mkdir(bakDir, 0755) == 0) break;
        if (tries == 99) return 0;
    }
    for (unsigned long i = 0; i < cnt; i++) {
        const char *nm = utf8(atIndex(list, i));
        if (!nm || !nm[0] || !strcmp(nm, ".") || !strcmp(nm, "..") || strchr(nm, '/')) continue;
        char src[MAX_PATH], dst[MAX_PATH];
        snprintf(src, sizeof(src), "%s/%s", dir, nm);
        snprintf(dst, sizeof(dst), "%s/%s", bakDir, nm);
        if (!clearCopyFile(src, dst)) return 0;
        (*outFiles)++;
    }
    return 1;
}
/* 删保存清单全部文件(index 先删,发送菜单立即不显示),返回残留文件数 */
static int clearSavedWipe(void) {
    char dir[MAX_PATH]; clearSavedDir(dir, sizeof(dir));
    for (int pass = 0; pass < 2; pass++) {
        id_t list = m2(filesDefaultManager(), "contentsOfDirectoryAtPath:error:", ns(dir), NULL);
        unsigned long cnt = list ? countOf(list) : 0;
        if (cnt == 0) return 0;
        for (unsigned long i = 0; i < cnt; i++) {
            const char *nm = utf8(atIndex(list, i));
            if (!nm || !nm[0] || strchr(nm, '/')) continue;
            if (pass == 0 && strcmp(nm, "index.tsv")) continue;
            char fp[MAX_PATH]; snprintf(fp, sizeof(fp), "%s/%s", dir, nm);
            unlink(fp);
        }
    }
    id_t list = m2(filesDefaultManager(), "contentsOfDirectoryAtPath:error:", ns(dir), NULL);
    return list ? (int)countOf(list) : 0;
}
static void onClearDb(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    if (g_queryState == 1) { logSet("正在查询中，等这批出结果再清空\n"); return; }
    trace("STEP db.clear.enter");
    char path[MAX_PATH];
    dbPath(path, sizeof(path));
    storeEnsureOpen();
    if (!storeReady()) {   /* 仓储不可用:只截快照 txt 不是清空,DB 还在 */
        g_clearDbBackedUp = 0; g_clearDbSavedN = 0;
        logSet("本地数据库仓储不可用，未清空：ID 库和保存清单原样保留，"
               "重启 App 后再试。\n");
        if (g_storeErr[0]) appLog("清空ID库取消 仓储不可用 %s", g_storeErr);
        rebuildHomeList();
        return;
    }
    if (ids_id_count(g_store) < 0) {   /* 条数都读不出:备份无从核对,不清 */
        g_clearDbBackedUp = 0; g_clearDbSavedN = 0;
        logSet("清空失败：读不出 ID 库条数，未清空，数据原样保留。\n");
        appLog("清空ID库取消 count失败 %s", ids_store_last_error(g_store));
        rebuildHomeList();
        return;
    }
    int dropped = g_pendingCount;
    int old = dbEntryCount(path);
    if (old < 0) {   /* 条数读不出:无从备份核对,取消清空不无备份清库 */
        g_clearDbBackedUp = 0; g_clearDbSavedN = 0;
        logSet("清空失败：读不出 ID 库条数，未清空，数据原样保留。\n");
        rebuildHomeList();
        return;
    }
    int savedN = storeReady() ? storeSelectionCount() : clearSavedListCount();
    int savedFileN = clearSavedFileCount();
    g_clearDbSavedN = savedN;
    char bak[MAX_PATH] = {0}, savedBak[MAX_PATH] = {0};
    int savedFiles = 0;
    if (old > 0 || savedN > 0 || savedFileN > 0) {
        unsigned now = nowLocal();
        unsigned dd = 0, dt = 0;
        dosStamp(now, &dd, &dt);
        char stamp[32];
        snprintf(stamp, sizeof(stamp), "%04u%02u%02u_%02u%02u%02u",
                 (unsigned)(dd >> 9) + 1980u, (unsigned)(dd >> 5) & 0x0Fu, (unsigned)dd & 0x1Fu,
                 (unsigned)dt >> 11, ((unsigned)dt >> 5) & 0x3Fu, ((unsigned)dt & 0x1Fu) * 2u);   /* DOS 秒存 /2 */
        int backedUp = 1;
        if (old > 0) {
            /* 快照刷新失败=备份内容不可靠(可能是旧快照),取消清空 */
            if (!storeExportIdSnapshot()) backedUp = 0;
            else {
                backedUp = 0;
                for (int tries = 0; tries < 100; tries++) {
                    if (tries == 0)
                        snprintf(bak, sizeof(bak),
                                 "%s/bundleid清单_备份_%s.txt",
                                 g_exportsDir, stamp);
                    else
                        snprintf(bak, sizeof(bak),
                                 "%s/bundleid清单_备份_%s-%d.txt",
                                 g_exportsDir, stamp, tries + 1);
                    if (access(bak, F_OK) != 0) {
                        backedUp = clearCopyFile(path, bak);
                        break;
                    }
                }
            }
        }
        /* 保存清单同批备份:主库已 0 条只剩保存清单时也要备份后清,
           不能再走「本来为空」把保存清单永久留在发送菜单里 */
        if (backedUp && (savedN > 0 || savedFileN > 0)) {
            if (storeReady() && savedN > 0) {
                backedUp = 0;
                for (int tries = 0; tries < 100; tries++) {
                    if (tries == 0)
                        snprintf(savedBak, sizeof(savedBak),
                                 "%s/saved-id-selections_备份_%s",
                                 g_exportsDir, stamp);
                    else
                        snprintf(savedBak, sizeof(savedBak),
                                 "%s/saved-id-selections_备份_%s-%d",
                                 g_exportsDir, stamp, tries + 1);
                    if (access(savedBak, F_OK) != 0) {
                        backedUp = storeBackupSelections(savedBak,
                                                          &savedFiles);
                        break;
                    }
                }
            }
            if (backedUp && savedFileN > 0) {
                int oldFiles = 0; char oldBak[MAX_PATH] = {0};
                backedUp = clearSavedBackup(stamp, &oldFiles,
                                            oldBak, sizeof(oldBak));
                savedFiles += oldFiles;
                if (!savedBak[0]) snprintf(savedBak, sizeof(savedBak), "%s", oldBak);
            }
        }
        if (!backedUp) {   /* 备份失败绝不清空:内存/选中/数字全不动,不留残留也不误清 */
            g_clearDbBackedUp = 0; g_clearDbSavedN = 0;
            logSet("备份失败，已取消清空，ID 库和保存清单原样保留。\n");
            crumbLog("清空ID库取消 备份失败 old=%d saved=%d", old, savedN);
            rebuildHomeList();
            return;
        }
        g_clearDbBackedUp = 1;
    } else g_clearDbBackedUp = 2;
    /* 备份成功(或本来为空)才清:先事务清表,每步查返回值,
       失败回滚且内存/保存清单文件全不动,不报已清空 */
    int clearOk = ids_store_begin(g_store) == 0;
    if (clearOk && ids_id_clear(g_store) != 0) clearOk = 0;
    if (clearOk && ids_selection_clear_all(g_store) != 0) clearOk = 0;
    if (clearOk && ids_store_commit(g_store) != 0) clearOk = 0;
    if (!clearOk) {
        ids_store_rollback(g_store);
        g_clearDbBackedUp = 0; g_clearDbSavedN = 0;
        logSet("清空失败：数据库事务未提交，已回滚，ID 库和保存清单原样保留。\n");
        appLog("清空ID库失败 事务回滚 %s", ids_store_last_error(g_store));
        rebuildHomeList();
        return;
    }
    int snapOk = storeExportIdSnapshot();   /* 失败只影响快照 txt,DB 已清 */
    if (!snapOk) appLog("清空后快照刷新失败 bundleid清单.txt 可能仍是旧内容");
    dbSelClearAll();
    pendSelReset();
    g_pendingCount = 0; g_pendingLen = 0; if (g_batch) g_batch[0] = 0;
    g_pendingIsNew = 0; g_pendingHuman[0] = 0;
    g_queryOut[0] = 0; g_lastQuery[0] = 0;
    if (g_pendRow) memset(g_pendRow, 0, (size_t)g_pendCap * sizeof(*g_pendRow));
    if (g_pendSel) memset(g_pendSel, 0, (size_t)g_pendCap * sizeof(*g_pendSel));
    if (g_pendBid) memset(g_pendBid, 0, (size_t)g_pendCap * sizeof(*g_pendBid));
    if (g_pendDup) memset(g_pendDup, 0, (size_t)g_pendCap * sizeof(*g_pendDup));
    memset(g_missNm, 0, sizeof(g_missNm));
    g_remainLen = 0; g_remainN = 0; if (g_remainBuf) g_remainBuf[0] = 0;
    g_pendN = 0; g_dbN = 0; g_missN = 0;
    pendPersist();   /* 清空同步删未确认存档,重启不复活 */
    failClear();
    g_pendFilter[0] = 0; g_libFilterText[0] = 0;
    int savedLeft = clearSavedWipe();   /* 保存清单一并清,发送菜单不再显示 */
    dbTrayDropIdLists();     /* 托盘里已选的 ID 清单同步去掉,显示不残留 */
    rebuildHomeList();       /* 分段/已选/汇总数字同帧归零 */
    dbQuickRefresh();        /* 发送 ID 库数字同步去掉 */
    crumbLog("清空ID库 old=%d saved=%d savedFiles=%d savedLeft=%d dropped=%d",
             old, savedN, savedFiles, savedLeft, dropped);
    if (g_clearDbBackedUp == 2) {
        logSet("已清空：数据库本来就是空的，未确认区和保存清单也已清空。\n");
    } else {
        const char *bakName = strrchr(bak, '/');
        bakName = bakName ? bakName + 1 : bak;
        const char *savedBakName = strrchr(savedBak, '/');
        savedBakName = savedBakName ? savedBakName + 1 : savedBak;
        char msg[1200];
        snprintf(msg, sizeof(msg),
                 "已清空数据库：原 %d 条记录已移出\n"
                 "未确认区也清空（丢弃 %d 条未入库结果）\n"
                 "保存清单也清空（%d 份）\n\n"
                 "原数据已备份，没丢：\n  exports/%s\n  exports/%s\n"
                 "找回主库：在查ID页「导入名单」选上面的备份 txt 手动导入"
                 "（不要贴回 bundleid清单.txt，那是数据库自动生成的快照，手改不回读）。\n"
                 "保存清单备份目录里是每份清单一个「清单名.txt」、每行「名称\\tBundle ID」，"
                 "同样用「导入名单扫描」选对应 txt 找回后重新保存清单；"
                 "把文件拷回 saved-id-selections 目录不会恢复（清单以数据库为准）。%s\n",
                 old, dropped, savedN,
                 bak[0] ? bakName : "(主库本来为空)",
                 savedBak[0] ? savedBakName : "(无保存清单)",
                 snapOk ? (savedLeft > 0
                     ? "\n注意：保存清单目录仍有残留文件未删净，请在文件 App 里检查 saved-id-selections。"
                     : "")
                        : "\n注意：清空后快照 txt 刷新失败，bundleid清单.txt 可能仍显示旧内容，以 App 内列表为准。");
        logSet(msg);
    }
    if (g_statusLabel) ceSetLabelText(g_statusLabel, "数据库已清空 · 0 条");
    traceNum("STEP db.cleared=", old);
}
/* ============== 最小 inflate：为了直接读 zip 图标包（不依赖 zlib） ============== */

typedef struct {
    const unsigned char *in;
    size_t inlen, incnt;
    long bitbuf;
    int bitcnt;
} CeBits;

typedef struct {
    short *count;    /* 16 */
    short *symbol;
} CeHuff;

static int ceBits(CeBits *s, int need) {
    long val = s->bitbuf;
    while (s->bitcnt < need) {
        if (s->incnt >= s->inlen) return -1;
        val |= (long)(s->in[s->incnt++]) << s->bitcnt;
        s->bitcnt += 8;
    }
    s->bitbuf = (long)(val >> need);
    s->bitcnt -= need;
    return (int)(val & ((1L << need) - 1));
}

static int ceDecode(CeBits *s, const CeHuff *h) {
    int len, code = 0, first = 0, count, index = 0;
    for (len = 1; len <= 15; len++) {
        int b = ceBits(s, 1);
        if (b < 0) return -1;
        code |= b;
        count = h->count[len];
        if (code - count < first) return h->symbol[index + (code - first)];
        index += count;
        first += count;
        first <<= 1;
        code <<= 1;
    }
    return -10;
}

static int ceConstruct(CeHuff *h, const short *length, int n) {
    int symbol, len, left;
    short offs[16];
    for (len = 0; len <= 15; len++) h->count[len] = 0;
    for (symbol = 0; symbol < n; symbol++) h->count[length[symbol]]++;
    if (h->count[0] == n) return 0;
    left = 1;
    for (len = 1; len <= 15; len++) {
        left <<= 1;
        left -= h->count[len];
        if (left < 0) return left;
    }
    offs[1] = 0;
    for (len = 1; len < 15; len++) offs[len + 1] = (short)(offs[len] + h->count[len]);
    for (symbol = 0; symbol < n; symbol++) {
        if (length[symbol] != 0) h->symbol[offs[length[symbol]]++] = (short)symbol;
    }
    return left;
}

static const short kLenBase[29] = {3,4,5,6,7,8,9,10,11,13,15,17,19,23,27,31,35,43,51,59,67,83,99,115,131,163,195,227,258};
static const short kLenExt[29]  = {0,0,0,0,0,0,0,0,1,1,1,1,2,2,2,2,3,3,3,3,4,4,4,4,5,5,5,5,0};
static const short kDistBase[30] = {1,2,3,4,5,7,9,13,17,25,33,49,65,97,129,193,257,385,513,769,1025,1537,2049,3073,4097,6145,8193,12289,16385,24577};
static const short kDistExt[30]  = {0,0,0,0,1,1,2,2,3,3,4,4,5,5,6,6,7,7,8,8,9,9,10,10,11,11,12,12,13,13};

static int ceCodes(CeBits *s, const CeHuff *lencode, const CeHuff *distcode,
                   unsigned char *out, size_t outcap, size_t *outpos) {
    int symbol, len;
    unsigned dist;
    for (;;) {
        symbol = ceDecode(s, lencode);
        if (symbol < 0) return symbol;
        if (symbol < 256) {
            if (*outpos >= outcap) return -3;
            out[(*outpos)++] = (unsigned char)symbol;
        } else if (symbol == 256) {
            return 0;
        } else {
            symbol -= 257;
            if (symbol >= 29) return -9;
            int b = ceBits(s, kLenExt[symbol]);
            if (b < 0) return -1;
            len = kLenBase[symbol] + b;
            symbol = ceDecode(s, distcode);
            if (symbol < 0) return symbol;
            if (symbol >= 30) return -9;
            b = ceBits(s, kDistExt[symbol]);
            if (b < 0) return -1;
            dist = (unsigned)kDistBase[symbol] + (unsigned)b;
            if ((size_t)dist > *outpos) return -11;
            if (*outpos + (size_t)len > outcap) return -3;
            while (len--) {
                out[*outpos] = out[*outpos - dist];
                (*outpos)++;
            }
        }
    }
}

static short g_fixLencnt[16], g_fixLensym[288], g_fixDistcnt[16], g_fixDistsym[30];
static CeHuff g_fixLencode, g_fixDistcode;
static pthread_once_t g_fixOnce = PTHREAD_ONCE_INIT;
static void ceFixedBuild(void) {
    short lengths[288];
    int sym;
    for (sym = 0; sym < 144; sym++) lengths[sym] = 8;
    for (; sym < 256; sym++) lengths[sym] = 9;
    for (; sym < 280; sym++) lengths[sym] = 7;
    for (; sym < 288; sym++) lengths[sym] = 8;
    g_fixLencode.count = g_fixLencnt;
    g_fixLencode.symbol = g_fixLensym;
    ceConstruct(&g_fixLencode, lengths, 288);
    for (sym = 0; sym < 30; sym++) lengths[sym] = 5;
    g_fixDistcode.count = g_fixDistcnt;
    g_fixDistcode.symbol = g_fixDistsym;
    ceConstruct(&g_fixDistcode, lengths, 30);
}
static int ceFixed(CeBits *s, unsigned char *out, size_t outcap, size_t *outpos) {
    pthread_once(&g_fixOnce, ceFixedBuild);
    return ceCodes(s, &g_fixLencode, &g_fixDistcode, out, outcap, outpos);
}

static int ceDynamic(CeBits *s, unsigned char *out, size_t outcap, size_t *outpos) {
    int nlen, ndist, ncode, index, err, b;
    short lengths[286 + 30];
    short lencnt[16], lensym[288], distcnt[16], distsym[30];
    short ccnt[16], csym[19];
    CeHuff lencode, distcode, codecode;
    static const short order[19] = {16,17,18,0,8,7,9,6,10,5,11,4,12,3,13,2,14,1,15};

    b = ceBits(s, 5); if (b < 0) return b; nlen = b + 257;
    b = ceBits(s, 5); if (b < 0) return b; ndist = b + 1;
    b = ceBits(s, 4); if (b < 0) return b; ncode = b + 4;
    if (nlen > 286 || ndist > 30) return -7;
    for (index = 0; index < ncode; index++) {
        b = ceBits(s, 3);
        if (b < 0) return b;
        lengths[order[index]] = (short)b;
    }
    for (; index < 19; index++) lengths[order[index]] = 0;

    codecode.count = ccnt;
    codecode.symbol = csym;
    err = ceConstruct(&codecode, lengths, 19);
    if (err < 0) return -8;

    index = 0;
    while (index < nlen + ndist) {
        int symbol = ceDecode(s, &codecode);
        if (symbol < 0) return symbol;
        if (symbol < 16) {
            lengths[index++] = (short)symbol;
        } else {
            int len = 0, repeat;
            if (symbol == 16) {
                if (index == 0) return -9;
                len = lengths[index - 1];
                b = ceBits(s, 2); if (b < 0) return b; repeat = 3 + b;
            } else if (symbol == 17) {
                b = ceBits(s, 3); if (b < 0) return b; repeat = 3 + b;
            } else {
                b = ceBits(s, 7); if (b < 0) return b; repeat = 11 + b;
            }
            if (index + repeat > nlen + ndist) return -9;
            while (repeat--) lengths[index++] = (short)len;
        }
    }
    if (lengths[256] == 0) return -9;

    lencode.count = lencnt;
    lencode.symbol = lensym;
    err = ceConstruct(&lencode, lengths, nlen);
    if (err < 0) return -8;
    distcode.count = distcnt;
    distcode.symbol = distsym;
    err = ceConstruct(&distcode, lengths + nlen, ndist);
    if (err < 0) return -8;
    return ceCodes(s, &lencode, &distcode, out, outcap, outpos);
}

static int ceInflate(const unsigned char *in, size_t inlen, unsigned char *out, size_t outcap, size_t *outlen) {
    CeBits s;
    size_t op = 0;
    int last, type, err;
    s.in = in;
    s.inlen = inlen;
    s.incnt = 0;
    s.bitbuf = 0;
    s.bitcnt = 0;
    do {
        last = ceBits(&s, 1);
        if (last < 0) return -1;
        type = ceBits(&s, 2);
        if (type < 0) return -1;
        if (type == 0) {
            s.bitbuf = 0;
            s.bitcnt = 0;
            if (s.incnt + 4 > s.inlen) return -1;
            unsigned len = (unsigned)s.in[s.incnt] | ((unsigned)s.in[s.incnt + 1] << 8);
            s.incnt += 4;
            if (s.incnt + len > s.inlen) return -1;
            if (op + len > outcap) return -3;
            memcpy(out + op, s.in + s.incnt, len);
            op += len;
            s.incnt += len;
            err = 0;
        } else if (type == 1) {
            err = ceFixed(&s, out, outcap, &op);
        } else if (type == 2) {
            err = ceDynamic(&s, out, outcap, &op);
        } else {
            return -2;
        }
        if (err != 0) return err;
    } while (!last);
    *outlen = op;
    return 0;
}
