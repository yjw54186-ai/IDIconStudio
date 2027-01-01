/* ============== 图标包：多个包 / 清空 / 导出 ID 列表 ============== */

/* 顶部三栏几何：包列表页无返回按钮、中间包名拉满；网格页左侧让出返回按钮、中间缩短。
   衔接动画(不是冻结):常驻的包名/只当前包按钮不销毁、不瞬移,frame 平滑变形衔接;
   返回按钮进出淡入淡出+轻滑,三者同曲线同时长,切换不生硬。 */
static void layoutTopBar(int animate) {
    if (!g_scopeBtn) return;
    CGRect_t sb = screenBounds();
    double W = sb.size.w;
    double topY = packTopBarY27(), topH = 34.0, side = 12.0, gap = 8.0, sideW = 112.0; /* 2.7 头部压缩:三栏高34 */
    CGRect_t sf = RECT(W - side - sideW, topY, sideW, topH);
    { CGRect_t cf = frameOf(g_scopeBtn);
      if (animate && (cf.origin.x != sf.origin.x || cf.size.w != sf.size.w))
          animFrameEase(g_scopeBtn, sf, CE_TOOL_CLOSE, 1);
      else if (!animate) vR(g_scopeBtn, "setFrame:", sf); }

    int inGrid = (g_packView == 2);
    double packX, packW;
    if (inGrid) {
        packX = side + sideW + gap;
        packW = (W - side - sideW - gap) - packX;
    } else {
        packX = side;
        packW = (W - side - sideW - gap) - side;
    }
    if (g_backBtn) {
        CGRect_t bf = RECT(side, topY, sideW, topH);
        id_t bl = m0(g_backBtn, "layer");
        if (animate && inGrid) {
            /* 进网格:返回按钮从左侧轻滑淡入,与包名缩短同步衔接 */
            vBool(g_backBtn, "setHidden:", 0);
            mD(g_backBtn, "setAlpha:", 1.0);
            vBool(g_backBtn, "setUserInteractionEnabled:", 1);
            CGRect_t cf = frameOf(g_backBtn);
            if (cf.size.w <= 0) vR(g_backBtn, "setFrame:", RECT(side - 18, topY, sideW, topH));
            animFrameEase(g_backBtn, bf, CE_TOOL_CLOSE, 1);
            if (bl && respondsTo(bl, "addAnimation:forKey:")) {
                id_t op = basicAnim("opacity", numd(0.0), numd(1.0), CE_TOOL_CLOSE, 0.0, 0, 0);
                keepAnim(op);
                if (op) { id_t tf = ceEaseCurve(1); if (tf) v1(op, "setTimingFunction:", tf);
                          m2(bl, "addAnimation:forKey:", op, ns("bk.op")); }
            }
        } else if (animate && !inGrid) {
            /* 回包列表:返回按钮淡出轻滑退场,不瞬间消失;模型 alpha 定格 0 防回弹闪现 */
            vBool(g_backBtn, "setUserInteractionEnabled:", 0);
            animFrameEase(g_backBtn, RECT(side - 18, topY, sideW, topH), CE_TOOL_CLOSE, 0);
            if (bl && respondsTo(bl, "addAnimation:forKey:")) {
                id_t op = basicAnim("opacity", numd(1.0), numd(0.0), CE_TOOL_CLOSE, 0.0, 0, 0);
                keepAnim(op); if (op) m2(bl, "addAnimation:forKey:", op, ns("bk.op"));
            }
            mD(g_backBtn, "setAlpha:", 0.0);
        } else {
            vBool(g_backBtn, "setHidden:", inGrid ? 0 : 1);
            mD(g_backBtn, "setAlpha:", inGrid ? 1.0 : 0.0);
            vBool(g_backBtn, "setUserInteractionEnabled:", inGrid ? 1 : 0);
            vR(g_backBtn, "setFrame:", bf);
        }
    }
    if (g_packBtn) {
        /* 包名按钮常驻显示当前包:位置/宽度平滑变形衔接,不瞬移、不淡入闪一下。
           与返回按钮同曲线同时长,变窄途中左侧让位同步,不重叠抖动。 */
        CGRect_t nf = RECT(packX, topY, packW, topH);
        CGRect_t cf = frameOf(g_packBtn);
        if (animate && cf.size.w > 0 &&
            (cf.origin.x != nf.origin.x || cf.size.w != nf.size.w))
            animFrameEase(g_packBtn, nf, CE_TOOL_CLOSE, 1);
        else if (!animate || cf.size.w <= 0)
            vR(g_packBtn, "setFrame:", nf);
    }
}

/* pack.ui 头部重排:搜索只在ID显示视图出现,包列表/网格折叠整行,
   导入导出与包名范围上移,滚动区顶随之;动画同切页档不瞬移 */
static void packHeaderLayout(int animate) {
    CGRect_t sb = screenBounds(); double W = sb.size.w;
    int showSearch = (g_packView == 0);
    if (g_searchField) vBool(g_searchField, "setHidden:", showSearch ? 0 : 1);
    if (g_searchBtn) vBool(g_searchBtn, "setHidden:", showSearch ? 0 : 1);
    double actY = showSearch ? 158.0 : 114.0; /* 2.7 导入/导出紧凑胶囊高36 */
    double halfW = (W - 24 - 8) / 2.0;
    if (g_packPickBtn) {
        CGRect_t nf = RECT(12, actY, halfW, 36);
        if (animate && frameOf(g_packPickBtn).origin.y != actY) animFrameEase(g_packPickBtn, nf, CE_TOOL_CLOSE, 1);
        else if (!animate) vR(g_packPickBtn, "setFrame:", nf);
    }
    if (g_packMapBtn) {
        CGRect_t nf = RECT(12 + halfW + 8, actY, halfW, 36);
        if (animate && frameOf(g_packMapBtn).origin.y != actY) animFrameEase(g_packMapBtn, nf, CE_TOOL_CLOSE, 1);
        else if (!animate) vR(g_packMapBtn, "setFrame:", nf);
    }
    if (g_iconScroll) {   /* 头部一动滚动区顶边同轮跟随,不等rebuild(忙/pending时包卡压范围行) */
        /* 2.7 固定区/分页条可见时滚动顶让到其下方(旧版只认mfFixed,分页时压条) */
        double st = packScrollTop27();
        if (showSearch && g_pagerFixed && !mBool0(g_pagerFixed, "isHidden"))
            st = packPagerY27(g_mfFixed && !mBool0(g_mfFixed, "isHidden")) + PACK_PAGER_H27;
        else if (showSearch && g_mfFixed && !mBool0(g_mfFixed, "isHidden"))
            st = PACK_MF_SCROLL27;
        vR(g_iconScroll, "setFrame:", RECT(0, st, W, sb.size.h - st));
    }
}
static void refreshPackButtons(int animate) {
    if (g_packBtn) {
        char t[180];
        if (g_curPack >= 0 && g_curPack < g_packN)
            snprintf(t, sizeof(t), "%s（%d 张）", g_packName[g_curPack], g_packIconN[g_curPack]);
        else
            snprintf(t, sizeof(t), "选择图标包");
        btnRetitle(g_packBtn, t);
    }
    if (g_scopeBtn) {
        /* 状态一目了然:文案写清当前范围(不是动作),全部包深蓝实心白字
           选中态,只当前包白玻璃蓝字;旧文案「只当前包/全部包:开」与
           顶部「当前用全部包」对不上,看不出当前到底哪个范围。 */
        const char *st = g_scopeAll ? "范围：全部包" : "范围：只当前包";
        int okCfg = glassBtnConfig(g_scopeBtn, st, 12.5, g_scopeAll ? 0.40 : 0.30, 0, ceAccent(), ceAccent()); /* beta1按钮无底色标准 */
        if (!okCfg) {
            /* legacy.scope:旧系统无玻璃配置,全部包实心底白字/只当前包毛玻璃蓝字,不裸字不蓝底蓝字 */
            btnRetitle(g_scopeBtn, st);
            if (g_scopeAll) cePrimarySolidFill(g_scopeBtn, 17.0, 0);
            else applyGlass(g_scopeBtn, 17.0, NULL, 0.10, 1, ceCard());
        }
        /* 无条件同步填充层+字色:配置成功路径也要清旧深蓝底残留,
           全部包=深蓝底白字,只当前包=白玻璃蓝字,绝不蓝底蓝字。 */
        { id_t fill = mLong(g_scopeBtn, "viewWithTag:", CE_PRIMARY_FILL_TAG);
          if (fill) vBool(fill, "setHidden:", (g_scopeAll && !okCfg) ? 0 : 1);
          id_t fg = (g_scopeAll && !okCfg) ? ceWhite() : ceAccent(); /* legacy.scope 实心底必白字 */
          mCN(g_scopeBtn, "setTitleColor:forState:", fg, 0);
          mCN(g_scopeBtn, "setTitleColor:forState:", fg, 1); }
        v1(g_scopeBtn, "setAccessibilityLabel:",
           ns(g_scopeAll ? "当前范围全部包，点按切换为只当前包"
                         : "当前范围只当前包，点按切换为全部包"));
    }
    /* 顶部摘要与按钮/实际范围同源同步:不只靠 rebuild 写摘要,
       重建忙/pending 时摘要滞后会出现「当前用全部包」配「只当前包」钮。 */
    if (g_iconSummary && g_packView == 1 && g_packN > 0) {
        int totalIcons = 0;
        for (int i = 0; i < g_packN; i++) totalIcons += g_packIconN[i];
        char t[300];
        snprintf(t, sizeof(t),
                 "%d 个包 · 共 %d 张 · 当前 %s\n点包卡切换当前包" /* pack.ui 摘要口径统一 */,
                 g_packN, totalIcons,
                 g_scopeAll ? "全部包" : (g_curPack >= 0 && g_curPack < g_packN ? g_packName[g_curPack] : "（未选）"));
        v1(g_iconSummary, "setText:", ns(t));
        v1(g_iconSummary, "setTextColor:", ceMuted());
    }
    scopePersist();   /* 范围变更(切换/选包/写入)统一回写,重进记住 */
    if (g_listBtn)
        btnRetitle(g_listBtn, g_packView == 0 ? "返回缩略图" : "ID 显示"); /* pack.ui 顶部钮缩短 */
    packHeaderLayout(animate);
    layoutTopBar(animate);
    refreshSearchGate();
}

/* 删除单个条目（目录或文件），成功返回 1 */
static int removeEntry(id_t fm, const char *path) {
    if (!path || !path[0]) return 0;
    id_t ok = m2(fm, "removeItemAtPath:error:", ns(path), NULL);
    return ok ? 1 : 0;
}

/* 清掉目录下非内置的包目录；loose=1 时连根目录散图一并删。
   不再只删已扫描登记的 MAX_PACK 个:超 32 个时未登记的包目录也一并扫删,
   否则清完重扫它们又冒出来。内置包保留;点开头目录(导入暂存/.last 等)不动。 */
static int clearImportedIn(id_t fm, const char *dir, int loose) {
    int removed = 0;
    id_t list = m2(fm, "contentsOfDirectoryAtPath:error:", ns(dir), NULL);
    if (!list) return 0;
    unsigned long n = countOf(list);
    for (unsigned long i = 0; i < n; i++) {
        const char *nm = utf8(atIndex(list, i));
        if (!nm || !nm[0] || nm[0] == '.') continue;
        if (strEqNoCase(nm, BUILTIN_PACK_NAME)) continue;   /* 内置素材包跳过 */
        char full[MAX_PATH];
        snprintf(full, sizeof(full), "%s/%s", dir, nm);
        id_t sub = m2(fm, "contentsOfDirectoryAtPath:error:", ns(full), NULL);
        if (sub) {
            /* 目录即导入包目录(A 带 ID / B 去 ID 副本同口径),登记与否都删;
               删除后复查不存在才计数,计数与实际一致 */
            if (removeEntry(fm, full) && access(full, F_OK) != 0) removed++;
        }
        else if (loose && isImgName(nm)) {
            if (removeEntry(fm, full) && access(full, F_OK) != 0) removed++;
        }  /* 根目录散图 */
    }
    return removed;
}

