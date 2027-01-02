/* ---------- 头像/标题/状态 ---------- */
static void dbAvatarLocalPath(char *out, size_t cap) {
    snprintf(out, cap, "%s/Documents/exports/muse-avatar3.img", g_root);
}
/* build282 头像白圆根因:快照裁到头像外白页(面板chip近白+顶部淡边
   直边)仍过旧len>=3000门落poster,dbAvatarImg本地无条件优先,
   坏图永久白圆。改内容校验:32x32采样非白占比+中心区非白占比,
   快照落盘前验、本地poster读时验,坏图删掉回随包图自愈。 */
static int dbAvatarImgReal282(id_t img, int *allPct, int *ctrPct) {
    if (allPct) *allPct = -1; if (ctrPct) *ctrPct = -1;
    if (!img || !respondsTo(img, "CGImage")) return 0;
    void *cg = (void *)m0(img, "CGImage");
    if (!cg) return 0;
    typedef void (*DrawFn282)(void *, CGRect_t, void *);
    static DrawFn282 draw282;
    if (!draw282) {
        void *h = dlopen("/System/Library/Frameworks/CoreGraphics.framework/CoreGraphics",
                         RTLD_NOW_LAZY);
        if (h) draw282 = (DrawFn282)dlsym(h, "CGContextDrawImage");
    }
    if (!draw282) return 1; /* 校验不可用不误杀真头像 */
    unsigned char buf[32 * 32 * 4];
    memset(buf, 0xFF, sizeof(buf)); /* 透明像素按白底计,不冒充内容 */
    void *space = CGColorSpaceCreateDeviceRGB();
    void *ctx = space ? CGBitmapContextCreate(buf, 32, 32, 8, 128, space, 1u)
                      : NULL;
    if (space) CGColorSpaceRelease(space);
    if (!ctx) return 1;
    draw282(ctx, RECT(0, 0, 32, 32), cg);
    CGContextRelease(ctx);
    int all = 0, ctr = 0;
    for (int y = 0; y < 32; y++) for (int x = 0; x < 32; x++) {
        unsigned char *p = buf + (y * 32 + x) * 4;
        int mn = p[0] < p[1] ? p[0] : p[1]; if (p[2] < mn) mn = p[2];
        if (mn < 232) { all++; if (x >= 8 && x < 24 && y >= 8 && y < 24) ctr++; }
    }
    if (allPct) *allPct = all * 100 / 1024;
    if (ctrPct) *ctrPct = ctr * 100 / 256;
    return all * 100 / 1024 >= 12 && ctr * 100 / 256 >= 10;
}
static id_t dbAvatarImg(void) {
    static int purged = 0;
    if (!purged) { purged = 1;   /* 旧错头像缓存强制弃用（购物车/文件图标） */
        char op[MAX_PATH];
        snprintf(op, sizeof(op), "%s/Documents/exports/muse-avatar.img", g_root); unlink(op);
        snprintf(op, sizeof(op), "%s/Documents/exports/muse-avatar2.img", g_root); unlink(op);
        appLog("头像: 旧缓存已弃用,只显占位或真头像");
    }
    char lp[MAX_PATH]; dbAvatarLocalPath(lp, sizeof(lp));
    if (access(lp, F_OK) == 0) {
        /* 本地头像缓存按 mtime+size 失效:文件被新头像覆盖即重读,不显旧图;
           未变直接返缓存,不每帧读盘解码 */
        static id_t cachedImg; static double cachedMtime; static long long cachedSize = -1;
        double mt = 0; long long fsz = -1;
        id_t fm = filesDefaultManager();
        id_t attrs = fm ? m2(fm, "attributesOfItemAtPath:error:", ns(lp), NULL) : NULL;
        if (attrs && respondsTo(attrs, "objectForKey:")) {
            id_t md = m1(attrs, "objectForKey:", ns("NSFileModificationDate"));
            if (md) mt = mDouble(md, "timeIntervalSince1970");
            id_t sd = m1(attrs, "objectForKey:", ns("NSFileSize"));
            if (sd) fsz = mLL(sd, "longLongValue");
        }
        if (fsz > 8LL * 1024 * 1024) {
            /* 头像缓存上限:超 8MB 必是抓错文件/整页截图,删掉不解码
               (大图解码峰值内存几十 MB,头像位只有几十 pt) */
            unlink(lp);
            if (cachedImg) { v0(cachedImg, "release"); cachedImg = NULL;
                             cachedSize = -1; }
            appLog("头像: 缓存超上限已删 size=%lld", fsz);
        } else if (cachedImg && mt == cachedMtime && fsz == cachedSize) {
            g_dbAvatarReady = 1; return cachedImg;
        }
        id_t img = access(lp, F_OK) == 0
                 ? m1(K("UIImage"), "imageWithContentsOfFile:", ns(lp)) : NULL;
        if (img) {
            int ap282 = -1, cp282 = -1;
            if (!dbAvatarImgReal282(img, &ap282, &cp282)) {
                /* build282 存量坏poster(白圆)自愈:删文件回随包图,
                   下次快照验过才重落;日志带采样占比定案 */
                unlink(lp); g_dbAvatarReady = 0;
                if (cachedImg) { v0(cachedImg, "release"); cachedImg = NULL;
                                 cachedSize = -1; }
                crumbLog("build282 头像坏poster已删 all=%d%% ctr=%d%% size=%lld",
                         ap282, cp282, fsz);
                img = NULL;
            }
        }
        if (img) {
            v0(img, "retain");
            if (cachedImg) v0(cachedImg, "release");
            cachedImg = img;
            /* build282 attrs读失败(mt=0/fsz=-1)不写缓存键防恒命中旧图 */
            cachedMtime = (mt > 0 && fsz >= 0) ? mt : -1;
            cachedSize = (mt > 0 && fsz >= 0) ? fsz : -2;
            g_dbAvatarReady = 1; return img;
        }
        if (cachedImg) { v0(cachedImg, "release"); cachedImg = NULL; cachedSize = -1; }
    }
    static id_t img;
    if (!img) {
        id_t bnd = m0(K("NSBundle"), "mainBundle");
        id_t ap = bnd ? mOO(bnd, "pathForResource:ofType:",
                            ns("muse-avatar"), ns("png")) : NULL;
        img = ap ? m1(K("UIImage"), "imageWithContentsOfFile:", ap) : NULL;
        if (img) v0(img, "retain");
    }
    return img;
}
/* ---------- 双浏览器头像(11:50用户纠正) ----------
   原顶部头像是 UIImageView 静态图(dbAvatarView),抓图落盘再贴,动画
   跟不了、也不是浏览器控件。现顶部头像控件本身换成第二个 WKWebView:
   与主网页共用 defaultDataStore 登录态;标识符设为手机(iPhone UA +
   手机内容模式 + 390 版式,11:55用户纠正:桌面标识下网页不显顶部
   头像)加载 muse.ai,JS 实时定位网页顶部头像(img/video/canvas),把整页
   transform 平移缩放使头像正好填满 68pt 圆,原生 layer 圆角裁切。
   头像 DOM 本体活着,网页里怎么动这里同步怎么动(实时动画跟随)。
   另一个浏览器是网页版主窗 g_dbWeb:打开网页版时本头像浏览器随
   名状态胶囊同组向上隐藏(dbTopCapWebSync),收起落回。JS 定位不到
   头像(未登录/落地页)时回报 found=0,原生 alpha=0.01 只显玻璃底圈,
   不把登录页左上角裁进圆里。 avatar.web
   头像动画不跟随(12:30真机:网页版头像在动,顶部头像静止,问是不是
   杀进程):没杀进程、没 stopLoading。头像窗此前三处被网页当后台:
   ①不吃触摸永无用户手势,配置又没放开自动播放,video 头像在主窗
   点过就能播、头像窗被自动播放策略按住;②可见垫片弱于主窗(只报
   hidden/visibilityState,没 hasFocus、没拦 visibilitychange),站点
   按失焦/隐藏暂停头像动画;③打开网页版时退让组把头像 alpha 写 0,
   WebKit 停渲染/rAF,落回后站点动画循环未必自己重启。另 tick 每
   350ms 无条件重设 viewport meta,可能触发页面 resize 重渲染、动画
   反复回首帧。现四处对齐主窗:自动播放全放开、可见/焦点垫片同
   主窗且 documentStart 全 frame 注入、头像 alpha 永不写 0 只写
   0.01、viewport/overflow 只在真变时写,锁定后 tick 降频只保活
   video;定位到的头像子树被暂停的 Web Animations 顺手 play 回来。
   avatar.anim
   头像被键盘顶(13:21真机:头像控件好像会被键盘顶,固定显示禁止
   锁定):头像页是居中 hero 布局,原生键盘升起缩 visualViewport,
   站点按 100dvh 重排把头像组顶上去,JS 漂移纠偏又跟着重锁变换,
   头像就在圆里跳。现固定显示:①注入样式把 html/body/根容器高度
   钉死 800(同原生整页帧高),键盘缩视口页面不重排不顶头像;
   ②键盘期间(原生同步 __ceAvatarKb 或 visualViewport 高度骤降
   >120 自检)tick 直接冻结:不 find、不漂移纠偏、不重锁,变换
   原样保留只补回被清的 lockTF、保活 video,键盘收起才恢复纠偏;
   ③原生头像 scrollView 关 contentInset 自动调整、偏移恒钉 0,
   WebKit 键盘避让不许滚头像页。主网页窗不受影响。avatar.kbfixed
   方案一逐帧闭环钉位(13:32用户选定,推翻锁一次变换):冻结变换
   不等于冻结页面——键盘升起网页重排头像移位,冻结+禁重锁使偏移
   累积越切越歪。现页面内 requestAnimationFrame 每帧量锁定头像
   实际视觉 rect,差多少补多少 body 变换:中心恒钉视口(VW/2,40)、
   最大边恒 68,键盘动画/状态切换/页面重排下一帧拉回,不冻结、
   不等 350ms tick。实时动画本体保留;头像容器自身浮动/缩放会被
   钉位抵消,脸部内部动画不受影响。误差<=0.25pt 且倍率误差
   <=0.2% 不写变换,防抖动与无谓合成。avatar.pinframe
   禁用头像控件键盘请求(13:35用户问能不能固定位置):JS documentStart
   拦可编辑元素 focus/autofocus+inputmode=none/readonly,原生只拦
   头像 WKWebView/WKContentView 成为第一响应,防头像页自己抢键盘
   触发 resize/scroll。边界:原生输入框升起的系统键盘仍会改变
   visualViewport,单靠禁头像键盘请求不能固定位置,必须与逐帧
   闭环钉位叠加。avatar.nokb */
