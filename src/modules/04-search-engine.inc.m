

/* ==================== 4.6 在线按名字查 Bundle ID ====================
   输入：顶部输入框（空格或 / 分隔多个名字），或 Documents 下任意 .txt 名单
   查询：Apple 官方公开接口 itunes.apple.com/search（https），只把 App 名字发出去
   输出：Documents/exports/bundleid_<时间>.txt
   线程：查询在 pthread 里跑（同步请求 + 12s 超时），完成后 performSelectorOnMainThread 回主线程刷 UI
================================================================== */

static char g_queryOut[40000];

static const struct { const char *name; const char *bid; } kKnownIds[] = {
    {"微信", "com.tencent.xin"}, {"wechat", "com.tencent.xin"},
    {"微信读书", "com.tencent.weread"}, {"企业微信", "com.tencent.ww"},
    {"qq", "com.tencent.mqq"}, {"qq邮箱", "com.tencent.qqmail"},
    {"qq音乐", "com.tencent.QQMusic"}, {"qq浏览器", "com.tencent.mttlite"},
    {"腾讯视频", "com.tencent.live4iphone"}, {"腾讯新闻", "com.tencent.news"},
    {"腾讯地图", "com.tencent.map"}, {"腾讯会议", "com.tencent.meeting"},
    {"支付宝", "com.alipay.iphoneclient"}, {"alipay", "com.alipay.iphoneclient"},
    {"淘宝", "com.taobao.taobao4iphone"}, {"taobao", "com.taobao.taobao4iphone"},
    {"天猫", "com.taobao.tmall"}, {"淘宝特价版", "com.taobao.special"},
    {"闲鱼", "com.taobao.fleamarket"}, {"飞猪", "com.taobao.trip"},
    {"钉钉", "com.laiwang.DingTalk"}, {"高德地图", "com.autonavi.amap"},
    {"高德", "com.autonavi.amap"}, {"百度地图", "com.baidu.map"},
    {"百度网盘", "com.baidu.netdisk"}, {"百度", "com.baidu.BaiduMobile"},
    {"微博", "com.sina.weibo"}, {"weibo", "com.sina.weibo"},
    {"优酷", "com.youku.YouKu"}, {"爱奇艺", "com.qiyi.iphone"},
    {"芒果tv", "com.hunantv.imgo.activity"},
    {"抖音", "com.ss.iphone.ugc.Aweme"}, {"douyin", "com.ss.iphone.ugc.Aweme"},
    {"今日头条", "com.ss.iphone.article.News"}, {"西瓜视频", "com.ss.iphone.article.Video"},
    {"番茄小说", "com.dragon.read"}, {"番茄免费小说", "com.dragon.read"},
    {"飞书", "com.bytedance.ee.lark"}, {"feishu", "com.bytedance.ee.lark"},
    {"剪映", "com.lemon.lvpro"}, {"小红书", "com.xingin.discover"},
    {"知乎", "com.zhihu.ios"}, {"哔哩哔哩", "tv.danmaku.bilianime"},
    {"bilibili", "tv.danmaku.bilianime"}, {"b站", "tv.danmaku.bilianime"},
    {"网易云音乐", "com.netease.cloudmusic"}, {"网易新闻", "com.netease.news"},
    {"美团", "com.meituan.imeituan"}, {"美团外卖", "com.meituan.itakeaway"},
    {"大众点评", "com.dianping.dpscope"}, {"饿了么", "me.ele.ios.eleme"},
    {"京东", "com.360buy.jdmobile"}, {"拼多多", "com.xunmeng.pinduoduo"},
    {"铁路12306", "com.12306.railway360"}, {"12306", "com.12306.railway360"},
    {"携程", "ctrip.com"}, {"携程旅行", "ctrip.com"},
    {"去哪儿", "com.qunar.iphoneclient8"}, {"滴滴", "com.xiaojukeji.didi"},
    {"滴滴出行", "com.xiaojukeji.didi"}, {"快手", "com.jiangjia.gif"},
    {"喜马拉雅", "com.gemd.iting"}, {"wps", "com.kingsoft.wpsoffice"},
    {"有道词典", "com.youdao.dict"}, {"有道云笔记", "com.youdao.note"},
    {"迅雷", "com.xunlei.mvideo"}, {"马蜂窝", "com.mfw.roadbook"},
    {"豆瓣", "com.douban.frodo"}, {"得到", "com.luojilab.LuoJiFM-IOS"},
    {"贝壳找房", "com.lianjia.beike"}, {"得物", "com.siwuai.duapp"},
    {"云闪付", "com.unionpay.chsp"}, {"招商银行", "com.cmbchina.MPBBank"},
    {"唯品会", "com.vipshop.iphone"}, {"原神", "com.miHoYo.Yuanshen"},
    {"王者荣耀", "com.tencent.smoba"}, {"和平精英", "com.tencent.tmgp.pubgmhd"},
    {"百度贴吧", "com.baidu.tieba"},
    {"同花顺", "cn.com.10jqka.IHexin"}, {"美图秀秀", "com.meitu.mtxx"},
    {"美颜相机", "com.meitu.myxj"}, {"唱吧", "com.changba.ktv"},
    {"搜狗输入法", "com.sogou.sogouinput"}, {"Keep", "com.gotokeep.keep"},
    {"交管12123", "com.tmri.12123"}, {"个人所得税", "cn.gov.tax.its"},
    {"中国移动", "cn.10086.app"}, {"中国联通", "com.chinaunicom.mobilebusiness"},
    {"中国电信", "CtClient"},
};