/* 只删掉用户已导入的图标包：A 带 ID 目录 + B 去 ID 副本 + 根散图；内置包保留不删 */
static int clearAllPacks(void) {
    hidePackDrop();   /* 下拉开着清包:先收起,防旧下标点到已删包 */
    iconsDirPath();
    cleanDirPath();
    id_t fm = filesDefaultManager();
    int removed = 0;
    removed += clearImportedIn(fm, g_iconDir, 1);    /* A 目录（含根散图） */
    removed += clearImportedIn(fm, g_cleanDir, 0);  /* B 无 ID 副本目录 */
    mkdir(g_iconDir, 0755);
    g_iconN = 0; g_mfN = 0; g_packN = 0;
    g_curPack = -1; g_innerPack = -1; g_scopeAll = 0; g_page = 0; g_packView = 0;
    packsScan();   /* 重扫：把保留下来的内置包读回内存并显示 */
    /* 选中按包名找回:清后只剩内置包才选中它(停用占位行不选),没有则未选,
       不让 packsScan 默认落到任意下标;同步 .last 防下次扫描找回已删包名 */
    g_curPack = -1;
    for (int i = 0; i < g_packN; i++)
        if (strEqNoCase(g_packName[i], BUILTIN_PACK_NAME) && !g_packDisabled[i]) { g_curPack = i; break; }
    if (g_curPack >= 0) writeLastPack(g_packName[g_curPack]);
    traceNum("STEP icons.cleared=", removed);
    return removed;
}

/* 清除已导入图标包只在图标包管理页内（doClearAllPacks），制作页旧红按钮入口已砍 */

/* 主页 7：把查询到 / 已入库的 ID 导出成 txt */
/* 系统文件「导出」选择器：让用户手动选保存位置（ExportToService） */
static void presentExportPicker(const char *filePath) {
    id_t cls = K("UIDocumentPickerViewController");
    if (!cls) { logSet("系统不支持文件选择器，文件已保留在 exports 目录。\n"); return; }
    if (!filePath || !filePath[0]) { logSet("导出文件路径为空，文件已保留在 exports 目录。\n"); return; }
    id_t fileURL = m1(K("NSURL"), "fileURLWithPath:", ns(filePath));
    if (!fileURL) { logSet("导出文件地址生成失败，文件已保留在 exports 目录。\n"); return; }
    id_t urls = m1(K("NSArray"), "arrayWithObject:", fileURL);
    if (!urls) { logSet("导出文件地址生成失败，文件已保留在 exports 目录。\n"); return; }
    id_t picker = m0(cls, "alloc");
    if (respondsTo(picker, "initForExportingURLs:asCopy:")) {
        picker = m2(picker, "initForExportingURLs:asCopy:", urls, (id_t)1);
    } else if (respondsTo(picker, "initWithURL:inMode:")) {
        picker = mCN(picker, "initWithURL:inMode:", fileURL, 1UL);   /* 1 = ExportToService */
    } else {
        if (picker) v0(picker, "release");
        picker = NULL;
    }
    if (!picker) { logSet("选择器创建失败，文件已保留在 exports 目录。\n"); return; }
    v1(picker, "setDelegate:", g_actionTarget);
    vBool(picker, "setAllowsMultipleSelection:", 1);   /* 可多选累加进托盘 */
    id_t window = ceKeyWindow();
    id_t host = window ? m0(window, "rootViewController") : NULL;
    if (!host) { v0(picker, "release"); logSet("没有活动窗口，选择器弹不出来。\n"); return; }
    if (respondsTo(picker, "popoverPresentationController")) {
        id_t pop = m0(picker, "popoverPresentationController");
        if (pop && respondsTo(pop, "setSourceView:")) v1(pop, "setSourceView:", m0(host, "view"));
    }
    g_pickMode = 3;
    vPresent(host, "presentViewController:animated:completion:", picker, 1);
    v0(picker, "release");   /* present 已持有 */
}

static void onExportIdList(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    dismissKeyboard();
    if (!g_exportsDir[0]) preparePaths();
    loadDbEntries();
    if (g_dbN == 0) {
        showNotice("ID 库为空", "当前还没有可导出的应用 ID。请先输入 App 名查询，结果满意点「添加到 ID 库」入库后，再导出应用 ID 文件。", 2);
        if (g_statusLabel) v1(g_statusLabel, "setText:", ns("可导出 0 条"));
        return;
    }
    /* 同 bid 多区服合并一行:区服列并列标注(cn/us),异名并列保留,不丢信息;
       条数先按去重后实际行数算,表头/提示/状态与写出一致 */
    int rowN = 0;
    for (int i = 0; i < g_dbN; i++) {
        if (!g_dbBid[i][0]) continue;
        int dup = 0;
        for (int j = 0; j < i; j++)
            if (g_dbBid[j][0] && strEqNoCase(g_dbBid[j], g_dbBid[i])) { dup = 1; break; }
        if (!dup) rowN++;
    }
    if (rowN == 0) {
        showNotice("ID 库为空", "当前还没有可导出的应用 ID。", 2);
        if (g_statusLabel) v1(g_statusLabel, "setText:", ns("可导出 0 条"));
        return;
    }
    unsigned now = nowLocal();
    unsigned dd = 0, dt = 0;
    dosStamp(now, &dd, &dt);
    /* DOS 时间秒位存的是秒/2,不能直接当秒用;真秒从 epoch 取,文件名精确到秒 */
    unsigned sec = now % 60u;
    char stamp[32];
    snprintf(stamp, sizeof(stamp), "%04u%02u%02u_%02u%02u%02u",
             (unsigned)(dd >> 9) + 1980u, (unsigned)(dd >> 5) & 0x0Fu, (unsigned)dd & 0x1Fu,
             (unsigned)dt >> 11, ((unsigned)dt >> 5) & 0x3Fu, sec);

    size_t cap = (size_t)rowN * 640 + 1024;
    char *buf = (char *)malloc(cap);
    if (!buf) {
        showNotice("导出失败", "内存不足，ID 清单没写出来。", 0);
        if (g_statusLabel) v1(g_statusLabel, "setText:", ns("导出失败 · 0 条"));
        traceNum("STEP ids.exported=", -1);
        return;
    }
    size_t len = 0;
    len += (size_t)snprintf(buf + len, cap - len,
                            CE_UTF8_BOM
                            "# 查询到的 ID 列表\n"
                            "# 生成 %04u-%02u-%02u %02u:%02u:%02u  共 %d 条\n"
                            "# 三列：App 名 <TAB> Bundle ID <TAB> 区服（同 ID 多区服合并一行）\n",
                            (unsigned)(dd >> 9) + 1980u, (unsigned)(dd >> 5) & 0x0Fu, (unsigned)dd & 0x1Fu,
                            (unsigned)dt >> 11, ((unsigned)dt >> 5) & 0x3Fu, sec,
                            rowN);
    int written = 0;
    for (int i = 0; i < g_dbN; i++) {
        if (!g_dbBid[i][0]) continue;
        int dup = 0;
        for (int j = 0; j < i; j++)
            if (g_dbBid[j][0] && strEqNoCase(g_dbBid[j], g_dbBid[i])) { dup = 1; break; }
        if (dup) continue;
        char nm[360], bd[180], regs[96];
        ceCleanField(nm, sizeof(nm), g_dbName[i][0] ? g_dbName[i] : g_dbBid[i]);
        ceCleanField(bd, sizeof(bd), g_dbBid[i]);
        regs[0] = 0;
        for (int j = i; j < g_dbN; j++) {
            if (!strEqNoCase(g_dbBid[j], g_dbBid[i])) continue;
            if (j > i && g_dbName[j][0] && strcmp(g_dbName[j], g_dbName[i]) != 0 &&
                !strstr(nm, g_dbName[j])) {
                size_t nl = strlen(nm);
                snprintf(nm + nl, sizeof(nm) - nl, " / %s", g_dbName[j]);
                ceCleanField(nm, sizeof(nm), nm);
            }
            const char *rg = g_dbRegion[j][0] ? g_dbRegion[j] : "-";
            if (!strstr(regs, rg)) {
                size_t rl = strlen(regs);
                snprintf(regs + rl, sizeof(regs) - rl, "%s%s", rl ? "/" : "", rg);
            }
        }
        if (len + 700 >= cap) break;   /* 容量按行数预留,正常不会走到;走到也按实际计数 */
        len += (size_t)snprintf(buf + len, cap - len, "%s\t%s\t%s\n", nm, bd, regs);
        written++;
    }

    /* 同秒多次导出不覆盖:目标名已存在就加序号;先写临时文件再 rename,
       写失败只删临时文件,不留半截目标文件 */
    char path[MAX_PATH], tmpPath[MAX_PATH];
    path[0] = 0; tmpPath[0] = 0;
    for (int seq = 1; seq < 1000; seq++) {
        if (seq == 1)
            snprintf(path, sizeof(path), "%s/查询到的ID列表_%s.txt", g_exportsDir, stamp);
        else
            snprintf(path, sizeof(path), "%s/查询到的ID列表_%s_%d.txt", g_exportsDir, stamp, seq);
        if (access(path, F_OK) != 0) break;
        path[0] = 0;
    }
    int ok = 0;
    if (path[0]) {
        for (int seq = 1; seq < 1000; seq++) {
            snprintf(tmpPath, sizeof(tmpPath), "%s/.idlist-%s-%d.tmp", g_exportsDir, stamp, seq);
            int fd = open(tmpPath, O_WRONLY | O_CREAT | O_EXCL, 0644);
            if (fd < 0) { tmpPath[0] = 0; continue; }
            size_t off = 0;
            ok = 1;
            while (off < len) {
                long w = write(fd, buf + off, len - off);
                if (w <= 0) { ok = 0; break; }
                off += (size_t)w;
            }
            if (close(fd) != 0) ok = 0;
            break;
        }
        if (ok && tmpPath[0]) {
            if (access(path, F_OK) == 0 || rename(tmpPath, path) != 0) ok = 0;
        }
        if (!ok && tmpPath[0]) unlink(tmpPath);
    }
    free(buf);

    char msg[900];
    if (!ok) {
        snprintf(msg, sizeof(msg), "写入失败：exports 目录不可写，未能导出 ID 列表。\n");
        logSet(msg);
        showNotice("导出失败", "ID 清单没写出来，检查存储空间后再试。", 0);
        if (g_statusLabel) v1(g_statusLabel, "setText:", ns("导出失败 · 0 条"));
        traceNum("STEP ids.exported=", -1);
        return;
    }

    /* 打开系统文件选择器，由用户手动选保存位置；文件先落在 exports 作为兜底 */
    presentExportPicker(path);

    size_t mlen = (size_t)snprintf(msg, sizeof(msg),
                                   "已生成 %d 条 ID 列表，请在系统面板里选择保存位置。\n\n前几条：\n", written);
    int shown = 0;
    for (int i = 0; i < g_dbN && shown < 6 && mlen + 200 < sizeof(msg); i++) {
        if (!g_dbBid[i][0]) continue;
        int dup = 0;
        for (int j = 0; j < i; j++)
            if (g_dbBid[j][0] && strEqNoCase(g_dbBid[j], g_dbBid[i])) { dup = 1; break; }
        if (dup) continue;
        mlen += (size_t)snprintf(msg + mlen, sizeof(msg) - mlen, "  %s  %s\n", g_dbBid[i], g_dbName[i]);
        shown++;
    }
    if (written > shown && mlen + 60 < sizeof(msg))
        snprintf(msg + mlen, sizeof(msg) - mlen, "  …共 %d 条\n", written);
    logSet(msg);
    if (g_statusLabel) {
        char st[160];
        snprintf(st, sizeof(st), "已生成 %d 条 · 请选择保存位置", written);
        v1(g_statusLabel, "setText:", ns(st));
    }
    traceNum("STEP ids.exported=", written);
}

