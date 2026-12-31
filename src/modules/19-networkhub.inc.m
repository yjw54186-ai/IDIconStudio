/* 2.7 Network Hub(紫序 LilaShift)线路面板占位层。
   idstudio 自有隧道(19-vpn/tunnel.m)已全部删除。
   真隧道 = NetworkHubCore(Swift)+NetworkHubPacketTunnel+Go NetworkHubTunnelCore,
   本地 Linux 交叉编译无法编 Swift/Go,须 macOS 云编译接入(见仓库 workflow)。
   本地包此处只保留面板入口与状态占位,不假装已连通。
   GPL-3.0: LilaShift (fafa888uk/LilaShift-3.0), sing-box GPL-3.0-or-later。 */
/* 节点数:原生网络中心资料库加密,计数落盘 idhub.nodeCount.v1
   (NetworkHubModel.library didSet 写)。旧版 g_vpnN 从未被赋值,
   统计/日志/入口永远显示节点 0 个。每次读落盘值,不缓存。 */
static int vpnNodeCount(void) {
    id_t ud = m0(K("NSUserDefaults"), "standardUserDefaults");
    if (!ud || !respondsTo(ud, "integerForKey:")) return 0;
    long n = (long)((long long (*)(id_t, SEL_T, id_t))objc_msgSend)(
        ud, S("integerForKey:"), ns("idhub.nodeCount.v1"));
    return n > 0 ? (int)n : 0;
}
static id_t g_vpnModeBtn[2];
static void vpnPersistFieldOnClose(void) { /* 订阅字段由 NetworkHubCore 持久化 */ }
static void onVpnFetchDone(id_t self, SEL_T cmd) { (void)self; (void)cmd; }
static void onVpnPingDone(id_t self, SEL_T cmd) { (void)self; (void)cmd; }
static void onTunnelWatchdog(id_t self, SEL_T cmd, id_t sender) { (void)self; (void)cmd; (void)sender; }
static void onTunnelStatusChanged(id_t self, SEL_T cmd, id_t sender) { (void)self; (void)cmd; (void)sender; }
static void onTunnelRetry(id_t self, SEL_T cmd, id_t sender) { (void)self; (void)cmd; (void)sender; }
static void onTunnelExitVerify(id_t self, SEL_T cmd, id_t sender) { (void)self; (void)cmd; (void)sender; }
static void onTunnelConnPoll(id_t self, SEL_T cmd, id_t sender) { (void)self; (void)cmd; (void)sender; }
static void vpnBuildInto(id_t card, double cw, double ch, double top) {
    (void)ch;
    double x = 20.0, w = cw - 40.0, y = top + 8.0;
    id_t hero = initFrame(C("UIView"), RECT(x, y, w, 92));
    v1(hero, "setBackgroundColor:", ceTint());
    roundView(hero, 20.0);
    vBool(hero, "setUserInteractionEnabled:", 0);
    v1(card, "addSubview:", hero);
    newLabel(hero, 16, 14, w - 32, 24, "Network Hub", 17.5, 0.36, ceInk());
    newLabel(hero, 16, 42, w - 32, 20, "线路 · Muse / Gemini / ChatGPT 走线路", 12.5, 0.0, ceMuted());
    newLabel(hero, 16, 62, w - 32, 20, "豆包 / DeepSeek / Kimi 直连", 12.5, 0.0, ceMuted());
    y += 108.0;
    const char *rows[4] = {"订阅", "节点", "分流规则", "延迟测试"};
    const char *subs[4] = {"云编译版接入 NetworkHubCore 后可添加",
                           "暂无节点", "AI 分流规则随隧道核心下发", "接入后可用"};
    for (int i = 0; i < 4; i++) {
        id_t row = initFrame(C("UIView"), RECT(x, y, w, 58));
        v1(row, "setBackgroundColor:", ceCard());
        roundView(row, 16.0);
        vBool(row, "setUserInteractionEnabled:", 0);
        v1(card, "addSubview:", row);
        newLabel(row, 16, 9, w - 32, 22, rows[i], 15.0, 0.30, ceInk());
        newLabel(row, 16, 32, w - 32, 18, subs[i], 12.0, 0.0, ceMuted());
        y += 68.0;
    }
    newLabel(card, x, y + 2, w, 36,
             "本地包未含隧道扩展;完整版经 macOS 云编译打包,企业/p12 签名。",
             11.5, 0.0, ceMuted());
}