static void cNorm(const char *in, char *out, size_t cap) {
    size_t k = 0;
    for (const char *p = in; *p && k + 1 < cap; p++) {
        unsigned char c = (unsigned char)*p;
        if (c == ' ' || c == '\t' || c == '-' || c == '\r' || c == '\n') continue;
        if (c >= 'A' && c <= 'Z') out[k++] = (char)(c - 'A' + 'a');
        else out[k++] = (char)c;
    }
    out[k] = 0;
}

static int hasVariantWord(const char *s) {
    static const char *w[] = {"概念","特价","极速","内测","体验","测试","lite","hd","pad","企业版","专业版"};
    for (int i = 0; i < (int)(sizeof(w)/sizeof(w[0])); i++) {
        if (strstr(s, w[i])) return 1;
    }
    return 0;
}

static int knownLookup(const char *q, char *out, size_t cap, char *shownName, size_t ncap) {
    char n1[256], n2[256];
    cNorm(q, n1, sizeof(n1));
    /* 去掉噪音词再试一次 */
    char tmp[256];
    snprintf(tmp, sizeof(tmp), "%s", q);
    static const char *noise[] = {"免费","官方","最新版","最新","正版","下载","手机版","客户端","官方版"};
    for (int i = 0; i < (int)(sizeof(noise)/sizeof(noise[0])); i++) {
        char *pos = strstr(tmp, noise[i]);
        while (pos) {
            size_t wl = strlen(noise[i]);
            memmove(pos, pos + wl, strlen(pos + wl) + 1);
            pos = strstr(tmp, noise[i]);
        }
    }
    cNorm(tmp, n2, sizeof(n2));

    for (int i = 0; i < (int)(sizeof(kKnownIds)/sizeof(kKnownIds[0])); i++) {
        char key[128];
        cNorm(kKnownIds[i].name, key, sizeof(key));
        if (strcmp(key, n1) == 0 || strcmp(key, n2) == 0) {
            snprintf(out, cap, "%s", kKnownIds[i].bid);
            if (shownName) snprintf(shownName, ncap, "(内置对照表)");
            return 1;
        }
    }
    return 0;
}

/* 只保留 URL 安全字符 */
static void urlEncode(const char *in, char *out, size_t cap) {
    static const char *hex = "0123456789ABCDEF";
    size_t k = 0;
    for (const unsigned char *p = (const unsigned char *)in; *p && k + 4 < cap; p++) {
        unsigned char c = *p;
        int safe = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ||
                   (c >= '0' && c <= '9') || c == '-' || c == '_' || c == '.' || c == '~';
        if (safe) out[k++] = (char)c;
        else {
            out[k++] = '%';
            out[k++] = hex[c >> 4];
            out[k++] = hex[c & 0xF];
        }
    }
    out[k] = 0;
}

/* 全局网络并发上限 128 路：查询（五区服×多名字）+ 图标下载共用一个闸门 */
static volatile int g_httpInFlight;
/* 带超时:槽位泄漏/死锁时不再无限自旋挂死查询线程,超时返回 0 调用方放弃本次请求。
   120s:单请求最长约 16s(两次 8s 尝试),大批排队也远小于此,超时基本可判异常。 */
static int httpAcquire(void) {
    for (long waitedMs = 0;; waitedMs += 2) {
        int cur = __sync_fetch_and_add(&g_httpInFlight, 0);
        if (cur < 128 && __sync_bool_compare_and_swap(&g_httpInFlight, cur, cur + 1)) return 1;
        if (waitedMs >= 120000) return 0;
        usleep(2000);
    }
}
static void httpRelease(void) {
    for (;;) {   /* 下溢钳制:计数不为负,防多 release 把闸门撑大 */
        int cur = __sync_fetch_and_add(&g_httpInFlight, 0);
        if (cur <= 0) return;
        if (__sync_bool_compare_and_swap(&g_httpInFlight, cur, cur - 1)) return;
    }
}