/* 图标页：管理图标包列表 */
static void onPacks(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    hidePackDrop();
    g_packView = 1;
    g_innerPack = -1;
    g_page = 0;
    refreshPackButtons(1);
    rebuildIconList();
}

/* 中间包选择下拉：列出全部包，点选切换当前包 */
static void hidePackDrop(void) {
    /* 收起缩回包名按钮整框(同弹窗退场),不再只淡出 */
    if (g_packDropBg) {
        id_t bg = g_packDropBg;
        vBool(bg, "setUserInteractionEnabled:", 0);
        fadeMaskOut(bg);
        g_packDropBg = NULL; g_packDropCard = NULL;
    } else if (g_packDropCard) { v0(g_packDropCard, "removeFromSuperview"); g_packDropCard = NULL; }
    g_packDropOpen = 0;
}

/* 下拉打开时的包名快照:点选按包名找回当前下标,期间清包/删包/重扫
   导致下标变化也不会点错包;包已不在则收起刷新,不错位执行 */
static char g_packDropNames[MAX_PACK][120];
static int g_packDropN;

/* 包名下拉：在中间按钮正下方内联展开选项，不做全屏压暗弹窗、不切换界面。
   选项放 UIScrollView:卡片高度封顶(最多露 15 行且不超屏),超出的滚动可达;
   打开时把当前包滚到可见区。 */
