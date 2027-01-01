/* IDIconStudio 3.0 宿主 C API:dualchat 新核心 -> 宿主壳。
   宿主实现在 src/modules/36b-chat-core.inc.m。aiIdx 与宿主
   kMxAssistants 同序:0 Muse 1 豆包 2 DeepSeek 3 Kimi 4 Gemini 5 ChatGPT 6 千问。 */
#ifndef DA_HOST_H
#define DA_HOST_H
#ifdef __cplusplus
extern "C" {
#endif
/* 液态玻璃:宿主 applyGlassUnified(真 UIGlassEffect,问问 Muse 白玻璃) */
void daHostApplyGlass(void *view, double radius);
/* 状态短词:kind 0信息 1生成中 2完成 3失败(状态气泡+名字卡副行) */
void daHostStatus(int aiIdx, const char *text, int kind);
/* 每 AI 状态回写:generating/loggedIn(-1确认中0未登录1已登录)/当前对话标题 */
void daHostState(int aiIdx, int generating, int loggedIn, const char *title);
/* 后台 AI 回复完成:未读角标+1(当前 AI 由宿主忽略) */
void daHostUnread(int aiIdx);
/* build192 清除全部历史进度:state 0进行 1完成 2部分失败 */
void daHostClearAllProgress(int aiIdx, int done, int total, int remaining, int failed, int state, const char *message);
/* 左卡数据变化(会话/sideItems):宿主刷新左卡内容 */
void daHostLeftRefresh(int aiIdx);
/* build334 左卡内提示(删除失败等):只在左侧页面提示,不影响主界面 */
void daHostLeftNote334(int aiIdx, const char *message);
/* build205 左抽屉关落位后6s窗:1=消息回调只缓存不reload/不notify
   (落位后2-4s静默死,常驻桥回调消息路此前无门);窗外0照常 */
int daHostDrawerCloseWindow(void);
/* build206 关窗剩余秒数(0=窗外):消息回调缓存到期回放,不丢历史加载 */
double daHostDrawerCloseWindowRemaining(void);
/* build338 左卡打开/横滑中:只开左卡不触发全量加载 */
int daHostDrawerOpen338(void);
/* build205 常驻回调面包屑(doReload/玻璃全扫定案用) */
void daHostCrumb(const char *msg);
/* 网页层(登录/云电脑/blob 播放)显隐请求:on=1 展开 */
void daHostWebLayer(int aiIdx, int on, int automatic);
/* 云电脑状态 */
void daHostCloud(int aiIdx, int on);
/* 开关胶囊状态变化:宿主刷新输入框开关胶囊 */
void daHostToggleSync(int aiIdx);
/* 开关桥验证终态:VC didChangeToggle 回滚落定后调用,on 为落定后
   真值(found=false 时为回滚后的本地态,不是桥上报的期望值),
   found=桥是否找到并验证了该开关。宿主(38)据此对登记过的
   pending 请求 emit 终态 ok/失败回滚;无 pending 的自发
   toggleState(页面加载同步)也 emit 普通状态同步给网页。 */
void daHostToggleResult(int aiIdx, const char *name, int on, int found);
/* 附件组预览:kind 1图片 2文件 3视频 4音频;idx 为点中下标 */
void daHostPreviewGroup(const char **urls, const char **names,
                        const int *kinds, int n, int idx,
                        int aiIdx, int msgIdx);
/* URL 下载(带 cookie/进度/落 muse-downloads/完成去向) */
void daHostDownload(const char *url, const char *name, int kind);
/* WKDownload 落点:宿主按当前下载目录(默认 muse-downloads/用户指定)
   清洗建议名、同名加时间戳,回填完整路径与落盘名;失败回 0。
   完成/失败统一走宿主下载记录+去向,不静默吞。 */
int daHostDownloadDestination(const char *suggested, char *outPath,
                              int pathCap, char *outName, int nameCap);
void daHostDownloadFinished(const char *path, const char *name,
                            int ok, const char *message);
/* 文本文件保存(代码下载):落下载目录+记录+分享去向 */
void daHostSaveTextFile(const char *name, const char *content);
/* 外开链接(Markdown 链接/来源) */
void daHostOpenURL(const char *url);
/* 运行预览:宿主快捷栏弹窗容器(同位置/动画,无衔接尖) build179 */
void daHostRunPreview(const char *html);
/* build181 消息链接/来源:快捷按钮同款弹窗内浏览器打开,不跳出App */
void daHostOpenLink(const char *url);
/* build182 搜索结果弹窗:快捷弹窗同款,条目站点|日期/标题/摘要/序号,点条目浏览器弹窗 */
void daHostSourcesPopup(const char **titles, const char **sites, const char **dates,
                        const char **snippets, const char **urls, int n);
/* build211 视频弹窗进出:控制面板 presentModal/dismissModal 同动画+液态玻璃 */
void daHostVideoPopupPresent(void *mask, void *card);
void daHostVideoPopupDismiss(void *mask, void *card);
/* 宿主根 VC(present 编辑重发等) */
void *daHostRootVC(void);
/* 深色模式 1/0 */
int daHostDark(void);
/* build241 系统主题色RGB+代次:粒子/气泡文字跟随,换主题代次变 */
int daHostTheme241(double *r, double *g, double *b);
/* build235 输入框窗口坐标(发送动画从输入框飞出起点),无输入框回0 */
int daHostInputRect(double *x, double *y, double *w, double *h);
/* build238 发送克隆盖住整条输入胶囊时隐藏真输入栏,展开时恢复 */
void daHostInputBarSetHidden238(int hidden);
/* build314 六家网页系统表单条(^v勾)压制:宿主运行时把WKContentView
   类链inputAccessoryView恒换nil;六桥创建/加载完成/登录展开/发送填字前
   调用,类缺失安全跳过,不reloadInputViews不扰第三方键盘。 */
void daHostKillWKAccessory314(void *web);
/* build431 六 AI 焦点门:可见登录层登记/摘除、显式发送窗口武装、
   后台定格交还第一响应。后台网页 autofocus 不得抢键盘;发送填字
   与登录层输入照常。 */
void daHostFocusGateSetVisible431(void *web, int on);
void daHostFocusGateArmSend431(void *web, double seconds);
void daHostFocusGateResign431(void *web);
/* build241 输入胶囊玻璃快照(+1 retain,调用方release),失败NULL */
void *daHostInputSnapshot241(void);
#ifdef __cplusplus
}
#endif
/* build328 发送轨迹单一算法:粒子与气泡本体共用同一函数/同一时序,
   不得各写一份。吸入0.34s(缩圆260+圆停80)后放出0.44s,
   时间律smootherstep五次(两端速度/加速度归零),空间律三次贝塞尔
   S曲线:C1在箭头尖正上方沿箭头方向垂直射出(升幅随距离),
   C2在落点左上方水平趋近。粒子落点=各字形点,气泡落点=气泡中心,
   同公式同参数只落点不同,气泡恒跟随粒子轨迹同拍。 */