static const char *kDbAvatarWebJS =
    "(function(){if(window.__ceAvatarWeb)return;window.__ceAvatarWeb=1;"
    /* 可见/焦点垫片同主窗 avatar.anim:赶在页面脚本前报 visible+有焦点,
       拦 visibilitychange,防站点按隐藏/失焦暂停头像动画;全 frame 注入,
       iframe 里的头像动画同样吃垫片,定位只在主 frame 做 */
    "try{Object.defineProperty(document,'hidden',{get:function(){return false;},configurable:true});"
    "Object.defineProperty(document,'visibilityState',{get:function(){return 'visible';},configurable:true});"
    "document.hasFocus=function(){return true;};"
    "document.addEventListener('visibilitychange',function(e){e.stopImmediatePropagation();},true);}catch(_){}"
    /* 禁用头像控件键盘请求 avatar.nokb:documentStart 就拦可编辑元素
       focus/autofocus/输入事件,程序化 HTMLElement.focus() 对输入框
       直接 no-op;tick 再扫 inputmode=none+readonly+tabindex=-1+
       contenteditable=false。只禁头像页自己请求/抢键盘,原生输入框
       升起的系统键盘仍改 visualViewport,位置恒定仍靠逐帧钉位。 */
    "try{window.__ceAvatarKbBlocked=window.__ceAvatarKbBlocked||0;"
    "var ceEditable=function(t){if(!t||t===document||t===document.body)return 0;"
    "var tag=((t.tagName||'')+'').toUpperCase();"
    "return tag==='INPUT'||tag==='TEXTAREA'||tag==='SELECT'||!!t.isContentEditable;};"
    "var ceBlockKb=function(e){var t=e&&e.target;if(!ceEditable(t))return;"
    "window.__ceAvatarKbBlocked++;"
    "if(e.preventDefault)e.preventDefault();"
    "if(e.stopImmediatePropagation)e.stopImmediatePropagation();"
    "else if(e.stopPropagation)e.stopPropagation();"
    "try{t.blur();}catch(_){}return false;};"
    "['focus','focusin','beforeinput','keydown','keypress','keyup','compositionstart']"
    ".forEach(function(ty){document.addEventListener(ty,ceBlockKb,true);});"
    "var ceProto=window.HTMLElement&&HTMLElement.prototype;"
    "if(ceProto&&ceProto.focus&&!ceProto.__ceAvatarNoKb){"
    "var ceOldFocus=ceProto.focus;"
    "try{Object.defineProperty(ceProto,'__ceAvatarNoKb',{value:1,configurable:true});}"
    "catch(_){ceProto.__ceAvatarNoKb=1;}"
    "ceProto.focus=function(){if(ceEditable(this)){window.__ceAvatarKbBlocked++;"
    "try{this.blur();}catch(_){}return;}return ceOldFocus.apply(this,arguments);};}"
    "window.__ceAvatarNoKeyboard=function(){try{"
    "var els=document.querySelectorAll('input,textarea,select,[contenteditable]');"
    "for(var i=0;i<els.length;i++){var el=els[i];try{"
    "if(el.getAttribute('inputmode')!=='none')el.setAttribute('inputmode','none');"
    "if(el.getAttribute('tabindex')!=='-1')el.setAttribute('tabindex','-1');"
    "if(el.tagName!=='SELECT'&&!el.hasAttribute('readonly'))el.setAttribute('readonly','');"
    "if(el.isContentEditable)el.setAttribute('contenteditable','false');"
    "}catch(_){}}"
    "var ae=document.activeElement;"
    "if(ceEditable(ae)){window.__ceAvatarKbBlocked++;ae.blur();}"
    "}catch(_){}};"
    "if(document.readyState==='loading')"
    "document.addEventListener('DOMContentLoaded',function(){window.__ceAvatarNoKeyboard();});"
    "else window.__ceAvatarNoKeyboard();}catch(_){}"
    "if(window.top!==window){window.__ceAvatarKeepAlive=function(){if(window.__ceAvatarPause)return;try{var vs=document.querySelectorAll('video');for(var i=0;i<vs.length;i++){var v=vs[i],r=v.getBoundingClientRect();if(r.width<30||r.width>120||r.top+r.height/2>110)continue;if(v.paused){v.muted=true;v.playsInline=true;var pr=v.play();if(pr&&pr.catch)pr.catch(function(){});}var host=v.parentElement||v;var ans=host.getAnimations?host.getAnimations({subtree:true}):[];for(var j=0;j<ans.length;j++)if(ans[j].playState==='paused')ans[j].play();}}catch(_){}};window.__ceAvatarResume=function(){window.__ceAvatarPause=0;window.__ceAvatarKeepAlive();};setInterval(window.__ceAvatarKeepAlive,500);window.__ceAvatarKeepAlive();return;}" /* avatar.live:内层frame保活+恢复,暂停后video/WebAnimations自动续播 */
    "var K=1,TX=0,TY=0,lastKey='',locked=0,lockCx=0,lockCy=0,lockW=0,lastDiag='',missSince=0,tickN=0,lastEl=null,lastPostAt=0,lastPostF=-1;"
    "var lockEl=null,lockScore=0,lockVW=0,lockTF='',lockTick=0,lastPlateN=0,plateEls=[],lockH=0,driftN=0,pendEl=null,pendN=0,pinErr=0,pinOn=0;"   /* 逐帧闭环钉位 avatar.pinframe:pinErr=最近一帧纠偏量pt,进diag验收+-1pt */   /* 状态顶头像 avatar.state:锁定高+持续偏移计数,防越切越歪 */   /* 性能 avatar.perf:锁定时刻+名字牌缓存,稳态跳过全页扫描 */   /* 身份锁定 avatar.flash:锁住同一个头像元素,不随候选评分换人 */
    /* 头像被键盘顶 avatar.kbfixed:键盘判定双路——原生同步
       __ceAvatarKb,或 visualViewport 比 innerHeight 矮>120 自检
       (原生信号漏/头像页重载时兜底);页面高度钉死800防居中
       hero 随键盘缩视口上移 */
    "function kbNow(){try{if(window.__ceAvatarKb)return 1;"
    "var vv=window.visualViewport;"
    "if(vv&&window.innerHeight-vv.height>120)return 1;}catch(_){}return 0;}"
    "function pinRoot(){try{if(document.getElementById('ceAvatarPin'))return;/* 白底 avatar.nowhite:页面底透明不垫白,头像位置 avatar.innermost 只认最内层媒体不锁带边距外层 */"
    "var st=document.createElement('style');st.id='ceAvatarPin';"
    "st.textContent='html,body{height:800px!important;min-height:800px!important;max-height:800px!important;background:transparent!important}body>*:first-child{height:800px!important;min-height:800px!important;max-height:800px!important;background:transparent!important}';"
    "(document.head||document.documentElement).appendChild(st);}catch(_){}}"
    /* 逐帧闭环钉位 avatar.pinframe:每帧量锁定头像视觉rect,中心差
       dx/dy与倍率差s一次补进body变换(TX'=目标-s*(rectCx-TX),
       K'=K*s,origin 0 0下恒等);键盘/状态/重排移多少下一帧拉回
       多少,不冻结不等tick。变换被站点清掉时先原样恢复本帧不量,
       免拿identity rect套旧TX/TY算错;元素隐藏rect=0时保留变换
       等它回来,不解锁不换人。 */
    "var pinStable=0,pinSlow=0,pinSlowT=0;function pinBurst(){pinStable=0;if(pinSlow){pinSlow=0;if(pinSlowT){clearTimeout(pinSlowT);pinSlowT=0;}pinOn=0;}pinStart();}/* heat.pinburst:慢速链setTimeout未到期时pinOn恒1,旧pinStart被守卫吞掉最迟125ms才纠偏;现清慢链立即rAF */try{window.addEventListener('resize',pinBurst);if(window.visualViewport)window.visualViewport.addEventListener('resize',pinBurst);}catch(_){}/* heat.pin:稳态8Hz检查,resize/键盘/偏移立即回逐帧 */"
    "function pinFrame(){if(window.__ceAvatarPause){pinOn=0;return;}pinOn=1;requestAnimationFrame(pinFrame);" /* avatar.live:可见恒逐帧钉位不降频,呼吸/说话动画连续不跳帧;不可见暂停省电 heat.avatar */
    "if(!locked||!lockEl||!lockEl.isConnected||!document.body)return;"
    "try{if(lockTF&&(!document.body.style.transform||"
    "document.body.style.transform==='none')){"
    "document.body.style.transformOrigin='0 0';"
    "document.body.style.transform=lockTF;return;}"
    "var r=lockEl.getBoundingClientRect();"
    "if(r.width<8||r.height<8)return;"
    "var VW=window.innerWidth||68,tcx=VW/2,tcy=40;"
    "var rcx=r.left+r.width/2,rcy=r.top+r.height/2;"
    "var sc=62/Math.max(r.width,r.height);" /* avatar.fit62:头像62径居中68容器,四周留3pt动画/外环不被圆裁 */
    "var dx=tcx-rcx,dy=tcy-rcy;"
    "pinErr=Math.max(Math.abs(dx),Math.abs(dy));"
    "if(pinErr<=0.25&&Math.abs(sc-1)<=0.002)return;/* avatar.live:误差内不写变换防抖,逐帧量测连续跟随 */"
    "TX=tcx-sc*(rcx-TX);TY=tcy-sc*(rcy-TY);K=K*sc;"
    "lockTF='translate('+TX+'px,'+TY+'px) scale('+K+')';"
    "document.body.style.transformOrigin='0 0';"
    "document.body.style.transform=lockTF;"
    "}catch(_){}}"
    "function pinStart(){if(pinOn)return;pinOn=1;requestAnimationFrame(pinFrame);}"
        /* 未定位/已定位刷屏降频:diag含pin/nokb/anim/plate等易变
       字段,exact去重恒不命中,tick 350ms一条post+原生crumb。
       key剥易变字段与near坐标;同found最少10s一条,found翻转
       立即报(原生ready/回退判定不延迟)。 */
    "function post(f,d){var key=f+'|'+String(d||'').replace(/(pin|nokb|anim|plate|vp)=[^ ]+/g,'').replace(/@\\d+,\\d+/g,'@');"
    "var nowP=Date.now();if(key===lastKey)return;"
    "if(f===lastPostF&&nowP-lastPostAt<10000)return;"
    "lastKey=key;lastPostAt=nowP;lastPostF=f;"
    "try{window.webkit.messageHandlers.ceAvatar.postMessage({found:f,diag:d||''});}catch(_){}}" 
    "function vis(e){var r=e.getBoundingClientRect();"
    "if(r.width<8||r.height<8)return 0;var st=getComputedStyle(e);"
    "return st.display!=='none'&&st.visibility!=='hidden'&&"
    "parseFloat(st.opacity||'1')>0.05;}"
    "function roundish(e,r){var n=e;for(var i=0;i<3&&n;i++){"
    "try{var br=getComputedStyle(n).borderRadius||'';var v=parseFloat(br)||0;"
    "if((br.indexOf('%')>=0&&v>=35)||v>=Math.min(r.width,r.height)*0.32)return 1;"
    "}catch(_){}n=n.parentElement;}return 0;}"
    /* 定位按版式宽不按视口宽:68pt圆里width=390版式,innerWidth只是68,
       旧版拿VW/2=34当中心,把左上角菜单按钮当头像裁进圆(真机截图)。
       版式宽取documentElement.clientWidth(390),头像恒在版式正中;
       菜单/通话/礼物靠居中过滤排除(不在正中)。12:11真机头像圆全空:
       真头像本体就在 button/a 里(点头像进资料),旧版把按钮内元素一律
       排除,真头像被误杀 found=0 只剩玻璃底圈。现只排除 aria 明示
       菜单/搜索/通话/礼物的,居中头像在按钮内照常入选。avatar.loc */
    "function layoutW(){var vw=window.innerWidth||68;"
    "var cw=document.documentElement?document.documentElement.clientWidth||0:0;"
    "return Math.max(vw,cw);}"
    "function badBtn(e){try{var n=e;for(var i=0;i<4&&n;i++){var a=((n.getAttribute&&"
    "(n.getAttribute('aria-label')||n.getAttribute('title')||''))+'').toLowerCase();"
    "if(/menu|search|phone|call|gift|invite|菜单|搜索|通话|邀请|礼物/.test(a))return 1;"
    "n=n.parentElement;}}catch(_){}return 0;}"
    /* 头像跳图 avatar.hop:13:17视频圆里在真头像/聊天生成的洛克王国大图/
       白底之间每秒跳,真头像缩成小图贴边——锁定在头像与聊天大图间来回
       换人:头像动画场景重挂载/淡入时find抓到顶部区内的聊天大图
       (cy<150,w<=200都放行),头像回来评分高160又换回,如此循环。
       现候选只认头像本体规格:w/h 30-120(聊天大图150+排除)、cy<=110
       (头像cy约40,聊天图中心再靠上也多在110下)、祖先带message/
       bubble/markdown/article的一律排除;评分大尺寸反扣分。 */
    "function badAnc(e){try{var n=e;for(var i=0;i<7&&n;i++){"
    "var a=((n.className||'')+' '+((n.getAttribute&&n.getAttribute('data-testid'))||'')+' '+(n.tagName||'')).toLowerCase();"
    "if(/message|bubble|markdown|article|prose/.test(a))return 1;"
    "n=n.parentElement;}}catch(_){}return 0;}"
    "function find(){var LW=layoutW();"
    "var els=[].slice.call(document.querySelectorAll('img,video,canvas,div[style*=background],span[style*=background],[class*=avatar],[class*=Avatar]'));"
    "var best=null,near=[];"
    "for(var i=0;i<els.length;i++){var e=els[i];"
    "var r=e.getBoundingClientRect();"   /* 性能 avatar.perf:几何先过滤,聊天大图不逐个getComputedStyle */
    "var w=r.width/K,h=r.height/K,cx=(r.left+r.width/2-TX)/K,cy=(r.top+r.height/2-TY)/K;"
    "if(w>=24&&w<=220&&h>=24&&h<=220&&cy>=0&&cy<340)"
    "near.push({d:Math.abs(cx-LW/2),t:e.tagName+':'+Math.round(w)+'@'+Math.round(cx)+','+Math.round(cy)});"
    "if(w<24||w>140||h<24||h>140)continue;var ratio=w/h;"   /* 聊天大图150+不入选 avatar.hop;24-140放宽区下方须头像语义/圆角才入选 */
    "if(ratio<0.8||ratio>1.25)continue;"
    "if(cy>150||cy<16)continue;"   /* 只认顶部头像区:聊天里的QQ大图居中也会入选,变换锁到它头像就被顶没 avatar.qqimg avatar.hop;cy110-150放宽区须头像语义/圆角 */
    "if(Math.abs(cx-LW/2)>Math.max(36,LW*0.20))continue;"
    "if(!vis(e)||badBtn(e)||badAnc(e))continue;"   /* 消息区元素不冒充头像 avatar.hop */   /* 只剩顶部居中候选才查样式/aria avatar.perf */
    "if(e.tagName==='CANVAS'&&w<40)continue;"
    "if(e.tagName==='IMG'&&e.naturalWidth&&e.naturalWidth<24)continue;"
    "var src=e.currentSrc||e.src||'';"
    "if(e.tagName==='IMG'&&(!src||/^data:image\\/svg/i.test(src)))continue;"
    "if(e.tagName!=='IMG'&&e.tagName!=='VIDEO'&&e.tagName!=='CANVAS'){"
    "var bg='';try{bg=getComputedStyle(e).backgroundImage||'';}catch(_){}"
    "if(!/url\\(/.test(bg)&&!/avatar/i.test(e.className||''))continue;}"
    "var meta=((e.alt||'')+' '+(e.className||'')+' '+src).toLowerCase();"
    "if(/file|document|attachment|download|zip|ipa|json|\\.txt|\\.pdf/.test(meta))continue;"
    "var wrap=(e.tagName!=='IMG'&&e.tagName!=='VIDEO'&&e.tagName!=='CANVAS'&&e.querySelector&&e.querySelector('img,video,canvas'))?1:0;"   /* 带边距外层容器含媒体本体,重扣分 avatar.innermost avatar.nowhite */
    "var relaxed=(cy>110||w>120||w<30||h>120||h<30)?1:0;"
    "if(relaxed&&!/avatar|profile|assistant|agent|muse/.test(meta)&&!roundish(e,{width:w,height:h}))continue;"   /* 放宽区定位:状态头像cy90-150/规格漂移可定位,无语义无圆角的聊天图仍排除 */
    "var sc=1000-Math.abs(cx-LW/2)*3-cy*0.5-Math.abs(w-56)*6-(w>90?(w-90)*4:0)-(wrap?500:0)-(relaxed?220:0)+((e.tagName==='IMG'||e.tagName==='VIDEO'||e.tagName==='CANVAS')?300:0);"   /* 大尺寸反扣分 avatar.hop;最内层媒体优先,56为原版头像规格 avatar.innermost */
    "if(roundish(e,{width:w,height:h}))sc+=180;"
    "if(/avatar|profile|assistant|agent|muse/.test(meta))sc+=260;"
    "if(e.tagName==='VIDEO')sc+=40;"
    "if(!best||sc>best.sc)best={e:e,sc:sc,cx:cx,cy:cy,w:w,h:h,LW:LW};}"
    "near.sort(function(a,b){return a.d-b.d;});"
    "lastDiag='LW='+Math.round(LW)+' near='+near.slice(0,4).map(function(x){return x.t;}).join('|');"
    "return best;}"
    /* S8 iframe 包装页 avatar.iframe:主 frame 是本地包装页,头像在
       440x800 iframe 内,外层 tick 不定位/不变换包装页(防把 iframe
       当页面重排),只保留禁键盘扫描;found/diag 由包装页检测脚本
       回报。iframe 内层 frame 在上面 top!==window 处已 return,
       只吃可见垫片+禁键盘,不做定位变换,防与外层固定变换叠加。 */
    "function tick(){if(window.__ceAvatarPause)return;try{tickN++;" /* heat.avatar:不可见tick空转只剩350ms标志检查 */
    "if(window.__ceAvatarS8||document.getElementById('ceAvatarFrame')){"
    "if(window.__ceAvatarNoKeyboard)window.__ceAvatarNoKeyboard();return;}"
    "pinRoot();"
    "if((!locked||tickN%6===0)&&window.__ceAvatarNoKeyboard)window.__ceAvatarNoKeyboard();"   /* React新挂输入框也禁键盘 avatar.nokb:heat.pin 全扫降到全查轮(约2.1s),focus拦截监听恒在防抢键盘 */
    /* 键盘期间固定显示 avatar.kbfixed 旧冻结口径作废:冻结变换挡
       不住页面重排,偏移反而累积;现逐帧闭环钉位 avatar.pinframe
       键盘期间照常纠偏,tick 不再冻结 */
    /* 键盘期间不再冻结 avatar.pinframe:逐帧钉位照常纠偏,键盘把
       页面顶多少下一帧拉回多少;tick身份/名字牌/保活照常跑 */
    "pinStart();"
    /* 锁定后降频 avatar.anim:定位已稳,每350ms全页扫描+重设viewport
       只会抢主线程/触发页面resize重渲染把动画打回首帧;锁定后约2秒
       才全查一次重锁,中间只保活video播放 */
    /* 状态顶头像 avatar.state:13:09真机切换状态(已同步/工作态)头像被顶,
       13:11越切越歪——网页头像状态切换时元素中心/尺寸在页面里移位,
       旧锁定变换纹丝不动,偏移一轮轮累积。降频tick只量锁定元素一个
       rect:中心偏离锁定点>4或尺寸变>45%就落到全查纠偏,不等2.1秒。 */
    "var driftNow=0;"   /* 关自适应 avatar.noadapt:不再量偏移触发纠偏 */
    "if(!locked&&missSince&&Date.now()-missSince>5000&&tickN%6!==0)return;"   /* 未定位降频:全页find扫描350ms->约2.1s,头像出现最迟2.1s定位,不刷主线程 */
    "if(locked&&tickN%6!==0){if(lastEl&&lastEl.tagName==='VIDEO'&&lastEl.paused){"
    "try{lastEl.muted=true;var pp=lastEl.play();if(pp&&pp.catch)pp.catch(function(){});}catch(_){}}return;}"
    "var m=document.querySelector('meta[name=viewport]');"
    "if(!m&&document.head){m=document.createElement('meta');m.name='viewport';"
    "document.head.appendChild(m);}"
    "var vc='width=device-width, initial-scale=1, minimum-scale=1, maximum-scale=1, user-scalable=no';"
    "if(m&&!/width=device-width/.test(m.getAttribute('content')||''))"
    "m.setAttribute('content',vc);"   /* 站点自带device-width就不重写,免每2秒resize闪 avatar.flash */
    "if(!document.body){post(0,'nobody');return;}"
    "if(document.documentElement.style.overflow!=='hidden')"
    "document.documentElement.style.overflow='hidden';"
    "if(document.body.style.overflow!=='hidden')document.body.style.overflow='hidden';"
    "if(document.body.style.margin!=='0px')document.body.style.margin='0';"
    "var VW=window.innerWidth||68,VH=window.innerHeight||68;"
    /* 固定缩放 avatar.flash:站点React重渲染清掉body变换时原样补回同一
       TX/TY/K,不重算不缩放;不清变换时不动,内容固定不随界面缩放 */
    "if(locked&&lockTF&&(!document.body.style.transform||"
    "document.body.style.transform==='none')){"
    "document.body.style.transformOrigin='0 0';"
    "document.body.style.transform=lockTF;}"
    /* 身份锁定 avatar.flash:12:58真机闪两下被顶没——每2秒全查按评分"
       换候选,聊天大图/骨架图评分一高就重锁变换把真头像顶出圆外,"
       下一轮又换回来,闪两下没了。现锁定后认同一个元素:它还连着且"
       几何 sane 就用它,不看评分;只有新候选评分高出160以上(真头像"
       后挂载)才换人。头像自身呼吸/说话动画改尺寸位置也不换人。"
       性能 avatar.perf:稳态只量锁定元素一个rect,不再每2.1秒全页"
       find扫描;锁定后约15秒内仍每轮全查防真头像后挂载,之后约"
       10.5秒全查一次,锁定失效立即全查。不砍动画不降帧。 */
    "var b=null,lockSane=0;"
    "if(locked&&lockEl&&lockEl.isConnected){try{"
    "var lr=lockEl.getBoundingClientRect();"
    "var lw=lr.width/K,lh=lr.height/K,"
    "lcx=(lr.left+lr.width/2-TX)/K,lcy=(lr.top+lr.height/2-TY)/K;"
    "var lLW=layoutW();"
    "if(lw>=20&&lw<=260&&lh>=20&&lh<=260&&lw/lh>=0.6&&lw/lh<=1.6&&"
    "lr.width>=20&&lr.height>=20&&"
    "Math.abs(lr.left+lr.width/2-(window.innerWidth||68)/2)<=140&&"
    "Math.abs(lr.top+lr.height/2-40)<=140){"   /* 身份判定按视觉rect不按页面坐标 avatar.pinframe:逐帧钉位补偿后页面坐标可漂出旧区,视觉中心恒在圆心附近才算 sane */
    "lockSane=1;b={e:lockEl,sc:lockScore,cx:lcx,cy:lcy,w:lw,h:lh,LW:lLW};}"
    "}catch(_){}}"
    "if(!lockSane||tickN-lockTick<=42||tickN%30===0){var fb=find();"
    /* 换人迟滞 avatar.hop:锁定还活着时新候选须连续两次全查都高出160
       才换人,单轮评分波动/头像淡入不跳图;锁定已断开(!lockSane)
       仍立即接严格候选,不等。 */
    "if(fb&&!lockSane){b=fb;pendEl=null;pendN=0;}"
    "else if(fb&&fb.e!==lockEl&&fb.sc>lockScore+160){"
    "if(pendEl===fb.e)pendN++;else{pendEl=fb.e;pendN=1;}"
    "if(pendN>=2){b=fb;pendEl=null;pendN=0;}}"
    "else{pendEl=null;pendN=0;}}"
    "if(!b){/* 闪屏迟滞 avatar.noflash avatar.flash:已锁定后找不到先"
    "不报0不解锁,变换和身份都留着等它回来;持续9秒找不到才报0 */"
    "if(!missSince)missSince=Date.now();"
    "if(locked&&Date.now()-missSince<9000)return;"
    "post(0,lastDiag+' VW='+VW);return;}missSince=0;"
    /* 整页浏览器裁切 avatar.fullpage:日志定案68小窗里near=空,页面不渲染
       头像(主窗同页能找到56x56头像)。浏览器改整页宽高正常渲染,原生
       68圆容器裁切;内容固定不随界面缩放。13:05真机对照原版:等比
       缩放不对,有些地方没显示出来(圈出下沿白衬衫)——旧K80把56
       头像放大到80塞进68圆,中心落圆内y=40,下沿到y=80被圆裁掉
       12pt,左右同样溢出,和原版整圆比例对不上。现改完整显示:
       K=62/max(w,h)单系数双轴同缩放不拉伸,头像62径居中68容器
       四周留3pt,中心对准圆心(视口y=40,原生web偏移-6后落圆内
       y=34),头顶/下沿白衬衫/左右及呼吸动画/外环全显示不被圆裁。
       网页上报容器按68/62放大,使头像本体仍与网页圆圈同大。
       下方名字牌靠下面几何扫描在头像浏览器里藏,不再靠放大把
       pill推出圆外。avatar.loc avatar.pos76 avatar.topmargin
       avatar.qqimg avatar.fit62 */
    /* 内容固定不随界面缩放:首次定位锁定变换,头像呼吸/微动不重算不跟着缩放;"
       自适应重锁只在候选真换位(中心移>28或尺寸变>40%)时,版式/机型变化自动跟上。avatar.loc */
    /* 逐帧闭环 avatar.pinframe 取代关自适应 avatar.noadapt 旧口径:
       tick 仍只在首次锁定/身份真换人时定变换初值,锁定后的中心/
       尺寸恒定交给 pinFrame 每帧闭环,不靠 tick 自适应重锁——
       350ms 纠偏太慢才是被顶来顶去的来源,逐帧纠偏下一帧拉回。 */
    "driftN=0;"
    "var relock=!locked||b.e!==lockEl;"   /* tick只定初值,恒定靠逐帧闭环 avatar.pinframe */
    "if(relock){K=62/Math.max(b.w,b.h);"
    "TX=VW/2-b.cx*K;TY=40-b.cy*K;"   /* 头像62径居中68容器留3pt边,完整显示不裁 avatar.fit62;中心偏移只平移不改K avatar.state */
    "locked=1;lockEl=b.e;lockScore=b.sc||lockScore;lockTick=tickN;driftN=0;"
    "lockCx=b.cx;lockCy=b.cy;lockW=b.w;lockH=b.h;lockVW=VW;"
    "lockTF='translate('+TX+'px,'+TY+'px) scale('+K+')';"
    "document.body.style.transformOrigin='0 0';"
    "document.body.style.transform=lockTF;}"
    "else if(b.sc>lockScore)lockScore=b.sc;"
    "lastEl=b.e;"
    /* 头像下沿白弧 avatar.platehide avatar.platehide2:12:35真机圆底
       一圈白弧线,是网页版名字牌 pill 上沿压进圆内(文字已推出圆外,
       pill 边还在)。12:44真机白弧还在:上一版只藏每点命中的第一个
       元素,且 elementsFromPoint 漏掉 pointer-events:none 的名字牌,
       藏到的可能是盖在 pill 上的透明层。现三路一起:①按几何扫描
       头像正下方居中短文字 pill(pointer-events:none 也藏);②圆底
       多点整栈全藏非头像元素,不再只藏第一个;③清头像本体及祖先
       border/box-shadow/outline,防头像容器白环下沿露弧。只在头像
       浏览器里藏,主网页窗不受影响,名字牌照常显示。 */
    "var plateN=lastPlateN;"
    "var doPlate=relock||driftN>0||tickN-lockTick<=18||tickN%30===0||"   /* 状态切换新名字牌随偏移扫描藏 avatar.state */
    "plateEls.some(function(x){return !x.isConnected;});"   /* 性能 avatar.perf:名字牌全DOM扫描只在重锁/初期/约10.5秒/缓存失效时跑,稳态不扫 */
    "if(doPlate){plateN=0;try{"
    "function hidePlate(el){if(!el||el===b.e||el===document.body||el===document.documentElement)return;"
    "if(el.contains&&el.contains(b.e))return;"
    "if(b.e.contains&&b.e.contains(el))return;"
    "if(el.querySelector&&el.querySelector('img,video,canvas'))return;"   /* 含媒体的容器不藏,防把头像本体一起藏没 avatar.qqimg */
    "if(el.dataset&&el.dataset.cePlateHidden){"
    "if(el.dataset.cePlateTick!==String(tickN)){el.dataset.cePlateTick=String(tickN);plateN++;}if(plateEls.indexOf(el)<0)plateEls.push(el);return;}"
    "el.style.setProperty('visibility','hidden','important');"
    "el.style.setProperty('opacity','0','important');"
    "if(el.dataset){el.dataset.cePlateHidden='1';el.dataset.cePlateTick=String(tickN);}if(plateEls.indexOf(el)<0)plateEls.push(el);plateN++;}"
    "var hid=document.querySelectorAll('[data-ce-plate-hidden]');"
    "for(var hi=0;hi<hid.length;hi++){var he=hid[hi];"
    "if(he===b.e||(he.contains&&he.contains(b.e))||"
    "(he.querySelector&&he.querySelector('img,video,canvas'))){"
    "he.style.removeProperty('visibility');he.style.removeProperty('opacity');"
    "if(he.dataset)delete he.dataset.cePlateHidden;}}"   /* 误藏自愈 avatar.flash */
    "var anc=b.e;for(var ai2=0;ai2<16&&anc;ai2++){try{"
    "if(anc.dataset&&anc.dataset.cePlateHidden){anc.style.removeProperty('visibility');"
    "anc.style.removeProperty('opacity');delete anc.dataset.cePlateHidden;}"   /* 自愈:祖先曾被误藏立即恢复 avatar.qqimg */
    "anc.style.setProperty('border','none','important');"
    "anc.style.setProperty('box-shadow','none','important');"
    "anc.style.setProperty('outline','none','important');}catch(_){}"
    "anc=anc.parentElement;}"
    "var cand=document.querySelectorAll('div,span,button,a,p');"
    "for(var ci=0;ci<cand.length;ci++){var el2=cand[ci];if(el2===b.e)continue;"
    "if(el2.contains&&el2.contains(b.e))continue;"
    "if(b.e.contains&&b.e.contains(el2))continue;"
    "var r2=el2.getBoundingClientRect();"
    "if(r2.width<36||r2.width>240||r2.height<14||r2.height>64)continue;"
    "if(Math.abs(r2.left+r2.width/2-VW/2)>36)continue;"
    "if(r2.top<51||r2.top>91)continue;"
    "var t2=(el2.textContent||'').replace(/\\s+/g,'');"
    "if(!t2||t2.length>20)continue;"
    "hidePlate(el2);}"
    "}catch(_){}lastPlateN=plateN;}"   /* 整栈藏匿已删 avatar.flash:圆底多点elementsFromPoint会藏到"
       不认识的包裹层,头像后挂载进被藏层就闪没;名字牌靠上面几何扫描藏足够,
       等比68后pill上沿落视口y约67仍在扫描51-91内 avatar.fit68 */
    /* 动画保活 avatar.anim:video 头像静音内联自动播(头像窗无手势,
       靠配置放开自动播放+这里 muted/playsInline);头像子树被站点按
       隐藏/失焦暂停的 Web Animations play 回来,只动头像这一棵 */
    "if(b.e.tagName==='VIDEO'&&b.e.paused){try{b.e.muted=true;b.e.playsInline=true;"
    "if(!b.e.hasAttribute('playsinline'))b.e.setAttribute('playsinline','');"
    "if(!b.e.hasAttribute('muted'))b.e.setAttribute('muted','');b.e.autoplay=true;"
    "var pr=b.e.play();if(pr&&pr.catch)pr.catch(function(){});}catch(_){}}"   /* 性能 avatar.perf:播放中不反复写属性/调play */
    "var animN=0;try{var host=b.e.parentElement||b.e;"
    "var ans=host.getAnimations?host.getAnimations({subtree:true}):[];animN=ans.length;"
    "for(var ai=0;ai<ans.length;ai++)if(ans[ai].playState==='paused')ans[ai].play();}catch(_){}"
    "post(1,'tag='+b.e.tagName+' cx='+Math.round(b.cx/10)*10+' cy='+Math.round(b.cy/10)*10+"
    "' w='+Math.round(b.w)+' LW='+Math.round(b.LW)+' VW='+VW+' plate='+plateN+' anim='+animN+' relock='+(relock?1:0)+' pin='+(Math.round(pinErr*2)/2)+' kb='+(kbNow()?1:0)+' nokb='+(window.__ceAvatarKbBlocked||0)+"
    "(b.e.tagName==='VIDEO'?' vp='+(b.e.paused?1:0):''));"
    "}catch(_){post(0,'err');}}"
    "window.__ceAvatarResume=function(){window.__ceAvatarPause=0;pinBurst();tick();};" /* heat.pin:回可见逐帧纠偏 */
    "setInterval(tick,350);"
    "if(document.readyState==='loading')document.addEventListener('DOMContentLoaded',tick);"
    "tick();})();";