static void showPackDrop(void) {
    hidePackDrop();
    id_t host = topMostView();
    if (!host) return;
    CGRect_t sb = screenBounds();
    double W = sb.size.w, H = sb.size.h;

    CGRect_t bf = g_packBtn ? frameOf(g_packBtn) : RECT(16, 230, W - 32, 38);
    double packX = bf.origin.x, packW = bf.size.w;

    /* 透明点击层：点下拉以外区域收起（不压暗背景，界面保持原样） */
    id_t bg = mLong(K("UIButton"), "buttonWithType:", 1);
    vR(bg, "setFrame:", RECT(0, 0, W, H));
    v1(bg, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    if (g_actionTarget && respondsTo(g_actionTarget, "doPickPackClose"))
        vTarget(bg, "addTarget:action:forControlEvents:", g_actionTarget, S("doPickPackClose"), BTN_EVENT_TOUCH_UP);
    v1(host, "addSubview:", bg);
    g_packDropBg = bg;

    int n = g_packN;
    g_packDropN = n < MAX_PACK ? n : MAX_PACK;
    for (int i = 0; i < g_packDropN; i++)
        snprintf(g_packDropNames[i], sizeof(g_packDropNames[0]), "%s", g_packName[i]);
    double rowH = 40.0, pad = 10.0, headH = 0.0;
    double contentH = headH + (n < 1 ? 1 : n) * rowH + pad;
    double cardH = contentH;
    double maxH = H - (bf.origin.y + bf.size.h + 16.0);
    double capH = 15.0 * rowH + pad;   /* 封顶露 15 行,更多滚动 */
    if (cardH > capH) cardH = capH;
    if (cardH > maxH) cardH = maxH;
    if (cardH < rowH + pad) cardH = rowH + pad;
    double cy = bf.origin.y + bf.size.h + 8.0;

    id_t card = initFrame(C("UIView"), RECT(packX, cy, packW, cardH));
    applyGlass(card, CE_MODAL_RADIUS, ceCard(), 0.10, 0, ceCard());
    roundView(card, CE_MODAL_RADIUS);
    v1(bg, "addSubview:", card);
    g_packDropCard = card;
    g_packDropOpen = 1;

    id_t sv = initFrame(C("UIScrollView"), RECT(0, 0, packW, cardH));
    v1(sv, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    vBool(sv, "setShowsHorizontalScrollIndicator:", 0);
    vBool(sv, "setShowsVerticalScrollIndicator:", contentH > cardH ? 1 : 0);
    styleScrollIndicator(sv, 6, 6, 2);
    vSize(sv, "setContentSize:", (CGSize_t){packW, contentH});
    v1(card, "addSubview:", sv);

    if (n < 1) {
        id_t empty = initFrame(C("UILabel"), RECT(10, pad / 2.0, packW - 20, 34));
        v1(empty, "setText:", ns("还没有图标包"));
        v1(empty, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 13.0, 0.06));
        v1(empty, "setTextColor:", ceMuted());
        v1Long(empty, "setTextAlignment:", 1);
        v1(sv, "addSubview:", empty);
    }
    for (int i = 0; i < g_packN; i++) {
        char row[240];
        snprintf(row, sizeof(row), "%s（%d 张）", g_packName[i], g_packIconN[i]);
        id_t b = (i == g_curPack)
            ? btnPrimary(row, RECT(10, headH + i * rowH + pad / 2.0, packW - 20, 34), 13.0)
            : btnSecondary(row, RECT(10, headH + i * rowH + pad / 2.0, packW - 20, 34), 13.0);
        v1Long(b, "setTag:", (long)i);
        if (g_actionTarget && respondsTo(g_actionTarget, "doPickPackRow"))
            vTarget(b, "addTarget:action:forControlEvents:", g_actionTarget, S("doPickPackRow"), BTN_EVENT_TOUCH_UP);
        v1(sv, "addSubview:", b);
    }
    /* 当前包滚到可见:居中对齐并夹在可滚动范围内,不动画(开场动画由 presentModal 做) */
    if (g_curPack >= 0 && g_curPack < g_packN && contentH > cardH) {
        double want = headH + g_curPack * rowH + pad / 2.0 - (cardH - 34.0) / 2.0;
        double maxOff = contentH - cardH;
        if (want < 0) want = 0;
        if (want > maxOff) want = maxOff;
        vPoint(sv, "setContentOffset:", (CGPoint_t){0.0, want});
    }
    presentModal(bg, card, g_packBtn);   /* 同网页按钮动画:从包名按钮整框展开 */
}

/* 中间按钮点击：展开 / 收起下拉 */
static void togglePackDrop(void) {
    if (g_packDropOpen) hidePackDrop();
    else showPackDrop();
}

static void onPickPackRow(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    long tag = (sender && respondsTo(sender, "tag")) ? (long)m0(sender, "tag") : -1L;
    int idx = (int)tag;
    /* 按打开时快照的包名找回当前下标:期间清包/删包/重扫下标变了也不点错;
       包已不在(被删/清空)则收起刷新,不拿旧下标执行 */
    if (idx >= 0 && idx < g_packDropN && g_packDropNames[idx][0]) {
        int found = -1;
        for (int q = 0; q < g_packN; q++)
            if (strEqNoCase(g_packName[q], g_packDropNames[idx])) { found = q; break; }
        if (found < 0) {
            hidePackDrop();
            refreshPackButtons(0);
            if (g_iconSummary) v1(g_iconSummary, "setText:", ns("这个图标包已不在，列表已刷新"));
            return;
        }
        idx = found;
    }
    if (idx < 0 || idx >= g_packN) return;
    int wasDetail = (g_packView == 2);   /* 3.6 详情内切包不回包列表 */
    int wasIdList = (g_packView == 0);
    hidePackDrop();
    g_curPack = idx;
    g_scopeAll = 0;
    writeLastPack(g_packName[idx]);
    g_page = 0;
    if (wasDetail) {
        /* 当前详情界面原地切到另一个包详情：标题/数量/网格由 rebuild 按新 inner 更新 */
        g_innerPack = idx;
        g_packView = 2;
        g_gridEnterAnim = 1;
        if (g_iconSummary) v1(g_iconSummary, "setText:", ns("加载中…"));
        refreshPackButtons(1);
        rebuildIconList();
        softListTransition(1);
    } else if (wasIdList) {
        g_innerPack = idx;
        g_packView = 0;
        scanIcons();
        loadManifest(-1);
        refreshPackButtons(0);
        rebuildIconList();
        softListTransition(1);
    } else {
        g_innerPack = -1;
        g_packView = 1;
        scanIcons();
        loadManifest(-1);
        refreshPackButtons(0);
        if (gPackCard[0] || gPackSubLabel[0]) updatePackSelectionInPlace();
        else rebuildIconList();
    }
    trace("STEP icons.pick=");
}

static void onPickPackClose(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    hidePackDrop();
}

/* 图标页：「只当前包 / 全部包」切换 */
static void onScopeAll(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    g_scopeAll = g_scopeAll ? 0 : 1;
    g_innerPack = -1;                 /* 退出内层网格上下文，避免扫描范围被残留包下标锁死 */
    scanIcons();
    loadManifest(-1);
    g_page = 0;
    if (g_packView == 2) g_packView = 1;   /* 网格视图切范围回包列表,防标题失真 */
    refreshPackButtons(0);
    rebuildIconList();
    refreshPackButtons(0);   /* 重建后再同步一次:按钮/摘要/实际范围三者一致 */
    traceNum("STEP icons.scopeAll=", g_scopeAll);
}

/* 顶部「打开图标包 ID 显示 / 返回缩略图」切换：清单(0) ⇄ 缩略图(1 包列表 / 2 包内网格) */
static void onListToggle(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    dismissKeyboard();
    if (g_packView == 0) {
        /* 返回之前所在的缩略图视图：在包内网格就回网格，否则回包列表 */
        g_packView = (g_innerPack >= 0) ? 2 : 1;
        g_page = 0;
        scanIcons();
        loadManifest(-1);
        refreshPackButtons(0);
        g_skipScanOnce = 1;
        rebuildIconList();
        softListTransition(0);  /* 3.3 后退：从左/上轻入 */
        trace("STEP icons.listToggle=back");
        return;
    }

    /* 进入 ID 显示前：先按当前选中包解析 manifest / 数据库 ID */
    scanIcons();
    loadManifest(-1);
    if (g_mfN == 0 && !g_scopeAll) {
        /* restore.nofalse:恢复绑定后当前素材包无清单,但恢复的绑定 ID 在全部包范围存在,
           不能误报「当前包没有 ID」;清清单抑制、切全部包按恢复结果重判。 */
        mapLoad();
        if (g_mapN > 0) {
            g_mfSuppressed = 0;
            g_scopeAll = 1;
            scanIcons();
            loadManifest(-1);
            refreshPackButtons(0);
        }
    }
    if (g_mfN == 0 && !g_scopeAll) {
        showNotice("当前包没有 ID", "当前图标包内没有 ID。切到带 ID 的图标包，或打开「全部包」检索所有图标包的 ID。", 2);
        return;
    }
    g_packView = 0;
    g_page = 0;
    refreshPackButtons(0);
    g_skipScanOnce = 1;
    rebuildIconList();
    softListTransition(1);  /* 3.3 前进：从右/下轻入 */
    trace("STEP icons.listToggle=open");
}

/* 图标页管理：一键清空全部图标包 */
static void onClearAllPacks(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    static double lastTap = 0;
    double now = mDouble(m0(K("NSDate"), "date"), "timeIntervalSince1970");
    if (now - lastTap > 5.0 || !btnConfirmArmedFor(sender)) {
        lastTap = now;
        /* confirm.arm:按钮本身变红实心白字带倒计时,不再只靠顶部小灰字 */
        id_t cur = (sender && respondsTo(sender, "currentTitle")) ? m0(sender, "currentTitle") : NULL;
        btnConfirmArm(sender, "再点一次确认清空", cur ? utf8(cur) : "一键清空导入的图标包", 0, 13.5);
        if (g_iconSummary) {
            v1(g_iconSummary, "setText:", ns("⚠ 待确认：将删除全部已导入图标包（内置素材包保留），再点红色按钮才执行。"));
            v1(g_iconSummary, "setTextColor:", ceRed());
        }
        return;
    }
    lastTap = 0;
    btnConfirmDisarm(0);
    int removed = clearAllPacks();
    refreshPackButtons(0);
    g_packView = 1;
    rebuildIconList();
    if (g_iconSummary) v1(g_iconSummary, "setTextColor:", ceMuted());
    { char m[160]; snprintf(m, sizeof(m), "已清空全部已导入图标包（删掉 %d 项），内置素材包保留。", removed);
      showNotice("已清空", m, 1); }
    traceNum("STEP icons.clearAll=", removed);
}

static void dbLater(const char *sel, id_t obj, double delay);   /* common modes定时(24) */
static int g_packFilled;   /* pack.lag 壳已建/数据已填分开:切页先播过渡,重活延后填 */
static void onPackFill(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd; (void)obj;
    if (g_packFilled || !g_iconPageVC) return;
    g_packFilled = 1;
    loadDbEntries(); scopeLoad(); packsScan();
    rebuildIconList(); refreshPackButtons(0);
    softListTransition(1);   /* pack.lag 内容填入带过渡,不再整页瞬现 */
    traceNum("STEP icons.fill dbN=", g_dbN);
}
static void onPackRefresh(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    dismissKeyboard();
    g_packFilled = 1;
    loadDbEntries(); packsScan(); scopeLoad();
    rebuildIconList(); refreshPackButtons(0);
    trace("STEP icons.refresh");
}
/* 2.5:图标包升格 tab1 整页内嵌(原全屏 modal 内容迁入),首次进页懒建,
   之后常驻不销毁(绑定/滚动状态保留);关闭钮改刷新。 */
static void packPageEnsure(void) {
    if (g_iconPageVC || !g_packPage) return;
    trace("STEP icons.enter");
    /* pack.lag 只建壳:读盘扫包/封面同步解码延到过渡播完的onPackFill,
       旧版settle后同步全做堵主线程=切入卡+内容瞬现无过渡 */

    CGRect_t sb = screenBounds();
    double W = sb.size.w, H = sb.size.h;

    id_t vc = m0(m0(g_rootVCCls, "alloc"), "init");
    id_t v = m0(vc, "view");
    installKeyboardTap(v);      /* 图标页是 present 的独立层级，单独挂点空白收键盘 */
    vR(v, "setFrame:", sb);
    v1(v, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));   /* 2.5透出root背景/盖层,背景勾选对本页生效 */
    vBool(v, "setOpaque:", 0);
    {
        id_t vl = m0(v, "layer");
        if (vl) { vBool(vl, "setMasksToBounds:", 1); mD(vl, "setCornerRadius:", 0.0); }
    }
    id_t cLabel = ceInk();
    id_t cSub = ceMuted();

    { id_t bar = initFrame(C("UIView"), RECT(14, 59, 8, 8));   /* 2.7 页头点随24pt标题中线 */
      v1(bar, "setBackgroundColor:", ceAccent());
      roundView(bar, 4); vBool(bar, "setClipsToBounds:", 1);
      vBool(bar, "setUserInteractionEnabled:", 0); v1(v, "addSubview:", bar); }
    id_t title = initFrame(C("UILabel"), RECT(28, 48, W - 200, 30));
    v1(title, "setText:", ns("图标包"));
    v1(title, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 24.0, 0.42)); /* 2.7 标题24 */
    v1(title, "setTextColor:", cLabel);
    v1(v, "addSubview:", title);

    id_t closeBtn = btnGhost("刷新", RECT(W - 12 - 56, 47, 56, 32), 13.0);
    if (g_actionTarget && respondsTo(g_actionTarget, "doPackRefresh")) {
        vTarget(closeBtn, "addTarget:action:forControlEvents:", g_actionTarget, S("doPackRefresh"), BTN_EVENT_TOUCH_UP);
    }
    v1(v, "addSubview:", closeBtn);

    g_listBtn = btnGhost("ID 显示", RECT(W - 12 - 56 - 8 - 88, 47, 88, 32), 12.5);
    if (g_actionTarget && respondsTo(g_actionTarget, "doListToggle")) {
        vTarget(g_listBtn, "addTarget:action:forControlEvents:", g_actionTarget, S("doListToggle"), BTN_EVENT_TOUCH_UP);
    }
    v1(v, "addSubview:", g_listBtn);

    g_iconSummary = initFrame(C("UILabel"), RECT(12, 80, W - 24, 30));
    v1(g_iconSummary, "setText:", ns("加载中…"));
    v1(g_iconSummary, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 12.0, 0.06));
    v1(g_iconSummary, "setTextColor:", cSub);
    v1Long(g_iconSummary, "setNumberOfLines:", 2);
    v1(v, "addSubview:", g_iconSummary);

    double sBtnW = 56.0;
    g_searchField = initFrame(C("UITextField"), RECT(12, 114, W - 24 - sBtnW - 8, 36));
    v1(g_searchField, "setPlaceholder:", ns("搜索 App 名 / Bundle ID"));
    v1Long(g_searchField, "setBorderStyle:", 0);
    v1(g_searchField, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 14.0, 0.05));
    v1Long(g_searchField, "setAutocapitalizationType:", 0);
    v1Long(g_searchField, "setAutocorrectionType:", 1);
    v1Long(g_searchField, "setReturnKeyType:", 6);
    v1Long(g_searchField, "setClearButtonMode:", 1);
    glassField(g_searchField, 18);
    /* 2.7 搜索胶囊液态玻璃感:半透明白底+发丝描边(浮层同口径) */
    v1(g_searchField, "setBackgroundColor:", tinted(ceCard(), 0.72));
    { id_t sfl = m0(g_searchField, "layer");
      if (sfl) { mD(sfl, "setCornerRadius:", 18.0);
                 mD(sfl, "setBorderWidth:", 0.5);
                 v1(sfl, "setBorderColor:", m0(tinted(ceMuted(), 0.22), "CGColor"));
                 vBool(sfl, "setMasksToBounds:", 1); } }
    v1(g_searchField, "setTintColor:", ceAccent());   /* 搜索光标跟随主题色 */
    id_t spad = initFrame(C("UIView"), RECT(0, 0, 14, 36));
    v1(g_searchField, "setLeftView:", spad);
    v1Long(g_searchField, "setLeftViewMode:", 3);
    if (g_actionTarget) vTarget(g_searchField, "addTarget:action:forControlEvents:", g_actionTarget, S("doSearch"), 524288UL);  /* 键盘搜索键 */
    v1(v, "addSubview:", g_searchField);

    g_searchBtn = btnSecondary("搜索", RECT(W - 12 - sBtnW, 114, sBtnW, 36), 13.5);   /* 单主按钮:导出为唯一染色主操作 */
    if (g_actionTarget && respondsTo(g_actionTarget, "doSearch")) {
        vTarget(g_searchBtn, "addTarget:action:forControlEvents:", g_actionTarget, S("doSearch"), BTN_EVENT_TOUCH_UP);
    }
    v1(v, "addSubview:", g_searchBtn);

    double halfW = (W - 24 - 8) / 2.0;
    id_t pickBtn = btnSecondary("导入图标 / ZIP", RECT(12, 114, halfW, 36), 13.5); g_packPickBtn = pickBtn; /* 默认包列表无搜索行 */
    if (g_actionTarget && respondsTo(g_actionTarget, "doIconPick")) {
        vTarget(pickBtn, "addTarget:action:forControlEvents:", g_actionTarget, S("doIconPick"), BTN_EVENT_TOUCH_UP);
    }
    v1(v, "addSubview:", pickBtn);

    id_t mapBtn = btnPrimary("导出图标包 ZIP", RECT(12 + halfW + 8, 114, halfW, 36), 13.5); g_packMapBtn = mapBtn;
    /* 2.7 主按钮主题色实心胶囊+白字(导入为白胶囊次钮) */
    v1(mapBtn, "setBackgroundColor:", ceAccent());
    mCN(mapBtn, "setTitleColor:forState:", ceWhite(), 0);
    mCN(mapBtn, "setTitleColor:forState:", ceWhite(), 1);
    roundView(mapBtn, 18.0); vBool(mapBtn, "setClipsToBounds:", 1);
    if (g_actionTarget && respondsTo(g_actionTarget, "doIconMap")) {
        vTarget(mapBtn, "addTarget:action:forControlEvents:", g_actionTarget, S("doIconMap"), BTN_EVENT_TOUCH_UP);
    }
    v1(v, "addSubview:", mapBtn);

    /* 顶部三栏：左返回 / 中包名下拉 / 右范围切换；几何由 layoutTopBar 按视图层级计算 */
    double topY = 158.0, topH = 34.0, side = 12.0, sideW = 112.0; /* 2.7 与layoutTopBar同几何 */

    /* 左：返回包列表（与右侧范围按钮同款胶囊，仅包内网格显示） */
    g_backBtn = btnSecondary("‹ 返回包列表", RECT(side, topY, sideW, topH), 12.5);
    if (g_actionTarget && respondsTo(g_actionTarget, "doPacks")) {
        vTarget(g_backBtn, "addTarget:action:forControlEvents:", g_actionTarget, S("doPacks"), BTN_EVENT_TOUCH_UP);
    }
    v1(v, "addSubview:", g_backBtn);

    char pt[200];
    if (g_curPack >= 0 && g_curPack < g_packN)
        snprintf(pt, sizeof(pt), "%s（%d 张）", g_packName[g_curPack], g_packIconN[g_curPack]);
    else
        snprintf(pt, sizeof(pt), "选择图标包");
    /* 中：当前包名下拉（浅蓝灰底 + 墨蓝字 + 细描边，差异化，不用纯白底） */
    g_packBtn = makeFilledButton(pt, RECT(side, topY, 200, topH), ceSoft(), ceAccent(), 13.5) /* theme.pack 包名钮跟随主题色 */;
    roundView(g_packBtn, 17.0);   /* 2.7 三栏胶囊圆角=高/2 */
    {
        id_t pl = respondsTo(g_packBtn, "titleLabel") ? m0(g_packBtn, "titleLabel") : NULL;
        if (pl) {
            vBool(pl, "setAdjustsFontSizeToFitWidth:", 1);
            mD(pl, "setMinimumScaleFactor:", 0.78);
            v1Long(pl, "setLineBreakMode:", 1);
        }
    }
    if (g_actionTarget && respondsTo(g_actionTarget, "doPickPack")) {
        vTarget(g_packBtn, "addTarget:action:forControlEvents:", g_actionTarget, S("doPickPack"), BTN_EVENT_TOUCH_UP);
    }
    v1(v, "addSubview:", g_packBtn);

    g_scopeBtn = btnSecondary(g_scopeAll ? "范围：全部包" : "范围：只当前包", RECT(W - side - sideW, topY, sideW, topH), 12.5);
    if (g_actionTarget && respondsTo(g_actionTarget, "doScopeAll")) {
        vTarget(g_scopeBtn, "addTarget:action:forControlEvents:", g_actionTarget, S("doScopeAll"), BTN_EVENT_TOUCH_UP);
    }
    v1(v, "addSubview:", g_scopeBtn);

    double scrollTop = 200.0; /* 2.7 非ID视图滚动顶,同packScrollTop27 */
    g_iconScroll = initFrame(C("UIScrollView"), RECT(0, scrollTop, W, H - scrollTop));
    { UIEdgeInsets_t ins = { 0, 0, 116.0, 0 };   /* dock悬浮让位,底部内容不被挡 */
      ((void (*)(id_t, SEL_T, UIEdgeInsets_t))objc_msgSend)(
          g_iconScroll, S("setContentInset:"), ins); }
    v1(g_iconScroll, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));   /* 透出下层渐变，玻璃才有东西折射 */
    styleScrollIndicator(g_iconScroll, 6, 10, 2);
    kbScroll(g_iconScroll);
    if (g_actionTarget) v1(g_iconScroll, "setDelegate:", g_actionTarget);   /* 滚动补 cell（窗口变化才布局） */
    v1(v, "addSubview:", g_iconScroll);

    v1Long(vc, "setModalPresentationStyle:", 0);   /* 0 = fullScreen，铺满屏幕，不透出下层、不漏黑边 */

    g_iconPageVC = vc;
    g_packView = 1;                       /* 进入即显示图标包与缩略图，无需点包名行 */
    g_innerPack = -1;
    g_page = 0;
    /* pack.lag 壳先上屏,数据延后填(见onPackFill) */

    /* 内容整体铺成白底全屏页，四周不露遮罩暗带、不漏黑边 */
    double insetX = 0.0, insetY = 0.0, cardW = W, cardH = H;
    id_t card = initFrame(C("UIView"), RECT(insetX, insetY, cardW, cardH));
    v1(card, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));   /* 2.5不自带底,透出root背景/盖层 */
    vBool(card, "setOpaque:", 0);
    {
        id_t cl = m0(card, "layer");
        if (cl) { vBool(cl, "setMasksToBounds:", 1); mD(cl, "setCornerRadius:", 0.0); }
    }
    v1(v, "addSubview:", card);
    {
        id_t subs = m0(v, "subviews");
        unsigned long n = subs ? countOf(subs) : 0;
        id_t move[64]; int mn = 0;
        for (unsigned long i = 0; i < n && mn < 64; i++) {
            id_t sv = atIndex(subs, i);
            if (sv == card) continue;
            move[mn++] = sv;
        }
        for (int i = 0; i < mn; i++) {
            CGRect_t fr = frameOf(move[i]);
            fr.origin.x -= insetX;
            fr.origin.y -= insetY;
            vR(move[i], "setFrame:", fr);
            v1(card, "addSubview:", move[i]);
        }
    }
    {
        id_t over = initFrame(C("UIView"), RECT(-8, -8, W + 16, H + 16));
        v1(over, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
        vBool(over, "setOpaque:", 0); vBool(over, "setUserInteractionEnabled:", 0);
        mCN(v, "insertSubview:atIndex:", over, 0);
    }

    v1(g_packPage, "addSubview:", v);   /* 内嵌进 tab1 页,不再 present */
    refreshPackButtons(0);   /* 壳几何/按钮先对齐,数据未填摘要保持加载中 */
    if (!g_packFilled) dbLater("doPackFill:", NULL, 0.34);
    trace("STEP icons.embedded");
}
/* 旧入口兼容:任何 doIcons 调用直接切到图标包页 */
static void onOpenIcons(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    dismissKeyboard();
    newShowTab(1);
}