static int ceHostSuffix(const char *host, const char *suffix) {
    if (!host || !suffix) return 0;
    size_t hl = strlen(host), sl = strlen(suffix);
    if (hl < sl) return 0;
    const char *tail = host + hl - sl;
    for (size_t i = 0; i < sl; i++) {
        char a = tail[i], b = suffix[i];
        if (a >= 'A' && a <= 'Z') a += 32;
        if (b >= 'A' && b <= 'Z') b += 32;
        if (a != b) return 0;
    }
    return hl == sl || host[hl - sl - 1] == '.';
}
static id_t httpGetSyncStatus(const char *urlStr, int *statusOut) {
    if (statusOut) *statusOut = 0;
    id_t url = m1(K("NSURL"), "URLWithString:", ns(urlStr));
    if (!url) return NULL;
    id_t req = ((id_t(*)(id_t, SEL_T, id_t, unsigned long, double))objc_msgSend)(
        K("NSMutableURLRequest"), S("requestWithURL:cachePolicy:timeoutInterval:"), url, 0UL, 5.0);
    if (!req) return NULL;
    if (!httpAcquire()) return NULL;   /* 等槽位超时:放弃本次,不 release 未拿到的槽 */
    /* P4:ceHttpSync 返回 retained data。VPN分流:苹果域名(itunes/mzstatic)直连不走代理,挂VPN也能查/下图标;
       本管线调用方全是苹果接口与图标CDN,非苹果域名保持原样走代理。 */
    const char *host = respondsTo(url, "host") ? utf8(m0(url, "host")) : "";
    int appleDirect = ceHostSuffix(host, "apple.com") ||
                      ceHostSuffix(host, "mzstatic.com");
    id_t resp = NULL;
    id_t data = appleDirect ? ceHttpSyncDirect(req, &resp, 8.0) : ceHttpSync(req, &resp, 8.0);
    if (statusOut && resp && respondsTo(resp, "statusCode"))
        *statusOut = (int)mLL(resp, "statusCode");
    if (resp) v0(resp, "release");   /* ceHttpSync resp 是 retained */
    if (!data) {   /* 兜底路径同样走 session,不用 dataWithContentsOfURL 同步阻塞 */
        id_t req2 = ((id_t(*)(id_t, SEL_T, id_t, unsigned long, double))objc_msgSend)(
            K("NSMutableURLRequest"), S("requestWithURL:cachePolicy:timeoutInterval:"), url, 0UL, 5.0);
        id_t resp2 = NULL;
        data = req2 ? (appleDirect ? ceHttpSyncDirect(req2, &resp2, 8.0)
                                   : ceHttpSync(req2, &resp2, 8.0)) : NULL;
        if (statusOut && resp2 && respondsTo(resp2, "statusCode"))
            *statusOut = (int)mLL(resp2, "statusCode");
        if (resp2) v0(resp2, "release");
    }
    httpRelease();
    return data;
}
static id_t httpGetSync(const char *urlStr) {
    return httpGetSyncStatus(urlStr, NULL);
}

static int scoreOf(const char *q, const char *name, const char *seller, const char *bid) {
    char qn[256], nn[256], sn[256];
    cNorm(q, qn, sizeof(qn));
    cNorm(name ? name : "", nn, sizeof(nn));
    cNorm(seller ? seller : "", sn, sizeof(sn));
    int s = 20;
    if (strcmp(nn, qn) == 0) s = 100;
    else if (strstr(nn, qn) == nn) s = 82;           /* 以输入名开头 */
    else if (strstr(nn, qn)) s = 70;                  /* 包含 */
    else if (sn[0] && strstr(sn, qn)) s = 40;
    if (seller && (strstr(sn, "tencent") || strstr(sn, "bytedance") || strstr(sn, "alibaba") ||
                   strstr(sn, "baidu") || strstr(sn, "netease") || strstr(sn, "bilibili"))) s += 3;
    for (int i = 0; i < (int)(sizeof(kKnownIds)/sizeof(kKnownIds[0])); i++) {
        if (bid && strcmp(kKnownIds[i].bid, bid) == 0) { s += 6; break; }
    }
    if (hasVariantWord(nn) && !hasVariantWord(qn)) s -= 55;
    return s;
}

/* 查一个名字，把结果行写进 line；返回 1 表示查到 */

/* 判断输入是否是 Bundle ID / 标识片段形态：全 ASCII、字母开头、仅含字母数字 . - _
   如 com.tencent / com.tencent.xin / tencent；中文或含空格/标点的名字不算 */