/* ---------- 方案八 S8 固定尺寸 iframe 隔离(可行性测试) avatar.iframe ----------
   头像浏览器改加载本地包装页(loadHTMLString,baseURL=https://muse.ai/),
   内嵌固定 440x800 iframe 加载 muse.ai。隔离原理:iframe 元素尺寸写死
   440x800,内层版式视口恒 440x800;原生键盘只缩外层 visualViewport,
   外层 CSS 变换是写死常量(不读 visualViewport/innerHeight 重算),
   内层 100dvh/居中 hero 不随键盘重排,头像不被顶。外层按已知坐标
   变换裁切:头像版式中心 cx=220(440/2)、cy 约 40、规格 56,
   K=62/56=1.107143,TX=50vw-220*K=50vw-243.571px,TY=40-40*K=-4.286px,
   变换后头像中心落外层 (VW/2,40),原生 web 帧偏移 (-x,-6) 再落
   68 圆心 (34,34),56*K=62 头像完整显示四周留3pt。原生 68 圆裁
   容器不变,网页上报容器按68/62放大保头像本体与圆圈同大。
   诚实边界(不冒充):
   ①X-Frame-Options/CSP frame-ancestors 可能拒嵌:baseURL=muse.ai 使
     包装页源与 iframe 同源,SAMEORIGIN/'self' 口径下可能放行,这只
     证明本 App 内可行,不证明任意跨域站点可嵌;DENY/'none' 仍会拒。
   ②跨域读不到 DOM:包装页 JS 读 iframe DOM 只在同源时成立;iframe
     跳到登录等异源域时 contentDocument/location 读取抛错或为 null,
     检测脚本报 verdict=load-ok-dom-cross-origin-unverified 且
     found=0,不把未验证画面当头像显示(alpha 保持 0.01)。
   ③Cookie 登录可能受限:iframe 请求走同一 defaultDataStore,但
     SameSite/第三方 Cookie 策略可能使内层拿不到登录态而停在登录页;
     检测报 load-ok-no-avatar path=...,不冒充已登录。
   ④load 事件不等于成功:被 XFO/CSP 拒嵌时 WebKit 可能仍触发 load
     且 frame 为 about:blank/空文档;检测以 load+同源 DOM 里真找到
     顶部居中 30-120 规格头像元素为唯一 verified 判据,12 秒无 load
     报 timeout-no-load suspected=XFO/CSP-or-network,load 后 blank
     超 12 秒报 suspected-blocked-blank。全部经 ceAvatar diag 回报
     avatar.iframe,原生记 crumbLog,未 verified 时圆内只显玻璃底圈。
   禁键盘:外层包装页无输入框+focusin 守卫+用户脚本 nokb 扫描;
   内层靠全 frame 用户脚本(documentStart)拦 focus/可编辑元素
   (尝试内层,frame 被拒嵌时内层文档不存在、无从注入,如实无内层)。
   回退开关:NSUserDefaults ceAvatarS8Direct=YES 时走原直载+逐帧钉位
   路径;默认 NO 走 iframe 供真机测可行性。失败不自动回退,免真机
   看到直载头像误判 iframe 可行;回退与否看 diag mode/verdict。 */