/* ============== 名单文件：模板 / 导入 / 清洗 ============== */

static char g_namesTxt[MAX_PATH];

static void namesTxtPath(void) {
    if (!g_namesTxt[0]) snprintf(g_namesTxt, sizeof(g_namesTxt), "%s/Documents/names.txt", g_root);
}

/* 首次启动写一个模板：用户可直接在「文件」App → 我的 iPhone → IDIconStudio 里编辑它 */
static void ensureNamesTemplate(void) {
    namesTxtPath();
    static char probe[8];
    if (readFileBytes(g_namesTxt, probe, sizeof(probe)) > 0) return;
    static const char tpl[] =
        "# 每行一个 App 名字，# 开头的行会被忽略\n"
        "# 填好后回到 App：查ID页「导入名单」选择这份文件，或在搜索页签填名字\n"
        "微信\n"
        "淘宝\n"
        "飞书\n";
    int fd = open(g_namesTxt, O_WRONLY | O_CREAT | O_TRUNC, 0644);
    if (fd >= 0) { write(fd, tpl, sizeof(tpl) - 1); close(fd); }
}

/* 读固定名单：优先 Documents/names.txt，没有就用 Documents 下任意 .txt */

/* 去 BOM、去行首 # 注释、统一换行;JSON 不做注释清洗(字符串里的 # 是内容) */
static void cleanNames(char *s) {
    if (!s) return;
    if ((unsigned char)s[0] == 0xEF && (unsigned char)s[1] == 0xBB && (unsigned char)s[2] == 0xBF) {
        memmove(s, s + 3, strlen(s + 3) + 1);
    }
    const char *probe = s;
    while (*probe == ' ' || *probe == '\t' || *probe == '\n' || *probe == '\r') probe++;
    int isJson = (*probe == '{' || *probe == '[');
    char *w = s;
    int lineStart = 1;
    for (char *p = s; *p; p++) {
        char c = *p;
        if (c == '\r') continue;
        if (!isJson && lineStart && c == '#') {
            while (*p && *p != '\n') p++;
            if (!*p) break;
            c = '\n';
        }
        *w++ = c;
        if (c == '\n') lineStart = 1;
        else if (c != ' ' && c != '\t') lineStart = 0;
    }
    *w = 0;
}

/* 有效名字行数（跳过空行、纯空白行） */

/* ---- 名单文件通用解析：txt / csv / json（苹果数据导出结构不固定，通用提取） ---- */
#define IMP_NAME_MAX 4096   /* 单次提取上限,超限置 g_impTruncNames 明示,不静默截断 */
static int g_impTruncNames;   /* 提取被上限/节点数截断 */
static int g_impTruncUtf8;    /* 文件末尾字符截断(UTF-8/16/32 不完整) */
static char g_impNames[IMP_NAME_MAX][120];
static int g_impN;
static int impLooksName(const char *t) {
    if (!t) return 0;
    while (*t == ' ' || *t == '\t' || *t == '"') t++;
    size_t len = strlen(t);
    while (len > 0 && (t[len-1] == ' ' || t[len-1] == '\t' || t[len-1] == '"' || t[len-1] == '\r')) len--;
    if (len < 1 || len > 100) return 0;
    char buf[128]; memcpy(buf, t, len); buf[len] = 0;
    if (strcasestr(buf, "http://") || strcasestr(buf, "https://") || strcasestr(buf, "www.") ||
        strchr(buf, '@')) return 0;                                   /* URL/邮箱 */
    int digits = 0, letters = 0, cjk = 0;
    for (size_t i = 0; i < len; i++) {
        unsigned char c = (unsigned char)buf[i];
        if (c >= '0' && c <= '9') digits++;
        else if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z')) letters++;
        else if (c >= 0xE0) cjk++;
    }
    if (digits == (int)len) return 1;                                 /* 纯数字名放行(12306 等) */
    if (letters == 0 && cjk == 0) return 0;                           /* 纯符号：价格等 */
    if (digits > 0 && (strchr(buf, '-') || strchr(buf, '/')) && letters <= 2 && cjk == 0 && digits >= 6)
        return 0;                                                     /* 日期 */
    if (strstr(buf, "¥") || strstr(buf, "$") || strstr(buf, "€")) return 0; /* 金额 */
    static const char *hdr[] = {"name","title","app name","item name","app","名称","应用名","应用名称",
        "date","price","order","订单号","日期","价格","金额","quantity","数量",NULL};
    for (int i = 0; hdr[i]; i++) if (!strcasecmp(buf, hdr[i])) return 0;
    return 1;
}
static void impAddName(const char *t) {
    if (!impLooksName(t)) return;
    while (*t == ' ' || *t == '\t' || *t == '"') t++;
    char nm[120]; snprintf(nm, sizeof(nm), "%s", t);
    size_t len = strlen(nm);
    while (len > 0 && (nm[len-1] == ' ' || nm[len-1] == '\t' || nm[len-1] == '"' || nm[len-1] == '\r')) nm[--len] = 0;
    if (!nm[0]) return;
    for (int i = 0; i < g_impN; i++) if (!strcmp(g_impNames[i], nm)) return;
    if (g_impN >= IMP_NAME_MAX) { g_impTruncNames = 1; return; }
    snprintf(g_impNames[g_impN++], 120, "%s", nm);
}
static int impKeyIsName(const char *k) {
    if (!k) return 0;
    char norm[64]; size_t n = 0;   /* 归一:去空格/_/-、转小写后精确匹配,不用子串 */
    for (const char *p = k; *p && n + 1 < sizeof(norm); p++) {
        unsigned char c = (unsigned char)*p;
        if (c == ' ' || c == '\t' || c == '_' || c == '-' || c == '"') continue;
        norm[n++] = (c >= 'A' && c <= 'Z') ? (char)(c + 32) : (char)c;
    }
    norm[n] = 0;
    static const char *keys[] = {"name","title","app","appname","item","itemname",
        "trackname","softwarename","名称","应用","应用名","应用名称","软件名","软件名称",NULL};
    for (int i = 0; keys[i]; i++) if (!strcmp(norm, keys[i])) return 1;
    return 0;
}
static int g_impNodes;
static void impWalkJSON(id_t o, int depth, int hint) {
    if (!o) return;
    if (depth > 12 || ++g_impNodes > 30000) { g_impTruncNames = 1; return; }
    if (g_impN >= IMP_NAME_MAX) return;
    if (isKindOf(o, "NSDictionary")) {
        id_t keys = m0(o, "allKeys");
        if (!keys) return;
        for (unsigned long i = 0; i < countOf(keys); i++) {
            const char *k = utf8(atIndex(keys, i));
            id_t v = m1(o, "objectForKey:", atIndex(keys, i));
            if (v && isKindOf(v, "NSString") && impKeyIsName(k)) impAddName(utf8(v));
            else impWalkJSON(v, depth + 1, impKeyIsName(k));
        }
    } else if (isKindOf(o, "NSArray")) {
        for (unsigned long i = 0; i < countOf(o); i++) {
            id_t v = atIndex(o, i);
            if (v && isKindOf(v, "NSString") && hint) impAddName(utf8(v));
            else impWalkJSON(v, depth + 1, hint);
        }
    }
}
/* CSV 一行切字段（处理双引号包裹），返回字段数 */
static int impCsvFields(char *line, char fields[][160], int maxF) {
    int n = 0, inQ = 0; char *w = fields[0]; char *end = fields[0] + 159;
    for (char *p = line; ; p++) {
        char c = *p;
        if (c == '"') { inQ = !inQ; continue; }
        if ((c == ',' || c == ';' || c == '\t' || c == 0) && !inQ) {
            *w = 0; n++;
            if (c == 0 || n >= maxF) break;
            w = fields[n]; end = fields[n] + 159;
            continue;
        }
        if (w < end) *w++ = c;
    }
    return n;
}
static void impParseText(char *buf) {
    /* JSON：首个非空字符 { 或 [ */
    char *p = buf;
    while (*p == ' ' || *p == '\t' || *p == '\n' || *p == '\r') p++;
    if (*p == '{' || *p == '[') {
        id_t data = ((id_t(*)(id_t, SEL_T, const void *, unsigned long))objc_msgSend)(
            K("NSData"), S("dataWithBytes:length:"), buf, (unsigned long)strlen(buf));
        id_t root = data ? jsonFromData(data) : NULL;
        if (root) { g_impNodes = 0; impWalkJSON(root, 0, 0); }
        if (g_impN > 0) return;
        /* JSON 解析不到名字时落到逐行提取兜底 */
    }
    int nameCol = -1, firstLine = 1;
    char *save = buf;
    for (char *q = buf; ; q++) {
        if (*q != '\n' && *q != 0) continue;
        int last = (*q == 0); *q = 0;
        char *line = save;
        while (*line == ' ' || *line == '\t' || *line == '\r') line++;
        if (line[0] && line[0] != '#') {
            if (strchr(line, ',') || strchr(line, ';') || strchr(line, '\t')) {
                static char fields[24][160];
                int nf = impCsvFields(line, fields, 24);
                if (firstLine) {
                    for (int i = 0; i < nf; i++)
                        if (impKeyIsName(fields[i]) && !impLooksName(fields[i])) { nameCol = i; break; }
                    if (nameCol < 0)
                        for (int i = 0; i < nf; i++)
                            if (impKeyIsName(fields[i])) { nameCol = i; break; }
                    if (nameCol >= 0) { firstLine = 0; if (last) break; save = q + 1; continue; }
                }
                if (nameCol >= 0 && nameCol < nf) impAddName(fields[nameCol]);
                else {
                    /* 无表头：取最像应用名的字段（优先含中文/字母且不太长） */
                    int best = -1; long bestScore = -1;
                    for (int i = 0; i < nf; i++) {
                        if (!impLooksName(fields[i])) continue;
                        long score = (long)strlen(fields[i]);
                        if (score > 60) score = 120 - score;
                        if (score > bestScore) { bestScore = score; best = i; }
                    }
                    if (best >= 0) impAddName(fields[best]);
                }
            } else {
                impAddName(line);
            }
            firstLine = 0;
        }
        if (last || g_impN >= IMP_NAME_MAX) break;
        save = q + 1;
    }
}
/* 名单编码归一化 → UTF-8（malloc，调用方 free）；真二进制返回 NULL。
   旧乱码判定只看前一字节是不是 UTF-8 首字节：中文 3 字节序列的第 2 个续字节
   前面是续字节而非首字节，每个汉字都被记一次 bad，模板 names.txt 本身就被拦。
   现改为严格 UTF-8 校验（续字节个数/过长编码/代理区/上限全查），
   UTF-16/32（带 BOM 或无 BOM 靠 NUL 分布）与 GBK/GB18030（Windows ANSI 中文名单）
   先转码再解析；zip/png/pdf/jpg/gif 魔数与散布 NUL/控制字符仍按二进制拦。 */