#define DA_SEND_SUCK328 0.34
#define DA_SEND_RELEASE328 0.44
static inline double daSendSmoother328(double t){
    if(t<0)t=0; if(t>1)t=1; return t*t*t*(t*(t*6-15)+10); }
static inline double daSendSqrt328(double v){
    if(v<=0)return 0; double x=v>1?v:1;
    for(int i=0;i<6;i++)x=0.5*(x+v/x); return x; }
static inline void daSendCurve328(double tipX,double tipY,
    double destX,double destY,double p,double startX,double startY,
    double *outX,double *outY){
    double ddx=destX-tipX, ddy=tipY-destY;
    double dist=daSendSqrt328(ddx*ddx+ddy*ddy);
    double lift=dist*0.38; if(lift<40)lift=40; if(lift>96)lift=96;
    double appr=ddx*0.32; if(appr<24)appr=24; if(appr>90)appr=90;
    double c1x=tipX+ddx*0.08, c1y=tipY-lift;
    double c2x=destX-appr;
    double c2y=destY-(ddy*0.18>44?44:(ddy*0.18<10?10:ddy*0.18));
    double q=1-p;
    *outX=q*q*q*startX+3*p*q*q*c1x+3*p*p*q*c2x+p*p*p*destX;
    *outY=q*q*q*startY+3*p*q*q*c1y+3*p*p*q*c2y+p*p*p*destY; }
#endif