static const char *kDbAvatarIframeHTML =
    "<!doctype html><html><head><meta charset='utf-8'>"
    "<meta name='viewport' content='width=device-width,initial-scale=1,minimum-scale=1,maximum-scale=1,user-scalable=no'>"
    "<style>html,body{margin:0;padding:0;width:100%;height:800px;overflow:hidden;background:transparent}"
    "#ceAvatarFrame{position:absolute;left:0;top:0;width:440px;height:800px;border:0;background:transparent;"
    "transform-origin:0 0;transition:transform .25s ease-out;transform:translate(calc(50vw - 243.571px),-4.286px) scale(1.107143)}</style></head>"
    "<body><iframe id='ceAvatarFrame' src='https://muse.ai/' width='440' height='800' "
    "allow='autoplay; encrypted-media' scrolling='no'></iframe>"
    "<script>window.__ceAvatarS8=1;"
    "var f=document.getElementById('ceAvatarFrame');"
    "var t0=Date.now(),loaded=0,loadAt=0,lastKey='',wasFound=0,missSince=0,lastPostAt=0,lastPostF=-1;"
    /* 同found降频10s:verified diag的ox/oy/K/nk/loadElapsed
       每查都变,exact去重失效刷屏;key剥易变数,found翻转与
       终局verdict(回退直载触发)立即报不延迟。 */
    "function post(found,diag){var k=found+'|'+String(diag).replace(/(ox|oy|ow|K|innerNokb|loadElapsed)=[^ ]+/g,'$1=');"
    "var nowP=Date.now();if(k===lastKey)return;"
    "var terminal=/cross-origin|suspected-blocked|timeout-no-load|load-ok-no-avatar|iframe-error/.test(diag);"
    "if(!terminal&&found===lastPostF&&nowP-lastPostAt<10000)return;"
    "lastKey=k;lastPostAt=nowP;lastPostF=found;"
    "try{window.webkit.messageHandlers.ceAvatar.postMessage({found:found,diag:diag});}catch(e){}}" 
    "function elS(){return Math.round((Date.now()-t0)/1000);}"
    "function cand(doc){var els=doc.querySelectorAll('img,video,canvas,div[style*=background],span[style*=background],[class*=avatar],[class*=Avatar]');var best=null;"   /* 定位放宽同直载:背景图/头像容器也入选,下方语义/规格门把关 */
    "for(var i=0;i<els.length;i++){var e=els[i];var r=e.getBoundingClientRect();"
    "var w=r.width,h=r.height,cx=r.left+w/2,cy=r.top+h/2;"
    "if(w<24||w>140||h<24||h>140)continue;if(w/h<0.75||w/h>1.33)continue;"
    "if(Math.abs(cx-220)>48)continue;if(cy<16||cy>150)continue;" 
    "var st=null;try{st=doc.defaultView.getComputedStyle(e);}catch(_){continue;}"
    "if(!st||st.display==='none'||st.visibility==='hidden'||parseFloat(st.opacity||'1')<=0.05)continue;"
    "if(e.tagName==='IMG'){var s=e.currentSrc||e.src||'';"
    "if(!s||s.indexOf('data:image/svg')===0)continue;}"
    "var meta=((e.alt||'')+' '+(e.className||'')+' '+(e.currentSrc||e.src||'')).toLowerCase();"
    "if(/file|document|attachment|download|zip|ipa|json/.test(meta))continue;"
    "var ancM=0,an=e;for(var ai=0;ai<7&&an;ai++){var ac=((an.className||'')+'').toLowerCase();if(/message|bubble|markdown|article|prose/.test(ac)){ancM=1;break;}an=an.parentElement;}"
    "if(ancM)continue;"
    "if(e.tagName!=='IMG'&&e.tagName!=='VIDEO'&&e.tagName!=='CANVAS'){var bg='';try{bg=doc.defaultView.getComputedStyle(e).backgroundImage||'';}catch(_){}"
    "if(!/url\\(/.test(bg)&&!/avatar/i.test(e.className||''))continue;}"
    "var relaxed=(cy>110||w>120||w<30)?1:0;"
    "if(relaxed&&!/avatar|profile|assistant|agent|muse/.test(meta))continue;"
    "var wrap=(e.tagName!=='IMG'&&e.tagName!=='VIDEO'&&e.tagName!=='CANVAS'&&e.querySelector&&e.querySelector('img,video,canvas'))?1:0;"
    "var sc=1000-Math.abs(cx-220)*3-cy*0.5-Math.abs(w-56)*6-(relaxed?220:0)-(wrap?500:0)+((e.tagName==='IMG'||e.tagName==='VIDEO'||e.tagName==='CANVAS')?300:0)+(e.tagName==='VIDEO'?40:0);" 
    "if(!best||sc>best.sc)best={e:e,sc:sc,cx:cx,cy:cy,w:w,h:h};}return best;}"

    /* build292 切换头像根因:变换写死cy=40/w=56,真机另一状态cy=90/w=64,
       头像在外层落到oy=101,圆裁区/快照rect186,6全是白页,poster永不落盘,
       切换面板只剩随包蓝M。改按实测cx/cy/w动态变换恒对准圆心(220,40)+68径;
       另canvas/fetch直提poster绕快照裁切/遮挡,原生验真才落盘。 */
    "var lastTx292=-1e9,lastTy292=0,lastK292=0,curB292=null,lastPoster292='',lastPosterAt292=0;"
    "function poster292(force){try{if(!curB292)return;var e=curB292.e;"
    "var src=e.currentSrc||e.src||'';var now=Date.now();"
    "if(!force&&src===lastPoster292&&now-lastPosterAt292<60000)return;"
    "lastPoster292=src;lastPosterAt292=now;"
    "var c=document.createElement('canvas');c.width=204;c.height=204;"
    "var x=c.getContext('2d');x.fillStyle='#fff';x.fillRect(0,0,204,204);"
    "var sw=e.naturalWidth||e.videoWidth||e.width||0,sh=e.naturalHeight||e.videoHeight||e.height||0;"
    "if(sw>8&&sh>8){var sq=Math.min(sw,sh);x.drawImage(e,(sw-sq)/2,(sh-sq)/2,sq,sq,0,0,204,204);}"
    "else x.drawImage(e,0,0,204,204);"
    "var u=c.toDataURL('image/png');"
    "window.webkit.messageHandlers.ceAvatar.postMessage({found:1,"
    "diag:'avatar.iframe verdict=poster292 canvas len='+u.length,poster:u});"
    "}catch(err){try{var e2=curB292.e,src2=e2.currentSrc||e2.src||'';"
    "if(!src2||src2.indexOf('data:')===0)throw 0;"
    "fetch(src2,{credentials:'include'}).then(function(r){return r.blob();})"
    ".then(function(bl){var fr2=new FileReader();fr2.onload=function(){try{"
    "window.webkit.messageHandlers.ceAvatar.postMessage({found:1,"
    "diag:'avatar.iframe verdict=poster292 fetch len='+String(fr2.result).length,"
    "poster:String(fr2.result)});}catch(_){}};fr2.readAsDataURL(bl);})"
    ".catch(function(){try{window.webkit.messageHandlers.ceAvatar.postMessage({found:1,"
    "diag:'avatar.iframe verdict=poster292 fail canvas+fetch'});}catch(_){}});"
    "}catch(_){try{window.webkit.messageHandlers.ceAvatar.postMessage({found:1,"
    "diag:'avatar.iframe verdict=poster292 fail canvas'});}catch(__){}}}}"
    "window.__ceAvatarPoster292=function(){poster292(1);};"
    "function keepAlive(){try{var d=f.contentDocument;if(!d)return;var vs=d.querySelectorAll('video');for(var i=0;i<vs.length;i++){var v=vs[i],r=v.getBoundingClientRect();if(r.width<30||r.width>120||r.top+r.height/2>110)continue;if(v.paused){v.muted=true;v.playsInline=true;var pr=v.play();if(pr&&pr.catch)pr.catch(function(){});}var host=v.parentElement||v;var ans=host.getAnimations?host.getAnimations({subtree:true}):[];for(var j=0;j<ans.length;j++)if(ans[j].playState==='paused')ans[j].play();}}catch(_){}}" /* avatar.live:外层保活内层头像video/动画 */
    "window.__ceAvatarResume=function(){window.__ceAvatarPause=0;try{if(f.contentWindow){f.contentWindow.__ceAvatarPause=0;if(f.contentWindow.__ceAvatarResume)f.contentWindow.__ceAvatarResume();}}catch(_){}keepAlive();check();};" /* avatar.live:外层恢复定义,暂停后必续播 */
    "var chkN=0;function check(){if(window.__ceAvatarPause)return;chkN++;keepAlive();if(wasFound&&(chkN%4)!==0)return;var el=elS();if(!wasFound&&el>20&&(chkN%6)!==0)return;" /* avatar.live:每500ms保活不降频,检测判定仍2s一查;未定位超20s检测降到3s一查 */
    "if(!loaded){if(el>=12)post(0,'avatar.iframe verdict=timeout-no-load elapsed>=12s suspected=XFO/CSP-or-network');"
    "else post(0,'avatar.iframe verdict=waiting-load');return;}"
    "var doc=null,href='';"
    "try{doc=f.contentDocument;href=f.contentWindow.location.href;}"
    "catch(e){post(0,'avatar.iframe verdict=load-ok-dom-cross-origin-unverified');return;}"
    "if(!doc||!href||href==='about:blank'){"
    "if(el>=12)post(0,'avatar.iframe verdict=suspected-blocked-blank elapsed>=12s xfo-csp=possible');"
    "else post(0,'avatar.iframe verdict=waiting-load');return;}"
    "var b=null;try{b=cand(doc);}"
    "catch(e){post(0,'avatar.iframe verdict=load-ok-dom-read-error-unverified');return;}"
    "if(b){wasFound=1;missSince=0;curB292=b;var nk=0;"
    "try{nk=f.contentWindow.__ceAvatarKbBlocked||0;}catch(_){}"
    /* build292 动态变换:实测中心/径恒对准圆心,不再写死cy40/w56 */
    "var K292=62/Math.max(b.w,b.h||b.w);if(K292<0.7)K292=0.7;if(K292>1.8)K292=1.8;"
    "var tx292=window.innerWidth/2-b.cx*K292,ty292=40-b.cy*K292;"
    "if(Math.abs(tx292-lastTx292)>1.5||Math.abs(ty292-lastTy292)>1.5||Math.abs(K292-lastK292)>0.01){"
    "lastTx292=tx292;lastTy292=ty292;lastK292=K292;"
    "f.style.transform='translate('+tx292+'px,'+ty292+'px) scale('+K292+')';}"
    "var fr=f.getBoundingClientRect(),ks=fr.width/440;" /* build291 外层坐标供快照裁切 */
    "post(1,'avatar.iframe verdict=verified-avatar tag='+b.e.tagName+"
    "' cx='+Math.round(b.cx/10)*10+' cy='+Math.round(b.cy/10)*10+' w='+Math.round(b.w)+"
    "' ox='+Math.round(fr.left+b.cx*ks)+' oy='+Math.round(fr.top+b.cy*ks)+"
    "' ow='+Math.round(b.w*ks)+' iw='+Math.round(window.innerWidth)+"
    "' frame=440x800 K='+K292.toFixed(3)+' dynTF292 innerNokb='+nk+"
    "' loadElapsed='+Math.round((loadAt-t0)/1000)+'s');poster292(0);return;}"
    "if(wasFound){if(!missSince)missSince=Date.now();"
    "if(Date.now()-missSince<9000)return;wasFound=0;}"
    "var path='/';try{path=new URL(href).pathname.replace(/[^a-zA-Z0-9/_-]/g,'').slice(0,60);}catch(_){}"
    "if(el>=20)post(0,'avatar.iframe verdict=load-ok-no-avatar path='+path+"
    "' elapsed>=20s suspected=login-or-blocked-or-layout-changed');"
    "else post(0,'avatar.iframe verdict=load-ok-waiting-avatar path='+path);}"
    "f.addEventListener('load',function(){loaded=1;if(!loadAt)loadAt=Date.now();"
    "post(0,'avatar.iframe verdict=load-event');check();});"
    "f.addEventListener('error',function(){"
    "post(0,'avatar.iframe verdict=iframe-error');});"
    "document.addEventListener('focusin',function(e){var t=e.target;"
    "if(t&&(t.tagName==='INPUT'||t.tagName==='TEXTAREA'||t.isContentEditable)){"
    "try{t.blur();}catch(_){}}},true);"
    "post(0,'avatar.iframe verdict=start frame=440x800 baseURL=muse.ai');"
    "setInterval(check,500);check();"
    "</script></body></html>";