extern unsigned long CFStringConvertEncodingToNSStringEncoding(unsigned int);
static int impUtf8Valid(const unsigned char *s, int n, int *ctrlOut) {
    int ctrl = 0;
    for (int i = 0; i < n; ) {
        unsigned char c = s[i];
        if (c < 0x80) {
            if (c < 0x09 || c == 0x0B || c == 0x0C || (c >= 0x0E && c < 0x20) || c == 0x7F) ctrl++;
            i++; continue;
        }
        int len; unsigned int cp, mincp;
        if (c >= 0xC2 && c <= 0xDF) { len = 2; cp = c & 0x1F; mincp = 0x80; }
        else if (c >= 0xE0 && c <= 0xEF) { len = 3; cp = c & 0x0F; mincp = 0x800; }
        else if (c >= 0xF0 && c <= 0xF4) { len = 4; cp = c & 0x07; mincp = 0x10000; }
        else return 0;
        if (i + len > n) return 0;
        for (int j = 1; j < len; j++) {
            unsigned char t = s[i + j];
            if ((t & 0xC0) != 0x80) return 0;
            cp = (cp << 6) | (t & 0x3F);
        }
        if (cp < mincp || cp > 0x10FFFF || (cp >= 0xD800 && cp <= 0xDFFF)) return 0;
        i += len;
    }
    if (ctrlOut) *ctrlOut = ctrl;
    return 1;
}
static char *impTranscode(const char *buf, int nb, unsigned long enc, const char *tag) {
    id_t data = ((id_t (*)(id_t, SEL_T, const void *, unsigned long))objc_msgSend)(
        K("NSData"), S("dataWithBytes:length:"), buf, (unsigned long)nb);
    if (!data) return NULL;
    id_t s = ((id_t (*)(id_t, SEL_T, id_t, unsigned long))objc_msgSend)(
        m0(K("NSString"), "alloc"), S("initWithData:encoding:"), data, enc);
    if (!s) return NULL;
    id_t out = ((id_t (*)(id_t, SEL_T, unsigned long))objc_msgSend)(s, S("dataUsingEncoding:"), 4UL);
    unsigned long len = out ? lengthOf(out) : 0;
    const char *bytes = out ? (const char *)m0(out, "bytes") : NULL;
    char *r = NULL;
    if (bytes && len > 0 && len <= 8UL * 1024 * 1024) {
        r = (char *)malloc(len + 1);
        if (r) {
            memcpy(r, bytes, len); r[len] = 0;
            if (memchr(r, 0, len)) { free(r); r = NULL; }
        }
    }
    v0(s, "release");
    if (r) trace(tag);
    return r;
}
/* 全文是合法 UTF-8、只差末尾一个字符的续字节:判定为截断文件,
   不再拿 GB18030 把残字节猜成别的字半截导入 */
static int impUtf8TruncTail(const unsigned char *s, int n) {
    for (int i = 0; i < n; ) {
        unsigned char c = s[i];
        if (c < 0x80) { i++; continue; }
        int len;
        if (c >= 0xC2 && c <= 0xDF) len = 2;
        else if (c >= 0xE0 && c <= 0xEF) len = 3;
        else if (c >= 0xF0 && c <= 0xF4) len = 4;
        else return 0;   /* 中途就非法,不是单纯尾截断,交 GB18030 路径 */
        if (i + len > n) {
            for (int j = i + 1; j < n; j++)
                if ((s[j] & 0xC0) != 0x80) return 0;
            return 1;
        }
        for (int j = 1; j < len; j++)
            if ((s[i + j] & 0xC0) != 0x80) return 0;
        i += len;
    }
    return 0;
}
static char *impDecodeNames(char *buf, int nb) {
    unsigned char *u = (unsigned char *)buf;
    if (nb >= 4 && ((u[0] == 'P' && u[1] == 'K' && u[2] == 3 && u[3] == 4) ||
                    (u[0] == 0x89 && u[1] == 'P' && u[2] == 'N' && u[3] == 'G') ||
                    !memcmp(u, "%PDF", 4) || !memcmp(u, "GIF8", 4) ||
                    (u[0] == 0xFF && u[1] == 0xD8 && u[2] == 0xFF)))
        return NULL;
    if (nb >= 4 && u[0] == 0xFF && u[1] == 0xFE && u[2] == 0 && u[3] == 0) {
        if (nb % 4) { g_impTruncUtf8 = 1; return NULL; }
        return impTranscode(buf, nb, 0x9c000100UL, "STEP import.enc=utf32le");
    }
    if (nb >= 4 && u[0] == 0 && u[1] == 0 && u[2] == 0xFE && u[3] == 0xFF) {
        if (nb % 4) { g_impTruncUtf8 = 1; return NULL; }
        return impTranscode(buf, nb, 0x98000100UL, "STEP import.enc=utf32be");
    }
    if (nb >= 2 && u[0] == 0xFF && u[1] == 0xFE) {
        if (nb % 2) { g_impTruncUtf8 = 1; return NULL; }
        return impTranscode(buf, nb, 0x94000100UL, "STEP import.enc=utf16le");
    }
    if (nb >= 2 && u[0] == 0xFE && u[1] == 0xFF) {
        if (nb % 2) { g_impTruncUtf8 = 1; return NULL; }
        return impTranscode(buf, nb, 0x90000100UL, "STEP import.enc=utf16be");
    }
    int nul = 0, ctrl = 0;
    for (int i = 0; i < nb; i++) {
        unsigned char c = u[i];
        if (c == 0) nul++;
        else if (c < 0x09 || c == 0x0B || c == 0x0C || (c >= 0x0E && c < 0x20) || c == 0x7F) ctrl++;
    }
    if (nul > 0) {
        int pairs = nb / 2, le = 0, be = 0;
        for (int i = 0; i < pairs; i++) {
            if (u[2 * i] && !u[2 * i + 1]) le++;
            if (!u[2 * i] && u[2 * i + 1]) be++;
        }
        if (pairs >= 2 && le > pairs * 3 / 5) {
            if (nb % 2) { g_impTruncUtf8 = 1; return NULL; }
            return impTranscode(buf, nb, 0x94000100UL, "STEP import.enc=utf16le-nobom");
        }
        if (pairs >= 2 && be > pairs * 3 / 5) {
            if (nb % 2) { g_impTruncUtf8 = 1; return NULL; }
            return impTranscode(buf, nb, 0x90000100UL, "STEP import.enc=utf16be-nobom");
        }
        return NULL;
    }
    if (ctrl > nb / 50 + 4) return NULL;
    int vctrl = 0;
    if (impUtf8Valid(u, nb, &vctrl)) {
        trace("STEP import.enc=utf8");
        char *r = (char *)malloc((size_t)nb + 1);
        if (r) { memcpy(r, buf, (size_t)nb); r[nb] = 0; }
        return r;
    }
    if (impUtf8TruncTail(u, nb)) { g_impTruncUtf8 = 1; return NULL; }
    /* 不是合法 UTF-8：按 GB18030（兼容 GBK/GB2312）转码，转出含替换符仍拦 */
    char *r = impTranscode(buf, nb, CFStringConvertEncodingToNSStringEncoding(0x0632),
                           "STEP import.enc=gb18030");
    if (r) {
        int c2 = 0;
        if (!impUtf8Valid((unsigned char *)r, (int)strlen(r), &c2) || strstr(r, "\xEF\xBF\xBD")) {
            free(r); return NULL;
        }
    }
    return r;
}
/* ---- 名单续查队列:查询引擎单批上限 5000(splitAndQuery QNAME_MAX),
   且每批结果覆盖未确认区(g_batch/g_pending),不能无脑自动连查冲掉
   上一批未确认结果。游标保留:一批查完弹窗让用户选继续下一批 /
   先处理本批;选后者后重新导入同一文件按游标续查,不从头重查。 ---- */
#define IMP_BATCH 5000
static char (*g_impQueue)[120];
static int g_impQueueN;
static int g_impCursor;      /* 下一批起始下标 */
static int g_impBusy;        /* 导入/查询/续查弹窗期间防 runloop 重入重复导入 */

static int impQueueSame(int n) {
    if (!g_impQueue || g_impQueueN != n) return 0;
    for (int i = 0; i < n; i++)
        if (strcmp(g_impQueue[i], g_impNames[i]) != 0) return 0;
    return 1;
}
static void impQueueClear(void) {
    free(g_impQueue); g_impQueue = NULL;
    g_impQueueN = 0; g_impCursor = 0;
}

/* 合并进 names.txt:旧内容原样保留,只追加旧名单里没有的新名字(去重);
   临时文件+rename,写失败旧文件不动。返回新增条数,-1=合并失败 */
static int impMergeNamesTxt(void) {
    namesTxtPath();
    char docDir[MAX_PATH];
    snprintf(docDir, sizeof(docDir), "%s/Documents", g_root);
    mkdir(docDir, 0755);
    char *old = NULL;
    long oldLen = 0;
    int fd0 = open(g_namesTxt, 0);
    if (fd0 >= 0) {
        long sz = (long)lseek(fd0, 0, SEEK_END);
        if (sz < 0 || sz > 16L * 1024 * 1024) { close(fd0); return -1; }
        if (lseek(fd0, 0, SEEK_SET) < 0) { close(fd0); return -1; }
        old = (char *)malloc((size_t)sz + 1);
        if (!old) { close(fd0); return -1; }
        while (oldLen < sz) {
            long r = read(fd0, old + oldLen, (size_t)(sz - oldLen));
            if (r <= 0) break;
            oldLen += r;
        }
        close(fd0);
        if (oldLen != sz) { free(old); return -1; }
        old[oldLen] = 0;
    }
    /* 逐个新名字查旧名单行(去首尾空白、跳注释行)是否已有 */
    int added = 0;
    size_t addCap = (size_t)g_impQueueN * 122 + 2;
    char *add = (char *)malloc(addCap);
    if (!add) { free(old); return -1; }
    size_t addLen = 0; add[0] = 0;
    for (int i = 0; i < g_impQueueN; i++) {
        const char *nm = g_impQueue[i];
        size_t nl = strlen(nm);
        int exists = 0;
        if (old) {
            const char *q = old;
            while (*q && !exists) {
                const char *e = strchr(q, '\n');
                const char *le = e ? e : q + strlen(q);
                const char *a = q, *b = le;
                while (a < b && (*a == ' ' || *a == '\t' || *a == '\r')) a++;
                while (b > a && (b[-1] == ' ' || b[-1] == '\t' || b[-1] == '\r')) b--;
                if (a < b && *a != '#' && (size_t)(b - a) == nl &&
                    memcmp(a, nm, nl) == 0) exists = 1;
                if (!e) break;
                q = e + 1;
            }
        }
        if (!exists) {
            memcpy(add + addLen, nm, nl); addLen += nl;
            add[addLen++] = '\n'; add[addLen] = 0;
            added++;
        }
    }
    if (added == 0) { free(old); free(add); return 0; }   /* 全已有:旧文件原样不动 */
    char tmpPath[MAX_PATH];
    tmpPath[0] = 0;
    int ok = 0;
    for (int seq = 1; seq < 100; seq++) {
        snprintf(tmpPath, sizeof(tmpPath), "%s.tmp-%d", g_namesTxt, seq);
        int fd = open(tmpPath, O_WRONLY | O_CREAT | O_EXCL, 0644);
        if (fd < 0) { tmpPath[0] = 0; continue; }
        ok = 1;
        const char *parts[3] = { old, (oldLen > 0 && old[oldLen - 1] != '\n') ? "\n" : "", add };
        size_t plens[3] = { (size_t)oldLen, strlen(parts[1]), addLen };
        for (int pi = 0; pi < 3 && ok; pi++) {
            size_t off = 0;
            while (off < plens[pi]) {
                long w = write(fd, parts[pi] + off, plens[pi] - off);
                if (w <= 0) { ok = 0; break; }
                off += (size_t)w;
            }
        }
        if (close(fd) != 0) ok = 0;
        break;
    }
    if (ok && tmpPath[0] && rename(tmpPath, g_namesTxt) != 0) ok = 0;
    if (!ok && tmpPath[0]) unlink(tmpPath);
    free(old); free(add);
    return ok ? added : -1;
}