static int isBundleIdQuery(const char *s) {
    if (!s || !s[0]) return 0;
    int ok = 1, hasDot = 0;
    if (!((s[0] >= 'a' && s[0] <= 'z') || (s[0] >= 'A' && s[0] <= 'Z'))) ok = 0;
    for (const char *p = s; *p; p++) {
        unsigned char c = (unsigned char)*p;
        if (c == '.') { hasDot = 1; continue; }
        if (!((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ||
              (c >= '0' && c <= '9') || c == '-' || c == '_')) { ok = 0; break; }
    }
    if (!ok) return 0;
    /* 纯字母且很短的（qq / wx / ali）按普通名字查，不当 ID 片段包含 */
    if (!hasDot && strlen(s) <= 4) return 0;
    return 1;
}

/* 不区分大小写的子串包含：标识片段通常小写，兼容大写输入 */
static int bidContains(const char *bid, const char *frag) {
    if (!bid || !frag || !frag[0]) return 0;
    size_t fl = strlen(frag);
    for (const char *p = bid; *p; p++) {
        size_t k = 0;
        while (k < fl) {
            char a = p[k], b = frag[k];
            if (a >= 'A' && a <= 'Z') a = (char)(a + 32);
            if (b >= 'A' && b <= 'Z') b = (char)(b + 32);
            if (a != b) break;
            k++;
        }
        if (k == fl) return 1;
    }
    return 0;
}

/* ===== 公司家族（腾讯系 / 阿里系 / 百度系 / 字节系）批量识别 ===== */
static const char *famTencentRoots[] = { "tencent", "qq", "weixin", "wechat", NULL };
static const char *famTencentCn[]   = { "腾讯", "微信", NULL };
static const char *famAliRoots[]    = { "alibaba", "aliyun", "alicloud", "taobao", "alipay",
                                        "antgroup", "alimama", "tmall", "ele", NULL };
static const char *famAliCn[]       = { "阿里", "淘宝", "支付宝", "蚂蚁", "天猫", NULL };
static const char *famBaiduRoots[]  = { "baidu", "quark", "haosou", "duokan", NULL };
static const char *famBaiduCn[]     = { "百度", "夸克", NULL };
static const char *famByteRoots[]   = { "bytedance", "ss.iphone", "volcengine", "snssdk",
                                        "douyin", "tiktok", "dragon.read", "xs.fm", "soda.music",
                                        "lemon.lv", "my.maya", "huoshan", "pipixia", "xt.retouch", NULL };
static const char *famByteCn[]      = { "字节", "抖音", "番茄", "剪映", "飞书", "汽水", NULL };

/* 仅公司/族名触发整批家族展开；具体产品品牌词（QQ/微信/淘宝…）走普通名字模糊匹配，不铺开整系 */
static const char *famTencentKeys[] = { "腾讯", "tencent", NULL };
static const char *famAliKeys[]     = { "阿里", "阿里巴巴", "alibaba", NULL };
static const char *famBaiduKeys[]   = { "百度", "baidu", NULL };
static const char *famByteKeys[]    = { "字节", "bytedance", "tiktok", NULL };

struct fam_t {
    const char *term;       /* 接口检索主词 */
    const char **keys;      /* 用户输入命中关键词 */
    const char **roots;     /* Bundle ID / 开发者名词根 */
    const char **cn;        /* 商店名中文品牌词 */
};
static const struct fam_t kFam[] = {
    { "tencent",   famTencentKeys, famTencentRoots, famTencentCn },
    { "阿里",      famAliKeys,     famAliRoots,     famAliCn },
    { "百度",      famBaiduKeys,   famBaiduRoots,   famBaiduCn },
    { "字节",      famByteKeys,    famByteRoots,    famByteCn },
};

/* 输入是否命中某公司家族:完整名优先,子串不截胡具体产品。
   归一化后与 key 相等,或 key+家族后缀(系/公司/集团/旗下/全部/所有/
   应用/软件/全家桶/app/apps)才展开;腾讯视频/百度网盘走普通查询。 */
static int familyMatch(const char *s) {
    if (!s || !s[0]) return -1;
    char n[256]; cNorm(s, n, sizeof(n));
    static const char *suf[] = {"系","公司","集团","旗下","全部","所有",
                                "应用","软件","全家桶","app","apps",NULL};
    for (int f = 0; f < (int)(sizeof(kFam) / sizeof(kFam[0])); f++) {
        for (int k = 0; kFam[f].keys[k]; k++) {
            char key[128]; cNorm(kFam[f].keys[k], key, sizeof(key));
            if (!strcmp(n, key)) return f;
            size_t kl = strlen(key);
            if (!strncmp(n, key, kl)) {
                for (int j = 0; suf[j]; j++)
                    if (!strcmp(n + kl, suf[j])) return f;
            }
        }
    }
    return -1;
}
/* root 须在 Bundle ID 分段开头或开发者名词边界,短 root(ele/qq)
   不再子串误命中无关词;qq 保留 qqmusic 类产品前缀形态。 */
static int famRootHit(const char *text, const char *root) {
    if (!text || !root || !root[0]) return 0;
    size_t rl = strlen(root);
    for (const char *p = text; *p; p++) {
        int boundary = (p == text) || p[-1] == '.' || p[-1] == '-' ||
                       p[-1] == '_' || p[-1] == ' ' || p[-1] == '/';
        if (!boundary) continue;
        size_t k = 0;
        while (k < rl && p[k]) {
            char a = p[k], b = root[k];
            if (a >= 'A' && a <= 'Z') a = (char)(a + 32);
            if (b >= 'A' && b <= 'Z') b = (char)(b + 32);
            if (a != b) break;
            k++;
        }
        if (k != rl) continue;
        char after = p[rl];
        if (!after || after == '.' || after == '-' || after == '_' ||
            after == ' ' || after == '/') return 1;
        if (rl >= 4) return 1;              /* 长 root 前缀形态可信 */
        if (!strcmp(root, "qq")) return 1;  /* qqmusic/qqmail */
    }
    return 0;
}
static int familyHit(const struct fam_t *f, const char *bid, const char *track, const char *seller) {
    if (!f) return 0;
    for (int i = 0; f->roots[i]; i++) {
        if (famRootHit(bid, f->roots[i])) return 1;
        if (seller && famRootHit(seller, f->roots[i])) return 1;
    }
    for (int i = 0; f->cn[i]; i++) {
        if (track && strstr(track, f->cn[i])) return 1;
    }
    return 0;
}

/* 模糊查询：同一个关键词把商店里相关的一批 App 都拿回来（按匹配度排序）
   每行： 输入名 \t BundleID \t 商店名 \t 开发者 \t 版本 \t 分数
   返回写入的行数（0 = 没查到） */
typedef struct { int sc; char bid[160]; char nm[200]; char sl[160]; char ver[80]; char art[700]; char region[8]; } cand_t;
/* 单区服查询任务：五区服各一线程并行 */
typedef struct { char url[900]; id_t arr; } RegionJob;
extern int pthread_join(unsigned long thread, void **retval);
static void *regionWorker(void *arg) {
    RegionJob *j = (RegionJob *)arg;
    id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
    trace("STEP q.net.begin");
    id_t data = httpGetSync(j->url);
    traceNum("STEP q.net.len=", data ? (int)lengthOf(data) : -1);
    if (data) {
        id_t root = ((id_t(*)(id_t, SEL_T, id_t, unsigned long, void *))objc_msgSend)(
            K("NSJSONSerialization"), S("JSONObjectWithData:options:error:"), data, 0UL, NULL);
        if (root && isKindOf(root, "NSDictionary")) {
            id_t a = m1(root, "objectForKey:", ns("results"));
            if (a && isKindOf(a, "NSArray") && countOf(a) > 0) { v0(a, "retain"); j->arr = a; }
        }
        v0(data, "release");
    }
    if (pool) v0(pool, "drain");
    return NULL;
}
typedef struct { cand_t *cd; int n; volatile int next; } IconJob;
static void *iconWorker(void *arg) {
    IconJob *j = (IconJob *)arg;
    for (;;) {
        int k = __sync_fetch_and_add(&j->next, 1);
        if (k >= j->n) break;
        id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
        if (j->cd[k].art[0]) saveIconFromArt(j->cd[k].bid, j->cd[k].art);
        if (pool) v0(pool, "drain");
    }
    return NULL;
}

/* ===== iOS 系统自带应用名录（Bundle ID 按 Apple 官方部署文档核实，大小写敏感）=====
   商店接口查不到系统应用，靠内置名录：关键词命中系统应用时只列系统应用，不混第三方结果 */
static const struct { const char *cn; const char *en; const char *alias; const char *bid; } kSystemApps[] = {
    {"电话", "Phone", "拨号", "com.apple.mobilephone"},
    {"信息", "Messages", "短信|imessage", "com.apple.MobileSMS"},
    {"FaceTime", "FaceTime", "视频通话", "com.apple.facetime"},
    {"相机", "Camera", "照相|拍照", "com.apple.camera"},
    {"照片", "Photos", "相册", "com.apple.mobileslideshow"},
    {"设置", "Settings", "", "com.apple.Preferences"},
    {"时钟", "Clock", "闹钟|秒表|计时器", "com.apple.mobiletimer"},
    {"天气", "Weather", "天气预报", "com.apple.weather"},
    {"地图", "Maps", "", "com.apple.Maps"},
    {"备忘录", "Notes", "笔记", "com.apple.mobilenotes"},
    {"提醒事项", "Reminders", "提醒|待办", "com.apple.reminders"},
    {"日历", "Calendar", "", "com.apple.mobilecal"},
    {"邮件", "Mail", "邮箱|电子邮件", "com.apple.mobilemail"},
    {"Safari", "Safari", "浏览器", "com.apple.mobilesafari"},
    {"App Store", "AppStore", "应用商店", "com.apple.AppStore"},
    {"健康", "Health", "", "com.apple.Health"},
    {"钱包", "Wallet", "", "com.apple.Passbook"},
    {"文件", "Files", "文件管理", "com.apple.DocumentsApp"},
    {"音乐", "Music", "", "com.apple.Music"},
    {"播客", "Podcasts", "podcast", "com.apple.podcasts"},
    {"电视", "TV", "appletv", "com.apple.tv"},
    {"图书", "Books", "电子书|ibooks", "com.apple.iBooks"},
    {"新闻", "News", "", "com.apple.news"},
    {"家庭", "Home", "家居", "com.apple.Home"},
    {"快捷指令", "Shortcuts", "捷径", "com.apple.shortcuts"},
    {"查找", "FindMy", "find my|查找设备", "com.apple.findmy"},
    {"语音备忘录", "VoiceMemos", "录音|录音机|voice memos", "com.apple.VoiceMemos"},
    {"计算器", "Calculator", "", "com.apple.calculator"},
    {"指南针", "Compass", "罗盘", "com.apple.compass"},
    {"测距仪", "Measure", "测量", "com.apple.measure"},
    {"放大器", "Magnifier", "放大镜", "com.apple.Magnifier"},
    {"翻译", "Translate", "", "com.apple.Translate"},
    {"无边记", "Freeform", "", "com.apple.freeform"},
    {"手记", "Journal", "日记", "com.apple.journal"},
    {"健身", "Fitness", "", "com.apple.Fitness"},
    {"Watch", "Watch", "applewatch|手表|苹果手表", "com.apple.Bridge"},
    {"通讯录", "Contacts", "联系人|电话簿", "com.apple.MobileAddressBook"},
    {"股市", "Stocks", "股票", "com.apple.stocks"},
    {"提示", "Tips", "使用技巧", "com.apple.tips"},
    {"iTunes Store", "iTunesStore", "itunes", "com.apple.MobileStore"},
    {"密码", "Passwords", "钥匙串", "com.apple.Passwords"},
    {"游戏", "Games", "applegames", "com.apple.games"},
    {"体育", "Sports", "", "com.apple.sports"},
    {"预览", "Preview", "", "com.apple.Preview"},
    {"邀请", "Invites", "", "com.apple.rsvp"},
    {"古典乐", "Classical", "古典音乐", "com.apple.music.classical"},
    {"Shazam", "Shazam", "听歌识曲", "com.shazam.Shazam"},
    {"支持", "Support", "applesupport", "com.apple.supportapp"},
    {"Apple Store", "AppleStore", "苹果商店|零售店", "com.apple.store.Jolly"},
    {"TestFlight", "TestFlight", "", "com.apple.TestFlight"},
    {"Swift Playgrounds", "SwiftPlaygrounds", "playgrounds|编程", "com.apple.Playgrounds"},
    {"Keynote", "Keynote", "讲演", "com.apple.Keynote"},
    {"Pages", "Pages", "文稿", "com.apple.Pages"},
    {"Numbers", "Numbers", "表格", "com.apple.Numbers"},
    {"库乐队", "GarageBand", "", "com.apple.mobilegarageband"},
    {"iMovie", "iMovie", "剪辑", "com.apple.iMovie"},
    {"Clips", "Clips", "", "com.apple.clips"},
    {"iCloud Drive", "iCloudDrive", "icloud|云盘", "com.apple.iCloudDriveApp"},
    {"开发者", "Developer", "wwdc", "developer.apple.wwdc-Release"},
    {"App Store Connect", "AppStoreConnect", "", "com.apple.AppStoreConnect"},
    {"Photo Booth", "PhotoBooth", "大头贴", "com.apple.Photo-Booth"},
};
#define SYS_APP_N ((int)(sizeof(kSystemApps) / sizeof(kSystemApps[0])))

/* 剥掉「苹果/ios/系统/自带」等前缀与「应用/app/软件」后缀，剩下的才是应用名本体；
   QQ音乐/腾讯地图这类第三方全名不剥、不反向包含，不会被系统名录截胡 */
static void sysStripQuery(const char *q, char *out, size_t cap) {
    cNorm(q, out, cap);
    static const char *pre[] = {"手机自带", "系统自带", "苹果手机", "iphone", "apple", "ios", "苹果", "系统", "自带"};
    static const char *suf[] = {"应用", "软件", "app"};
    int changed = 1;
    while (changed && out[0]) {
        changed = 0;
        for (int i = 0; i < (int)(sizeof(pre) / sizeof(pre[0])); i++) {
            size_t pl = strlen(pre[i]);
            if (strncmp(out, pre[i], pl) == 0) {
                memmove(out, out + pl, strlen(out + pl) + 1);
                changed = 1;
            }
        }
        for (int i = 0; i < (int)(sizeof(suf) / sizeof(suf[0])); i++) {
            size_t ol = strlen(out), sl = strlen(suf[i]);
            if (ol >= sl && strcmp(out + ol - sl, suf[i]) == 0) {
                out[ol - sl] = 0;
                changed = 1;
            }
        }
    }
}

/* 单个名字段（中文名/英文名/别名段）对查询的匹配分：100 精确 / 90 前缀 / 80 包含 / 0 不中 */
static int sysSegScore(const char *seg, const char *q, int allowPartial) {
    char sn[160];
    cNorm(seg, sn, sizeof(sn));
    if (!sn[0] || !q[0]) return 0;
    if (strcmp(sn, q) == 0) return 100;
    if (!allowPartial) return 0;
    if (strstr(sn, q) == sn) return 90;
    if (strstr(sn, q)) return 80;
    return 0;
}

static int sysAppScore(int idx, const char *q, int allowPartial) {
    int best = sysSegScore(kSystemApps[idx].cn, q, allowPartial);
    int s = sysSegScore(kSystemApps[idx].en, q, allowPartial);
    if (s > best) best = s;
    /* 别名以 | 分段逐段比 */
    const char *a = kSystemApps[idx].alias;
    while (a && *a) {
        const char *bar = strchr(a, '|');
        size_t ll = bar ? (size_t)(bar - a) : strlen(a);
        char seg[96];
        if (ll > 0 && ll < sizeof(seg)) {
            memcpy(seg, a, ll);
            seg[ll] = 0;
            s = sysSegScore(seg, q, allowPartial);
            if (s > best) best = s;
        }
        if (!bar) break;
        a = bar + 1;
    }
    return best;
}

/* 系统应用查询：命中返回写入行数（只列系统应用）；未命中返回 0，走原联网查询 */
static int systemQuery(const char *name, char *out, size_t cap) {
    char q[256];
    sysStripQuery(name, q, sizeof(q));
    int scores[96];
    for (int i = 0; i < SYS_APP_N && i < 96; i++) scores[i] = 0;

    if (!q[0]) {
        /* 只输入「系统应用/苹果/ios/自带」等：列全部系统应用 */
        char raw[256];
        cNorm(name, raw, sizeof(raw));
        if (!raw[0]) return 0;
        if (strcmp(raw, "应用") == 0 || strcmp(raw, "app") == 0 || strcmp(raw, "软件") == 0) return 0;
        for (int i = 0; i < SYS_APP_N && i < 96; i++) scores[i] = 70;
    } else if (strchr(name, '.') && isBundleIdQuery(name) && bidContains(name, "apple")) {
        /* com.apple.xxx 形态：按 Bundle ID 片段列系统应用 */
        for (int i = 0; i < SYS_APP_N && i < 96; i++)
            if (bidContains(kSystemApps[i].bid, name)) scores[i] = 95;
    } else {
        /* 先精确：有精确命中只列精确的（如「音乐」只列 Apple 音乐，不带古典乐） */
        int anyExact = 0;
        for (int i = 0; i < SYS_APP_N && i < 96; i++) {
            scores[i] = sysAppScore(i, q, 0);
            if (scores[i] == 100) anyExact = 1;
        }
        if (!anyExact) {
            /* 部分匹配门槛：至少 2 个汉字或 3 个字母，单个汉字不触发 */
            int allowPartial = (strlen(q) >= 6) || (strlen(q) >= 3 && (unsigned char)q[0] < 0x80);
            if (!allowPartial) return 0;
            for (int i = 0; i < SYS_APP_N && i < 96; i++)
                scores[i] = sysAppScore(i, q, 1);
        }
    }

    int order[96], n = 0;
    for (int i = 0; i < SYS_APP_N && i < 96; i++)
        if (scores[i] > 0) order[n++] = i;
    if (n == 0) return 0;
    for (int i = 1; i < n; i++) {
        int key = order[i], j = i - 1;
        while (j >= 0 && scores[order[j]] < scores[key]) { order[j + 1] = order[j]; j--; }
        order[j + 1] = key;
    }
    size_t used = 0;
    int rows = 0;
    out[0] = 0;
    for (int k = 0; k < n; k++) {
        int i = order[k];
        char nameC[256]; ceCleanField(nameC, sizeof(nameC), name);
        int w = snprintf(out + used, cap - used, "%s\t%s\t%s\tApple 系统应用\t-\t%d\tsys\n",
                         nameC, kSystemApps[i].bid, kSystemApps[i].cn, scores[i]);
        if (w <= 0 || (size_t)w >= cap - used) break;
        used += (size_t)w;
        rows++;
    }
    return rows;
}

#define CAND_MAX 96
static int queryCandidates(const char *name, char *out, size_t cap, int maxCand) {
    if (cap < 600) return 0;
    out[0] = 0;
    /* 系统应用关键词：只列 iOS 系统自带应用 ID，不联网、不混第三方结果 */
    { int sysRows = systemQuery(name, out, cap); if (sysRows > 0) return sysRows; }
    int idQuery = isBundleIdQuery(name);
    int fam = familyMatch(name);
    char bid[200], shown[200];
    bid[0] = shown[0] = 0;
    /* 家族族词（腾讯系/百度…）要列整批，不被内置对照表的单条精确命中截胡 */
    if (fam < 0 && knownLookup(name, bid, sizeof(bid), shown, sizeof(shown))) {
        char nameC[256]; ceCleanField(nameC, sizeof(nameC), name);
        snprintf(out, cap, "%s\t%s\t%s\t%s\t%s\t100\tcn\n", nameC, bid, nameC, "内置对照表", "-");
        return 1;
    }

    const char *termWord = (fam >= 0) ? kFam[fam].term : name;
    char enc[512];
    urlEncode(termWord, enc, sizeof(enc));
    /* ID / 家族形态：多取候选（再按前缀或家族词根筛）；普通名字形态：放宽到 18 条，避免中文高相关应用被截断 */
    int wide = (idQuery || fam >= 0);
    /* 多接口兜底：国区无返回依次换美区/港区/台区/日区，任一有结果即用 */
    static const char *kCountries[5] = { "cn", "us", "hk", "tw", "jp" };
    id_t arrs[5] = { NULL, NULL, NULL, NULL, NULL };
    /* 五区服并行发出（全局闸门封顶 128 路），不再逐区串行等 */
    {
        RegionJob jobs[5];
        unsigned long ths[4] = {0, 0, 0, 0};
        for (int ci = 0; ci < 5; ci++) {
            snprintf(jobs[ci].url, sizeof(jobs[ci].url),
                     "https://itunes.apple.com/search?term=%s&country=%s&entity=software&limit=%d",
                     enc, kCountries[ci], wide ? 100 : 18);
            jobs[ci].arr = NULL;
        }
        for (int ci = 1; ci < 5; ci++)
            if (pthread_create(&ths[ci - 1], NULL, regionWorker, &jobs[ci]) != 0) ths[ci - 1] = 0;
        regionWorker(&jobs[0]);
        for (int ci = 1; ci < 5; ci++) {
            if (ths[ci - 1]) pthread_join(ths[ci - 1], NULL);
            else regionWorker(&jobs[ci]);   /* 线程没起来就本线程补查，不丢区服 */
        }
        for (int ci = 0; ci < 5; ci++) arrs[ci] = jobs[ci].arr;
    }
    if (!arrs[0] && !arrs[1] && !arrs[2] && !arrs[3] && !arrs[4]) return 0;

    cand_t *cd = (cand_t *)malloc(sizeof(cand_t) * CAND_MAX);
    if (!cd) {
        for (int ci = 0; ci < 5; ci++) if (arrs[ci]) v0(arrs[ci], "release");
        return 0;
    }
    int cn = 0;
    /* 区服配额两轮:首轮每区保底 CAND_MAX/5,次轮再填满总上限,
       国区高分再多也填不满五区名额。 */
    int kept[5] = {0,0,0,0,0}, lowKept[5] = {0,0,0,0,0};
    unsigned long nextIdx[5] = {0,0,0,0,0};
    for (int pass = 0; pass < 2 && cn < CAND_MAX; pass++) {
    for (int ci = 0; ci < 5 && cn < CAND_MAX; ci++) {
    if (!arrs[ci]) continue;
    unsigned long n = countOf(arrs[ci]);
    for (unsigned long i = nextIdx[ci]; i < n && cn < CAND_MAX; i++) {
        if (pass == 0 && kept[ci] >= CAND_MAX / 5) { nextIdx[ci] = i; break; }
        nextIdx[ci] = i + 1;
        id_t it = atIndex(arrs[ci], i);
        if (!it || !isKindOf(it, "NSDictionary")) continue;
        const char *b = utf8(m1(it, "objectForKey:", ns("bundleId")));
        const char *t = utf8(m1(it, "objectForKey:", ns("trackName")));
        const char *sl = utf8(m1(it, "objectForKey:", ns("sellerName")));
        const char *v = utf8(m1(it, "objectForKey:", ns("version")));
        if (!b || !b[0] || strlen(b) >= sizeof(cd[0].bid)) continue;
        int sc;
        if (idQuery) {
            if (!bidContains(b, name)) continue;
            size_t nl = strlen(name), pref = 1;
            for (size_t k = 0; k < nl; k++) {
                char a2 = b[k], c = name[k];
                if (a2 >= 'A' && a2 <= 'Z') a2 = (char)(a2 + 32);
                if (c >= 'A' && c <= 'Z') c = (char)(c + 32);
                if (a2 != c) { pref = 0; break; }
            }
            sc = pref ? 90 : 70;
        } else if (fam >= 0) {
            if (!familyHit(&kFam[fam], b, t, sl)) continue;
            sc = 72;
        } else {
            sc = scoreOf(name, t, sl, b);
            if (sc < 30 && lowKept[ci] >= 12) continue;
            if (sc < 30) lowKept[ci]++;
        }
        int dup = 0;
        for (int k = 0; k < cn; k++)
            if (!strcmp(cd[k].bid, b) &&
                !strcmp(cd[k].region, kCountries[ci])) { dup = 1; break; }
        if (dup) continue;
        cd[cn].sc = sc;
        ceCleanField(cd[cn].bid, sizeof(cd[cn].bid), b);
        ceCleanField(cd[cn].nm, sizeof(cd[cn].nm), t ? t : "-");
        ceCleanField(cd[cn].sl, sizeof(cd[cn].sl), sl ? sl : "-");
        ceCleanField(cd[cn].ver, sizeof(cd[cn].ver), v ? v : "-");
        const char *art = utf8(m1(it, "objectForKey:", ns("artworkUrl100")));
        ceCleanField(cd[cn].art, sizeof(cd[cn].art), art ? art : "");
        snprintf(cd[cn].region, sizeof(cd[cn].region), "%s", kCountries[ci]);
        cn++; kept[ci]++;
    }
    }
    }
    for (int ci = 0; ci < 5; ci++) if (arrs[ci]) v0(arrs[ci], "release");
    if (cn == 0) { free(cd); return 0; }

    /* 按匹配度从高到低排（候选数量很小，插入排序足够） */
    for (int i = 1; i < cn; i++) {
        cand_t key = cd[i];
        int j = i - 1;
        while (j >= 0 && cd[j].sc < key.sc) { cd[j + 1] = cd[j]; j--; }
        cd[j + 1] = key;
    }

    if (maxCand <= 0) maxCand = wide ? CAND_MAX : 8;
    if (maxCand > cn) maxCand = cn;
    /* 输出选择同样保底:每区先留 maxCand/5(至少1)个名额,再按分填满,
       防排序后国区占满 maxCand。选完按分重排展示。 */
    {
        int quota = maxCand / 5; if (quota < 1) quota = 1;
        int sel[CAND_MAX], sn = 0;
        char picked[CAND_MAX]; memset(picked, 0, sizeof(picked));
        for (int ci = 0; ci < 5 && sn < maxCand; ci++) {
            int got = 0;
            for (int k = 0; k < cn && sn < maxCand && got < quota; k++) {
                if (picked[k] || strcmp(cd[k].region, kCountries[ci]))
                    continue;
                picked[k] = 1; sel[sn++] = k; got++;
            }
        }
        for (int k = 0; k < cn && sn < maxCand; k++)
            if (!picked[k]) { picked[k] = 1; sel[sn++] = k; }
        cand_t *tmp = (cand_t *)malloc(sizeof(cand_t) * (size_t)sn);
        if (tmp) {
            for (int k = 0; k < sn; k++) tmp[k] = cd[sel[k]];
            for (int i = 1; i < sn; i++) {
                cand_t key = tmp[i]; int j = i - 1;
                while (j >= 0 && tmp[j].sc < key.sc) {
                    tmp[j + 1] = tmp[j]; j--;
                }
                tmp[j + 1] = key;
            }
            memcpy(cd, tmp, sizeof(cand_t) * (size_t)sn);
            free(tmp);
            maxCand = sn;
        }
    }
    /* 官方图标并行缓存（每名 8 路，全局闸门封顶 128），不再逐张串行下载拖住搜索 */
    {
        IconJob ij; ij.cd = cd; ij.n = maxCand; ij.next = 0;
        int nw = maxCand < 8 ? maxCand : 8;
        unsigned long ths[7] = {0,0,0,0,0,0,0};
        for (int w = 1; w < nw; w++)
            if (pthread_create(&ths[w - 1], NULL, iconWorker, &ij) != 0) ths[w - 1] = 0;
        iconWorker(&ij);
        for (int w = 1; w < nw; w++) if (ths[w - 1]) pthread_join(ths[w - 1], NULL);
    }
    size_t used = 0;
    int rows = 0;
    for (int k = 0; k < maxCand; k++) {
        char nameC[256]; ceCleanField(nameC, sizeof(nameC), name);
        int w = snprintf(out + used, cap - used, "%s\t%s\t%s\t%s\t%s\t%d\t%s\n",
                         nameC, cd[k].bid, cd[k].nm, cd[k].sl, cd[k].ver, cd[k].sc, cd[k].region);
        if (w <= 0 || (size_t)w >= cap - used) break;
        used += (size_t)w;
        rows++;
    }
    free(cd);
    return rows;
}