static int g_dbAvatarDirectForced; /* build425 iframe失败自动回退直载(逻辑) */
static int dbAvatarS8Direct(void) {   /* 回退直载开关 avatar.iframe:默认0走iframe */
    id_t d = m0(K("NSUserDefaults"), "standardUserDefaults");
    if (!d || !respondsTo(d, "boolForKey:")) return 0;
    return ((signed char (*)(id_t, SEL_T, id_t))objc_msgSend)(
        d, S("boolForKey:"), ns("ceAvatarS8Direct")) ? 1 : 0;
}
static void dbAvatarWebLoad(int force);
static id_t dbAvatarWebEnsure(id_t page, double x, double y, double size) {
    if (g_dbAvatarWeb) return g_dbTitleAvatar;   /* 圆裁容器 avatar.fullpage */
    dlopen("/System/Library/Frameworks/WebKit.framework/WebKit", RTLD_NOW_LAZY);
    id_t wkCls = K("WKWebView"), cfgCls = K("WKWebViewConfiguration");
    if (!wkCls || !cfgCls) return NULL;
    id_t cfg = m0(m0(cfgCls, "alloc"), "init");
    id_t storeCls = K("WKWebsiteDataStore");
    if (cfg && storeCls && respondsTo(cfg, "setWebsiteDataStore:"))
        v1(cfg, "setWebsiteDataStore:", m0(storeCls, "defaultDataStore"));
    if (cfg && respondsTo(cfg, "setAllowsInlineMediaPlayback:"))
        vBool(cfg, "setAllowsInlineMediaPlayback:", 1);
    /* 自动播放全放开 avatar.anim:头像窗不吃触摸永无用户手势,默认
       自动播放策略会把 video 头像按在首帧;主窗点过能播、这里不能,
       正是真机静止的原因之一。WKAudiovisualMediaTypesNone=0 */
    if (cfg && respondsTo(cfg, "setMediaTypesRequiringUserActionForPlayback:"))
        v1Long(cfg, "setMediaTypesRequiringUserActionForPlayback:", 0);
    id_t pagePrefs = cfg && respondsTo(cfg, "defaultWebpagePreferences")
                   ? m0(cfg, "defaultWebpagePreferences") : NULL;
    if (pagePrefs && respondsTo(pagePrefs, "setAllowsContentJavaScript:"))
        vBool(pagePrefs, "setAllowsContentJavaScript:", 1);   /* P4:替代已废弃 javaScriptEnabled */
    if (pagePrefs && respondsTo(pagePrefs, "setPreferredContentMode:"))
        v1Long(pagePrefs, "setPreferredContentMode:", 1);   /* 手机内容模式:桌面模式下不显头像 avatar.mobileua */
    id_t ucc = cfg && respondsTo(cfg, "userContentController")
             ? m0(cfg, "userContentController") : NULL;
    if (ucc && g_actionTarget && respondsTo(ucc, "addScriptMessageHandler:name:"))
        m2(ucc, "addScriptMessageHandler:name:", g_actionTarget, ns("ceAvatar"));
    id_t scriptCls = K("WKUserScript");
    if (ucc && scriptCls && respondsTo(ucc, "addUserScript:")) {
        id_t sc = m0(scriptCls, "alloc");
        sc = ((id_t (*)(id_t, SEL_T, id_t, long, int))objc_msgSend)(
            sc, S("initWithSource:injectionTime:forMainFrameOnly:"),
            ns(kDbAvatarWebJS), 0L, 0);   /* documentStart,全frame:可见垫片进iframe,定位只主frame avatar.anim */
        if (sc) v1(ucc, "addUserScript:", sc);
    }
    /* 整页尺寸浏览器+68圆裁容器 avatar.fullpage:68x68小窗里网页不
       渲染头像(日志near=空,主窗同页有56头像),故浏览器给整页宽高
       (pageW x 800)正常移动版式渲染,偏移使页面中心对准圆心,
       容器clips+圆角只露头像圆。x=(pageW-68)/2故web.x=-x。 */
    double pageW = 2.0 * x + size;
    id_t web = m0(wkCls, "alloc");
    web = ((id_t (*)(id_t, SEL_T, CGRect_t, id_t))objc_msgSend)(
        web, S("initWithFrame:configuration:"), RECT(-x, -6.0, pageW, 800.0), cfg);
    if (!web) return NULL;
    id_t box = initFrame(C("UIView"), RECT(x, y, size, size));
    if (!box) return NULL;
    g_dbAvatarWeb = web; g_dbTitleAvatar = box;
    v0(web, "retain");
    ceInstallAvatarNoKeyboard(web);   /* 加载前禁头像页请求/抢键盘 avatar.nokb */
    if (respondsTo(web, "setCustomUserAgent:"))
        v1(web, "setCustomUserAgent:", ns(
            "Mozilla/5.0 (iPhone; CPU iPhone OS 17_4 like Mac OS X) "
            "AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.4 "
            "Mobile/15E148 Safari/604.1"));   /* 手机标识符 avatar.mobileua */
    if (respondsTo(web, "setNavigationDelegate:"))
        v1(web, "setNavigationDelegate:", g_actionTarget);
    if (respondsTo(web, "setUIDelegate:"))
        v1(web, "setUIDelegate:", g_actionTarget);
    vBool(web, "setOpaque:", 0);
    v1(web, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    vBool(web, "setUserInteractionEnabled:", 0);   /* 只显示,不吃触摸 */
    vBool(box, "setUserInteractionEnabled:", 0);
    vBool(box, "setOpaque:", 0);
    v1(box, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    vBool(box, "setClipsToBounds:", 1);
    { id_t layer = m0(box, "layer");
      if (layer) { mD(layer, "setCornerRadius:", size / 2.0);
                   vBool(layer, "setMasksToBounds:", 1); } }  /* 裁成头像圆 */
    v1Long(web, "setAutoresizingMask:", 0);   /* 固定显示:父级尺寸变不拉伸头像浏览器 avatar.kbfixed */
    v1Long(box, "setAutoresizingMask:", 0);
    id_t scroll = respondsTo(web, "scrollView") ? m0(web, "scrollView") : NULL;
    if (scroll) {
        vBool(scroll, "setOpaque:", 0); /* ai.db96 头像WebView容器清透明 */
        v1(scroll, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
        if (respondsTo(web, "setUnderPageBackgroundColor:"))
            v1(web, "setUnderPageBackgroundColor:", m0(K("UIColor"), "clearColor"));
        vBool(scroll, "setScrollEnabled:", 0);
        /* 关自适应 avatar.noadapt avatar.kbfixed:键盘/安全区不许
           系统自适应改头像页 contentInset 把头像顶走,偏移恒0 */
        if (respondsTo(scroll, "setContentInsetAdjustmentBehavior:"))
            v1Long(scroll, "setContentInsetAdjustmentBehavior:", 2);   /* never */
        if (respondsTo(scroll, "setContentInset:")) {
            UIEdgeInsets_t zero = {0, 0, 0, 0};
            ((void (*)(id_t, SEL_T, UIEdgeInsets_t))objc_msgSend)(
                scroll, S("setContentInset:"), zero);
        }
        vPoint(scroll, "setContentOffset:", (CGPoint_t){0, 0});
        vBool(scroll, "setBounces:", 0);
        vBool(scroll, "setShowsVerticalScrollIndicator:", 0);
        vBool(scroll, "setShowsHorizontalScrollIndicator:", 0);
        id_t sl = m0(scroll, "layer");
        if (sl) { mD(sl, "setCornerRadius:", 0.0);
                  vBool(sl, "setMasksToBounds:", 0); }
    }
    /* alpha 0.01不节流 avatar.fullpage:alpha=0时WKWebView停渲染,
       JS永远定位不到(同主窗收起alpha0.01口径);0.01近乎不可见,
       JS定位到头像后dbAvatarAnimRefresh定格1。 */
    mD(box, "setAlpha:", 0.01);   /* JS定位到头像前不显,防登录页裁进圆 */
    v1(box, "setAccessibilityLabel:", ns("Muse 头像"));
    v1(box, "addSubview:", web);
    if (page) v1(page, "addSubview:", box);
    crumbLog("双浏览器头像: 头像WKWebView已建 整页浏览器68圆裁容器 手机UA 自动播放放开 avatar.web avatar.mobileua avatar.fullpage avatar.noring avatar.pos76 avatar.anim avatar.platehide avatar.platehide2 avatar.topmargin avatar.qqimg avatar.fit68 avatar.perf avatar.state avatar.hop avatar.kbfixed avatar.noadapt avatar.nowhite avatar.innermost avatar.pinframe avatar.nokb avatar.iframe web.ghost");
    return box;
}
static void dbAvatarWebLoad(int force) {
    if (!g_dbAvatarWeb) return;
    if (g_dbAvatarWebLoaded && !force) return;
    /* perf444 冷启动卡顿:头像是 muse.ai 整页(440x800)WebView,
       与 webui/当前AI页/图标包注入同秒拉起,内存 165->492MB 且首帧
       settleLag 87.8。开屏期延后 2.5s 再载,poster 静态图先顶,
       不与冷启动重活抢内存/CPU;force(未ready节流重载)不延后。 */
    if (!force && g_splash) {
        static int avatarDefer444;
        if (!avatarDefer444) {
            avatarDefer444 = 1;
            extern char _dispatch_main_q;
            dispatch_after(dispatch_time(0, 2500000000LL),
                           (void *)&_dispatch_main_q, ^{
                avatarDefer444 = 0;
                if (!g_dbAvatarWebLoaded) dbAvatarWebLoad(0);
            });
        }
        return;
    }
    if (force && g_dbAvatarWebReady) return;   /* 已实时显示不重载闪烁 */
    /* perf470 force重载最小间隔8s:多路节流重载(静态刷新/tick/点按)
       同秒叠加只跑一次整页重载,不反复拉 muse.ai 整页抢内存 */
    { static double lastAvatarLoad470; double now470 = dbNow();
      if (force && g_dbAvatarWebLoaded && now470 - lastAvatarLoad470 < 8.0) return;
      lastAvatarLoad470 = now470; }
    id_t url = m1(K("NSURL"), "URLWithString:", ns("https://muse.ai/"));
    if (!url) return;
    g_dbAvatarWebLoaded = 1; g_dbAvatarWebReady = 0;
    ceInstallAvatarNoKeyboard(g_dbAvatarWeb);   /* 重载/进程回收后仍禁键盘 avatar.nokb */
    /* S8 默认 iframe 隔离 avatar.iframe:本地包装页+固定440x800 iframe;
       ceAvatarS8Direct=YES 才回退原直载+逐帧钉位。失败不自动回退,
       verdict 进 diag 明示,不冒充 iframe 成功。 */
    if (!dbAvatarS8Direct() && !g_dbAvatarDirectForced &&
        respondsTo(g_dbAvatarWeb, "loadHTMLString:baseURL:")) {
        ((id_t (*)(id_t, SEL_T, id_t, id_t))objc_msgSend)(
            g_dbAvatarWeb, S("loadHTMLString:baseURL:"),
            ns(kDbAvatarIframeHTML), url);
        crumbLog("双浏览器头像: 加载网页版头像区 force=%d mode=iframe frame=440x800 baseURL=muse.ai fallbackSwitch=ceAvatarS8Direct avatar.web avatar.iframe", force);
        return;
    }
    id_t req = m1(K("NSURLRequest"), "requestWithURL:", url);
    if (!req) { g_dbAvatarWebLoaded = 0; return; }
    v1(g_dbAvatarWeb, "loadRequest:", req);
    crumbLog("双浏览器头像: 加载网页版头像区 force=%d mode=direct-fallback avatar.web avatar.iframe", force);
}
/* build269 头像同步(用户截图:切换面板 Muse 蓝M,聊天顶部实时真头像):
   面板 chip/消息行走 poster(dbAvatarImg),旧抓图链 dbAvatarFetch 在
   新核心 WebView eval fetchImg,但 ceImg handler 只注册在已删的旧
   g_dbWeb(27),回传无人收,poster 永不落盘只剩随包蓝M。改同源截
   顶部实时头像 WKWebView 圆裁区落 poster,面板/消息行与聊天界面
   一致;定位成功/开切换面板时节流触发,失败保留旧 poster 不冒充。 */
static void aiPanelRefresh269(void);   /* 35e:面板开着则重渲染 */
static double g_dbAvatarOx291, g_dbAvatarOy291, g_dbAvatarOw291, g_dbAvatarIw291; /* build291 JS外层头像中心/径/视口宽 */
static void dbAvatarSnapTry282(int attempt282);
static void dbAvatarSnapLater282(int attempt282, double delay282) {
    /* found跃迁只证明DOM定位,不保证首帧已绘;延迟截+拒收间隔重试 */
    id_t tc = K("NSTimer");
    if (!tc || !respondsTo(tc, "scheduledTimerWithTimeInterval:repeats:block:")) {
        dbAvatarSnapTry282(attempt282); return;
    }
    ((id_t (*)(id_t, SEL_T, double, signed char, void *))objc_msgSend)(
        tc, S("scheduledTimerWithTimeInterval:repeats:block:"),
        delay282, 0, (void *)^{ dbAvatarSnapTry282(attempt282); });
}
static void dbAvatarSnapSync269(void) {
    dbAvatarSnapLater282(0, 0.9);
    /* build292 开面板/定位成功同时直提poster,不只等快照裁切 */
    if (g_dbAvatarWeb)
        ceEvalSubmit(g_dbAvatarWeb, 0,
                     "window.__ceAvatarPoster292&&window.__ceAvatarPoster292();",
                     NULL);
}
static void dbAvatarSnapTry282(int attempt282) {
    static int busy269; static double last269;
    if (busy269 || !g_dbAvatarWeb || !g_dbTitleAvatar) return;
    /* build282 评审实锤:开面板先退让把头像盒alpha写0.01,旧alpha守卫
       把面板触发每次吞掉;非Muse页开面板curIdx守卫同样吞。快照截
       WebView内容不依赖盒alpha/当前页,只认定位ready。 */
    if (!g_dbAvatarWebReady) return;
    double now = dbNow();
    if (!attempt282 && now - last269 < 2.0) return;
    if (!respondsTo(g_dbAvatarWeb,
                    "takeSnapshotWithConfiguration:completionHandler:"))
        return;
    id_t cfgCls = K("WKSnapshotConfiguration");
    if (!cfgCls) return;
    CGRect_t wf = frameOf(g_dbAvatarWeb), bf = frameOf(g_dbTitleAvatar);
    if (bf.size.w < 40 || bf.size.h < 40) return;
    /* build291 快照拒收根因(日志try0-3 all0/0/0/15% ctr0/0/0/1%):
       旧裁圆裁区换算rect=186,6与头像真中心错位约60pt,±20变体够不着。
       改按JS回报外层中心ox/oy/径ow裁:0=中心+ow 1=中心+68
       2=中心+ow*1.3 3=旧圆裁区;CSSpx按bounds/iw换算到view点。 */
    double rx = -wf.origin.x, ry = -wf.origin.y;
    double sw291 = bf.size.w, sh291 = bf.size.h;
    if (g_dbAvatarOw291 > 20 && attempt282 < 3) {
        double ks291 = g_dbAvatarIw291 > 50 ? wf.size.w / g_dbAvatarIw291 : 1.0;
        double side291 = attempt282 == 0 ? g_dbAvatarOw291
                       : attempt282 == 1 ? 68.0 : g_dbAvatarOw291 * 1.3;
        sw291 = sh291 = side291 * ks291;
        rx = g_dbAvatarOx291 * ks291 - sw291 / 2.0;
        ry = g_dbAvatarOy291 * ks291 - sh291 / 2.0;
    }
    if (rx < 0) rx = 0;
    if (ry < 0) ry = 0;
    id_t cfg = m0(m0(cfgCls, "alloc"), "init");
    if (!cfg) return;
    if (respondsTo(cfg, "setRect:"))
        ((void (*)(id_t, SEL_T, CGRect_t))objc_msgSend)(
            cfg, S("setRect:"), RECT(rx, ry, sw291, sh291));
    if (respondsTo(cfg, "setSnapshotWidth:"))
        v1(cfg, "setSnapshotWidth:",
           mLong(K("NSNumber"), "numberWithInt:", 204));
    if (respondsTo(cfg, "setAfterScreenUpdates:"))
        vBool(cfg, "setAfterScreenUpdates:", 1);
    busy269 = 1; if (!attempt282) last269 = now;
    ((void (*)(id_t, SEL_T, id_t, void *))objc_msgSend)(
        g_dbAvatarWeb,
        S("takeSnapshotWithConfiguration:completionHandler:"), cfg,
        (void *)^(id_t img, id_t err) {
            busy269 = 0;
            CGSize_t sz = img
                ? ((CGSize_t (*)(id_t, SEL_T))objc_msgSend)(img, S("size"))
                : (CGSize_t){0, 0};
            int ap282 = -1, cp282 = -1;
            int real282 = img && sz.w >= 40 && sz.h >= 40 &&
                          dbAvatarImgReal282(img, &ap282, &cp282);
            id_t png = real282 ? UIImagePNGRepresentation(img) : NULL;
            if (!png || lengthOf(png) < 3000) {
                crumbLog("build291 头像快照拒收 try=%d rect=%.0f,%.0f,%.0fx%.0f "
                         "wf=%.0f,%.0f,%.0fx%.0f img=%.0fx%.0f all=%d%% ctr=%d%% "
                         "len=%lu err=%s",
                         attempt282, rx, ry, sw291, sh291,
                         wf.origin.x, wf.origin.y, wf.size.w, wf.size.h,
                         sz.w, sz.h, ap282, cp282, lengthOf(png),
                         err ? "有" : "无");
                if (attempt282 < 3) dbAvatarSnapLater282(attempt282 + 1, 0.9);
                return;
            }
            char dir[MAX_PATH];
            snprintf(dir, sizeof(dir), "%s/Documents/exports", g_root);
            mkdir(dir, 0755);
            char ap[MAX_PATH]; dbAvatarLocalPath(ap, sizeof(ap));
            id_t wok282 = m2(png, "writeToFile:atomically:", ns(ap), (id_t)1);
            if (!wok282) {
                crumbLog("build282 头像poster写盘失败 try=%d", attempt282);
                return;
            }
            g_dbAvatarReady = 1;
            crumbLog("build291 头像同步 快照落poster try=%d rect=%.0f,%.0f "
                     "all=%d%% ctr=%d%% len=%lu",
                     attempt282, rx, ry, ap282, cp282, lengthOf(png));
            dbAvatarStaticRefresh();
            aiPanelRefresh269();
        });
    v0(cfg, "release");
}
/* 头像被键盘顶 avatar.kbfixed:键盘升/收同步给头像页JS,键盘期间
   JS冻结变换禁止重锁(关自适应 avatar.noadapt);只在升/收跃迁时发,
   不随键盘动画帧刷。头像页重载完成也补同步一次。 */
static void dbAvatarKbSync(void) {
    if (!g_dbAvatarWeb) return;
    char js[64];
    snprintf(js, sizeof(js), "window.__ceAvatarKb=%d;", g_dbKbH > 0 ? 1 : 0);
    ceEvalSubmit(g_dbAvatarWeb, 0, js, NULL);   /* 头像窗独立串行 eval.registry */
}
/* heat.avatar:头像页是整页muse.ai+可见垫片,不可见时仍rAF逐帧钉位
   +350ms tick+video动画=发热大头。不可见(切走Claude页/网页层展开
   盖住/退后台)暂停rAF/tick/iframe检测/video;可见恢复原帧率,
   不降可见品质(用户口径)。状态跃迁才eval,不刷JS。 */
static void dbAvatarPauseSync(void) {
    if (!g_dbAvatarWeb) return;
    int paused = g_appBackground ? 1 : 0; /* ai.db70 WebView不暂停:切AI/网页盖住不pause重载空白,只退后台暂停 */
    static int lastPaused = -1;
    if (paused && paused == lastPaused) return;   /* avatar.live:恢复不去重,页面重载/同页点按必重发续播 */
    lastPaused = paused;
    const char *js = paused
        ? "window.__ceAvatarPause=1;"
          "try{document.querySelectorAll('video').forEach(function(v){v.pause();});}catch(_){}"
          "try{var f=document.getElementById('ceAvatarFrame');"
          "if(f&&f.contentWindow){f.contentWindow.__ceAvatarPause=1;"
          "f.contentWindow.document.querySelectorAll('video').forEach(function(v){v.pause();});}}catch(_){}"
        : "window.__ceAvatarPause=0;"
          "try{document.querySelectorAll('video').forEach(function(v){v.muted=true;v.playsInline=true;var p=v.play();if(p&&p.catch)p.catch(function(){});});}catch(_){}"
          "try{var f=document.getElementById('ceAvatarFrame');"
          "if(f&&f.contentWindow){f.contentWindow.__ceAvatarPause=0;"
          "if(f.contentWindow.__ceAvatarResume)f.contentWindow.__ceAvatarResume();"
          "f.contentWindow.document.querySelectorAll('video').forEach(function(v){v.muted=true;v.playsInline=true;var p=v.play();if(p&&p.catch)p.catch(function(){});});}}catch(_){}"
          "if(window.__ceAvatarResume)window.__ceAvatarResume();";   /* avatar.live:恢复必续播video+内层恢复 */
    ceEvalSubmit(g_dbAvatarWeb, 0, js, NULL);   /* 头像窗独立串行 eval.registry */
    crumbLog("头像暂停同步 paused=%d heat.avatar", paused);
}

/* ceAvatar 回报(原 31 dbScriptMessage 的头像分支,31 已删故迁入 26;
   37 需注册 userContentController:didReceiveScriptMessage: -> 本函数)。
   只认主 frame + https://muse.ai(及子域),其余丢弃。 */
static int dbAvatarBridgeOriginOk(id_t frame) {
    if (!frame || !respondsTo(frame, "isMainFrame") ||
        !mBool0(frame, "isMainFrame")) return 0;
    id_t org = respondsTo(frame, "securityOrigin")
             ? m0(frame, "securityOrigin") : NULL;
    const char *host = org && respondsTo(org, "host")
                     ? utf8(m0(org, "host")) : "";
    const char *proto = org && respondsTo(org, "protocol")
                      ? utf8(m0(org, "protocol")) : "";
    if (!proto || strcmp(proto, "https") || !host) return 0;
    size_t hn = strlen(host), dn = strlen("muse.ai");
    return !strcmp(host, "muse.ai") ||
           (hn > dn && host[hn - dn - 1] == '.' &&
            !strcmp(host + hn - dn, "muse.ai"));
}
void daHostState(int aiIdx, int generating, int loggedIn,
                 const char *title); /* 36b 实现,头像实证登录走统一落态 */
static void dbScriptMessage(id_t self, SEL_T cmd, id_t ucc, id_t msg) {
    (void)self; (void)cmd; (void)ucc;
    const char *handler = (msg && respondsTo(msg, "name"))
                        ? utf8(m0(msg, "name")) : "";
    if (!handler || strcmp(handler, "ceAvatar")) return;
    id_t frame = msg && respondsTo(msg, "frameInfo")
               ? m0(msg, "frameInfo") : NULL;
    if (!dbAvatarBridgeOriginOk(frame)) {
        crumbLog("JS桥拒绝:ceAvatar 非主frame或origin不在白名单");
        return;
    }
    id_t body = msg && respondsTo(msg, "body") ? m0(msg, "body") : NULL;
    int found = 0; const char *diag = "";
    if (body && respondsTo(body, "objectForKey:")) {
        id_t f = m1(body, "objectForKey:", ns("found"));
        found = (f && respondsTo(f, "intValue") && mLL(f, "intValue")) ? 1 : 0;
        diag = utf8(m1(body, "objectForKey:", ns("diag")));
        if (!diag) diag = "";
    }
    { /* 原生侧日志降频兜底(JS侧已降频):found/verdict翻转即记,
         同态30s一条并带suppressed;poster/回退/ready逻辑不受影响 */
      static int lastFoundLog = -1, suppressedLog;
      static char lastVerdictLog[64];
      static double lastLogAt;
      char verdict[64] = "";
      const char *vp = diag ? strstr(diag, "verdict=") : NULL;
      if (vp) snprintf(verdict, sizeof(verdict), "%.40s", vp + 8);
      else snprintf(verdict, sizeof(verdict), "%.40s", diag ?: "");
      double nowLog = dbNow();
      if (found != lastFoundLog ||
          strcmp(verdict, lastVerdictLog) ||
          nowLog - lastLogAt >= 30.0) {
          crumbLog("双浏览器头像: JS定位 found=%d %s suppressed=%d avatar.web avatar.loc",
                   found, diag, suppressedLog);
          lastFoundLog = found;
          snprintf(lastVerdictLog, sizeof(lastVerdictLog), "%s", verdict);
          lastLogAt = nowLog; suppressedLog = 0;
      } else suppressedLog++;
    }
    if (g_dbTitleAvatar && diag && strstr(diag, "avatar.iframe"))
        v1(g_dbTitleAvatar, "setAccessibilityLabel:",
           ns(found ? "Muse 头像" : "Muse 头像 iframe 未验证"));
    if (found && diag && strstr(diag, "verified-avatar")) {
        /* build291 头像实证登录:顶部真头像只在已登录对话页出现,
           主桥漏报时以此确认Muse登录态并落盘(面板恢复同键) */
        const char *po291;
        if ((po291 = strstr(diag, " ox="))) g_dbAvatarOx291 = atof(po291 + 4);
        if ((po291 = strstr(diag, " oy="))) g_dbAvatarOy291 = atof(po291 + 4);
        if ((po291 = strstr(diag, " ow="))) g_dbAvatarOw291 = atof(po291 + 4);
        if ((po291 = strstr(diag, " iw="))) g_dbAvatarIw291 = atof(po291 + 4);
        id_t ud291 = m0(K("NSUserDefaults"), "standardUserDefaults");
        if (ud291 && respondsTo(ud291, "setInteger:forKey:"))
            ((void (*)(id_t, SEL_T, long, id_t))objc_msgSend)(
                ud291, S("setInteger:forKey:"), 2L, ns("ceAiLoggedIn282_0"));
        if (aiCurIdx() == 0 && g_dbLoggedIn != 1) {
            crumbLog("build291 头像实证Muse已登录 ox=%.0f oy=%.0f ow=%.0f iw=%.0f",
                     g_dbAvatarOx291, g_dbAvatarOy291, g_dbAvatarOw291, g_dbAvatarIw291);
            /* 统一落态:旧版只写g_dbLoggedIn,面板态g_aiStateLoggedIn
               与落盘不同步=登录态多处矛盾;走daHostState同口径 */
            daHostState(0, g_dbGen ? 1 : 0, 1, g_dbCurTitle);
        }
    }
    /* build292 poster直提落盘:canvas/fetch dataURL解码验真才写,
       写完静态层+切换面板同源刷新,蓝M不再冒充真头像 */
    if (body && respondsTo(body, "objectForKey:")) {
        const char *poster292 = utf8(m1(body, "objectForKey:", ns("poster")));
        const char *comma292 = poster292 ? strchr(poster292, ',') : NULL;
        if (poster292 && comma292 && strstr(poster292, ";base64") &&
            strlen(poster292) < 3000000) {
            id_t data292 = ((id_t (*)(id_t, SEL_T, id_t, unsigned long))objc_msgSend)(
                m0(K("NSData"), "alloc"),
                S("initWithBase64EncodedString:options:"), ns(comma292 + 1), 0UL);
            id_t img292 = data292 ? m1(K("UIImage"), "imageWithData:", data292) : NULL;
            int ap292 = -1, cp292 = -1;
            if (img292 && dbAvatarImgReal282(img292, &ap292, &cp292)) {
                id_t png292 = UIImagePNGRepresentation(img292);
                char dir292[MAX_PATH];
                snprintf(dir292, sizeof(dir292), "%s/Documents/exports", g_root);
                mkdir(dir292, 0755);
                char apath292[MAX_PATH]; dbAvatarLocalPath(apath292, sizeof(apath292));
                if (png292 && lengthOf(png292) >= 3000 &&
                    m2(png292, "writeToFile:atomically:", ns(apath292), (id_t)1)) {
                    g_dbAvatarReady = 1;
                    crumbLog("build292 切换头像 poster直提落盘 all=%d%% ctr=%d%% len=%lu",
                             ap292, cp292, lengthOf(png292));
                    dbAvatarStaticRefresh();
                    aiPanelRefresh269();
                } else crumbLog("build292 切换头像 poster直提写盘失败");
            } else crumbLog("build292 切换头像 poster直提拒收 all=%d%% ctr=%d%%",
                            ap292, cp292);
            if (data292) v0(data292, "release");
        }
    }
    /* build425 逻辑修:iframe 模式失败(跨源不可读/被拒嵌空白/超时/
       20s无头像)旧版只记 diag 不回退,实时层恒不 ready,各处只剩蓝M。
       现自动切直载+逐帧钉位重载一次,直载是已验证路径。 */
    if (!found && !g_dbAvatarDirectForced && !dbAvatarS8Direct() && diag &&
        (strstr(diag, "cross-origin-unverified") ||
         strstr(diag, "suspected-blocked-blank") ||
         strstr(diag, "timeout-no-load") ||
         strstr(diag, "load-ok-no-avatar"))) {
        g_dbAvatarDirectForced = 1; g_dbAvatarWebLoaded = 0;
        crumbLog("build425 Muse头像iframe失败自动回退直载 diag=%s", diag);
        dbAvatarWebLoad(0);
    }
    if (found != g_dbAvatarWebReady) {
        g_dbAvatarWebReady = found;
        dbAvatarStaticRefresh(); /* build240 定位到切实时层,未定位显poster不白圆 */
        dbAvatarAnimRefresh();
        if (found) dbAvatarSnapSync269(); /* build269 定位成功截实时头像同步poster */
    }
}
/* ===== 移植B:26 头像构建/动画/状态气泡保留 sixai 原样(禁区);
   名字/状态/登录 cookie 接线照 3.0(六家隔离,defaultDataStore) ===== */
static void dbHeaderRefresh(void) {
    if (!g_dbTitleLabel) return;
    static char lastTitle[260] = "\x01";
    const char *t = aiCurName();   /* 六家各自名字,不串 */
    if (t && strcmp(lastTitle, t)) {
        snprintf(lastTitle, sizeof(lastTitle), "%s", t);
        v1(g_dbTitleLabel, "setText:", ns(t));
        if (g_dbTopCap) dbChatLayout();   /* 名字变长变短,胶囊跟随自适应 cap.fit */
    }
    if (g_dbInputPh) {
        char ph[200];
        snprintf(ph, sizeof(ph), "可按住 转文字"); /* build253 按图 */
        v1(g_dbInputPh, "setText:", ns(ph));
    }
    dbAvatarStaticRefresh(); /* build173 头像按当前AI官方图标,切AI/状态刷新都同步不串图 */
}
static const char *dbAgentName(void) { return aiCurName(); }
static void onAvatarNameRefreshDone(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd; (void)obj;
    dbHeaderRefresh(); dbChatStatusRefresh();
}
static void dbAvatarNameRefreshTap(void) {
    if (g_dbLoggedIn == 0) {   /* 掉线点头像同点胶囊:开网页层重登(浏览器移植) */
        museEnsure(); dbShowWeb(1, 0);
        return;
    }
    if (!g_dbAvatarWebReady) dbAvatarWebLoad(1);   /* S8头像未定位顺带补载(sixai) */
    dbScrapeSoon(0.1);   /* 新核心刷新当前 AI(六家隔离) */
    dbNote("正在刷新…");
    dbLater("doAvatarNameRefreshDone:", NULL, 1.2);
}
static void dbConvNamePrompt(void) {
    dbPromptShow("给这个对话命名（清空保存恢复原名）", g_dbCurTitle, ^(id_t val) {
        if (!val) return;
        char name[200];
        snprintf(name, sizeof(name), "%s", utf8(val) ? utf8(val) : "");
        daCoreRenameCurrent(name);   /* 命名交新核心当前会话 */
        dbNote(name[0] ? "对话名称已保存" : "已恢复原对话名");
    });
}
static char g_dbCtlMode[40];   /* ai.p17 模式名(35e 定义,此处只读) */
static void dbSetStatus(const char *s) {
    static char lastStatus[320] = "\x01";
    int changed = 0;
    /* ai.p17 工作模式挂进名字卡副行:空对话页头像下的气泡会被名字卡压掉半截,
       模式改由「豆包」这张卡的第二行显示(用户圈定位置) */
    /* ai.p17 副行只放纯文字:技能提示等前导的 / ／ › ▸ · • | 一律剥掉 */
    char clean[340];
    snprintf(clean, sizeof(clean), "%s", s ? s : "");
    int ci = 0, clen = (int)strlen(clean);
    while (ci < clen && (clean[ci] == ' ' || clean[ci] == '\t' ||
                         clean[ci] == '/' || clean[ci] == '|' ||
                         (ci + 2 < clen && clean[ci] == '\xEF' && clean[ci+1] == '\xBC' &&
                          clean[ci+2] == '\x8F') ||
                         (ci + 2 < clen && clean[ci] == '\xE2' && clean[ci+1] == '\x80' &&
                          (clean[ci+2] == '\xA2' || clean[ci+2] == '\xA3' ||
                           clean[ci+2] == '\xA4' || clean[ci+2] == '\xA5' ||
                           clean[ci+2] == '\xA6')) ||
                         (ci + 2 < clen && clean[ci] == '\xE2' && clean[ci+1] == '\x96' &&
                          (clean[ci+2] == '\xB8' || clean[ci+2] == '\xB9'))))
        ci += (clean[ci] == '\xEF' || clean[ci] == '\xE2') ? 3 : 1;
    char full[400];
    if (g_dbCtlMode[0] && !strstr(clean + ci, "工作·"))
        snprintf(full, sizeof(full), "%s%s工作·%s",
                 clean + ci, (clean + ci)[0] ? " · " : "", g_dbCtlMode);
    else
        snprintf(full, sizeof(full), "%s", clean + ci);
    s = full;
    if (g_dbStatus && s && strcmp(lastStatus, s)) {
        changed = 1;
        snprintf(lastStatus, sizeof(lastStatus), "%s", s);
        v1(g_dbStatus, "setText:", ns(s));
        int bad = strstr(s, "掉线") || strstr(s, "加载失败") || strstr(s, "请登录") || strstr(s, "发送失败") || strstr(s, "需要验证") || strstr(s, "验证未通过") || strstr(s, "网络异常"); /* ai.db5 短词失败态红字 */
        v1(g_dbStatus, "setTextColor:", bad ? ceRed() : ceMuted());
    }
    dbHeaderRefresh();
    if (changed && g_dbTopCap) dbChatLayout();   /* 状态内容变,胶囊自适应 cap.fit */
}
/* 去蓝环(12:27真机截图红圈):头像外围蓝色分段线框整圈去掉,
   不再画任何颜色的环(发送中黄/成功绿/失败红一并去掉,免换个
   颜色又冒出来);发送状态改由顶部状态行+连接徽标文字表示。
   下面只保留发送链状态判定(dbAvatarRingStateNow)供徽标用,
   环视图本身恒隐藏恒透明,网页展开退让组里留着只为同组动画
   几何不变。avatar.noring */
static int dbAvatarRingStateNow(void) {
    /* 3.0:状态只认新核心回写标志(生成/发送/失败/完成),气泡动画本身 sixai 原样。 */
    if (g_dbSendPhase || g_dbGen || g_dbRestorePending) {
        g_dbAvatarOutcome = 1; return 1;
    }
    if (g_dbAvatarOutcome == 3) return 3;
    return g_dbAvatarOutcome;
}
static void dbAvatarRingSync(int st) {
    (void)st;   /* 状态判定在 dbAvatarRingStateNow,供徽标/状态行用 */
    if (!g_dbAvatarRing) return;
    vBool(g_dbAvatarRing, "setHidden:", 1);   /* 去蓝环:恒隐藏 avatar.noring */
    mD(g_dbAvatarRing, "setAlpha:", 0.0);
}
/* 头像状态液态小字圆角徽标:已连接/发送中/已完成/发送失败其他状态同样,
   同一68x20全圆角胶囊只换10pt小字;玻璃与发送ID库弹窗(dbGlassCard)
   一模一样:白液态玻璃ceWhite/overlay0.10,不再黄/绿/红彩色tint,
   状态靠文字区分(发送失败小字红,其余蓝字同弹窗行;去蓝环)。
   发送中/发送失败随状态常驻;已完成在发送中->返回跃迁后显3.2秒;
   已连接在连接成功后显3.2秒(发送/失败态优先,不被连接提示盖掉);
   未发送不挂徽标免常驻遮头像。常驻绿点已删。掉线撤已连接。 */
/* ai.p10 头像下方状态气泡:宽度跟文字实测自适应(固定68会把"网络未通"挤爆),
   胶囊半径=高/2,出现时弹簧弹入,和豆包手机版头像下的小气泡一致 */
static double g_dbBadgeW = 68.0;
static int g_dbBadgePops = 0;
static double dbBadgeTextW(id_t label) {
    double w = 0;
    if (label && respondsTo(label, "text") && respondsTo(label, "font")) {
        id_t t = m0(label, "text");
        id_t f = m0(label, "font");
        if (t && f && respondsTo(t, "sizeWithAttributes:")) {
            id_t attrs = m0(K("NSMutableDictionary"), "dictionary");
            if (attrs) {
                m2(attrs, "setObject:forKey:", f, ns("NSFont"));
                CGSize_t sz = ((CGSize_t (*)(id_t, SEL_T, id_t))objc_msgSend)(
                    t, S("sizeWithAttributes:"), attrs);
                if (sz.w > 0) w = sz.w;
            }
        }
    }
    return w;
}
static void dbBadgeFit(void) {
    if (!g_dbAvatarConnBadge) return;
    double tw = dbBadgeTextW(g_dbAvatarConnBadgeLabel);
    double w = tw > 0 ? tw + 18.0 : 68.0;
    if (w < 58.0) w = 58.0;
    if (w > 168.0) w = 168.0;   /* ai.p17 容纳「工作 · 模式名」 */
    g_dbBadgeW = w;
    CGRect_t bf = frameOf(g_dbAvatarConnBadge);
    double W2 = g_dbPageW > 0 ? g_dbPageW : bf.origin.x * 2.0 + bf.size.w;
    vR(g_dbAvatarConnBadge, "setFrame:", RECT((W2 - w) / 2.0, bf.origin.y, w, 20));
    if (g_dbAvatarConnBadgeLabel)
        vR(g_dbAvatarConnBadgeLabel, "setFrame:", RECT(0, 0, w, 20));
}
static void dbBadgePop(void) {
    if (!g_dbAvatarConnBadge) return;
    id_t cls = K("UIView");
    if (cls && respondsTo(cls, "animateWithDuration:delay:usingSpringWithDamping:initialSpringVelocity:options:animations:completion:")) {
        id_t b = g_dbAvatarConnBadge;
        v0(b, "retain");
        ((void (*)(id_t, SEL_T, double, double, double, double, unsigned long, void *, void *))objc_msgSend)(
            cls, S("animateWithDuration:delay:usingSpringWithDamping:initialSpringVelocity:options:animations:completion:"),
            0.26, 0.0, CE_DAWN_DAMPING, 0.4, 0UL,
            (void *)(void (^)(void))^{
                ((void (*)(id_t, SEL_T, CGAffine_t))objc_msgSend)(
                    b, S("setTransform:"), (CGAffine_t){1.0, 0, 0, 1.0, 0, 0}); },
            (void *)(void (^)(int))^(int fin) { (void)fin; v0(b, "release"); });
    }
}
static void dbAvatarConnRefresh(void) {
    static int prevSt = -1;
    int st = dbAvatarRingStateNow();
    if (prevSt == 1 && st == 2) {   /* 真返回结果跃迁:已完成徽标计时 */
        g_dbDoneBadgeUntil = dbNow() + 3.2;
        int gen = ++g_dbConnBadgeGen;
        dbLater("doAvatarConnHide:",
                m1(K("NSNumber"), "numberWithLong:", (id_t)(long)gen), 3.25);
    }
    prevSt = st;
    int kind = -1;
    if (g_dbNetBad) kind = 4;   /* 网络未通:徽标不显发送中假象 */
    else if (st == 1) kind = 1;
    else if (st == 3) kind = 3;
    /* ai.db12 生成完成不再挂错位已完成徽标,状态只走顶部短词;完成即回正常名 */
    else if (g_dbConnOk && dbNow() < g_dbConnBadgeUntil) kind = 0;
    /* ai.p17 头像下气泡要显当前工作模式:没有连接/发送态时也挂模式气泡 */
    if (kind < 0 && g_dbCtlMode[0]) kind = 5;
    if (g_dbAvatarConnBadge && kind != g_dbBadgeKind) {
        g_dbBadgeKind = kind;
        if (kind >= 0) {
            const char *st = kind == 4 ? "◌ 网络未通" :
                             kind == 1 ? "◌ 发送中" :
                             kind == 3 ? "✕ 发送失败" :
                             kind == 2 ? "✓ 已完成" :
                             kind == 5 ? "" : "✓ 已连接";
            /* ai.p17 气泡 = 连接/发送态 + 「工作 · 模式名」,宽度随字走 */
            char txb[128];
            if (g_dbCtlMode[0])
                snprintf(txb, sizeof(txb), "%s%s工作 · %s",
                         st, st[0] ? " · " : "", g_dbCtlMode);
            else
                snprintf(txb, sizeof(txb), "%s", st);
            const char *tx = txb;
            /* 顶部状态徽标同发送ID库弹窗:白液态玻璃,不带状态彩色tint */
            applyGlass(g_dbAvatarConnBadge, 10.0, ceCard(), 0.10, 0, ceCard());
            roundView(g_dbAvatarConnBadge, 10.0);
            if (g_dbAvatarConnBadgeLabel) {
                v1(g_dbAvatarConnBadgeLabel, "setText:", ns(tx));
                /* 白玻璃上蓝字同弹窗清单行;发送失败红字保语义 */
                v1(g_dbAvatarConnBadgeLabel, "setTextColor:",
                   (kind == 3 || kind == 4) ? ceRed() : ceAccent());
            }
            { char axb[160];
              snprintf(axb, sizeof(axb), "%s%s%s",
                       kind == 4 ? "网络未通，仍在发送中，未确认接收" :
                       kind == 1 ? "发送中" : kind == 3 ? "发送失败" :
                       kind == 2 ? "已完成" : kind == 5 ? "工作模式" : "连接成功",
                       g_dbCtlMode[0] ? "，" : "", g_dbCtlMode);
              v1(g_dbAvatarConnBadge, "setAccessibilityLabel:", ns(axb)); }
            dbBadgeFit();   /* ai.p10 气泡宽跟文字走 */
            ceCrossfade(g_dbAvatarConnBadge);
        }
    }
    if (g_dbAvatarConnBadge)
        /* 网页展开时名状态胶囊组隐藏,徽标同组不被刷新重新显出 web.caphide;
           ai.p17 空对话页(还没有消息)气泡会被「豆包」名字卡压掉半截,直接不显,
           工作模式改在名字卡副行显示 */
        vBool(g_dbAvatarConnBadge, "setHidden:", 1);   /* ai.p17 气泡会被头像/名字卡压住,一律不显,内容并到名字卡副行 */
    if (0) {
        g_dbBadgePops = g_dbBadgePops + 1;   /* ai.p10 每次新状态弹一次 */
        double sc = 0.86 + 0.04 * (g_dbBadgePops % 2);
        ((void (*)(id_t, SEL_T, CGAffine_t))objc_msgSend)(
            g_dbAvatarConnBadge, S("setTransform:"),
            (CGAffine_t){sc, 0, 0, sc, 0, 0});
        dbBadgePop();
    }
    if (g_dbAvatarDot) vBool(g_dbAvatarDot, "setHidden:", 1);
}
static void onAvatarConnHide(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd;
    long gen = obj && respondsTo(obj, "longValue") ? (long)mLL(obj, "longValue") : -1;
    if (gen != g_dbConnBadgeGen) return;
    dbAvatarConnRefresh();   /* 胶囊收起,状态行/徽标继续表发送状态 */
}
static void dbAvatarAnimRefresh(void) {
    if (!g_museActive) return;   /* send.switch 不在Claude页不刷隐藏头像玻璃,切回重同步 */
    if (!g_dbTitleAvatar && !g_dbAvatarBackdrop) return;
    /* 发送状态只认发送链真实状态,不再按思考文字猜工作类型 */
    int st = dbAvatarRingStateNow();
    dbAvatarRingSync(st);
    dbAvatarConnRefresh();
    /* 网页展开头像同组隐藏 web.caphide:状态刷新不许把 alpha 写回显出,
       收起网页时退让组落回后再按登录态定格 */
    if (aiCurIdx() == 0 || (g_wuiAvatarOn && g_wuiAvatarVisible)) {   /* 非 Muse 头像盒由 35e 托管,这里不写 alpha 防打架;webui overlay显式可见时按Muse管(原生当前AI可能未同步) */
        /* build240 容器alpha恒1显poster兜底,只藏未定位的实时Web层;
           旧版容器0.01+白底圈1.0=头像白圆。build422 webui托管时
           alpha只认网页上报的visible,隐藏态不被状态刷新写回。 */
        if (g_dbTitleAvatar)
            mD(g_dbTitleAvatar, "setAlpha:",
               g_wuiAvatarOn ? (g_wuiAvatarVisible ? 1.0 : 0.01)
               : (g_dbWebVisible || g_aiTopCapYielded) ? 0.01 : 1.0);
        if (g_dbAvatarWeb)
            mD(g_dbAvatarWeb, "setAlpha:", g_dbAvatarWebReady ? 1.0 : 0.01);
        if (g_dbAvatarBackdrop)
            mD(g_dbAvatarBackdrop, "setAlpha:", 0.0); /* build240 不垫白圆 */
    }
    if (g_dbAvatarRing)
        mD(g_dbAvatarRing, "setAlpha:", 0.0); /* avatar.noring 恒透明 */
}
static void onAvatarRefresh(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd; (void)obj;
    if (g_dbAvatarWeb && !g_dbAvatarWebLoaded) dbAvatarWebLoad(0);
    dbAvatarAnimRefresh();   /* 切回页面/回前台补回被系统清掉的环动画 */
}
static void dbChatStatusRefresh(void) {
    /* send.switch 不在Claude页只存note不刷隐藏页(头像玻璃/发送键/整页
       布局全是主线程重活,发送后切页时与目标页刷新叠加卡死);刮取应用/
       生成完成/未读/容器派发不走这里,后台继续生成,切回进页重同步。 */
    if (!g_museActive) return;
    char buf[340];
    if (g_dbLoggedIn == 0) {
        snprintf(buf, sizeof(buf), "未登录，点击登录");
    } else if (g_dbLoggedIn == 1) {
        if (g_dbGen) {
            int sec = g_dbGenStartAt > 0 ? (int)(dbNow() - g_dbGenStartAt) : 0;
            if (sec < 0) sec = 0;
            if (g_dbNetBad)
                snprintf(buf, sizeof(buf),
                         "已登录 · 网络未通，仍在发送中 · 未确认接收 · %d 秒", sec);
            else if (g_dbGen == 2)
                snprintf(buf, sizeof(buf), "已登录 · 正在停止生成…");
            else if (g_dbThinkText[0] && g_dbGenChars > 0)
                snprintf(buf, sizeof(buf), "已登录 · %s · 已生成 %d 字 · %d 秒%s",
                         g_dbThinkText, g_dbGenChars, sec,
                         g_museActive ? "" : "（后台接收中）");
            else if (g_dbThinkText[0])
                snprintf(buf, sizeof(buf), "已登录 · %s · %d 秒%s",
                         g_dbThinkText, sec,
                         g_museActive ? "" : "（后台接收中）");
            else if (g_dbGenChars > 0)
                snprintf(buf, sizeof(buf), "已登录 · %s 正在回复… 已生成 %d 字 · %d 秒%s",
                         dbAgentName(), g_dbGenChars, sec,
                         g_museActive ? "" : "（后台接收中）");
            else
                snprintf(buf, sizeof(buf), "已登录 · %s 思考中… · %d 秒%s",
                         dbAgentName(), sec,
                         g_museActive ? "" : "（后台接收中）");
        } else if (g_dbRestorePending) {
            snprintf(buf, sizeof(buf), "正在恢复上次离开时的会话…");
        } else {
            /* 已登录就不再显连接中:空新对话同步 mn=0 时旧逻辑不更新 note,
               初始"正在连接"会一直挂着(截图定案),这里兜底清掉 */
            const char *note = g_dbSyncNote;
            /* build240 串台防线:别家名字开头的状态一律不显 */
            { static const char *names[7] = {"Muse","豆包","DeepSeek","Kimi","Gemini","ChatGPT","千问"};
              for (int ni = 0; ni < 7; ni++)
                  if (ni != aiCurIdx() && strstr(note, names[ni])) { note = "已同步"; break; } }
            if (strstr(note, "已登录")) note = "已同步"; /* 状态去重:不显豆包已登录重复 */
            else if (!strcmp(note, "已同步对话")) note = "已同步";
            else if (strstr(note, "正在连接") || strstr(note, "连接同步中"))
                note = "已同步";
            snprintf(buf, sizeof(buf), "已登录 · %s", note);
        }
    } else if (g_dbRestorePending) {
        snprintf(buf, sizeof(buf), "正在恢复上次离开时的会话…");
    } else {
        /* build240 登录态未确认时不显残留note(截图:Muse下显豆包已登录);
           只认本家短词,其余回正在连接 */
        const char *note = g_dbSyncNote;
        static const char *names[7] = {"Muse","豆包","DeepSeek","Kimi","Gemini","ChatGPT","千问"};
        int cross = strstr(note, "已登录") != NULL;
        for (int ni = 0; ni < 7; ni++)
            if (ni != aiCurIdx() && strstr(note, names[ni])) cross = 1;
        snprintf(buf, sizeof(buf), "%s", cross ? "正在连接…" : note);
    }
    dbSetStatus(buf);
    dbAvatarAnimRefresh();
    dbAvatarConnRefresh();   /* ai.p17 名字卡副行/头像气泡跟模式与消息数同步 */
    dbSendBtnRefresh();
    if (g_dbBanner) vBool(g_dbBanner, "setHidden:", g_dbLoggedIn == 0 ? 0 : 1);
}
static void dbNote(const char *s) {
    snprintf(g_dbSyncNote, sizeof(g_dbSyncNote), "%s", s ? s : "");
    dbChatStatusRefresh();
}
/* 回复是否还没完:生成中/发送管线中/我方回执未到终态。已完成(4)/已停止(6)/
   未接收(5)都不算,不给已结束的会话弹恢复提示。 */
static int dbReplyPendingNow(void) {
    return (g_dbGen || g_dbSendPhase) ? 1 : 0;
}
static void onMuseSaveCacheLater(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd; (void)obj;
    daCoreSaveState();   /* send.switch 切页落盘延后合并,不堵切页动画 */
}
static void dbRestoreOnLeave(void) {
    if (!dbReplyPendingNow()) return;
    g_dbRestoreAway = 1;
    appLog("恢复会话: 回复没完时离开,回来提示恢复");
    /* send.switch pending已在发送收进容器/生成开始时落盘,这里只延后
       合并补存,不在切页同步JSON+SQLite堵主线程;消息不丢不重复。 */
    if (g_actionTarget && K("NSObject"))
        ((void(*)(id_t, SEL_T, id_t, SEL_T, id_t))objc_msgSend)(
            K("NSObject"),
            S("cancelPreviousPerformRequestsWithTarget:selector:object:"),
            g_actionTarget, S("doMuseSaveCacheLater:"), NULL);
    dbLater("doMuseSaveCacheLater:", NULL, 0.6);
}
static void dbRestoreOnEnter(void) {
    if (!g_dbRestorePending && !(g_dbRestoreAway && dbReplyPendingNow()))
        return;
    g_dbRestorePending = 1;
    g_dbRestoreAway = 0;
    g_dbShowTurn = 1;   /* 回复未完的恢复是例外:这一轮要显示 */
    appLog("恢复会话: 正在恢复上次离开时的会话");
    dbNote("正在恢复上次离开时的会话…");
}

/* ===== 登录态导出/导入:照 3.0 defaultDataStore(六家 cookie 一并) ===== */
static void loginExportAsk(void) {
    id_t card = mineOpenModal("导出登录态？", 330);
    if (!card) return;
    double cw = g_mineCardW, ch = g_mineCardH;
    newLabel(card, 22, 60, cw - 44, 108,
             "将导出六个助手的全部登录 cookie 到\n"
             "「文件」App 可见的 Documents 目录。\n"
             "文件含登录凭证,等同账号钥匙:\n"
             "只自己保管/迁移,切勿外传给任何人。",
             13.5, 0.06, ceMuted());
    double bw = (cw - 44 - 12) / 2.0;
    id_t ok = btnPrimary("确认导出", RECT(22, ch - 64, bw, 44), 15);
    newTap(ok, "doMineAction:", 230);
    v1(card, "addSubview:", ok);
    id_t cancel = btnSecondary("取消", RECT(22 + bw + 12, ch - 64, bw, 44), 15);
    newTap(cancel, "doMineAction:", 100);
    v1(card, "addSubview:", cancel);
}
static id_t loginCookieStore(void) {
    id_t ds = m0(K("WKWebsiteDataStore"), "defaultDataStore");
    return ds && respondsTo(ds, "httpCookieStore") ? m0(ds, "httpCookieStore") : NULL;
}
static void loginExportDo(void) {
    id_t cs = loginCookieStore();
    if (!cs || !respondsTo(cs, "getAllCookies:")) {
        showNotice("导出失败", "拿不到网页登录态存储,稍后再试。", 0);
        return;
    }
    ((void (*)(id_t, SEL_T, void *))objc_msgSend)(cs, S("getAllCookies:"),
        _Block_copy(^(id_t cookies) {
            id_t arr = m0(K("NSMutableArray"), "array");
            double now = dbNow();
            unsigned long n = (cookies && respondsTo(cookies, "count"))
                            ? countOf(cookies) : 0;
            for (unsigned long i = 0; i < n; i++) {
                id_t c = atIndex(cookies, i);
                if (!c || !respondsTo(c, "name")) continue;
                const char *name = utf8(m0(c, "name"));
                const char *val = respondsTo(c, "value") ? utf8(m0(c, "value")) : "";
                const char *dom = respondsTo(c, "domain") ? utf8(m0(c, "domain")) : "";
                if (!name[0] || !dom[0]) continue;
                const char *path = respondsTo(c, "path") ? utf8(m0(c, "path")) : "/";
                id_t exp = respondsTo(c, "expiresDate") ? m0(c, "expiresDate") : NULL;
                double expTs = exp ? mDouble(exp, "timeIntervalSince1970") : 0;
                if (expTs <= 0) expTs = now + 7.0 * 86400.0;   /* session 给 +7 天 */
                int secure = respondsTo(c, "isSecure") && mBool0(c, "isSecure") ? 1 : 0;
                id_t d = m0(K("NSMutableDictionary"), "dictionary");
                m2(d, "setObject:forKey:", ns(name), ns("name"));
                m2(d, "setObject:forKey:", ns(val), ns("value"));
                m2(d, "setObject:forKey:", ns(dom), ns("domain"));
                m2(d, "setObject:forKey:", ns(path[0] ? path : "/"), ns("path"));
                m2(d, "setObject:forKey:",
                   mD(K("NSNumber"), "numberWithDouble:", expTs), ns("expires"));
                m2(d, "setObject:forKey:",
                   m1(K("NSNumber"), "numberWithLong:", (id_t)(long)secure),
                   ns("secure"));
                if (arr) v1(arr, "addObject:", d);
            }
            unsigned long cnt = arr ? countOf(arr) : 0;
            appLog("登录态导出: store=%lu", cnt);
            if (cnt == 0) {
                appLog("登录态导出: 无 cookie 可导出");
                showNotice("没有可导出的登录态",
                           "六个助手都还没有登录记录,先去 Chat 页登录再导出。", 2);
                return;
            }
            id_t root = m0(K("NSMutableDictionary"), "dictionary");
            m2(root, "setObject:forKey:", ns("IDIconStudio"), ns("app"));
            m2(root, "setObject:forKey:", ns("login-state"), ns("kind"));
            m2(root, "setObject:forKey:",
               m1(K("NSNumber"), "numberWithLong:", (id_t)1L), ns("version"));
            m2(root, "setObject:forKey:",
               m1(K("NSNumber"), "numberWithLong:", (id_t)(long)now),
               ns("exportedAt"));
            m2(root, "setObject:forKey:", arr, ns("cookies"));
            id_t data = m3(K("NSJSONSerialization"),
                "dataWithJSONObject:options:error:", root, (id_t)1L, NULL);
            char ts[32]; dbTimeStamp(ts, sizeof(ts));
            char dir[MAX_PATH], path[MAX_PATH], fname[96];
            snprintf(dir, sizeof(dir), "%s/Documents", g_root);
            mkdir(dir, 0755);
            snprintf(fname, sizeof(fname), "IDIconStudio-login-%s.json", ts);
            snprintf(path, sizeof(path), "%s/%s", dir, fname);
            int ok = data && m2(data, "writeToFile:atomically:",
                                ns(path), (id_t)1) != NULL;
            appLog("登录态导出: %lu 条 %s", cnt, ok ? "成功" : "写文件失败");
            if (!ok) {
                showNotice("导出失败", "文件没写成功,检查剩余空间后再试。", 0);
                return;
            }
            char msg[512];
            snprintf(msg, sizeof(msg),
                     "已导出 %lu 条登录 cookie。\n文件:%s\n"
                     "位置:「文件」App → 我的 iPhone → IDIconStudio\n"
                     "含登录凭证,勿外传。", cnt, fname);
            showNotice("登录态已导出", msg, 1);
        }));
}
/* 导入入口:系统文件选择器选 json(g_pickMode=12,15 分发回 loginImportPickedURL) */
static void loginImportAsk(void) {
    dismissKeyboard();
    static const char *const kLoginTypes[] = {
        "public.json", "public.text", "public.data" };
    id_t picker = ceDocPicker(kLoginTypes, 3);
    if (!picker) {
        showNotice("打不开文件选择器", "稍后再试,或把登录态文件放进「文件」App 再选。", 2);
        return;
    }
    g_pickMode = 12;
    v1(picker, "setDelegate:", g_actionTarget);
    vBool(picker, "setAllowsMultipleSelection:", 0);
    id_t window = ceKeyWindow();
    id_t host = window ? m0(window, "rootViewController") : NULL;
    if (!host) {
        g_pickMode = 0;
        showNotice("打不开文件选择器", "没有活动窗口,稍后再试。", 2);
        return;
    }
    if (respondsTo(picker, "popoverPresentationController")) {
        id_t pop = m0(picker, "popoverPresentationController");
        if (pop && respondsTo(pop, "setSourceView:"))
            v1(pop, "setSourceView:", m0(host, "view"));
    }
    vPresent(host, "presentViewController:animated:completion:", picker, 1);
}

/* 3.0 登录态导入:解析导出 JSON 的 cookies 数组,逐条写入默认 store。
   只接受本应用导出格式(app/kind/cookies),不猜其它结构。 */
static void loginImportPickedURL(id_t url) {
    if (!url) return;
    id_t data = m1(K("NSData"), "dataWithContentsOfURL:", url);
    id_t root = data ? m3(K("NSJSONSerialization"),
        "JSONObjectWithData:options:error:", data, NULL, NULL) : NULL;
    id_t arr = root && respondsTo(root, "objectForKey:")
             ? m1(root, "objectForKey:", ns("cookies")) : NULL;
    if (!arr || !respondsTo(arr, "count")) {
        showNotice("导入失败", "文件不是本应用导出的登录态 JSON。", 0);
        return;
    }
    id_t cs = loginCookieStore();
    if (!cs || !respondsTo(cs, "setCookie:completionHandler:")) {
        showNotice("导入失败", "拿不到网页登录态存储,稍后再试。", 0);
        return;
    }
    unsigned long n = countOf(arr); int okN = 0;
    for (unsigned long i = 0; i < n; i++) {
        id_t d = atIndex(arr, i);
        if (!d || !respondsTo(d, "objectForKey:")) continue;
        id_t props = m0(K("NSMutableDictionary"), "dictionary");
        const char *keys[4] = { "name", "value", "domain", "path" };
        const char *pkeys[4] = { "NSHTTPCookieName", "NSHTTPCookieValue",
                                 "NSHTTPCookieDomain", "NSHTTPCookiePath" };
        int bad = 0;
        for (int k = 0; k < 4; k++) {
            id_t v = m1(d, "objectForKey:", ns(keys[k]));
            if (!v && k < 3) bad = 1;
            if (v) m2(props, "setObject:forKey:", v, ns(pkeys[k]));
        }
        if (bad) continue;
        id_t exp = m1(d, "objectForKey:", ns("expires"));
        if (exp && respondsTo(exp, "doubleValue")) {
            id_t date = mD(K("NSDate"), "dateWithTimeIntervalSince1970:",
                           mDouble(exp, "doubleValue"));
            if (date) m2(props, "setObject:forKey:", date, ns("NSHTTPCookieExpires"));
        }
        id_t sec = m1(d, "objectForKey:", ns("secure"));
        if (sec && respondsTo(sec, "boolValue") && mBool0(sec, "boolValue"))
            m2(props, "setObject:forKey:", ns("TRUE"), ns("NSHTTPCookieSecure"));
        id_t cookie = m1(K("NSHTTPCookie"), "cookieWithProperties:", props);
        if (!cookie) continue;
        ((void (*)(id_t, SEL_T, id_t, void *))objc_msgSend)(
            cs, S("setCookie:completionHandler:"), cookie, NULL);
        okN++;
    }
    appLog("登录态导入: %d/%lu 条写入 store", okN, n);
    char msg[256];
    snprintf(msg, sizeof(msg), "已导入 %d 条登录 cookie,回到 Chat 页刷新即可。", okN);
    showNotice(okN ? "登录态已导入" : "导入失败", msg, okN ? 1 : 0);
    if (okN) dbScrapeSoon(0.5);
}