static void impRunNextBatch(void) {
    if (!g_impQueue || g_impCursor >= g_impQueueN) {
        impQueueClear();
        g_impBusy = 0;
        return;
    }
    if (g_queryState == 1) {   /* 理论上 startQuery 同步返回不会发生;真发生不跳批 */
        g_impBusy = 0;
        showNotice("正在查询中", "这一批查完后重新导入同一文件，从断点续查剩下的。", 3);
        return;
    }
    int start = g_impCursor;
    int end = start + IMP_BATCH;
    if (end > g_impQueueN) end = g_impQueueN;
    int batches = (g_impQueueN + IMP_BATCH - 1) / IMP_BATCH;
    int batchNo = start / IMP_BATCH + 1;
    char *joined = (char *)malloc((size_t)(end - start) * 122 + 1);
    if (!joined) {
        g_impBusy = 0;
        showNotice("导入失败", "内存不足，这一批没查。重新导入同一文件可从断点续查。", 0);
        return;
    }
    size_t jlen = 0; joined[0] = 0;
    for (int i = start; i < end; i++) {
        size_t nl = strlen(g_impQueue[i]);
        memcpy(joined + jlen, g_impQueue[i], nl); jlen += nl;
        joined[jlen++] = '\n'; joined[jlen] = 0;
    }
    if (batches > 1) {
        char t[200];
        snprintf(t, sizeof(t), "名单查询进度：第 %d/%d 批（第 %d–%d 个 / 共 %d 个）\n",
                 batchNo, batches, start + 1, end, g_impQueueN);
        logSet(t);
        if (g_statusLabel) {
            char st[160];
            snprintf(st, sizeof(st), "查名单第 %d/%d 批 · %d/%d", batchNo, batches, end, g_impQueueN);
            v1(g_statusLabel, "setText:", ns(st));
        }
        /* 让进度先上屏再进查询的 runloop spin */
        v1(m0(K("NSRunLoop"), "currentRunLoop"), "runUntilDate:",
           mD(K("NSDate"), "dateWithTimeIntervalSinceNow:", 0.05));
    }
    startQuery(joined);   /* 同步阻塞到本批查完(spin runloop),返回即本批完成 */
    free(joined);
    g_impCursor = end;
    traceNum("STEP import.cursor=", g_impCursor);
    if (g_impCursor < g_impQueueN) {
        int remain = g_impQueueN - g_impCursor;
        char body[420];
        snprintf(body, sizeof(body),
                 "第 %d/%d 批已查完（已查 %d/%d 个），还剩 %d 个没查。\n"
                 "注意：继续查下一批会覆盖当前未确认结果。要保存本批，先选「先处理本批」，点「追加本次结果到数据库」保存后，重新导入同一文件，会从第 %d 个续查，不重查前面的。",
                 batchNo, batches, g_impCursor, g_impQueueN, remain, g_impCursor + 1);
        if (g_statusLabel) {
            char st[160];
            snprintf(st, sizeof(st), "已查 %d/%d · 还剩 %d 个待续查", g_impCursor, g_impQueueN, remain);
            v1(g_statusLabel, "setText:", ns(st));
        }
        /* g_impBusy 保持 1:弹窗期间防重复导入冲掉队列;选先处理才放行 */
        dbDialogShow("名单还没查完", body, "继续下一批", "先处理本批", 0, ^(int pick) {
            if (pick == 1) {
                impRunNextBatch();
            } else {
                g_impBusy = 0;
                char t[240];
                snprintf(t, sizeof(t),
                         "名单续查已暂停：已查 %d/%d 个，还剩 %d 个。处理完本批结果后，重新导入同一文件从第 %d 个续查。\n",
                         g_impCursor, g_impQueueN, g_impQueueN - g_impCursor, g_impCursor + 1);
                logSet(t);
            }
        });
        return;
    }
    int total = g_impQueueN;
    impQueueClear();
    g_impBusy = 0;
    if (batches > 1 && g_statusLabel) {
        char st[160];
        snprintf(st, sizeof(st), "名单 %d 个已分 %d 批查完", total, batches);
        v1(g_statusLabel, "setText:", ns(st));
    }
    traceNum("STEP import.done=", total);
}

/* 导入一个名字文件的完整流程：读（封顶 2MB）→ 编码归一化 → 通用解析提取应用名
   → 合并进 names.txt（旧名单保留）→ 分批查询（512/批，游标续查） */
static int ingestNamesFileRun(const char *srcPath) {
#define IMP_FILE_MAX (2 * 1024 * 1024)
    int fd0 = open(srcPath, 0);
    long fsize = fd0 >= 0 ? (long)lseek(fd0, 0, SEEK_END) : -1;
    if (fd0 >= 0) close(fd0);
    if (fsize > IMP_FILE_MAX) {
        showNotice("文件太大了", "名单文件上限 2MB。把应用名单单独存成 txt/csv/json 再导入，或改粘贴名单。", 2);
        return 0;
    }
    /* readFileBytes 只读 cap-1:cap 给 MAX+2 才能完整读恰好 2MB,
       且读出 >MAX 说明文件在检查后变大,明确拒绝不半截导入 */
    char *buf = (char *)malloc(IMP_FILE_MAX + 2);
    if (!buf) return 0;
    int nb = readFileBytes(srcPath, buf, IMP_FILE_MAX + 2);
    if (nb > IMP_FILE_MAX) {
        free(buf);
        showNotice("文件太大了", "名单文件上限 2MB，未导入。把应用名单单独存成 txt/csv/json 再导入，或改粘贴名单。", 2);
        return 0;
    }
    if (nb <= 0) {
        free(buf);
        showNotice("导入失败", "这个文件读不出内容，可能是空文件或没给访问权限。换个位置再试，或改粘贴名单。", 0);
        return 0;
    }
    buf[nb] = 0;
    g_impTruncUtf8 = 0;
    char *text = impDecodeNames(buf, nb);
    free(buf);
    if (!text) {
        if (g_impTruncUtf8)
            showNotice("文件被截断", "这个文件末尾字符不完整（像是下载/复制到一半），未导入。重新导出或复制完整文件再导入。", 2);
        else
            showNotice("文件像是乱码/二进制", "只支持 txt/csv/json 文本名单（UTF-8/UTF-16/GBK 均可）。苹果数据导出请选其中的 csv/json，或改粘贴名单。", 2);
        return 0;
    }
    cleanNames(text);
    g_impN = 0;
    g_impTruncNames = 0;
    impParseText(text);
    free(text);
    if (g_impN <= 0) {
        showNotice("没提取到应用名",
                   "这个文件里没找到像应用名的字段。导出文件格式不固定，改用粘贴名单：官方 App Store 头像→已购项目，抄/粘应用名导入。", 2);
        return 0;
    }
    traceNum("STEP import.count=", g_impN);
    if (g_inputField) v1(g_inputField, "setText:", ns(""));
    /* 同一份名单且有未查完游标:续查,不从头;不同名单则替换旧队列并明示 */
    int resume = (g_impCursor > 0 && g_impCursor < g_impQueueN && impQueueSame(g_impN));
    if (!resume) {
        if (g_impQueue && g_impCursor > 0 && g_impCursor < g_impQueueN) {
            char t[200];
            snprintf(t, sizeof(t), "上一份名单还剩 %d 个没查，已按新导入的名单重新开始。",
                     g_impQueueN - g_impCursor);
            showNotice("名单已更换", t, 3);
        }
        impQueueClear();
        g_impQueue = (char (*)[120])malloc(sizeof(char[120]) * (size_t)g_impN);
        if (!g_impQueue) {
            showNotice("导入失败", "内存不足，名单没导入。", 0);
            return 0;
        }
        memcpy(g_impQueue, g_impNames, sizeof(char[120]) * (size_t)g_impN);
        g_impQueueN = g_impN;
        g_impCursor = 0;
    }
    int added = impMergeNamesTxt();
    if (added < 0)
        showNotice("names.txt 没合并上", "旧名单原样保留、没有被覆盖；本次名单照常查询。检查存储空间后可重新导入合并。", 2);
    if (g_impTruncNames) {
        char t[220];
        snprintf(t, sizeof(t),
                 "文件里应用名超过单次提取上限，本次提取前 %d 个查询；超出的没导入，拆成两个文件再导剩下的。",
                 g_impN);
        showNotice("名单超上限", t, 2);
    }
    if (g_impQueueN > IMP_BATCH && !resume) {
        char t[240];
        snprintf(t, sizeof(t),
                 "提取到 %d 个应用名，分 %d 批查（每批 %d 个）。每批查完会弹窗问继续还是先处理本批，不会静默截断。",
                 g_impQueueN, (g_impQueueN + IMP_BATCH - 1) / IMP_BATCH, IMP_BATCH);
        showNotice("名单较长", t, 3);
    }
    v1(m0(K("NSRunLoop"), "currentRunLoop"), "runUntilDate:",
       mD(K("NSDate"), "dateWithTimeIntervalSinceNow:", 0.45));
    g_impBusy = 1;   /* 查询/续查弹窗全程占位,impRunNextBatch 结束或暂停时清 */
    impRunNextBatch();
    return 1;
#undef IMP_FILE_MAX
}

/* 重入防线:startQuery 与提示弹窗都 spin runloop,期间再点导入/选择器回调
   会重入 ingest 冲掉队列与 g_impNames;忙时明确拒绝,不重复导入 */
static void ingestNamesFile(const char *srcPath) {
    if (g_impBusy) {
        char t[200];
        if (g_impQueue && g_impCursor < g_impQueueN)
            snprintf(t, sizeof(t), "上一份名单已查 %d/%d 个，还剩 %d 个。先在弹窗里选继续下一批或先处理本批。",
                     g_impCursor, g_impQueueN, g_impQueueN - g_impCursor);
        else
            snprintf(t, sizeof(t), "正在导入/查询名单，等这一批结束再导入。");
        showNotice("正在处理名单", t, 3);
        return;
    }
    g_impBusy = 1;
    /* 到达查询阶段后 busy 由 impRunNextBatch 在查完/暂停时清(弹窗等待中保持占用);
       提前失败返回 0 在这里清,防旧暂停队列在场时 busy 误留卡死后续导入 */
    if (!ingestNamesFileRun(srcPath)) g_impBusy = 0;
}

static void handlePickedURL(id_t url) {
    if (!url) {
        logSet("导入失败：没有拿到文件地址\n");
        return;
    }
    trace("STEP import.url");
    int scoped = respondsTo(url, "startAccessingSecurityScopedResource") &&
                 mBool0(url, "startAccessingSecurityScopedResource");
    id_t ps = respondsTo(url, "path") ? m0(url, "path") : NULL;
    const char *p = ps ? utf8(ps) : NULL;
    if (!p || !p[0]) {
        logSet(
            "导入失败：拿不到文件路径。\n"
            "换成「我的 iPhone」里的文件再试；也可以在「文件」App 里直接把内容写进 IDIconStudio/names.txt。\n");
        if (scoped) v0(url, "stopAccessingSecurityScopedResource");
        return;
    }
    ingestNamesFile(p);
    if (scoped) v0(url, "stopAccessingSecurityScopedResource");
}

static void musePickedURL(id_t url);     /* 2.2 Muse参考图（定义在 Muse块） */
static void fileCtlPickedClose(id_t ctrl); /* 36 文件控件嵌入选择器收口 */
static void mineSubmitPickedURL(id_t url); /* 我的页投稿选包（定义在新版 UI 块） */
static void stIpaPickedURL(id_t url);
static void stxImportPickedURL(id_t url);   /* 失效扫描非商店 IPA 修复(35b) */
static void dlDirPickedURL(id_t url);       /* 下载存储路径选文件夹(35e) */
static void loginImportPickedURL(id_t url); /* 登录态导入(26) */
/* sheet下拉关闭选择器(03:36):交互式下拉才走这里,程序dismiss不走;
   复位pickMode并按取消回下载管理,不困在选择器。 */
static void onPresentDismiss(id_t self, SEL_T cmd, id_t pc) {
    (void)self; (void)cmd; (void)pc;
    if (g_pickMode == 11) { g_pickMode = 0; dlDirPickedURL(NULL); }
    if (g_pickMode == 12) { g_pickMode = 0; loginImportPickedURL(NULL); }
}
static void stIpaCleanupRepair(const char *reason); /* 取消/关闭删 IPA 副本(35b) */
/* iOS 11+：documentPicker:didPickDocumentsAtURLs: */
static void onPickedURLs(id_t self, SEL_T cmd, id_t ctrl, id_t urls) {
    (void)self; (void)cmd; (void)ctrl;
    if (g_pickMode == 0) dbContainerPause(0);
    trace("STEP import.picked");
    if (!urls || !respondsTo(urls, "count") || countOf(urls) == 0) {
        g_pickMode = 0;   /* 空urls也复位,防残留mode串到下次选择器 */
        logSet("没有选中文件\n");
        return;
    }
    if (g_pickMode == 3) {                 /* 导出 ID 列表：系统已把文件复制到所选位置 */
        g_pickMode = 0;
        logSet("ID 列表已保存到你选择的位置。\n");
        return;
    }
    if (g_pickMode == 1) {                 /* 批量导入图标:P3 后台解压,完成回调刷新+清单弹窗 */
        g_pickMode = 0;
        if (!importIconsFromURLs(urls) && g_iconSummary)
            v1(g_iconSummary, "setText:", ns("正在导入/导出中，等这次完成再导…"));
        return;
    }
    if (g_pickMode == 2) {                 /* 绑定单张 */
        g_pickMode = 0;
        handleBindURL(atIndex(urls, 0));
        return;
    }
    if (g_pickMode == 4 || g_pickMode == 5 || g_pickMode == 8) { g_pickMode = 0; return; } /* 发现页工具已删,陈旧mode直接丢弃 */
    if (g_pickMode == 6) {                 /* 我的页投稿选图标包 */
        g_pickMode = 0;
        mineSubmitPickedURL(atIndex(urls, 0));
        return;
    }
    if (g_pickMode == 11) { g_pickMode = 0; vDismiss(ctrl); dlDirPickedURL(atIndex(urls, 0)); return; } /* 打开确认即保存关闭选择器回下载管理(03:36) */
    if (g_pickMode == 12) { g_pickMode = 0; loginImportPickedURL(atIndex(urls, 0)); return; } /* 登录态导入 */
    if (g_pickMode == 10) { g_pickMode = 0; stxImportPickedURL(atIndex(urls, 0)); return; }
    if (g_pickMode == 9) {                 /* 非商店应用 IPA/Info.plist 修复 */
        g_pickMode = 0;
        stIpaPickedURL(atIndex(urls, 0));
        return;
    }
    if (g_pickMode == 7) {                 /* Muse附件：多选逐个暂存托盘，不直发 */
        g_pickMode = 0;
        fileCtlPickedClose(ctrl);          /* 嵌入控件先关,全屏无操作 */
        for (unsigned long i = 0; i < countOf(urls); i++) musePickedURL(atIndex(urls, i));
        return;
    }
    handlePickedURL(atIndex(urls, 0));
}

/* 系统文档浏览器(文件 App 浏览界面)选文件回调(2026-12-26 01:15):
   URL 是安全作用域原文件,先逐个 musePickedURL 同步拷进沙盒进
   托盘,再关控件摘除浏览器——顺序反了摘除后访问权可能失效。
   导入回调(拖放/创建导入)同路进托盘;失败明示不假装。 */
static void onDocBrowserPicked(id_t self, SEL_T cmd, id_t ctrl, id_t urls) {
    (void)self; (void)cmd;
    trace("STEP docbrowser.picked");
    if (!urls || !respondsTo(urls, "count") || countOf(urls) == 0) return;
    if (g_pickMode == 7) g_pickMode = 0;
    for (unsigned long i = 0; i < countOf(urls); i++)
        musePickedURL(atIndex(urls, i));
    fileCtlPickedClose(ctrl);
}
static void onDocBrowserImported(id_t self, SEL_T cmd, id_t ctrl,
                                 id_t srcURL, id_t dstURL) {
    (void)self; (void)cmd; (void)srcURL;
    trace("STEP docbrowser.imported");
    if (g_pickMode == 7) g_pickMode = 0;
    if (dstURL) musePickedURL(dstURL);
    fileCtlPickedClose(ctrl);
}
static void onDocBrowserImportFailed(id_t self, SEL_T cmd, id_t ctrl,
                                     id_t url, id_t err) {
    (void)self; (void)cmd; (void)ctrl; (void)url; (void)err;
    trace("STEP docbrowser.importfailed");
    showNotice("文件导入失败", "这个文件没能导入，换一个再试。", 2);
}
/* iOS 10 及更早：documentPicker:didPickDocumentAt: */
static void onPickedOne(id_t self, SEL_T cmd, id_t ctrl, id_t url) {
    (void)self; (void)cmd; (void)ctrl;
    trace("STEP import.picked.old");
    if (g_pickMode == 3) {
        g_pickMode = 0;
        logSet("ID 列表已保存到你选择的位置。\n");
        return;
    }
    if (g_pickMode == 1) {
        id_t arr = m1(K("NSArray"), "arrayWithObject:", url);
        g_pickMode = 0;
        if (!importIconsFromURLs(arr) && g_iconSummary)
            v1(g_iconSummary, "setText:", ns("正在导入/导出中，等这次完成再导…"));
        return;
    }
    if (g_pickMode == 2) {
        g_pickMode = 0;
        handleBindURL(url);
        return;
    }
    if (g_pickMode == 4 || g_pickMode == 5 || g_pickMode == 8) { g_pickMode = 0; return; }
    if (g_pickMode == 6) {
        g_pickMode = 0;
        mineSubmitPickedURL(url);
        return;
    }
    if (g_pickMode == 11) { g_pickMode = 0; vDismiss(ctrl); dlDirPickedURL(url); return; }
    if (g_pickMode == 12) { g_pickMode = 0; loginImportPickedURL(url); return; } /* 登录态导入 */
    if (g_pickMode == 10) { g_pickMode = 0; stxImportPickedURL(url); return; }
    if (g_pickMode == 9) {
        g_pickMode = 0;
        stIpaPickedURL(url);
        return;
    }
    if (g_pickMode == 7) {
        g_pickMode = 0;
        fileCtlPickedClose(ctrl);
        musePickedURL(url);
        return;
    }
    handlePickedURL(url);
}

static void onPickCancel(id_t self, SEL_T cmd, id_t ctrl) {
    (void)self; (void)cmd;
    fileCtlPickedClose(ctrl);              /* 嵌入文件控件取消关控件 */
    if (g_pickMode == 0) dbContainerPause(0);
    trace("STEP import.cancel");
    if (g_pickMode == 11) { g_pickMode = 0; vDismiss(ctrl); dlDirPickedURL(NULL); return; }
    if (g_pickMode == 12) { g_pickMode = 0; loginImportPickedURL(NULL); return; } /* 登录态导入取消 */
    if (g_pickMode == 10) { g_pickMode = 0; stxImportPickedURL(NULL); return; }
    if (g_pickMode == 9) {   /* 非商店修复取消:删副本+复位按钮文案 stale.nonreset */
        g_pickMode = 0;
        stIpaPickedURL(NULL);   /* 统一取消复位:不永久卡修复中 */
        return;
    }
    int wasIcon = (g_pickMode != 0);
    int wasDisc = (g_pickMode == 4 || g_pickMode == 5 || g_pickMode == 6 || g_pickMode == 7 || g_pickMode == 8);
    g_pickMode = 0;
    if (wasDisc) return;                 /* 工具/投稿取消选文件，弹窗保持原样 */
    if (wasIcon) {                       /* 来自图标页，别覆盖主页正文 */
        if (g_iconSummary) v1(g_iconSummary, "setText:", ns("已取消选择"));
        return;
    }
    {
        logSet(
            "已取消导入。\n\n"
            "三个入口任选：\n"
            "1) 查ID页「导入名单」，从「文件」里选 txt/csv/json\n"
            "2) 「文件」App → 我的 iPhone → IDIconStudio → names.txt，直接编辑，"
            "再点「导入名单扫描」读取它\n"
            "3) 搜索页签直接打名字，或粘贴文本名单扫描\n");
    }
}

/* 「导入名单 TXT」按钮：弹系统文件选择器 */
static void onImportPicker(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    g_pickMode = 0;   /* 名单导入固定 mode 0，防上次选择器模式残留串台 */
    trace("STEP import.enter");
    if (g_queryState == 1) {
        logSet("正在查询中，这一批结束再导入\n");
        showNotice("正在查询中", "这一批查完再导入名单。", 3);
        return;
    }
    dismissKeyboard();   /* 导入名单弹选择器前收键盘 */

    id_t cls = K("UIDocumentPickerViewController");
    if (!cls) {
        logSet(
            "这个系统没有可用的文件选择器。\n"
            "改用：「文件」App → 我的 iPhone → IDIconStudio → names.txt，"
            "编辑后在搜索页签填名字查询，或粘贴文本名单扫描。\n");
        return;
    }
    static const char *const kImportTypes[] = {
        "public.plain-text", "public.text", "public.data" };
    id_t picker = ceDocPicker(kImportTypes, 3);
    if (!picker) {
        logSet("文件选择器创建失败，请改用 names.txt 方式\n");
        showNotice("打不开文件选择器", "改用粘贴名单扫描，或把名单放进 names.txt。", 2);
        return;
    }
    v1(picker, "setDelegate:", g_actionTarget);     /* delegate 必须活得比 picker 久：用全局 target */
    vBool(picker, "setAllowsMultipleSelection:", 0);

    id_t window = ceKeyWindow();
    id_t host = window ? m0(window, "rootViewController") : NULL;
    if (!host) {
        v0(picker, "release");
        logSet("没有活动窗口，文件选择器弹不出来\n");
        showNotice("打不开文件选择器", "稍后再试。", 2);
        return;
    }
    if (respondsTo(picker, "popoverPresentationController")) {
        id_t pop = m0(picker, "popoverPresentationController");
        if (pop && respondsTo(pop, "setSourceView:")) v1(pop, "setSourceView:", m0(host, "view"));
    }
    vPresent(host, "presentViewController:animated:completion:", picker, 1);
    v0(picker, "release");   /* present 已持有 */
    trace("STEP import.presented");
}
