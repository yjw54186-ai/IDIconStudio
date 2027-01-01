/* DeepSeek web bridge: native shell <-> chat.deepseek.com page.
   Data comes only from the web page DOM; commands drive the page itself. */
(function () {
  if (window.__daBridge) return;
  var CFG = {
    name: 'DeepSeek', handler: 'daBridge_deepseek', home: 'https://chat.deepseek.com/',
    convSelectors: ['a[href*="/a/chat/s/"]', '[class*="sidebar"] a[href]', 'aside a[href]', 'nav a[href]'],
    convSkip: ['开启新对话', '新对话', 'New chat', 'DeepSeek'],
    groupSelectors: ['.ds-message', '[class*="dad65929"]', '[class*="message-group"]', '[class*="chat-message"]', '[class*="message-item"]'],
    userSelectors: ['[class*="fa81"]', '[class*="user-message"]', '[data-role="user"]', '[class*="human-message"]'],
    aiSelectors: ['.ds-assistant-message-main-content', '[class*="f9bf7997"]', '[class*="assistant-message"]', '[data-role="assistant"]', '.ds-markdown'],
    blockSelectors: ['[class*="fa81"]', '[class*="f9bf7997"]', '.ds-markdown', '[class*="ds-markdown"]'],
    userClassRe: /fa81|user|human/i, aiClassRe: /f9bf7997|assistant|markdown/i,
    thinkingSelectors: ['.ds-think-content', '[class*="ds-think-content"]', '[class*="edb250b1"]', '[class*="ds-think"]', '[class*="think-content"]', '[class*="thinking"]', '[class*="reasoning"]'],
    contentSelectors: ['.ds-assistant-message-main-content', '.ds-markdown', '[class*="ds-markdown"]', '[class*="markdown"]'],
    composerSelectors: ['textarea[placeholder*="DeepSeek"]', 'textarea'],
    stopSelectors: ['button[aria-label*="停止"]', '[role="button"][aria-label*="停止"]'],
    newSelectors: ['button[aria-label*="新对话"]', '[role="button"][aria-label*="新对话"]'],
    attachSelectors: ['button[aria-label*="附件"]', 'button[aria-label*="上传"]', '[role="button"][aria-label*="附件"]'],
    attachWords: ['上传文件', '添加文件', '附件', 'Upload'],
    refsSelectors: ['[class*="source-list"]', '[class*="reference-list"]'],
    actionWords: ['分享', '朗读', '复制', '重新生成', '赞', '踩'],
    sendSelectors: ['button[aria-label*="发送"]', '[role="button"][aria-label*="发送"]',
      'button[aria-label*="Send"]', '[class*="send-button"]', '[class*="sendButton"]',
      '[class*="_send"]', 'button[type="submit"]'],
    sendWords: ['发送', 'Send'], stopWords: ['停止生成', '停止', 'Stop'],
    regenSelectors: ['button[aria-label*="重新生成"]', '[class*="regenerate"]', '[data-testid*="regenerate"]'],
    likeSelectors: ['button[aria-label*="赞"]', '[role="button"][aria-label*="赞"]', '[class*="like-button"]'],
    actionOrder: ['copy', 'regen', 'like', 'dislike', 'speak', 'share', 'database'], /* build182真机7图标:复制/重新生成/赞/踩/朗读/分享/数据库 */
    dislikeSelectors: ['button[aria-label*="踩"]', '[role="button"][aria-label*="踩"]', '[class*="dislike-button"]'],
    regenWords: ['重新生成', '重新回答', 'Regenerate', 'regenerate'], likeWords: ['赞', '点赞', '好评', 'Like', '有用', 'like'],
    dislikeWords: ['踩', '点踩', '差评', 'Dislike', '没用', 'dislike'], newWords: ['开启新对话', '新对话', 'New chat'],
    searchWords: ['搜索', 'Search'], attachWords: ['附件', '上传', 'Attach', 'Upload'],
    loginWords: ['登录', 'Log in', 'Sign in'],
    sideSelectors: ['[class*="sidebar"]', 'aside', 'nav', '[class*="ds-sidebar"]', '[class*="side-bar"]'],
    sideNoiseWords: ['复制', '重新生成', '分享', '点赞', '点踩', '深度思考', '智能搜索', '联网搜索', '停止生成', '编辑', '朗读', '来源', '参考资料'],
    /* DS现行标签智能搜索优先于旧联网搜索,防页面残留旧词抢先命中;
       noCollapseRepeat:fa81单节点无嵌套副本,用户真发哈哈哈哈不折叠 */
    noCollapseRepeat: true,
    toggles: { thinking: ['深度思考', 'DeepThink'], webSearch: ['智能搜索', '联网搜索'], work: ['专家模式', 'Expert Mode'] }
  };
  var lastMsgHash = '', lastConvHash = '', lastDiag = '', wasGenerating = false, lastLoginPost = 0, lastBlockedPost = 0, lastLoggedInPost = 0, observer = null, timer = null, scheduleSince = 0;
  /* Generic (CFG-driven, all providers): sidebar mirror (sideItems),
     cloud-PC takeover detection (cloud), in-page video play (playMsg).
     Only providers whose CFG declares sideSelectors/cloudSelectors use
     them (Doubao first); others are untouched. */
  var lastSideHash = '', lastCloud = null, sideIndex = {}, lastEntries = [];
  /* build336 DeepSeek接收:停止钮纯图标无aria/文字,CFG无stopSelectors,
     stopWords永不命中=gen恒0(145038日志全程gen=0),原生首段即定案
     pending/reveal收尾、终局补刮永不触发。两路判定:①右下圆钮启用
     且输入框空=停止态(空框闲置时该钮禁用,打字时框非空);②本桥
     发送成功后末条助手内容增长期。稳定1.6s后强制终刮一轮。 */
  var dsExpectGen336 = false, dsLastAsstSig336 = '', dsLastGrowAt336 = 0,
      dsGrowTimer336 = null;
  /* build337第2项 思考/代码流式+闪退防护状态:
     dsGrowGen337 网页直发(非本桥发送)时靠末条助手前缀增长判生成;
     dsSigRing337 虚拟列表A/B截断帧翻转不续期生成态,防终刮/钉底
     环永不收尾;dsPostAt337 生成期post限流150ms,全表+附件base64
     不再50ms一发压原生;dsStructAt337 结构气泡全文档扫描限1s一次
     (思考期助手条缺失时旧版每50ms扫8000个div+innerText布局,
     WebContent进程被打爆闪退主因之一);dsStopCache337 停止钮几何
     判定缓存120ms,isGenerating一轮刮取被调多次不重复扫。 */
  var dsGrowGen337 = false, dsSigRing337 = [], dsMaxSigLen337 = 0,
      dsLastGrowText337 = '', dsLastCid337 = '', dsPostAt337 = 0,
      dsPendingPost337 = null, dsPendingTimer337 = null,
      dsStructAt337 = 0, dsStopCache337 = { at: 0, val: null };
  /* build443 done定稿锁存(build442日志14:52:34 done len=18645,
     14:52:38又gen=1、14:52:40弹恢复提示、14:52:42才gen=0):
     根因是gen纯瞬时判定无锁存——定稿后页面残留的停止钮/右下
     圆钮启用态、结构刮取抖动下截断帧回满帧的前缀"增长",任一
     出现就把已定稿轮次重新拉回gen=1。修:gen真->假且末条是
     助手时锁存12s,窗内isGenerating恒假、增长不续期不重arm
     终刮;逃逸只认真正新一轮(用户条数增加/桥发送成功/重新
     生成已点)或末条实质增长(超定稿最大长64字,截断帧回满帧
     不超)。内容本身照常post,只是不再翻gen。 */
  var dsDone443 = { at: 0, cid: '', userN: 0, maxLen: 0 };
  var dsPrevGen443 = false;
  /* build443 结构刮取缓存:旧版force刮绕过1s限流、非force限流
     跳过,同一轮在"结构用户1·结构助手0"与"0·0+条数保持"间
     反复跳。改:force也不绕限流,限流窗内复用上次结构条目
     (entryOf仍现刮内容);新扫描与仍挂载的旧条目合并,虚拟
     列表抖动下计数不跳。切会话cid不符不复用。 */
  var dsStructCache443 = { cid: '', items: [] };
  function dsDoneLatched443() {
    if (!dsDone443.at) return false;
    if (dsDone443.cid !== location.pathname ||
        Date.now() - dsDone443.at > 12000) {
      dsDone443.at = 0; return false;
    }
    return true;
  }
  function dsClearDone443() { dsDone443.at = 0; }
  /* build443 真正新一轮(发送成功/重新生成/编辑重发/网页直发
     用户条增加):清锁存并重置增长基线,上一轮长回复的最大长
     不许抬高本轮定稿后的实质增长逃逸门槛 */
  function dsNewRound443() {
    dsClearDone443();
    dsMaxSigLen337 = 0; dsLastGrowText337 = '';
  }
  /* 选项消息卡住专项(DeepSeek单独核):①发送弱证据(框清空+
     生成/助手增长)不许认残留停止钮/上一轮增长预期/被更新
     发送覆盖后的证据,强证据只认本条用户气泡真上屏;
     ②右下圆钮停止/发送靠svg签名学习区分,框里有草稿时
     停止态不再被掩盖(旧版框非空恒不判停止,生成停顿期
     填字后点发送=点中停止钮取消上一轮);
     ③重试防重复按顺序判:同文旧轮已有助手回复不许挡本轮
     重试,同文末条无回复才算已上屏不重发(防重复);
     ④选项/列表/问题行不许被contentOf块拼接的60%门吞掉。 */
  var dsSendSeq443 = 0, dsStopSvg443 = '', dsIdleSvg443 = '';
  function dsSvgSig443(b) {
    try {
      var svg = b && b.querySelector ? b.querySelector('svg') : null;
      if (!svg) return '';
      var s = String(svg.innerHTML || svg.outerHTML || '');
      return s ? hash(s) : '';
    } catch (e) { return ''; }
  }
  function dsRetryBlocked443(entries, text) {
    var norm443 = function (t) {
      return String(t || '').replace(/\s+/g, ' ').trim(); };
    var want443 = norm443(text), at443 = -1;
    if (!want443 || !entries || !entries.length) return false;
    for (var i443 = 0; i443 < entries.length; i443++) {
      var m443 = entries[i443].msg || entries[i443];
      /* DS带附件用户气泡正文常拼文件名/大小,短文(A)精确等值
         永不命中,重试防重复失效会重发附件;带附件时包含即认 */
      if (m443.role === 'user' &&
          (norm443(m443.content) === want443 ||
           ((m443.attachments || []).length &&
            norm443(m443.content).indexOf(want443) >= 0)))
        at443 = i443;
    }
    if (at443 < 0) return false;
    for (var j443 = at443 + 1; j443 < entries.length; j443++) {
      var a443 = entries[j443].msg || entries[j443];
      if (a443.role !== 'user' &&
          ((a443.content || '').trim() || (a443.thinking || '').trim() ||
           (a443.attachments || []).length))
        return false; /* 同文旧轮已答完,本轮重试是新发送 */
    }
    return true; /* 同文已上屏且其后无回复:不重发防重复 */
  }
  function dsTailSig443(entries) {
    if (!entries || !entries.length) return '0';
    var m443 = entries[entries.length - 1].msg ||
               entries[entries.length - 1];
    return entries.length + '|' + m443.role + '|' +
      hash(String(m443.content || '') + '|' +
           String(m443.thinking || ''));
  }
  function dsAssistantAfterUser443(entries, text) {
    var norm443 = function (t) {
      return String(t || '').replace(/\s+/g, ' ').trim(); };
    var asst443 = false;
    if (!entries) return false;
    for (var i443 = entries.length - 1; i443 >= 0; i443--) {
      var m443 = entries[i443].msg || entries[i443];
      if (m443.role === 'user')
        return asst443 && (norm443(m443.content) === norm443(text) ||
          ((m443.attachments || []).length &&
           norm443(m443.content).indexOf(norm443(text)) >= 0));
      if ((m443.content || '').trim() || (m443.thinking || '').trim())
        asst443 = true;
    }
    return false;
  }
  function dsOptionLinesMissing443(whole, joined) {
    function key443(line) {
      return line.trim()
        .replace(/^([-*•]|\d{1,3}[.)、])\s+/, '')
        .replace(/\*\*/g, '').replace(/\s+/g, ' ');
    }
    function isOpt443(line) {
      var t = line.trim();
      return /^([-*•]|\d{1,3}[.)、])\s+\S/.test(t) ||
        /^(\*\*)?[A-Ha-h](\*\*)?\s*[.)、:：]\s*\S/.test(t) ||
        /^[(（][A-Ha-h][)）]\s*\S/.test(t) ||
        /^选项\s*[A-Ha-h一二三四五六七八1-8]\s*[:：.)、]?\s*\S/.test(t) ||
        /^[(（][1-8][)）]\s*\S/.test(t) ||
        /^[A-Ha-h]\s*选项\s*[:：]\s*\S/.test(t) ||
        /^\|[^|]+\|/.test(t) ||
        (t.length >= 4 && /[？?]$/.test(t));
    }
    function counts443(s) {
      var map = {};
      String(s || '').split('\n').forEach(function (line) {
        if (!isOpt443(line)) return;
        var k = key443(line);
        map[k] = (map[k] || 0) + 1;
      });
      return map;
    }
    var w443 = counts443(whole), j443 = counts443(joined);
    for (var k443 in w443)
      if (w443[k443] > (j443[k443] || 0)) return true;
    return false;
  }
  function dsArmFinalScrape336() {
    if (dsGrowTimer336) clearTimeout(dsGrowTimer336);
    dsGrowTimer336 = setTimeout(function () {
      dsGrowTimer336 = null;
      if (Date.now() - dsLastGrowAt336 >= 2500) { /* 思考/搜索停顿常超1.5s,窗口太短误判生成结束 */
        dsExpectGen336 = false; dsGrowGen337 = false;
        /* build443 定稿锁存不在此置:此处可能只是思考/搜索停顿
           且末条基线未必是本轮,锁存只认scrapeMessages里gen
           真->假的定稿帧(与原生done同一判定) */
        /* build337 终刮前先滚底等尾部渲染再刮两轮,不刮截断帧 */
        dsScrollBottom337(true);
        setTimeout(function () { scrapeMessages(true); }, 300);
        daLater346('final900', function () { scrapeMessages(true); }, 900);
      } else dsArmFinalScrape336();
    }, 2600);
  }
  /* build337 DeepSeek点∨才继续显示根因(2026-12-29真机截图:网页停在
     思考段∨钮出现,主界面圣诞树代码只剩头3行):桥从不滚网页,页面
     stick-to-bottom一旦脱离底部(思考展开/收起、展开网页卡改视口)
     就不再跟随,∨钮出现;底部尾部未渲染/虚拟列表未挂载,刮取只
     拿到截断帧,用户手点∨滚底渲染后MutationObserver才刮全。
     修:生成期后台自动钉底——直设消息滚动容器scrollTop到底(不
     模拟点∨,防误点发送/停止钮),scroll事件让页面重新stick;
     滚后300ms补刮等尾部挂载。非生成期不抢用户在网页里翻历史,
     只在终刮/切对话/原生拉刮/首载时滚一次。 */
  var dsPinTimer337 = null, dsLastPinAt337 = 0, dsPinLogged337 = false,
      dsRescrape337 = null;
  function dsScrollBox337() {
    var seeds = [];
    try {
      var groups = qAllUnion(CFG.groupSelectors);
      if (groups.length) seeds.push(groups[groups.length - 1]);
      var c = composer(); if (c) seeds.push(c);
    } catch (e) {}
    if (document.body) seeds.push(document.body);
    var best = null, bestGap = 40;
    seeds.forEach(function (seed) {
      var n = seed;
      for (var d = 0; d < 14 && n; d++) {
        try {
          if (n.scrollHeight && n.clientHeight) {
            var gap = n.scrollHeight - n.clientHeight;
            var oy = '';
            try { oy = daStyle346(n).overflowY || ''; } catch (e2) {}
            /* 只认消息/输入框祖先链上的真滚动容器,侧栏不在链上不误滚 */
            if (gap > bestGap &&
                (oy === 'auto' || oy === 'scroll' ||
                 n === document.scrollingElement)) {
              best = n; bestGap = gap;
            }
          }
        } catch (e3) {}
        n = n.parentElement;
      }
    });
    return best;
  }
  function dsScrollBottom337(force) {
    var now = Date.now();
    if (!force && now - dsLastPinAt337 < 120) return false;
    dsLastPinAt337 = now;
    var dist = -1;
    try {
      var box = dsScrollBox337();
      if (box) {
        dist = box.scrollHeight - box.clientHeight - box.scrollTop;
        if (dist > 24) {
          box.scrollTop = box.scrollHeight;
          try { box.dispatchEvent(new Event('scroll', { bubbles: true })); }
          catch (e) {}
        }
      } else {
        var de = document.documentElement;
        dist = de.scrollHeight - window.innerHeight - (window.scrollY || 0);
        if (dist > 24) window.scrollTo(0, de.scrollHeight);
      }
    } catch (e4) { return false; }
    if (dist > 24) {
      if (!dsPinLogged337) {
        dsPinLogged337 = true;
        post('diag', 'build337 自动滚底 dist=' + Math.round(dist));
      }
      /* 尾部虚拟挂载是异步的,滚后补刮一轮拿全,不靠手点∨ */
      if (!dsRescrape337) {
        dsRescrape337 = setTimeout(function () {
          dsRescrape337 = null; scrapeMessages(true);
        }, 300);
      }
      return true;
    }
    return false;
  }
  function dsPinLoop337(on) {
    if (on && !dsPinTimer337) {
      dsPinTimer337 = setInterval(function () {
        if (!dsExpectGen336 && !isGenerating()) { dsPinLoop337(false); return; }
        dsScrollBottom337(false);
      }, 400);
    } else if (!on && dsPinTimer337) {
      clearInterval(dsPinTimer337); dsPinTimer337 = null;
    }
  }

  function post(action, data) {
    try { window.webkit.messageHandlers[CFG.handler].postMessage({ action: action, data: data }); } catch (e) {}
  }
  function txt(el) { return el ? (el.innerText || el.textContent || '').trim() : ''; }
  function visible(el) {
    if (!el) return false;
    var r = el.getBoundingClientRect();
    var st = daStyle346(el);
    return r.width > 0 && r.height > 0 && st.display !== 'none' && st.visibility !== 'hidden' && parseFloat(st.opacity || '1') > 0; /*build352 opacity0隐藏钮不算可见,防生成判定恒真*/
  }
  function qAll(selectors, root) {
    root = root || document;
    for (var i = 0; i < selectors.length; i++) {
      try { var els = root.querySelectorAll(selectors[i]); if (els.length) return { els: els, sel: selectors[i] }; } catch (e) {}
    }
    return { els: [], sel: '' };
  }
  function q(selectors, root) { var r = qAll(selectors, root); return r.els.length ? r.els[0] : null; }
  function qVisible(selectors, root) {
    /* 六家发送根因:旧版只查第一个命中选择器,命中隐藏/禁用副本就
       返回空,后面的真发送钮永远轮不到。改全部选择器并集逐个验
       可见+未禁用,优先 button/role=button 本体不拿外壳 div。 */
    var els = qAllUnion(selectors || [], root), fallback = null;
    for (var i = 0; i < els.length; i++) {
      var el = els[i];
      if (!visible(el) || el.disabled) continue;
      if (el.getAttribute && el.getAttribute('aria-disabled') === 'true') continue;
      if (el.tagName === 'BUTTON' || (el.getAttribute && el.getAttribute('role') === 'button'))
        return el;
      if (!fallback) fallback = el;
    }
    return fallback;
  }
  /* Union of ALL selectors (not first-hit only): mobile layouts often hit
     only the assistant selector (.ds-markdown) while the user selector
     misses, and first-hit block scraping then returns replies alone --
     native merge appended local user bubbles after them (order grouped
     by role, 1.1.5). Union + DOM order keeps turns interleaved. */
  function qAllUnion(selectors, root) {
    root = root || document;
    var out = [], seen347 = new Set(); /*347 Set去重避O(n^2)*/
    (selectors || []).forEach(function (sel) {
      try {
        var els = root.querySelectorAll(sel);
        for (var i = 0; i < els.length; i++)
          if (!seen347.has(els[i])) { seen347.add(els[i]); out.push(els[i]); } /*347*/
      } catch (e) {}
    });
    return out;
  }
  /* build179 Kimi/豆包顺序倒置根因:两站消息容器 DOM 序与视觉序相反
     (column-reverse/虚拟列表新消息在 DOM 前),compareDocumentPosition
     排出来整表倒序,本地气泡 baseline 也随之错位。改按视觉位置
     (getBoundingClientRect.top)排序:上=旧、下=新;零尺寸隐藏副本
     无视觉位置,回退 DOM 序不乱跳。六家统一,正常 DOM 序站视觉序
     与 DOM 序一致不受影响。 */
  function visualCmp(a, b) {
    try {
      var ra = a.getBoundingClientRect(), rb = b.getBoundingClientRect();
      if (ra.height > 0 && rb.height > 0 && Math.abs(ra.top - rb.top) > 2)
        return ra.top - rb.top;
    } catch (e) {}
    return domSort([a, b])[0] === a ? -1 : 1;
  }
  function visualSort(els) {
    /* rect 只量一次,比较器不再每对重排版 */
    var deco460 = els.map(function (el) {
      var r460 = { top: 0, left: 0 };
      try { r460 = el.getBoundingClientRect(); } catch (e) {}
      return { el: el, top: r460.top, left: r460.left };
    });
    deco460.sort(function (a, b) {
      return (a.top - b.top) || (a.left - b.left);
    });
    return deco460.map(function (d) { return d.el; });
  }
  function domSort(els) {
    return els.slice().sort(function (a, b) {
      try {
        if (a === b || !a.compareDocumentPosition || !b.compareDocumentPosition) return 0;
        var pos = a.compareDocumentPosition(b);
        if (pos & 4) return -1; /* b follows a */
        if (pos & 2) return 1;
      } catch (e) {}
      return 0;
    });
  }
  /* Nested candidates: an assistant/user container holding content blocks
     wins over its inner markdown (else one long reply splits into many
     messages); a generic wrapper loses to the specific block inside. */
  function pruneNested(els) {
    return els.filter(function (el) {
      return !els.some(function (o) {
        if (o === el || !o.contains || !el.contains) return false;
        if (o.contains(el)) return matchesAny(o, CFG.userSelectors) || matchesAny(o, CFG.aiSelectors);
        if (el.contains(o)) return !(matchesAny(el, CFG.userSelectors) || matchesAny(el, CFG.aiSelectors));
        return false;
      });
    });
  }
  function innermost(els) {
    return els.filter(function (el) {
      return !els.some(function (o) {
        return o !== el && el.contains && o.contains && el.contains(o);
      });
    });
  }
  /* Outermost candidates win for CONTENT blocks: innermost() kept only the
     deepest [class*="markdown"] fragments -- citation chips inside a list
     (ds-markdown-cite "-2") and code wrappers -- and discarded the list
     text / code around them (1.1.6 weather reply collapsed to -2 -4 -1,
     python block vanished). Sibling blocks all survive; nested ones are
     already inside their outermost block, so nothing double-counts. */
  function outermost(els) {
    return els.filter(function (el) {
      return !els.some(function (o) {
        return o !== el && o.contains && el.contains && o.contains(el);
      });
    });
  }
  function matchesAny(el, selectors) {
    if (!el || !el.matches) return false;
    for (var i = 0; i < (selectors || []).length; i++) {
      try { if (el.matches(selectors[i])) return true; } catch (e) {}
    }
    return false;
  }
  function findBtn(selectors, words, root) {
    return qVisible(selectors, root) || findByText(words, root);
  }

  /* build179 DeepSeek思考过滤:思考markdown与正文同类,祖先链命中思考
     选择器/类名即思考块,永不作正文条目。廉价判定,刮取期可用。 */
  function isThinkingEl(el) {
    var n = el;
    for (var i = 0; i < 8 && n; i++) {
      if (matchesAny(n, CFG.thinkingSelectors)) return true;
      var cls = String((n.className && n.className.baseVal !== undefined
        ? n.className.baseVal : n.className) || '');
      if (/(ds-think|think-content|thinking|reasoning|thought-block|chain-of-thought)/i.test(cls))
        return true;
      n = n.parentElement;
    }
    return false;
  }
  /* build180 DeepSeek操作行定位(换定位法):179真机重新生成/赞踩没生效。
     根因三处:①regenerate只在正文块内找文字钮,没走操作行;
     ②actionRowBtn按parentElement分组,ds-icon-button各有包裹层时
     每组只剩1个全被丢弃;③clickEl的pointerClick点本体后又点内层
     svg,赞/踩被toggle两次抵消。改:几何行分组(同top一行)、嵌套
     按钮去重、hover露钮后多轮重试、单次点击、失败带定位证据。 */
  /* build183:真机证据条目高1044,下方@12px行只认出2个图标、无7钮行
     (@-1029x3/@-970x3/@-328x1/@-197x2均为条目内行)。操作钮多半
     不是button/[role=button]/icon-button元素(或被尺寸/标签过滤),
     只按旧选择器收永远凑不齐7个。扩识别:①选择器加ds-icon等
     图标类;②每个svg向上找可点祖先(div/span包裹层,含单svg、
     尺寸合钮、cursor:pointer或图标类)全收,找不到祖先收svg本体
     (点击冒泡到网页处理层);③尺寸放宽10~72;④扫描上限改按
     收集数封顶,不再按NodeList下标800截断(长历史操作行排在
     800个钮之后会被整段漏掉);⑤几何去重:svg与其祖先钮中心
     重合只留大者,防一行数出14个。复制标签不再排除——操作行
     第1个就是复制,排掉它顺序位整体左移一位点错钮;代码行靠
     代码容器排除+候选行须在条目下方几何过滤,下载/运行仍排除。 */
  /* build185:真机重新生成不生效、点赞变下载。根因:代码块头栏
     复制/下载/运行钮混入候选行,顺序位整体错位(赞位点到下载)。
     旧排除只认精确标签+固定code类名,真机头栏标签/类名对不上
     就漏。彻底排除四道:①条目正文(el)内部钮一律不收——操作行
     在正文下方正文外,代码钮全在正文内;②标签/文本含下载/运行/
     复制代码/download/copy code子串绝不进候选(不再只认精确);
     ③祖先类名含code/hljs/highlight段、或小祖先文本同时含下载+
     复制/运行(代码头栏)、或小祖先紧邻pre(头栏在pre上下)全排;
     ④候选行须严格在条目下方(top>=条目底-2),旧-80容差会把
     正文底部代码行当操作行。 */
  function isCodeChromeBtn(b) {
    var lab = btnLabel(b) + ' ' + txt(b);
    if (/(下载|运行|复制代码|download|copy\s*code)/i.test(lab)) return true;
    if (/^(run)$/i.test(btnLabel(b))) return true;
    var n = b;
    for (var d = 0; d < 8 && n && n !== document.body; d++) {
      var cls = String((n.className && n.className.baseVal !== undefined
        ? n.className.baseVal : n.className) || '');
      if (/(code[-_ ]?block|codeblock|md-code|code[-_ ]?header|codeheader|hljs|highlight|(^|[-_ ])code($|[-_ ]))/i.test(cls))
        return true;
      var nr = n.getBoundingClientRect ? n.getBoundingClientRect() : null;
      if (nr && nr.height > 0 && nr.height <= 80) {
        var t = txt(n).replace(/\s+/g, '');
        if (t.indexOf('下载') >= 0 && (t.indexOf('复制') >= 0 || t.indexOf('运行') >= 0))
          return true;
        /* 头栏紧邻pre:小祖先的兄弟是pre本体即代码头栏(不查含pre
           的兄弟——操作行兄弟正是含代码的正文,会误排真操作行) */
        var sibs = [n.previousElementSibling, n.nextElementSibling];
        for (var s = 0; s < 2; s++) {
          if (sibs[s] && sibs[s].tagName === 'PRE') return true;
        }
      }
      n = n.parentElement;
    }
    return false;
  }
  function iconBtnsIn(root, excludeEl) {
    var out = [], outR = []; /* 矩形缓存:去重循环不再逐个量rect */
    if (!root || !root.querySelectorAll) return out;
    var comp = composer();
    function clsOf(el) {
      return String((el.className && el.className.baseVal !== undefined
        ? el.className.baseVal : el.className) || '');
    }
    function accept(b) {
      if (!b || out.length >= 1200) return;
      if (excludeEl && excludeEl.contains && excludeEl.contains(b)) return;
      if (String(b.tagName).toLowerCase() !== 'svg' && txt(b).length > 4) return;
      var r = b.getBoundingClientRect();
      if (r.width < 10 || r.width > 72 || r.height < 10 || r.height > 72) return;
      if (b.closest && b.closest('pre, code, aside, nav, header')) return;
      if (isCodeChromeBtn(b)) return;
      if (comp && comp.contains && comp.contains(b)) return;
      var cx = r.left + r.width / 2, cy = r.top + r.height / 2;
      for (var j = 0; j < out.length; j++) {
        var o = out[j], orr = outR[j];
        var ocx = orr.left + orr.width / 2, ocy = orr.top + orr.height / 2;
        if (Math.abs(ocx - cx) <= 8 && Math.abs(ocy - cy) <= 8) {
          /* 同一图标的svg/内层/外层只留面积大者(点击目标) */
          if (r.width * r.height > orr.width * orr.height) { out[j] = b; outR[j] = r; }
          return;
        }
        if (o.contains && o.contains(b)) return;
        if (b.contains && b.contains(o)) { out.splice(j, 1); outR.splice(j, 1); j--; }
      }
      out.push(b); outR.push(r);
    }
    var els = root.querySelectorAll('button, [role="button"], [class*="icon-button"], [class*="iconButton"], [class*="ds-icon"], [class*="icon-btn"], [class*="action-btn"]');
    for (var i = 0; i < els.length; i++) {
      var b = els[i];
      if (!b.querySelector || !b.querySelector('svg, img')) continue;
      accept(b);
    }
    /* svg可点祖先全收:操作钮是普通div/span包svg时旧选择器全漏 */
    var svgs = root.querySelectorAll('svg');
    for (var s = 0; s < svgs.length; s++) {
      var svg = svgs[s], sr = svg.getBoundingClientRect();
      if (sr.width < 8 || sr.width > 48 || sr.height < 8 || sr.height > 48) continue;
      if (svg.closest && svg.closest('pre, code, aside, nav, header')) continue;
      var best = null, n = svg.parentElement;
      for (var d = 0; d < 6 && n && n !== document.body; d++) {
        if (n.querySelectorAll && n.querySelectorAll('svg').length > 1) break;
        var nr = n.getBoundingClientRect();
        if (nr.width >= 10 && nr.width <= 72 && nr.height >= 10 && nr.height <= 72) {
          var clickable = n.tagName === 'BUTTON' ||
            (n.getAttribute && n.getAttribute('role') === 'button') ||
            /icon|btn|button|action/i.test(clsOf(n)) || !!n.onclick;
          if (!clickable) {
            try { clickable = daStyle346(n).cursor === 'pointer'; } catch (e) {}
          }
          if (clickable) best = n; /* 继续向上取仍含单svg的更大点击层 */
        }
        if (n === root) break;
        n = n.parentElement;
      }
      accept(best || svg);
    }
    return out;
  }
  function btnLabel(b) {
    return ((b.getAttribute && (b.getAttribute('aria-label') || b.getAttribute('title') ||
      b.getAttribute('data-testid'))) || txt(b) || '').trim();
  }

  /* build187 DeepSeek指纹对位:顺序猜法真机仍失败(重新生成不生效、
     点赞变下载)。根因:条目el是正文片段,代码块头栏(复制/下载/
     运行3钮)在片段下方被当操作行——3钮行赞位=下载、重新生成无位;
     头栏钮图标无标签、类名哈希、兄弟非pre,旧排除全漏。换方法:
     ①svg几何指纹:采样图标轮廓点归一化8x8占用网格+指纹哈希,
     按形状特征分类复制/重新生成/赞/踩/朗读/分享/数据库/下载,
     下载指纹绝不点、含下载钮的行整行拒绝;②搜索域扩到消息容器
     (.ds-message)内条目下方全域,真操作行在消息末尾不漏;
     ③失败证据扩到条目下方全部可点元素tag/class/文本/坐标/指纹。 */
  function iconGrid(b) {
    var svg = (b && String(b.tagName).toLowerCase() === 'svg') ? b
      : (b && b.querySelector ? b.querySelector('svg') : null);
    if (!svg || !svg.querySelectorAll) return null;
    var geos = svg.querySelectorAll('path,circle,ellipse,rect,line,polyline,polygon');
    var pts = [];
    for (var i = 0; i < geos.length; i++) {
      var geo = geos[i];
      try {
        var len = geo.getTotalLength ? geo.getTotalLength() : 0;
        if (!len || !geo.getPointAtLength) continue;
        var steps = Math.max(10, Math.min(140, Math.round(len * 2)));
        var m = geo.getCTM ? geo.getCTM() : null;
        for (var k = 0; k <= steps; k++) {
          var pt = geo.getPointAtLength(len * k / steps);
          var x = pt.x, y = pt.y;
          if (m && svg.createSVGPoint) {
            var sp = svg.createSVGPoint(); sp.x = x; sp.y = y;
            var tp = sp.matrixTransform(m); x = tp.x; y = tp.y;
          }
          pts.push([x, y]);
        }
      } catch (e) {}
    }
    if (pts.length < 8) return null;
    /* bbox等比归一化:图标在viewBox内留白不一,按轮廓包围盒
       等比缩放居中填满8x8,模板匹配不受留白影响 */
    var minX = 1e9, minY = 1e9, maxX = -1e9, maxY = -1e9;
    pts.forEach(function (pt) {
      if (pt[0] < minX) minX = pt[0]; if (pt[0] > maxX) maxX = pt[0];
      if (pt[1] < minY) minY = pt[1]; if (pt[1] > maxY) maxY = pt[1];
    });
    if (maxX - minX < 1 || maxY - minY < 1) return null;
    var scale = Math.max(maxX - minX, maxY - minY);
    var offX = (scale - (maxX - minX)) / 2, offY = (scale - (maxY - minY)) / 2;
    var g = [];
    for (var j = 0; j < 64; j++) g.push(0);
    pts.forEach(function (pt) {
      var cx = Math.floor((pt[0] - minX + offX) / scale * 8);
      var cy = Math.floor((pt[1] - minY + offY) / scale * 8);
      if (cx < 0) cx = 0; if (cx > 7) cx = 7;
      if (cy < 0) cy = 0; if (cy > 7) cy = 7;
      g[cy * 8 + cx] = 1;
    });
    var fp = '';
    for (var h = 0; h < 16; h++) {
      var nib = (g[h * 4] << 3) | (g[h * 4 + 1] << 2) | (g[h * 4 + 2] << 1) | g[h * 4 + 3];
      fp += nib.toString(16);
    }
    return { g: g, fp: fp };
  }
  /* 纯网格分类(可单测):8x8占用网格与图标模板F1匹配
     (命中率+精确率),最高分<0.45判未知。模板为通用描边图标
     轮廓(复制/重新生成/赞/踩/朗读/分享/数据库/下载)。 */
  var ICON_TEMPLATES = {
    download: ['...##...','...##...','.#.##.#.','..####..',
               '...##...','#......#','#......#','########'],
    share:    ['...##...','..####..','.#.##.#.','...##...',
               '#..##..#','#......#','#......#','########'],
    regen:    ['..####.#','.#....##','#......#','#.......',
               '.......#','#......#','##....#.','#.####..'],
    like:     ['...##...','..#..#..','..#...#.','##....#.',
               '#.#....#','#.#...#.','#.#..#..','.#####..'],
    dislike:  ['.#####..','#.#..#..','#.#...#.','#.#....#',
               '##....#.','..#...#.','..#..#..','...##...'],
    copy:     ['.#####..','.#...#..','.#...###','.#...#.#',
               '.#####.#','...#...#','...#...#','...#####'],
    speak:    ['......#.','....#..#','..#....#','.###...#',
               '.###...#','..#....#','....#..#','......#.'],
    database: ['..####..','.#....#.','#......#','#......#',
               '.#....#.','#......#','#......#','..####..']
  };
  function iconKindGrid(g) {
    var occ = 0, i;
    for (i = 0; i < 64; i++) occ += g[i] ? 1 : 0;
    var scores = {}, best = '?', bestScore = 0;
    for (var k in ICON_TEMPLATES) {
      var t = ICON_TEMPLATES[k], hit = 0, tCells = 0;
      for (var r = 0; r < 8; r++) for (var cc = 0; cc < 8; cc++) {
        if (t[r].charAt(cc) === '#') { tCells++; if (g[r * 8 + cc]) hit++; }
      }
      var recall = tCells ? hit / tCells : 0;
      var precision = occ ? hit / occ : 0;
      var f1 = (recall + precision) ? 2 * recall * precision / (recall + precision) : 0;
      scores[k] = Math.round(f1 * 100) / 100;
      if (f1 > bestScore) { bestScore = f1; best = k; }
    }
    return { kind: bestScore >= 0.45 ? best : '?', best: best,
             score: Math.round(bestScore * 100) / 100, scores: scores };
  }
  function iconKind(b) {
    var ig = iconGrid(b);
    if (!ig) return { kind: '?', best: '?', score: 0, fp: '' };
    var r = iconKindGrid(ig.g);
    r.fp = ig.fp;
    return r;
  }
  /* 条目下方全部可点元素:消息容器内全域+文档条目下方260px,
     逐个带指纹分类,按视觉序排 */
  function dsZone(el) {
    var er = el.getBoundingClientRect();
    var container = null, n = el;
    for (var d = 0; d < 12 && n && n !== document.body; d++) {
      if (matchesAny(n, CFG.groupSelectors)) { container = n; break; }
      n = n.parentElement;
    }
    var bottomLimit = er.bottom + 260;
    if (container) {
      var cr = container.getBoundingClientRect();
      if (cr.bottom + 80 > bottomLimit) bottomLimit = cr.bottom + 80;
    }
    var seen = [], zone = [];
    [container, document.body].forEach(function (root) {
      if (!root) return;
      iconBtnsIn(root, el).forEach(function (b) {
        var r = b.getBoundingClientRect();
        if (r.top < er.bottom - 40 || r.top > bottomLimit) return;
        if (r.left < er.left - 60 || r.left > er.left + 560) return;
        var cx = r.left + r.width / 2, cy = r.top + r.height / 2;
        for (var i = 0; i < seen.length; i++)
          if (Math.abs(seen[i][0] - cx) <= 8 && Math.abs(seen[i][1] - cy) <= 8) return;
        seen.push([cx, cy]);
        var ik = iconKind(b);
        zone.push({ b: b, r: r, lab: btnLabel(b), kind: ik.kind,
                    best: ik.best, score: ik.score, fp: ik.fp });
      });
    });
    zone.sort(function (a, b) {
      return (Math.abs(a.r.top - b.r.top) > 10 ? a.r.top - b.r.top : a.r.left - b.r.left);
    });
    return zone;
  }
  /* 几何行:同中心Y(±10)一排(build183:svg本体与包裹钮高度不一,
     top可差数px,按top分组会把一行拆散),行内按left排;
     同left重复只留一个 */
  function rowGroups(btns) {
    var rows = [];
    btns.slice().sort(function (a, b) {
      var ra = a.getBoundingClientRect(), rb = b.getBoundingClientRect();
      return ((ra.top + ra.height / 2) - (rb.top + rb.height / 2)) || (ra.left - rb.left);
    }).forEach(function (b) {
      var r = b.getBoundingClientRect(), cy = r.top + r.height / 2, placed = false;
      for (var i = 0; i < rows.length; i++) {
        if (Math.abs(rows[i].cy - cy) <= 10) {
          if (!rows[i].btns.some(function (o) {
            return Math.abs(o.getBoundingClientRect().left - r.left) <= 4;
          })) { rows[i].btns.push(b); if (r.top < rows[i].top) rows[i].top = r.top; }
          placed = true; break;
        }
      }
      if (!placed) rows.push({ top: r.top, cy: cy, btns: [b] });
    });
    rows.forEach(function (row) {
      row.btns.sort(function (a, b) {
        return a.getBoundingClientRect().left - b.getBoundingClientRect().left;
      });
      row.left = row.btns.length ? row.btns[0].getBoundingClientRect().left : 0;
    });
    return rows;
  }
  /* build187证据:条目下方全部可点元素tag/class/文本/坐标/指纹分类 */
  function dsEvidence(el, zone) {
    var er = el ? el.getBoundingClientRect() : { top: 0, bottom: 0, left: 0 };
    var desc = (zone || []).slice(0, 24).map(function (z) {
      var cls = String((z.b.className && z.b.className.baseVal !== undefined
        ? z.b.className.baseVal : z.b.className) || '').split(/\s+/)[0].slice(0, 14);
      var t = txt(z.b).slice(0, 6);
      return z.b.tagName + (cls ? '.' + cls : '') +
        (z.lab ? '「' + z.lab.slice(0, 8) + '」' : '') + (t ? '「' + t + '」' : '') +
        '@' + Math.round(z.r.left - er.left) + ',' + Math.round(z.r.top - er.bottom) +
        ' ' + Math.round(z.r.width) + 'x' + Math.round(z.r.height) +
        ' ' + z.best + ':' + z.score + ' fp:' + (z.fp || '-');
    }).join(' | ');
    return '条目' + (el ? (el.tagName + '.' + String(el.className || '').slice(0, 40)) : '无') +
      ' 高' + Math.round(er.bottom - er.top) + ' 下方钮' + (zone ? zone.length : 0) +
      ': ' + (desc || '无');
  }
  /* build187对位:①命名钮 ②svg指纹分类命中(下载绝不点)
     ③顺序位兜底(行含下载指纹整行拒绝,命中下载拦截) */
  function dsLocate(el, kind) {
    if (!el) return { btn: null, evidence: '无条目' };
    var er = el.getBoundingClientRect();
    var order = CFG.actionOrder || ['copy', 'regen', 'like', 'dislike', 'speak', 'share', 'database'];
    var zone = dsZone(el);
    var evidence = dsEvidence(el, zone);
    var words = kind === 'regen' ? CFG.regenWords : kind === 'like' ? CFG.likeWords : CFG.dislikeWords;
    var i, z;
    for (i = 0; i < zone.length; i++) {
      z = zone[i];
      if (z.kind === 'download') continue;
      if (z.lab && words.some(function (w) { return z.lab.indexOf(w) >= 0; }))
        return { btn: z.b, evidence: evidence + ' 命中命名钮' + z.lab };
    }
    var fpHit = null;
    for (i = 0; i < zone.length; i++) {
      z = zone[i];
      if (z.kind === kind && (!fpHit || z.score > fpHit.score)) fpHit = z;
    }
    /* build194 真机赞+重新生成没生效其他生效:指纹误认优先于顺序位
       点错钮。合格操作行>=5钮时顺序位优先(真机顺序已实锤),
       指纹只作无合格行/短行兜底,下载拦截不变。 */
    /* 顺序位兜底:几何行>=3钮、严格条目下方、左缘贴近;
       行内任一钮下载指纹(>=0.45)整行拒绝——代码头栏行特征 */
    var rows = rowGroups(zone.map(function (zz) { return zz.b; }));
    var byBtn = {};
    zone.forEach(function (zz, idx) { byBtn[idx] = zz; });
    function zoneOf(b) {
      for (var j = 0; j < zone.length; j++) if (zone[j].b === b) return zone[j];
      return null;
    }
    var cands = rows.filter(function (row) {
      if (row.btns.length < 3 || row.btns.length > 9) return false;
      if (row.top < er.bottom - 2 || row.top > er.bottom + 260) return false;
      if (Math.abs(row.left - er.left) > 160) return false;
      return !row.btns.some(function (b) {
        var zz = zoneOf(b);
        return zz && zz.kind === 'download';
      });
    }).sort(function (a, b) {
      return Math.abs(a.top - er.bottom) - Math.abs(b.top - er.bottom);
    });
    if (!cands.length) {
      if (fpHit) return { btn: fpHit.b, evidence: evidence + ' 指纹命中' + kind + ':' + fpHit.score + ' fp:' + fpHit.fp + ' build194' };
      return { btn: null, evidence: evidence + ' 无指纹命中无合格行 build194' };
    }
    if (cands[0].btns.length < 5 && fpHit)
      return { btn: fpHit.b, evidence: evidence + ' 短行指纹命中' + kind + ':' + fpHit.score + ' fp:' + fpHit.fp + ' build194' };
    var row = cands[0];
    var idx = order.indexOf(kind);
    if (row.btns.length === 3) idx = { copy: 0, like: 1, dislike: 2 }[kind];
    if (idx === undefined || idx < 0 || idx >= row.btns.length)
      return { btn: null, evidence: evidence + ' 该行' + row.btns.length + '钮无' + kind + '位' };
    var target = zoneOf(row.btns[idx]);
    if ((target && target.kind === 'download') || isCodeChromeBtn(row.btns[idx]) ||
        (el.contains && el.contains(row.btns[idx])))
      return { btn: null, evidence: evidence + ' 顺序位' + (idx + 1) + '是下载/代码钮已拦截' };
    return { btn: row.btns[idx], evidence: evidence + ' 顺序位优先' + (idx + 1) + '/' + row.btns.length + ' build194' };
  }
  function hoverEl(el) {
    /* build181:强制露操作行——注入样式把图标钮透明/隐藏态拉回可见,
       hover范围扩到消息容器祖先12层 */
    try {
      if (!document.getElementById('da-ds-reveal')) {
        var st = document.createElement('style');
        st.id = 'da-ds-reveal';
        st.textContent = '[class*="ds-icon-button"],[class*="icon-button"],[class*="ds-icon"]{opacity:1!important;visibility:visible!important;pointer-events:auto!important}';
        (document.head || document.documentElement).appendChild(st);
      }
    } catch (e) {}
    var n = el;
    for (var i = 0; i < 12 && n; i++) {
      ['pointerover', 'mouseover', 'mouseenter', 'mousemove'].forEach(function (t) {
        try {
          var r = n.getBoundingClientRect ? n.getBoundingClientRect() : { left: 0, top: 0, width: 0, height: 0 };
          n.dispatchEvent(new MouseEvent(t, { bubbles: true, cancelable: true,
            clientX: r.left + r.width / 2, clientY: r.top + r.height / 2, view: window }));
        } catch (e) {}
      });
      n = n.parentElement;
    }
  }
  /* 单次点击:只发一轮pointer/mouse序列,不点内层svg(防toggle抵消) */
  function clickOnce(b) {
    var r = b.getBoundingClientRect();
    var x = r.left + r.width / 2, y = r.top + r.height / 2;
    var opts = { bubbles: true, cancelable: true, clientX: x, clientY: y,
                 button: 0, buttons: 1, pointerId: 1, pointerType: 'touch',
                 isPrimary: true, view: window };
    ['pointerover', 'mouseover', 'pointerdown', 'mousedown',
     'pointerup', 'mouseup'].forEach(function (t) {
      try {
        b.dispatchEvent((t.indexOf('pointer') === 0 && window.PointerEvent)
          ? new PointerEvent(t, opts) : new MouseEvent(t, opts));
      } catch (e) {}
    });
    try { b.click(); } catch (e) {
      try { b.dispatchEvent(new MouseEvent('click', opts)); } catch (e2) {}
    }
  }
  /* hover露钮->定位->单点,三轮重试(0/450/950ms);cb(btn,evidence) */
  function dsAction(el, kind, cb) {
    /* 切对话/重刮后旧条目已脱离文档:rect全零,zone会把页面
       顶部按钮误认操作行点错;直接报没定位到 */
    if (!el || (el.isConnected === false) ||
        !el.getBoundingClientRect ||
        el.getBoundingClientRect().height <= 0) {
      cb(null, '条目已不在页面（刚切对话/刷新），未点击');
      return;
    }
    var tries = 0, lastEv = '';
    var attempt = function () {
      tries++;
      if (el && el.scrollIntoView && tries === 1) {
        try { el.scrollIntoView({ block: 'center' }); } catch (e) {}
      }
      hoverEl(el);
      var hit = dsLocate(el, kind);
      lastEv = hit.evidence;
      if (hit.btn) { clickOnce(hit.btn); cb(hit.btn, lastEv); return; }
      if (tries < 3) { setTimeout(attempt, tries === 1 ? 450 : 500); return; }
      cb(null, lastEv);
    };
    attempt();
  }
  function buttons() { return document.querySelectorAll('button, [role="button"], a'); }
  /* build332 findByText 精确优先:trim 全等 > startsWith 边界 > 子串。
     旧版首个子串命中即点,同名/包含文本元素(如会话标题含「发送」、
     「删除对话」抢在「删除」前)会误点。每档内按 words 顺序、再按
     DOM 顺序;字段逐个比(不拼串,防跨字段拼出假子串)。 */
  function findByText(words, root) {
    if (!words || !words.length) return null;
    var els = (root || document).querySelectorAll('button, [role="button"], a, [aria-label]');
    var cand = [];
    for (var i = 0; i < els.length; i++) {
      /* DS历史会话链接标题含发送/停止/深度思考/登录等词时,子串档
         会把会话链接误认发送/停止/开关/登录钮并点开旧对话;
         /a/chat/s/链接永远不是操作钮,整棵排除 */
      var convA = els[i].closest ? els[i].closest('a[href*="/a/chat/s/"]') : null;
      if (convA) continue;
      if (!visible(els[i])) continue;
      cand.push({ el: els[i], fields: [txt(els[i]),
        (els[i].getAttribute('aria-label') || '').trim(),
        (els[i].getAttribute('title') || '').trim(),
        (els[i].getAttribute('data-testid') || '').trim()] });
    }
    function boundary(f, w) {
      if (f.indexOf(w) !== 0 || f.length <= w.length) return false;
      var c = f.charAt(w.length);
      return !/[0-9A-Za-z_\u4e00-\u9fff]/.test(c);
    }
    for (var tier = 0; tier < 3; tier++)
      for (var j = 0; j < words.length; j++) {
        var w = String(words[j] == null ? '' : words[j]).trim();
        if (!w) continue;
        for (var k = 0; k < cand.length; k++)
          for (var m = 0; m < cand[k].fields.length; m++) {
            var f = cand[k].fields[m];
            if (!f) continue;
            if (tier === 0 ? f === w
                : tier === 1 ? boundary(f, w)
                : f.indexOf(w) >= 0) return cand[k].el;
          }
      }
    return null;
  }
  function hash(s) { var h = 0; for (var i = 0; i < s.length; i++) { h = ((h << 5) - h + s.charCodeAt(i)) | 0; } return '' + h + ':' + s.length; }

  /* Citation chips: DeepSeek renders them as tiny "-2" / "2" elements
     (class ds-markdown-cite), other sites as sup / [n] anchors. They must
     become a plain [n] at sentence end -- never list content, never a
     fake source title, and never at the cost of the surrounding text. */
  function citeNum(node) {
    if (!node || node.nodeType !== 1) return '';
    var label = txt(node).replace(/\s+/g, '');
    var m = label.match(/^-?\[?(\d{1,3})\]?$/);
    if (!m) return '';
    var tag = (node.tagName || '').toLowerCase();
    var cls = String((node.className && node.className.baseVal !== undefined
      ? node.className.baseVal : node.className) || '');
    var aria = (node.getAttribute && (node.getAttribute('aria-label') || '')) || '';
    if (tag === 'sup' || /cite|citation|reference|footnote/i.test(cls) ||
        /cite|citation|引用|来源/i.test(aria)) return m[1];
    /* DeepSeek chip label literally carries the minus: "-2" */
    if (/^-\d{1,3}$/.test(label) || /^\[\d{1,3}\]$/.test(label)) return m[1];
    return '';
  }
  function cleanCiteText(s) {
    return String(s || '')
      .replace(/\[citation:([\d,\s-]+)\]/gi, function (_, g) {
        var nums = [];
        g.split(',').forEach(function (part) {
          var r = part.trim().match(/^(\d+)\s*-\s*(\d+)$/);
          if (r) { for (var n = +r[1]; n <= +r[2] && n < +r[1] + 20; n++) nums.push(n); }
          else if (/^\d+$/.test(part.trim())) nums.push(+part.trim());
        });
        return nums.map(function (n) { return '[' + n + ']'; }).join('');
      });
  }

  /* Code-block header bar: DeepSeek mobile renders it as plain div/span
     controls (NOT <button>): "html 复制 下载 运行". The old strip required
     a <button> descendant, so the chrome leaked into the body line by line
     and the language (only in the header text, pre/code carry no
     language-* class) was lost -- native showed "code" + chrome text
     (1.1.8). Detect the bar by its exact token set, capture lang + whether
     the page offered 运行/Run, and hand both to the following <pre>. */
  var CODE_ACTIONS = ['复制代码', '复制', '下载', '运行', 'Copy code', 'Copy', 'Download', 'Run'];
  function codeChromeInfo(node) {
    var tag = (node.tagName || '').toLowerCase();
    if (tag !== 'div' && tag !== 'span' && tag !== 'section' && tag !== 'header') return null;
    if (node.querySelector && node.querySelector('pre')) return null;
    var t = txt(node).replace(/\s+/g, ' ').trim();
    if (!t || t.length > 48) return null;
    /* lone language label ("html" in its own span, actions in siblings):
       only chrome when its parent also holds a <pre> or an action control */
    if (/^[A-Za-z][\w+#.-]{0,19}$/.test(t) && CODE_ACTIONS.indexOf(t) < 0 &&
        /^(html|css|javascript|js|typescript|ts|python|py|java|c|cpp|c\+\+|csharp|go|rust|swift|kotlin|php|ruby|sql|json|xml|svg|bash|shell|sh|markdown|md|yaml|yml|toml|ini|text|plaintext)$/i.test(t)) {
      var par = node.parentElement || node.parentNode;
      var sibText = par ? txt(par).replace(/\s+/g, ' ') : '';
      if (par && ((par.querySelector && par.querySelector('pre')) ||
                  /(复制|下载|运行|Copy|Download|Run)/.test(sibText)))
        return { lang: t.toLowerCase(), run: /(运行|Run)/.test(sibText) };
      return null;
    }
    var rest = t, lang = '', run = false, actions = 0;
    /* build337 头栏内联span无空格拼接(html复制下载运行)也认语言+动作,
       否则lang/run全丢,html块变```code原生运行钮判无可运行代码 */
    var lm = rest.match(/^([A-Za-z][\w+#.-]{0,19})\s*(?=(复制|下载|运行|Copy|Download|Run)(?=$|[\s|·•]))/);
    if (lm && CODE_ACTIONS.indexOf(lm[1]) < 0) { lang = lm[1].toLowerCase(); rest = rest.slice(lm[0].length); }
    while (rest) {
      var hit = '';
      for (var i = 0; i < CODE_ACTIONS.length; i++)
        if (rest.indexOf(CODE_ACTIONS[i]) === 0) { hit = CODE_ACTIONS[i]; break; }
      if (!hit) return null;
      if (hit === '运行' || hit === 'Run') run = true;
      actions++;
      rest = rest.slice(hit.length).replace(/^[\s|·•]+/, '');
    }
    return actions ? { lang: lang, run: run } : null;
  }
  function inferCodeLang(code) {
    var s = String(code || '').replace(/^\s+/, '');
    if (/^<!doctype\s+html/i.test(s) || /^<html[\s>]/i.test(s)) return 'html';
    /* build337 html片段(无doctype)也保html语言,原生才给运行 */
    if (/^<(head|body|div|span|style|script|canvas|section|main|header|footer|table|form|button|input|!--)[\s>]/i.test(s)) return 'html';
    if (/^<svg[\s>]/i.test(s)) return 'svg';
    if (/^<\?xml/i.test(s)) return 'xml';
    return '';
  }

  /* DOM -> markdown-ish text, preserving structure for native renderer */
  /* build337 keepHidden:折叠思考/预览态隐藏代码在DOM里是display:none,
     旧版walk整棵跳过=思考刮空、html代码刮不到。思考提取传true;
     正文里隐藏子树含pre也照走(代码页签未展开),按钮/svg仍跳。 */
  function toMarkdown(root, keepHidden337) {
    if (!root) return '';
    var out = [];
    var pendingLang = '', pendingRun = false;
    function walk(node, inLi) {
      if (node.nodeType === 3) { out.push(cleanCiteText(node.nodeValue)); return; }
      if (node.nodeType !== 1) return;
      var tag = node.tagName.toLowerCase();
      if (tag === 'script' || tag === 'style' || tag === 'button' || tag === 'svg') return;
      /* hidden mirror/animation copies (Kimi user bubble x5, build177):
         aria-hidden / hidden / inline display:none never body text */
      if (node !== root && node.getAttribute && !keepHidden337) {
        var hid337 = node.getAttribute('aria-hidden') === 'true' ||
            node.getAttribute('hidden') !== null ||
            /display\s*:\s*none|visibility\s*:\s*hidden/i
              .test(node.getAttribute('style') || '');
        if (hid337 && !(node.querySelector && node.querySelector('pre')))
          return;
      }
      var cite = citeNum(node);
      if (cite) { out.push('[' + cite + ']'); return; }
      if (tag === 'br') { out.push('\n'); return; }
      if (tag === 'pre') {
        var codeEl = node.querySelector ? node.querySelector('code') : null;
        var cls = String(node.className || '') + ' ' + String(codeEl ? codeEl.className || '' : '');
        var lm = cls.match(/language-([\w+#-]+)/i) || cls.match(/lang-([\w+#-]+)/i);
        var lang = lm ? lm[1].toLowerCase()
          : ((node.getAttribute && node.getAttribute('data-language')) ||
             (codeEl && codeEl.getAttribute && codeEl.getAttribute('data-language')) || '');
        /* build351 代码完整刮取 build337 代码刮全:innerText在屏外/content-visibility下会
           截断(圣诞树只剩头几行),textContent是DOM全文,两者取长;
           领先chrome行仍由下方剥离 */
        var codeSrc337 = codeEl || node;
        var codeIt337 = codeSrc337.innerText || '';
        var codeTc337 = codeSrc337.textContent || '';
        var code = (codeTc337.replace(/\s/g, '').length >
                    codeIt337.replace(/\s/g, '').length
                    ? codeTc337 : codeIt337).replace(/\n+$/, '');
        try { var le351All351 = Array.prototype.slice.call(
            codeSrc337.querySelectorAll('[class*="line"],[class*="Line"]'));
          var le351 = le351All351.filter(function (e351) {
              var c351 = String(e351.className || '');
              /* 行号槽/inline片段不是代码行;容器+子行同收会整段重复 */
              if (/line-?numbers?|gutter|inline/i.test(c351)) return false;
              return !Array.prototype.some.call(le351All351, function (o351) {
                return o351 !== e351 && e351.contains && e351.contains(o351) &&
                  !/line-?numbers?|gutter|inline/i.test(String(o351.className || ''));
              });
            });
          if (le351.length > 1) { var jj351 = [];
            for (var li351 = 0; li351 < le351.length; li351++) jj351.push(le351[li351].textContent || '');
            var joined351 = jj351.join('\n');
            var bare351 = function (s351) { return s351.replace(/\s/g, '').length; };
            /* 只在行拼接近全文且更长时采用,防片段拼接冒充整段代码 */
            if (joined351.length > code.length &&
                bare351(joined351) >= bare351(code) * 0.9 &&
                bare351(joined351) <= bare351(code) * 1.1)
              code = joined351; } } catch (e351) {}
        /* header chrome sometimes sits INSIDE pre as leading lines */
        var lines = code.split('\n');
        for (var k = 1; k <= 4 && k < lines.length; k++) {
          var probe = { tagName: 'DIV', querySelector: function () { return null; },
                        innerText: lines.slice(0, k).join(' '), textContent: '' };
          var ci = codeChromeInfo(probe);
          if (ci) {
            if (ci.lang && !lang) lang = ci.lang;
            if (ci.run) pendingRun = true;
            lines = lines.slice(k); code = lines.join('\n');
            break;
          }
        }
        if (!lang) lang = pendingLang || inferCodeLang(code);
        var fence = '```';
        while (code.indexOf(fence) >= 0) fence += '`';
        /* fence info: "<lang>[ run]" -- run only when the page itself
           offered 运行/Run, native mirrors that (no run button otherwise) */
        out.push('\n' + fence + (lang || 'code') + (pendingRun ? ' run' : '') +
                 '\n' + code + '\n' + fence + '\n');
        pendingLang = ''; pendingRun = false;
        return;
      }
      var chrome = codeChromeInfo(node);
      if (chrome) {
        if (chrome.lang) pendingLang = chrome.lang;
        if (chrome.run) pendingRun = true;
        return;
      }
      if (tag === 'code') {
        var ct337 = node.textContent || '';
        /* build337 无pre包裹的多行code(流式未闭合/代码容器直挂code)
           旧版单反引号包整段,原生不认代码块。改围栏输出,语言取
           头栏pendingLang或按内容推断,run标记同pre路。 */
        if (ct337.indexOf('\n') >= 0 || ct337.length > 160) {
          var cl337 = String(node.className || '');
          var cm337 = cl337.match(/language-([\w+#-]+)/i);
          var clang337 = cm337 ? cm337[1].toLowerCase()
            : (pendingLang || inferCodeLang(ct337) || 'code');
          var cf337 = '```';
          while (ct337.indexOf(cf337) >= 0) cf337 += '`';
          out.push('\n' + cf337 + clang337 + (pendingRun ? ' run' : '') +
                   '\n' + ct337.replace(/\n+$/, '') + '\n' + cf337 + '\n');
          pendingLang = ''; pendingRun = false;
        } else {
          /* 行内代码含反引号时单反引号包不住,原生渲染断裂 */
          var tick443 = ct337.indexOf('`') >= 0 ? '``' : '`';
          out.push(tick443 + ct337 + tick443);
        }
        return;
      }
      if (tag === 'strong' || tag === 'b') { out.push('**'); kids(node, inLi); out.push('**'); return; }
      if (tag === 'em' || tag === 'i') { out.push('*'); kids(node, inLi); out.push('*'); return; }
      if (tag === 'a') {
        var href = node.getAttribute('href') || '';
        var label = txt(node);
        if (href && label && href.indexOf('javascript:') !== 0 &&
            !/^-?\d{1,3}$/.test(label.replace(/\s+/g, '')))
          { out.push('[' + label + '](' + (node.href || href) + ')'); return; }
        kids(node, inLi); return;
      }
      if (/^h[1-6]$/.test(tag)) { out.push('\n' + '#'.repeat(+tag[1]) + ' '); kids(node, inLi); out.push('\n'); return; }
      if (tag === 'ol' || tag === 'ul') {
        var idx = (tag === 'ol' && node.getAttribute &&
                   parseInt(node.getAttribute('start'), 10)) || 0;
        if (idx) idx--; /* start=5首项仍是5,不重编为1 */
        for (var ci = 0; ci < node.childNodes.length; ci++) {
          var ch = node.childNodes[ci];
          if (ch.nodeType === 1 && ch.tagName.toLowerCase() === 'li') {
            var lv = ch.getAttribute && parseInt(ch.getAttribute('value'), 10);
            idx = lv ? lv : idx + 1;
            out.push('\n' + (tag === 'ol' ? idx + '. ' : '- '));
            kids(ch, true);
          } else walk(ch, inLi);
        }
        out.push('\n');
        return;
      }
      if (tag === 'li') { out.push('\n- '); kids(node, true); return; }
      if (tag === 'tr') {
        var cells = node.querySelectorAll('th, td'), parts = [];
        for (var i = 0; i < cells.length; i++)
          parts.push(toMarkdown(cells[i]).replace(/\s*\n\s*/g, ' ')
            .replace(/\|/g, '/').trim());
        if (parts.length) {
          out.push('\n| ' + parts.join(' | ') + ' |');
          if (node.querySelector && node.querySelector('th'))
            out.push('\n| ' + parts.map(function () { return '---'; }).join(' | ') + ' |');
        }
        return;
      }
      if (tag === 'table') { out.push('\n'); kids(node, inLi); out.push('\n'); return; }
      if (tag === 'blockquote') { out.push('\n> '); kids(node, inLi); out.push('\n'); return; }
      if (tag === 'p' || tag === 'div' || tag === 'section' || tag === 'article') {
        /* li内多块(选项行+说明行各一p)旧版无分隔拼成一行,
           选项行与说明黏连;非首块补换行保行,首块不加防松散列表 */
        if (inLi && node.previousElementSibling) out.push('\n');
        kids(node, inLi);
        if (!inLi) out.push('\n');
        return;
      }
      if (tag === 'img') return;
      kids(node, inLi);
    }
    function kids(node, inLi) { for (var i = 0; i < node.childNodes.length; i++) walk(node.childNodes[i], inLi); }
    walk(root, false);
    return out.join('').replace(/[ \t]+\n/g, '\n').replace(/\n{3,}/g, '\n\n').trim();
  }

  function composer() {
    /* build289 登录根因:Muse输入框不是textarea/contenteditable=true
       (旧桥D.input认input[type=text]/[role=textbox]/contenteditable=""
       才能发出,新桥composer()认不到->checkLogin恒-1确认中,且
       doSend填字也落空)。改旧桥实证的宽查找+打分:全部候选并集,
       排除密码/搜索/隐藏/窄小副本,消息placeholder/底部/宽者优先。 */
    var cfgSels289 = CFG.composerSelectors || [];
    var sels = cfgSels289.concat(
      ['textarea', '[contenteditable="true"]', '[contenteditable=""]',
       '[contenteditable]', '[role="textbox"]', 'input[type="text"]',
       'input:not([type])']);
    var seen289 = [], first = null, best289 = null, bestSc289 = -1e9;
    for (var i = 0; i < sels.length; i++) {
      var els = [];
      try { els = document.querySelectorAll(sels[i]); } catch (e) {}
      for (var j = 0; j < els.length; j++) {
        var el289 = els[j];
        if (typeof editableIn === 'function') {
          try { el289 = editableIn(el289) || el289; } catch (e289a) {}
        }
        if (!el289 || seen289.indexOf(el289) >= 0) continue;
        seen289.push(el289);
        if (!first) first = el289;
        if (!visible(el289) || el289.disabled) continue;
        var type289 = String(el289.type || '').toLowerCase();
        if (/^(password|search|email|tel|number|url|hidden|checkbox|radio|file)$/.test(type289)) continue;
        var r289 = el289.getBoundingClientRect();
        if (r289.width < 60 || r289.height < 14) continue;
        var ph289 = ((el289.getAttribute && (el289.getAttribute('placeholder') || '')) + ' ' +
          (el289.getAttribute && (el289.getAttribute('aria-label') || '')) + ' ' +
          (el289.getAttribute && (el289.getAttribute('data-placeholder') || '')));
        if (/搜索|search/i.test(ph289)) continue;
        /* DS登录页手机号/邮箱/验证码框不是聊天输入框,认了会把
           未登录误判已登录且发送填进登录框 */
        if (/手机号|邮箱|验证码|密码|phone|e-?mail|verification|password/i.test(ph289)) continue;
        var sc289 = r289.width / 10 + r289.bottom / 20;
        if (i < cfgSels289.length) sc289 += 500 - i * 10;
        if (/发送消息|发消息|输入消息|输入|消息|提问|message|ask|chat/i.test(ph289)) sc289 += 1000;
        if (el289.tagName === 'TEXTAREA') sc289 += 300;
        if (el289.getAttribute && el289.getAttribute('contenteditable') !== null) sc289 += 200;
        if (r289.bottom > window.innerHeight * 0.55) sc289 += 400;
        if (window.innerWidth > 700 && r289.left < 440 && r289.width < 360) sc289 -= 500;
        if (sc289 > bestSc289) { bestSc289 = sc289; best289 = el289; }
      }
    }
    /* 无合格候选返回null:first可能是隐藏副本/密码框/搜索框,
       拿它兜底会让checkLogin把登录页误判有输入框(state=-1
       永远确认中)且doSend填字落进错框 */
    return best289;
  }
  function composerSel() {
    var sels = (CFG.composerSelectors || []).concat(['textarea', '[contenteditable="true"]']);
    for (var i = 0; i < sels.length; i++) {
      try { if (document.querySelector(sels[i])) return sels[i]; } catch (e) {}
    }
    return '';
  }
  /* Fill strategies, escalated in doSend when the page state does not
     react (Doubao 1.1.12: text visible in the box but the mic never
     turned into a send button -- React/Slate state never saw the fill).
     'exec' goes through the real editing pipeline (beforeinput/input
     fired by the browser); 'native' is the prototype-setter bypass with
     explicit beforeinput/input/change; 'chars' retypes chunk by chunk
     with key events, which controlled editors cannot ignore. */
  function fireInput(el, text) {
    try { el.dispatchEvent(new InputEvent('beforeinput',
      { bubbles: true, cancelable: true, inputType: 'insertText', data: text })); } catch (e) {}
    try { el.dispatchEvent(new InputEvent('input',
      { bubbles: true, inputType: 'insertText', data: text })); } catch (e) {
      el.dispatchEvent(new Event('input', { bubbles: true })); }
    el.dispatchEvent(new Event('change', { bubbles: true }));
  }
  function focusComposer(el) {
    /* build431 DS输入框是原生textarea:旧版填字前先派一串
       pointer/mouse/click,后台webview里触发网页autofocus/
       滚动/键盘。textarea只需focus+selection,跳过指针序列;
       focus带preventScroll,桥控聚焦不抢原生输入。 */
    if (el.tagName === 'TEXTAREA' || el.tagName === 'INPUT') {
      try { el.focus({ preventScroll: true }); } catch (e) {
        try { el.focus(); } catch (e2) {} }
      return;
    }
    try {
      var r = el.getBoundingClientRect();
      var x = r.x + Math.min(40, r.width / 2), y = r.y + Math.min(24, r.height / 2);
      var opts = { bubbles: true, cancelable: true, clientX: x, clientY: y,
                   button: 0, buttons: 1, pointerId: 1, pointerType: 'touch',
                   isPrimary: true, view: window };
      ['pointerdown','mousedown','pointerup','mouseup','click'].forEach(function (t) {
        try { el.dispatchEvent(window.PointerEvent && t.indexOf('pointer') === 0
          ? new PointerEvent(t, opts) : new MouseEvent(t, opts)); } catch (e) {}
      });
    } catch (e) {}
    try { el.focus({ preventScroll: true }); } catch (e) { el.focus(); }
    try { el.dispatchEvent(new FocusEvent('focus', { bubbles: false })); } catch (e) {}
    try { el.dispatchEvent(new FocusEvent('focusin', { bubbles: true })); } catch (e) {}
    if (el.tagName !== 'TEXTAREA' && el.tagName !== 'INPUT') {
      try {
        var sel = window.getSelection(), range = document.createRange();
        range.selectNodeContents(el); range.collapse(false);
        sel.removeAllRanges(); sel.addRange(range);
      } catch (e) {}
    }
  }
  function selectAllIn(el) {
    focusComposer(el);
    if (el.tagName === 'TEXTAREA' || el.tagName === 'INPUT') {
      try { el.setSelectionRange(0, (el.value || '').length); } catch (e) {}
    } else {
      try { window.getSelection().selectAllChildren(el); } catch (e) {}
    }
  }
  function nativeSet(el, text) {
    if (el.tagName === 'TEXTAREA' || el.tagName === 'INPUT') {
      var proto = el.tagName === 'TEXTAREA' ? window.HTMLTextAreaElement.prototype : window.HTMLInputElement.prototype;
      var setter = Object.getOwnPropertyDescriptor(proto, 'value');
      /* React value-tracker: if a prior fill already tracked this exact
         text while state stayed empty, re-setting it fires no onChange.
         Reset tracker to a sentinel so input diff is seen. */
      try { if (el._valueTracker) el._valueTracker.setValue('\u0001__da__'); } catch (e) {}
      if (setter && setter.set) setter.set.call(el, text); else el.value = text;
    } else el.textContent = text;
  }
  function setComposerValue(el, text, strategy) {
    var normT = function (t) { return (t || '').replace(/\s+/g, ' ').trim(); };
    if (strategy === 'chars') {
      selectAllIn(el);
      var cleared = false;
      try { cleared = document.execCommand('delete', false, null); } catch (e) {}
      if (!cleared || composerText(el) !== '') { nativeSet(el, ''); fireInput(el, ''); }
      focusComposer(el);
      try { el.dispatchEvent(new CompositionEvent('compositionstart', { bubbles: true, data: '' })); } catch (e) {}
      var step = text.length > 240 ? 40 : 1;
      for (var i = 0; i < text.length; i += step) {
        var chunk = text.slice(i, i + step);
        ['keydown', 'keypress'].forEach(function (t) {
          try { el.dispatchEvent(new KeyboardEvent(t,
            { key: chunk, bubbles: true, cancelable: true })); } catch (e) {} });
        var ins = false;
        try { ins = document.execCommand('insertText', false, chunk); } catch (e) {}
        if (!ins) {
          if (el.tagName === 'TEXTAREA' || el.tagName === 'INPUT')
            nativeSet(el, (el.value || '') + chunk);
          else el.textContent = (el.textContent || '') + chunk;
          fireInput(el, chunk);
        }
        try { el.dispatchEvent(new KeyboardEvent('keyup',
          { key: chunk, bubbles: true })); } catch (e) {}
      }
      try { el.dispatchEvent(new CompositionEvent('compositionend', { bubbles: true, data: text })); } catch (e) {}
      fireInput(el, text);
      return 'chars';
    }
    if (strategy === 'paste') {
      /* build173 豆包发送真触发:粘贴事件是编辑器(React/Lexical/Slate)
         认账的提交路径,exec/native填字只进DOM不进状态时靠它逼提交 */
      selectAllIn(el);
      try {
        var dt = new DataTransfer();
        dt.setData('text/plain', text);
        el.dispatchEvent(new ClipboardEvent('paste',
          { bubbles: true, cancelable: true, clipboardData: dt }));
      } catch (e) {}
      if (normT(composerText(el)) === normT(text)) { fireInput(el, text); return 'paste'; }
      /* 粘贴没落字:落回exec/native,不假报 */
    }
    if (strategy !== 'native') {
      selectAllIn(el);
      var ok = false;
      try { ok = document.execCommand('insertText', false, text); } catch (e) {}
      if (ok && normT(composerText(el)) === normT(text)) return 'exec';
    }
    focusComposer(el);
    fireInput(el, text);
    nativeSet(el, text);
    fireInput(el, text);
    return 'native';
  }
  function sendLog(step, detail) {
    post('sendLog', { step: step, detail: detail || '' });
  }
  function composerText(c) {
    if (!c) return '';
    if (c.tagName === 'TEXTAREA' || c.tagName === 'INPUT') return c.value || '';
    return (c.innerText || c.textContent || '').trim();
  }
  function btnEnabled(b) {
    if (!b) return false;
    if (b.disabled) return false;
    if (b.getAttribute && (b.getAttribute('aria-disabled') === 'true' ||
        b.getAttribute('disabled') !== null)) return false;
    var cls = ' ' + ((b.className && b.className.baseVal !== undefined ? b.className.baseVal : b.className) || '') + ' ';
    /* build188: ds-icon-button--disabled 结尾无分隔符,旧正则要求尾随
       [\s_-] 漏判禁用态,waitStage 误判已启用点空气 */
    if (/[\s_-](disabled|is-disabled|btn-disabled)([\s_-]|$)/i.test(cls)) return false;
    try {
      var st = daStyle346(b);
      if (st.pointerEvents === 'none' || st.display === 'none' || st.visibility === 'hidden') return false;
    } catch (e) {}
    return true;
  }
  function describeBtn(b) {
    if (!b) return 'none';
    var r = b.getBoundingClientRect ? b.getBoundingClientRect() : { x: 0, y: 0, width: 0, height: 0 };
    var cls = ((b.className && b.className.baseVal !== undefined ? b.className.baseVal : b.className) || '');
    return b.tagName + ' aria=' + ((b.getAttribute && b.getAttribute('aria-label')) || '') +
      ' cls=' + String(cls).slice(0, 60) + ' text=' + txt(b).slice(0, 20) +
      ' rect=' + Math.round(r.x) + ',' + Math.round(r.y) + ' ' + Math.round(r.width) + 'x' + Math.round(r.height) +
      ' enabled=' + btnEnabled(b) + ' svg=' + !!(b.querySelector && b.querySelector('svg'));
  }
  /* Geometric fallback: the send control on mobile layouts (DeepSeek screenshot)
     is an unlabelled blue circular up-arrow at the composer's bottom-right.
     Score visible svg buttons near the composer: right side, near bottom edge,
     compact, blue-ish background; penalise left-side attach and text pills. */
  function geometricSendButton(c, includeMic) {
    if (!c) return null;
    var cr = c.getBoundingClientRect();
    var scope = c, best = null, bestScore = -1;
    for (var up = 0; up < 8 && scope; up++) {
      /* build188 真机:网页输入正常、原生发不出。DS 发送钮与操作行
         同为 div.ds-icon-button 包 svg(非 button/role),旧几何查找只收
         button/[role=button] 永远找不到,sendSelectors 的 aria 发送
         也不存在,多级尝试全点空气。扩到 ds-icon 类 + svg 可点祖先 */
      var btns = scope.querySelectorAll ? scope.querySelectorAll(
        'button, [role="button"], [class*="ds-icon-button"], [class*="icon-button"], [class*="ds-icon"], [class*="icon-btn"]') : [];
      for (var i = 0; i < btns.length; i++) {
        var b = btns[i];
        if (!visible(b) || !b.querySelector || !b.querySelector('svg')) continue;
        if (txt(b).length > 2) continue; /* text pills are toggles, not send */
        var blabel = txt(b) + ' ' + ((b.getAttribute && b.getAttribute('aria-label')) || '') +
                     ' ' + ((b.getAttribute && b.getAttribute('title')) || '');
        /* Muse composer: mic occupies bottom-right while empty, send
           replaces/appears beside it after typing -- never click mic,
           attach, camera, call or gift controls as send. */
        if (!includeMic && /语音|麦克风|录音|附件|添加|照片|相机|电话|礼物|voice|mic|record|attach|camera|call|gift|upload/i.test(blabel)) continue;
        var r = b.getBoundingClientRect();
        if (r.width < 20 || r.width > 72 || r.height < 20 || r.height > 72) continue;
        var cx = r.x + r.width / 2, cy = r.y + r.height / 2;
        if (cx < cr.x + cr.width * 0.55) continue; /* must be on the right side */
        if (cy < cr.y - 30 || cy > cr.y + cr.height + 60) continue;
        var score = cx + cy;
        try {
          var bg = daStyle346(b).backgroundColor || '';
          var m = bg.match(/rgba?\((\d+),\s*(\d+),\s*(\d+)/);
          if (m && +m[3] > 120 && +m[3] > +m[1] + 40) score += 10000; /* blue circle */
        } catch (e) {}
        if (btnEnabled(b)) score += 1000;
        if (score > bestScore) { bestScore = score; best = b; }
      }
      if (best && up >= 2) break;
      scope = scope.parentElement;
    }
    return best;
  }
  /* Corner-button identity before fill (Doubao 1.1.12): the bottom-right
     control is a mic while empty and becomes send after real typing.
     An unlabelled mic passes the label exclusion, so geometric picking
     alone would click the mic. Fingerprint the pre-fill corner button;
     after fill, an unchanged neutral-coloured corner button is still
     the mic (fill did not reach page state) -- never click it, escalate
     the fill strategy instead. A selector/text match is always trusted,
     and a blue filled circle is a send button even if unchanged. */
  var preCornerFp = '';
  function btnBg(b) {
    try { return daStyle346(b).backgroundColor || ''; } catch (e) { return ''; }
  }
  function isBlueBg(b) {
    var m = btnBg(b).match(/rgba?\((\d+),\s*(\d+),\s*(\d+)/);
    return !!(m && +m[3] > 120 && +m[3] > +m[1] + 40);
  }
  function btnFingerprint(b) {
    if (!b) return '';
    var svg = b.querySelector ? b.querySelector('svg') : null;
    var svgSig = svg ? String(svg.innerHTML || svg.outerHTML || '') : '';
    var cls = ((b.className && b.className.baseVal !== undefined ? b.className.baseVal : b.className) || '');
    return [b.tagName, cls, (b.getAttribute && b.getAttribute('aria-label')) || '',
      (b.getAttribute && b.getAttribute('data-testid')) || '', txt(b), btnBg(b),
      svgSig.length + ':' + svgSig.slice(0, 80)].join('|');
  }
  function sendButton() {
    var b = qVisible(CFG.sendSelectors) || findByText(CFG.sendWords);
    if (b) return b;
    var g = geometricSendButton(composer());
    if (g && preCornerFp && btnFingerprint(g) === preCornerFp && !isBlueBg(g))
      return null; /* unchanged neutral corner: still the mic */
    return g;
  }
  function pointerClick(b) {
    var r = b.getBoundingClientRect();
    var x = r.x + r.width / 2, y = r.y + r.height / 2;
    var opts = { bubbles: true, cancelable: true, clientX: x, clientY: y,
                 screenX: x, screenY: y, button: 0, buttons: 1, pointerId: 1,
                 pointerType: 'touch', isPrimary: true, view: window };
    try { b.dispatchEvent(new TouchEvent('touchstart',
      { bubbles: true, cancelable: true,
        touches: [new Touch({ identifier: 1, target: b, clientX: x, clientY: y })] })); } catch (e) {}
    var seq = ['pointerdown', 'mousedown', 'pointerup', 'mouseup', 'click'];
    for (var i = 0; i < seq.length; i++) {
      var ev = null;
      try {
        ev = (seq[i].indexOf('pointer') === 0 && window.PointerEvent)
          ? new PointerEvent(seq[i], opts) : new MouseEvent(seq[i], opts);
      } catch (e) { try { ev = new MouseEvent(seq[i], opts); } catch (e2) {} }
      if (ev) b.dispatchEvent(ev);
    }
    try { b.dispatchEvent(new TouchEvent('touchend',
      { bubbles: true, cancelable: true, touches: [],
        changedTouches: [new Touch({ identifier: 1, target: b, clientX: x, clientY: y })] })); } catch (e) {}
    /* build188: 不点内层 svg 二次冒泡——发送钮点后变停止钮,
       内层二次 click 可能把刚开始的生成取消掉(build175 Muse 同坑) */
  }
  function enterKey(c) {
    try { c.focus({ preventScroll: true }); } catch (e) { c.focus(); }
    var types = ['keydown', 'keypress', 'keyup'];
    for (var i = 0; i < types.length; i++) {
      var ev = null;
      try {
        /* plain Enter only: shiftKey explicitly false so editors that
           treat Shift+Enter as newline still send (Doubao口径) */
        ev = new KeyboardEvent(types[i], { key: 'Enter', code: 'Enter', keyCode: 13,
                                           which: 13, shiftKey: false, altKey: false,
                                           metaKey: false, ctrlKey: false,
                                           bubbles: true, cancelable: true });
      } catch (e) {}
      if (ev) {
        try { Object.defineProperty(ev, 'keyCode', { get: function () { return 13; } }); } catch (e2) {}
        try { Object.defineProperty(ev, 'which', { get: function () { return 13; } }); } catch (e3) {}
        c.dispatchEvent(ev);
      }
    }
  }
  /* build431 原生输入为主:桥控聚焦用完即blur,webview隐藏时
     输入框不许留焦点弹键盘/顶页面。 */
  function dsBlurComposer431() {
    try {
      var ae = document.activeElement;
      var c = composer();
      if (ae && c && (ae === c || (c.contains && c.contains(ae))) &&
          ae.blur) ae.blur();
    } catch (e) {}
  }
  function userMessageTexts() { return messageSnapshot().users; }
  /* Multi-stage send: fill -> wait button enabled -> pointer sequence ->
     native click -> Enter -> form submit, verifying after each stage
     (composer cleared OR the user message appears). Every step is logged
     to native boot-log via sendLog; final verdict via sendResult. */

  /* build300 发送逻辑根因(真机录屏:豆包选图进托盘后点左圆箭头发送,
     弹系统文件选择器「图标包下载路径」):原生无文字+托盘有附件时
     直接hostOpenAttachment点网页input[type=file],系统必弹选择器,
     附件根本没发。改:托盘文件base64随发送命令下桥,桥构造File注入
     网页file input(change/input事件触发网页上传)或粘贴事件兜底,
     等上传/发送钮可用再走原doSend/点发送钮。发送路径永不click
     file input本身,永不弹文件选择器。 */
  function decodeFiles300(list) {
    /* 大附件内存:旧版 atob 整串二进制字符串 + Uint8Array + File
       三份拷贝,24MB 文件峰值近百 MB。改分片解码(每片 256K
       b64 字符,须 4 的倍数)直填预分配字节数组,不产生整串
       二进制副本;解码完立即清 f.b64 释放引用(重试由原生
       保留托盘重新下发,不靠 JS 留档)。 */
    var out = [];
    (list || []).forEach(function (f) {
      try {
        var b64 = String(f.b64 || '');
        var pad = b64.endsWith('==') ? 2 : (b64.endsWith('=') ? 1 : 0);
        var total = Math.max(0, Math.floor(b64.length * 3 / 4) - pad);
        var bytes = new Uint8Array(total);
        var off = 0, CH = 262144;
        for (var p = 0; p < b64.length; p += CH) {
          var bin = atob(b64.slice(p, p + CH));
          for (var i = 0; i < bin.length && off < total; i++)
            bytes[off++] = bin.charCodeAt(i);
        }
        f.b64 = '';
        out.push(new File([bytes], f.name || 'attachment',
          { type: f.mime || 'application/octet-stream' }));
      } catch (e) { sendLog('files300-decode-fail', String(e && e.message)); }
    });
    return out;
  }
  function dsComposerScope431() {
    var c = composer(), scope = c;
    for (var up = 0; up < 5 && scope && scope.parentElement; up++) {
      var par = scope.parentElement;
      var r = par.getBoundingClientRect ? par.getBoundingClientRect() : null;
      if (!r || r.height > 460) break;
      scope = par;
    }
    return scope;
  }
  /* build431 DS附件托盘确认:注入后输入区应出现文件名/图片
     预览/文件卡,且无上传中/进度/spinner。基线在注入前记
     (图片数/文本),新预览出现才算上传落位。 */
  function dsTray431(files, base431) {
    var scope = dsComposerScope431();
    if (!scope) return { seen: false, uploading: false };
    var scopeText = txt(scope);
    var imgN = scope.querySelectorAll ? scope.querySelectorAll('img').length : 0;
    var chip = scope.querySelector &&
      scope.querySelector('[class*="file-card"], [class*="upload-preview"], ' +
        '[class*="file-preview"], [class*="attachment"], [class*="file-item"]');
    var chipSeen431 = !!chip && !!((chip.querySelector &&
        chip.querySelector('img')) ||
      (txt(chip) && !/^(附件|上传|添加文件)$/.test(txt(chip).trim())));
    var seen = chipSeen431 || imgN > (base431 ? base431.imgN : 0);
    if (!seen) {
      for (var i = 0; i < files.length; i++) {
        var nm = files[i].name || '';
        var stem = nm.replace(/\.[^.]+$/, '');
        if ((nm && scopeText.indexOf(nm) >= 0) ||
            (stem.length >= 3 && scopeText.indexOf(stem) >= 0)) {
          seen = true; break;
        }
      }
    }
    var uploading = /上传中|处理中|解析中|识别中|正在上传|uploading|processing/i.test(scopeText) ||
      !!(scope.querySelector &&
         scope.querySelector('progress, [role="progressbar"], [aria-busy="true"], ' +
           '[class*="progress"], [class*="spinner"], [class*="loading"], ' +
           '[class*="uploading"], [class*="pending"], svg animate, svg animateTransform'));
    /* 托盘签名:预览图src/文件名/进度文案变化=还在上传或重渲染,
       签名稳定才算上传落位(3.5MB图预览秒出但上传没完,旧版
       只看预览出现1.2s就发,页面重渲染把填字清掉还没发) */
    var sig431 = imgN + '|' + scopeText.slice(0, 120);
    if (scope.querySelectorAll) {
      var imgs431 = scope.querySelectorAll('img');
      for (var ii431 = 0; ii431 < imgs431.length; ii431++)
        sig431 += '|' + String(imgs431[ii431].src || '').slice(0, 80);
    }
    return { seen: seen, uploading: uploading, sig: sig431 };
  }
  function injectFiles300(files) {
    /* build431 DS附件入口打分:旧版取首个file input或首个
       accept类型前缀命中,页面多input(头像/设置/附件)时注错
       入口,文件根本没进对话托盘还报成功。打分:在输入区
       祖先内>accept匹配扩展名/mime>multiple;头像/设置/侧栏
       入口重罚,全是错入口时宁可粘贴兜底不乱注。 */
    var inputs = document.querySelectorAll('input[type="file"]');
    var scope431 = dsComposerScope431();
    var input = null, bestScore431 = -1e9;
    for (var i = 0; i < inputs.length; i++) {
      var inp = inputs[i];
      var acc = (inp.getAttribute('accept') || '').toLowerCase();
      var sig = (acc + ' ' + String(inp.className || '') + ' ' +
        ((inp.getAttribute && (inp.getAttribute('aria-label') || '')) || '') +
        ' ' + ((inp.getAttribute && (inp.getAttribute('data-testid') || '')) || ''))
        .toLowerCase();
      var score = 0;
      if (/avatar|profile|头像|settings|设置/.test(sig)) score -= 1000;
      if (inp.closest && inp.closest('aside, nav, header')) score -= 500;
      var n = inp, inScope = false;
      for (var d = 0; d < 8 && n; d++) {
        if (scope431 && n === scope431) { inScope = true; break; }
        n = n.parentElement;
      }
      if (inScope) score += 500;
      if (inp.multiple) score += 50;
      /* accept逐个文件判:旧版只看首文件,图+pdf混发注进只收
         图片的入口,pdf被网页静默吞掉还验真成功 */
      if (acc) {
        var accOk443 = files.every(function (f443) {
          var type = String(f443.type || '').toLowerCase();
          var ext = '.' + String(f443.name || '').split('.').pop().toLowerCase();
          return acc.indexOf(type) >= 0 ||
            acc.indexOf(type.split('/')[0] + '/*') >= 0 ||
            acc.indexOf('*/*') >= 0 || acc.indexOf(ext) >= 0;
        });
        score += accOk443 ? 300 : -400;
      }
      if (score > bestScore431) { bestScore431 = score; input = inp; }
    }
    if (input && bestScore431 > -500) {
      try {
        var dt = new DataTransfer();
        files.forEach(function (f) { dt.items.add(f); });
        input.files = dt.files;
        input.dispatchEvent(new Event('input', { bubbles: true }));
        input.dispatchEvent(new Event('change', { bubbles: true }));
        return 'file-input score=' + bestScore431 +
               ' accept=' + (input.getAttribute('accept') || '-');
      } catch (e) { sendLog('files300-input-fail', String(e && e.message)); }
    }
    var c = composer();
    if (c) {
      try {
        var ed = (typeof editableIn === 'function' ? editableIn(c) : null) || c;
        try { ed.focus({ preventScroll: true }); } catch (e0) {}
        var dt2 = new DataTransfer();
        files.forEach(function (f) { dt2.items.add(f); });
        ed.dispatchEvent(new ClipboardEvent('paste',
          { bubbles: true, cancelable: true, clipboardData: dt2 }));
        return 'paste';
      } catch (e2) { sendLog('files300-paste-fail', String(e2 && e2.message)); }
    }
    return '';
  }
  function sendWithFiles300(args) {
    var capErr460 = daCapErr460((args && args.files) || []);
    if (capErr460) {
      post('sendResult', { turnId: (args && args.turnId) || '',
        ok: false, method: 'attach-cap460', detail: capErr460 });
      post('error', capErr460);
      return;
    }
    if (!daMeaningful460(args && args.text) &&
        !((args && args.files) || []).length) {
      post('sendResult', { turnId: (args && args.turnId) || '',
        ok: false, method: 'empty460', detail: '消息是空的，没有发送' });
      return;
    }
    var text = args.text || '';
    var turnId443 = (args && args.turnId) || '';
    var epoch443 = window.__daSendEpoch443 || 0;
    var filesStopped443 = false;
    var daFilesStop443 = function () {
      if (filesStopped443) return; filesStopped443 = true;
      daSendRelease347(sendKey347);
      post('sendResult', { turnId: turnId443, ok: false,
        method: 'stopped443', detail: '已停止，附件未发送' });
    };
    var sig347 = daAttachSig347(args.files); /*347*/
    var sendKey347 = '347|' +
      String(text).replace(/\s+/g, ' ').trim() + '|' + sig347 +
      '|' + turnId443; /*347 幂等键带turnId:同文连发不同轮不互吞,同轮重试才去重*/
    if (!daSendOnce347(sendKey347)) {
      sendLog('send-files-dup347', 'skip');
      post('sendResult', { turnId: turnId443, ok: true, method: 'already-sent',
        detail: 'build347 同文本/附件短窗内已发送，未二次转发' });
      return;
    }
    /* 重试防重复:上轮附件已上屏但验真失败时,原生重试不许
       再注入一份(同文末条带附件且其后无回复才挡,同文旧轮
       已答完不挡本轮新发) */
    if (args.retry && text) {
      try { scrapeMessages(true); } catch (eFR443) {}
      if (lastEntries.length && dsRetryBlocked443(lastEntries, text)) {
        post('sendResult', { turnId: turnId443, ok: true,
          method: 'already-sent', detail: '网页上已有该条附件消息，未重复发送' });
        return;
      }
    }
    var files = decodeFiles300(args.files || []);
    /* 部分解码失败不许只发子集还报成功:附件少一份是静默丢 */
    if ((args.files || []).length && files.length < args.files.length) {
      daSendRelease347(sendKey347);
      post('sendResult', { turnId: turnId443, ok: false, method: 'files300',
        detail: '附件数据不完整（' + files.length + '/' +
                args.files.length + '），没发送' });
      return;
    }
    if (!files.length) {
      if (text) { doSend(text, false, sig347, true, turnId443); return; } /*347*/
      daSendRelease347(sendKey347);
      post('sendResult', { turnId: turnId443, ok: false, method: 'files300',
        detail: '附件数据没传到网页层，没发送' });
      return;
    }
    preCornerFp = ''; /* 上一轮doSend的右下角指纹不挡本轮发送钮 */
    var scope0 = dsComposerScope431();
    var base431 = { imgN: scope0 && scope0.querySelectorAll
      ? scope0.querySelectorAll('img').length : 0 };
    var baseSnap431 = messageSnapshot();
    var baseUsers431 = baseSnap431.users.length;
    var baseGen431 = baseSnap431.generating;
    var baseStop431 = !!stopButton(); /* 残留停止钮不算本轮生成证据 */
    var baseUserEntries431 = lastEntries.filter(function (e) {
      return e.msg && e.msg.role === 'user'; }).length;
    sendLog('files300-start', 'n=' + files.length + ' textLen=' + text.length);
    var how = injectFiles300(files);
    if (!how) {
      sendLog('files300-failed', 'no-input-no-composer');
      daSendRelease347(sendKey347);
      post('sendResult', { turnId: turnId443, ok: false, method: 'files300',
        detail: '网页附件入口没找到，附件没发出去（未弹文件选择）' });
      post('error', '网页附件入口没找到，附件没发出去');
      return;
    }
    sendLog('files300-injected', how);
    function verifyFiles431(left, method431) {
      var ev431 = '';
      try {
        scrapeMessages(true);
        var snap431 = messageSnapshot();
        var userEntries431 = lastEntries.filter(function (e) {
          return e.msg && e.msg.role === 'user'; });
        var lastUser431 = userEntries431[userEntries431.length - 1];
        var norm431 = function (t) {
          return String(t || '').replace(/\s+/g, ' ').trim(); };
        /* 强证据优先:新用户轮须带附件或正文含本条文字,旧轮
           重计数/残留停止钮/上一轮生成预期都不许假成功;
           生成证据须新出现停止钮且托盘已清(附件真离开输入区) */
        if (userEntries431.length > baseUserEntries431 && lastUser431 &&
            ((lastUser431.msg.attachments || []).length ||
             (text && norm431(lastUser431.msg.content)
                .indexOf(norm431(text).slice(0, 80)) >= 0)))
          ev431 = 'user-turn-appeared';
        else if (text && snap431.users.length > baseUsers431 &&
                 norm431(snap431.users[snap431.users.length - 1])
                   .indexOf(norm431(text).slice(0, 80)) >= 0)
          ev431 = 'user-message-appeared';
        else if (!baseGen431 && !baseStop431 && stopButton() &&
                 !dsTray431(files, base431).seen)
          ev431 = 'generation-started';
      } catch (e431) {}
      if (ev431) {
        dsNewRound443(); /* build443 附件发送成功=新一轮,清定稿锁存 */
        dsExpectGen336 = true; dsLastGrowAt336 = Date.now();
        dsScrollBottom337(true); dsPinLoop337(true); dsArmFinalScrape336();
        sendLog('files300-verified', method431 + ' ' + ev431);
        post('sendResult', { turnId: turnId443, ok: true, method: 'files300',
          detail: '附件已发送（' + ev431 + '）' });
        dsBlurComposer431();
        return;
      }
      if (left <= 0) {
        daSendRelease347(sendKey347);
        post('sendResult', { turnId: turnId443, ok: false, method: 'files300',
          detail: '附件点了发送但网页没出现新一轮/生成态，没确认发出' });
        post('error', '附件没确认发出，请重试');
        dsBlurComposer431();
        return;
      }
      setTimeout(function () { verifyFiles431(left - 1, method431); }, 350);
    }
    /* build431 上传确认后再发:旧版等3拍(1.8s)就发,大文件
       还在上传时点发送/报成功,附件实际没跟上。托盘预览
       出现+无上传中+发送钮可用,稳定2拍才发;15s没确认
       报失败,不把文字单独发掉丢附件。 */
    var polls = 0, stable431 = 0, lastSig431 = '', everSeen443 = false;
    var totalBytes431 = files.reduce(function (a, f) {
      return a + (f.size || 0); }, 0);
    /* 大图最短等待:预览出现不等于上传完成,按体积给上传时间
       (约1MB/s估,2s打底),期间托盘签名须稳定 */
    var minPolls431 = Math.ceil((2000 +
      Math.min(9000, totalBytes431 / 1000)) / 600);
    var go = function () {
      if (epoch443 !== (window.__daSendEpoch443 || 0)) {
        daFilesStop443(); return; /* 点停止后上传确认循环不再点发送 */
      }
      polls++;
      var tray431 = dsTray431(files, base431);
      if (tray431.seen) everSeen443 = true;
      var b = null;
      try { b = sendButton(); } catch (e) {}
      var btnReady431 = !!b && btnEnabled(b);
      if (tray431.seen && !tray431.uploading && btnReady431 &&
          tray431.sig === lastSig431) stable431++;
      else stable431 = 0;
      lastSig431 = tray431.sig;
      if (stable431 < 3 || polls < minPolls431) {
        /* 注入被网页忽略时托盘永不出现,旧版等满45s才报失败
           pending久卡;12s从未见托盘即定案失败(真上传预览
           秒级出现,大文件也先出卡再传) */
        if (polls < 75 && (everSeen443 || polls < 20)) {
          setTimeout(go, 600); return;
        }
        daSendRelease347(sendKey347);
        sendLog('files431-upload-unconfirmed',
          'seen=' + tray431.seen + ' uploading=' + tray431.uploading);
        post('sendResult', { turnId: turnId443, ok: false, method: 'files300',
          detail: '附件上传没确认完成（托盘预览没出现或仍在上传），没发送' });
        post('error', '附件上传没确认完成，没发送');
        return;
      }
      sendLog('files431-upload-confirmed', 'polls=' + polls);
      if (text) { doSend(text, false, sig347, true, turnId443); return; } /*347*/
      if (isGenerating()) {
        /* 生成中右下圆钮是停止钮,纯附件也不许点它 */
        daSendRelease347(sendKey347);
        post('sendResult', { turnId: turnId443, ok: false, method: 'files300',
          detail: '网页正在生成，附件没发送（避免误点停止）' });
        return;
      }
      var b2 = null;
      try { b2 = sendButton(); } catch (e2) {}
      if (b2 && btnEnabled(b2)) {
        clickEl(b2);
        sendLog('files300-sent', 'send-button');
        verifyFiles431(20, 'send-button');
      } else {
        var c = composer();
        if (c) {
          try { c.focus({ preventScroll: true }); } catch (e3) {}
          ['keydown', 'keypress', 'keyup'].forEach(function (t) {
            try { c.dispatchEvent(new KeyboardEvent(t,
              { key: 'Enter', code: 'Enter', keyCode: 13, which: 13,
                bubbles: true, cancelable: true })); } catch (e4) {}
          });
        }
        sendLog('files300-sent', 'enter');
        verifyFiles431(20, 'enter');
      }
    };
    setTimeout(go, 600);
  }
  function doSend(text, isRetry, sig347, gated347, turnId443) {
    turnId443 = turnId443 || '';
    if (!gated347 && !daMeaningful460(text)) {
      post('sendResult', { turnId: turnId443 || '', ok: false,
        method: 'empty460', detail: '消息是空的，没有发送' });
      return;
    }
    var epoch443 = window.__daSendEpoch443 || 0; /*347*/ try{document.dispatchEvent(new KeyboardEvent('keydown',{key:'Escape',bubbles:true}));}catch(e){} /*349 发送优先关左菜单*/
    var c = composer();
    if (!c) {
      sendLog('no-composer', 'input not found');
      post('sendResult', { turnId: turnId443, ok: false, method: 'none', detail: '网页版输入框没找到（未登录或页面改版）' });
      post('error', '网页版输入框没找到（未登录或页面改版）');
      checkLogin(); return;
    }
    var sendKey347 = '347|' +
      String(text || '').replace(/\s+/g, ' ').trim() + '|' +
      (sig347 || '') + '|' + turnId443; /* 键带turnId同文连发不互吞 */
    if (!gated347 && !daSendOnce347(sendKey347)) { /*347 发送验证不二次转发*/
      sendLog('send-dup347', 'skip');
      post('sendResult', { turnId: turnId443, ok: true, method: 'already-sent',
        detail: 'build347 同文本/附件短窗内已发送，未二次转发' });
      return;
    }
    var norm = function (t) { return (t || '').replace(/\s+/g, ' ').trim(); };
    var before = messageSnapshot();
    var beforeUsers = before.users;
    if (isRetry && norm(composerText(c)) !== norm(text)) {
      /* 防重复按顺序判:旧版全文任意同文用户条都挡重试,同文
         旧轮已答完(如连答两次A)本轮失败重试永远报已发送、
         消息丢失;现只认同文末条且其后无助手回复才不重发。
         刮取无条目时回旧口径,不冒险重发。 */
      try { scrapeMessages(true); } catch (eR443) {}
      var blocked443 = lastEntries.length
        ? dsRetryBlocked443(lastEntries, text)
        : beforeUsers.some(function (u) { return norm(u) === norm(text); });
      if (blocked443) {
        sendLog('retry-already-sent', 'user message already on page, skip resend');
        post('sendResult', { turnId: turnId443, ok: true, method: 'already-sent', detail: '网页上已有该条，未重复发送' });
        scrapeMessages(true); return;
      }
    }
    /* 本次真填字发送的序号:更新的发送覆盖输入框后,旧发送
       的框清空/生成/助手增长弱证据作废,只认其用户气泡 */
    var mySeq443 = ++dsSendSeq443;
    var baseStop443 = !!stopButton();
    var baseLatched443 = dsDoneLatched443();
    var baseTail443 = dsTailSig443(lastEntries);
    var baseEntriesLen443 = lastEntries.length;
    sendLog('start', 'retry=' + !!isRetry + ' len=' + text.length + ' composer=' + composerSel());
    var preCorner = geometricSendButton(c, true);
    preCornerFp = btnFingerprint(preCorner);
    sendLog('corner-before', describeBtn(preCorner) + ' fp=' + preCornerFp.slice(0, 60));
    var fillStrategy = 'already';
    if (norm(composerText(c)) !== norm(text)) fillStrategy = setComposerValue(c, text);
    /* 填字真落框过,后续框清空/变化才算发送证据;填字没落框时
       空框是初始态,不能误判composer-cleared假成功 */
    var fillMatched = norm(composerText(c)) === norm(text);
    sendLog('filled', 'strategy=' + fillStrategy + ' composerLen=' + composerText(c).length +
            ' match=' + (norm(composerText(c)) === norm(text)));
    var baseline = beforeUsers.length;
    var baseAssistants = before.assistants.length;
    var baseLastAssistant = baseAssistants ? norm(before.assistants[baseAssistants - 1]) : '';
    /* Multi-signal verify (any one wins): composer cleared is NOT reliable
       on contenteditable composers that remount or keep placeholder text
       (Muse sent fine yet was marked failed, 1.1.10). Also accept the user
       bubble appearing (selector or structural), generation starting
       (stop button, only if not already generating), or a new/growing
       assistant reply. */
    function verified() {
      /* build431 发送验真收紧:composer-cleared/composer-changed
         单独不再算成功(填字被吞/框重挂都假成功)。须填字真
         落框,且新用户轮原文计数增长,或(生成开始/助手增长
         且框已清空)双证据。 */
      if (!fillMatched) return '';
      var cc = composer();
      var ctext = cc ? composerText(cc).trim() : '';
      var placeholder = cc && cc.getAttribute
        ? (cc.getAttribute('placeholder') || cc.getAttribute('data-placeholder') || '') : '';
      var cleared431 = !!cc && norm(ctext) !== norm(text) &&
        (ctext === '' || (placeholder && norm(ctext) === norm(placeholder)));
      var snap = messageSnapshot();
      var exactBefore431 = beforeUsers.filter(function (u) {
        return norm(u) === norm(text); }).length;
      var exactNow431 = snap.users.filter(function (u) {
        return norm(u) === norm(text); }).length;
      if (exactNow431 > exactBefore431) return 'user-message-appeared';
      /* 短文(A/选A)子串命中旧气泡不算上屏,只认精确计数增长;
         带附件时DS用户气泡拼文件名,精确等值永不命中,新用户
         条数增长+末条包含原文(含短文)才算上屏 */
      if ((norm(text).length >= 4 || gated347) &&
          snap.users.length > baseline &&
          norm(snap.users[snap.users.length - 1]).indexOf(norm(text)) >= 0)
        return 'user-message-appeared';
      if (!cleared431) return '';
      /* 更新的发送已覆盖输入框:框清空/生成/助手增长都是那
         一条的证据,旧发送只认上面自己的用户气泡,不假成功 */
      if (mySeq443 !== dsSendSeq443) return '';
      /* build443 锁存窗内紧接着发下一条:填字真落框且框已清空
         =本轮发送已离开输入框,清锁存让后续尝试的生成守卫
         恢复真实判定,防下一级尝试把停止钮当发送钮误点;
         仍须新证据才算成功(残留停止钮在基线已记,不算新) */
      if (dsDoneLatched443()) {
        dsClearDone443(); snap = messageSnapshot();
      }
      /* 生成证据只认新出现的停止钮:旧口径snap.generating含
         上一轮增长预期(dsExpectGen/dsGrowGen)与定稿残留停止
         钮,框被吞清+任一残留即假成功、回复永不到 */
      if (!before.generating && !baseStop443 && stopButton())
        return 'generation-started';
      /* 助手证据:同文用户条之后出现助手内容/思考=本轮回复
         (顺序证据);定稿锁存窗内紧发下一条时上一轮尾部增长
         也会让助手计数/长度涨,此时只认顺序证据,不认计数 */
      if (lastEntries.length > baseEntriesLen443 &&
          dsTailSig443(lastEntries) !== baseTail443 &&
          dsAssistantAfterUser443(lastEntries, text))
        return 'assistant-after-user';
      if (baseLatched443) return '';
      if (!before.generating && snap.assistants.length > baseAssistants)
        return 'assistant-reply-appeared';
      if (!before.generating && snap.assistants.length && baseAssistants &&
          norm(snap.assistants[snap.assistants.length - 1]) !== baseLastAssistant &&
          norm(snap.assistants[snap.assistants.length - 1]).length > baseLastAssistant.length)
        return 'assistant-reply-growing';
      return '';
    }
    /* 输入框已被更新发送/草稿覆盖时不许点发送:旧版无条件点
       圆钮,把别人的文字当本条发出且本条假成功静默丢失 */
    function composerMismatch443() {
      var cc443 = composer();
      var ct443 = cc443 ? norm(composerText(cc443)) : '';
      return !!ct443 && ct443 !== norm(text);
    }
    var attempts = [
      { name: 'pointer-click', run: function () {
          if (isGenerating() || composerMismatch443()) return false; /* build431 生成中圆钮是停止 */
          var b = sendButton(); sendLog('attempt-pointer', describeBtn(b));
          if (!b) return false; pointerClick(b); return true; } },
      { name: 'native-click', run: function () {
          if (isGenerating() || composerMismatch443()) return false;
          var b = sendButton(); sendLog('attempt-click', describeBtn(b));
          if (!b) return false; b.click(); return true; } },
      { name: 'enter-key', run: function () {
          var cc = composer(); sendLog('attempt-enter', cc ? cc.tagName : 'none');
          if (!cc || composerMismatch443()) return false; enterKey(cc);
          /* build188: DS 认 keydown Enter,但合成事件 isTrusted=false
             时部分 handler 查 composition/beforeinput;补一发
             beforeinput insertParagraph 逼提交(框里仍是原文才补) */
          if (norm(composerText(cc)) === norm(text)) {
            try { cc.dispatchEvent(new InputEvent('beforeinput',
              { bubbles: true, cancelable: true, inputType: 'insertParagraph' })); } catch (e) {}
          }
          return true; } },
      { name: 'form-submit', run: function () {
          var cc = composer();
          var form = cc && cc.closest ? cc.closest('form') : null;
          sendLog('attempt-form', form ? 'form found' : 'no form');
          if (!form || composerMismatch443()) return false;
          if (form.requestSubmit) form.requestSubmit(); else form.submit();
          return true; } },
      { name: 'pointer-click-2', run: function () {
          if (isGenerating() || composerMismatch443()) return false;
          var b = sendButton(); sendLog('attempt-pointer2', describeBtn(b));
          if (!b) return false; pointerClick(b); return true; } },
      { name: 'refill-chars-click', run: function () {
          /* 字在框里发不出:逐字重填逼编辑器状态提交,再点发送;
             框里已无此文说明可能已发,不重填防重复 */
          if (isGenerating()) return false;
          var cc = composer();
          if (!cc || norm(composerText(cc)) !== norm(text)) return false;
          setComposerValue(cc, text, 'chars');
          fillMatched = norm(composerText(cc)) === norm(text);
          var b = sendButton(); sendLog('attempt-refill', describeBtn(b));
          if (!b) return false; pointerClick(b); return true; } },
      { name: 'force-selector-click', run: function () {
          /* build173 发送钮存在但disabled/aria-disabled残留时qVisible
             永远跳过它,多级尝试点的是空气。最后手段:按选择器找到
             本体,摘disabled后点本体+祖先链(React handler常挂父层) */
          if (isGenerating()) return false;
          var cc = composer();
          if (!cc || norm(composerText(cc)) !== norm(text)) return false;
          var els = qAllUnion(CFG.sendSelectors || []);
          for (var i = 0; i < els.length; i++) {
            var b = els[i];
            if (!visible(b)) continue;
            sendLog('attempt-force', describeBtn(b));
            try { b.removeAttribute('disabled'); b.disabled = false;
                  b.removeAttribute('aria-disabled'); } catch (e) {}
            pointerClick(b);
            var p = b.parentElement;
            for (var k = 0; k < 3 && p; k++) {
              try { p.click(); } catch (e) {}
              p = p.parentElement;
            }
            return true;
          }
          /* build188: 选择器全 miss 时几何兜底——composer 右下最右
             图标钮即发送钮,摘禁用类后单点本体 */
          var g = geometricSendButton(cc, true);
          if (g) {
            sendLog('attempt-force-geo', describeBtn(g));
            try { g.removeAttribute('disabled'); g.disabled = false;
                  g.removeAttribute('aria-disabled');
                  if (g.classList) {
                    var rm = [];
                    for (var ci = 0; ci < g.classList.length; ci++)
                      if (/disabled/i.test(g.classList[ci])) rm.push(g.classList[ci]);
                    rm.forEach(function (cn) { g.classList.remove(cn); });
                  } } catch (e) {}
            pointerClick(g);
            return true;
          }
          return false; } }
    ];
    function sendEvidence() {
      try {
        var cc = composer();
        var corner = geometricSendButton(cc, true);
        var sb = sendButton();
        return '定位证据:输入框=' + (cc ? cc.tagName + ' placeholder=' +
          ((cc.getAttribute && cc.getAttribute('placeholder')) || '') +
          ' 框内字数=' + composerText(cc).length + ' 与发送文一致=' +
          (norm(composerText(cc)) === norm(text)) : '没找到') +
          ' 发送钮=' + describeBtn(sb) + ' 右下角钮=' + describeBtn(corner) +
          ' 填字策略=' + fillStrategy;
      } catch (e) { return '定位证据:取证异常 ' + (e && e.message); }
    }
    var finished443 = false;
    function finish(ok, method, detail) {
      if (finished443) return; finished443 = true; /* 回执只发一次,停止/迟到验证不双报 */
      if (ok) { /* build336 发送成功置生成预期,增长续期/稳定终刮 */
        dsNewRound443(); /* build443 发送成功=新一轮,清定稿锁存 */
        dsExpectGen336 = true; dsLastGrowAt336 = Date.now();
        dsPinLogged337 = false; /* build337 本轮首次自动滚底打一条diag证据 */
        dsScrollBottom337(true); dsPinLoop337(true);
        dsArmFinalScrape336();
      }
      /* 明确失败释放幂等键:否则3s内原生重试被误报already-sent
         成功,消息实际没发出去 */
      if (!ok) { daSendRelease347(sendKey347); detail = detail + '。' + sendEvidence(); }
      dsBlurComposer431(); /* build431 桥控聚焦用完即还 */
      sendLog(ok ? 'verified' : 'failed', 'method=' + method + ' ' + detail);
      post('sendResult', { turnId: turnId443, ok: ok, method: method, detail: detail });
      setTimeout(function () { scrapeMessages(true); }, 500);
    }
    /* Attempts exhausted is not yet failure: slow sites clear the composer
       / paint the bubble seconds later. Poll the multi-signal verify and
       keep scraping to native for ~8s before declaring failure -- a reply
       already on the page must never be marked 发送失败. */
    function pollVerify(left) {
      var v = verified();
      sendLog('poll-verify', 'left=' + left + ' result=' + (v || 'not-yet'));
      if (v) { finish(true, 'poll', v); return; }
      if (epoch443 !== (window.__daSendEpoch443 || 0)) {
        finish(false, 'stopped443', '已停止，发送未完成'); return;
      }
      scrapeMessages(true);
      if (left <= 0) { scrapeMessages(true); var v460 = verified(); if (v460) { finish(true, 'timeout-scrape460', v460); return; } finish(false, 'all', '多级发送均未生效（按钮/Enter/表单都试过，轮询无回复）'); return; }
      setTimeout(function () { pollVerify(left - 1); }, 700);
    }
    function runAttempt(idx, genWaits431) {
      /* 先验真再查停止:已上屏/已生成时点停止是停生成,不是
         发送失败;旧序报stopped失败,原生重试会重复发送 */
      var v = verified();
      if (v && idx > 0) { finish(true, attempts[idx - 1].name, v); return; }
      if (epoch443 !== (window.__daSendEpoch443 || 0)) {
        finish(false, 'stopped443', '已停止，发送未完成'); return;
      }
      if (idx >= attempts.length) { pollVerify(18); return; }
      /* 带附件发送:上传完成/页面重渲染会把已填文字清掉
         (截图:图挂托盘、文字不在框)。每级尝试前框里不是
         原文就重填,绝不空框点发送把图单独发掉或堵在gen-wait */
      if (gated347 && text) {
        var cc431 = composer();
        /* 只在框空时重填:框里是更新发送/草稿的文字时覆写
           会把别人的文字吞掉再把本条冒充发出 */
        if (cc431 && !norm(composerText(cc431))) {
          var strat431 = setComposerValue(cc431, text,
            idx % 2 ? 'native' : 'chars');
          fillMatched = norm(composerText(cc431)) === norm(text);
          sendLog('refill-gated431', 'idx=' + idx + ' strategy=' +
            strat431 + ' match=' + fillMatched);
        }
      }
      /* build431 生成中重试会点到停止钮取消生成:每级尝试前
         查生成态,生成中只等不点(上一轮生成/刚发出未验到
         都等),等满约32s才走轮询定案。 */
      if (isGenerating()) {
        if ((genWaits431 || 0) < 40) {
          sendLog('gen-wait431', 'idx=' + idx + ' waits=' + (genWaits431 || 0));
          setTimeout(function () {
            runAttempt(idx, (genWaits431 || 0) + 1); }, 800);
          return;
        }
        pollVerify(18); return;
      }
      var did = false;
      try { did = attempts[idx].run(); } catch (e) { sendLog('attempt-error', attempts[idx].name + ' ' + (e && e.message)); }
      setTimeout(function () {
        var v2 = verified();
        sendLog('verify', 'after=' + attempts[idx].name + ' did=' + did + ' result=' + (v2 || 'not-yet') +
                ' composerLen=' + composerText(composer()).length);
        if (v2) finish(true, attempts[idx].name, v2);
        else runAttempt(idx + 1);
      }, 800);
    }
    /* Wait for a real send button (selector match, or corner button that
       changed from the pre-fill mic) to become enabled. If it never
       appears, the fill likely never reached page state: escalate the
       fill strategy (exec -> chars -> native) and wait again, instead
       of clicking the mic. Attempts still run at the end (Enter/form)
       with pointer stages skipping a suspect mic via sendButton(). */
    var fillStages = ['paste', 'chars', 'native'], loggedFound = false;
    (function waitStage(stage, waited) {
      /* 被更新发送覆盖/已点停止:不许再升级填字覆写输入框
         (旧版无此守卫,旧发送的paste/chars/native会把新
         发送文字盖掉再点发送,新消息静默丢失);转轮询只认
         本条用户气泡强证据定案,回执不悬空 */
      if (mySeq443 !== dsSendSeq443 ||
          epoch443 !== (window.__daSendEpoch443 || 0)) {
        pollVerify(18); return;
      }
      var b = sendButton();
      if (b && !loggedFound) { loggedFound = true; sendLog('button-found', describeBtn(b)); }
      if (b && btnEnabled(b)) {
        sendLog('button-enabled', 'stage=' + stage + ' waitedMs=' + waited + ' ' + describeBtn(b));
        runAttempt(0); return;
      }
      var limit = stage < fillStages.length ? 1500 : 2000;
      if (waited >= limit) {
        if (stage < fillStages.length) {
          var corner = geometricSendButton(composer(), true);
          sendLog('mic-suspect', 'stage=' + stage + ' corner=' + describeBtn(corner) +
                  ' unchanged=' + (btnFingerprint(corner) === preCornerFp));
          var cc = composer();
          var strat = cc ? setComposerValue(cc, text, fillStages[stage]) : 'none';
          if (cc && norm(composerText(cc)) === norm(text)) fillMatched = true;
          sendLog('fill-escalate', 'strategy=' + strat + ' composerLen=' +
                  (cc ? composerText(cc).length : -1));
          waitStage(stage + 1, 0); return;
        }
        sendLog('button-wait-timeout', describeBtn(b) + ' waitedMs=' + waited);
        runAttempt(0); return;
      }
      setTimeout(function () { waitStage(stage, waited + 150); }, 150);
    })(0, 0);
  }
  /* build336 右下圆钮停止态:生成中同位圆钮由禁用箭头变启用停止钮,
     输入框已清空;闲置空框该钮禁用(ds-icon-button--disabled),
     打字待发框非空,两态都不误判。附件暂存待发时空框发送钮也
     启用,输入区有预览图时不判停止。 */
  function dsCornerStop336() {
    try {
      var c = composer();
      if (!c) return null;
      var b = geometricSendButton(c, true);
      if (!b) return null;
      var sig443 = dsSvgSig443(b);
      if (composerText(c).trim()) {
        /* 框里有草稿/待发文字时旧版恒不判停止:生成停顿期
           增长预期过期后gen假0,填字点发送正中停止钮、上一轮
           被取消。靠已学习的停止svg签名认:与停止签名同且与
           闲置发送签名不同才判停止;签名未学/两态同图不判,
           保持旧口径不误杀真发送。 */
        if (sig443 && btnEnabled(b) && sig443 === dsStopSvg443 &&
            sig443 !== dsIdleSvg443)
          return b;
        /* 不许在框里有字时学闲置签名:DS深度思考/智能搜索停顿
           超增长窗后expect/grow已过期但仍在生成,此时圆钮是
           停止钮,学成idle会永久毒化签名(之后真发送被判停止
           堵gen-wait,或停止再也认不出点中取消)。闲置签名只
           认下方空框禁用态,那是DS确定信号。 */
        return null;
      }
      if (!btnEnabled(b)) {
        if (sig443) dsIdleSvg443 = sig443; /* 空框禁用=闲置发送箭头 */
        return null;
      }
      /* 附件托盘在输入框祖先层(截图实证:只爬2层查不到预览图,
         空框+附件发送钮被误判停止钮,gen假1、发送尝试被
         gen-wait堵32s)。用与托盘确认同一输入区范围查。 */
      var scope = dsComposerScope431();
      if (scope && scope.querySelector &&
          scope.querySelector('img, [class*="file-card"], [class*="attachment"], [class*="upload-preview"], [class*="file-preview"], [class*="file-item"]'))
        return null;
      /* 学习停止签名须可信:本桥预期生成中,或与已知闲置签名
         不同;否则可能是托盘漏检的附件发送箭头,学错会把
         后续真发送误判停止堵gen-wait */
      if (sig443 && (dsExpectGen336 || dsGrowGen337 ||
          (dsIdleSvg443 && sig443 !== dsIdleSvg443)))
        dsStopSvg443 = sig443;
      return b;
    } catch (e) { return null; }
  }
  function stopButton() {
    var now337 = Date.now();
    if (now337 - dsStopCache337.at < 120) return dsStopCache337.val;
    var v337 = qVisible(CFG.stopSelectors) || findByText(CFG.stopWords) ||
               dsCornerStop336();
    dsStopCache337 = { at: now337, val: v337 };
    return v337;
  }
  function isGenerating() {
    /* build443 定稿锁存窗内残留停止钮/圆钮启用态/生成预期
       一律不许把已done轮次拉回gen=1(逃逸见dsNewRound443与
       scrapeMessages实质增长判定);心跳/钉底环随之停,不再
       定稿后无谓重刮 */
    if (dsDoneLatched443()) return false;
    if (stopButton()) return true;
    return (dsExpectGen336 || dsGrowGen337) &&
           Date.now() - dsLastGrowAt336 < 2700;
  }
  /* build337 围栏必须行首原生segmentsFor才认代码块:流式原始markdown
     文本(如下:```python)补换行;未闭合围栏不合成闭合,原生已按
     流式代码段渲染。 */
  function normalizeFences337(t) {
    return String(t || '').replace(/([^\n`])(`{3,})/g, '$1\n$2');
  }
  /* build337 子树文本长封顶估算:不走innerText(强制布局)不拼大串,
     stripJunk/searchInfoOf对每个div调txt()是O(n^2)布局,长思考+
     长代码生成期每50ms一轮=闪退。超封顶直接跳过短文本判定。 */
  function cappedTextLen337(el, cap) {
    var total = 0, stack = [el];
    while (stack.length) {
      var n = stack.pop();
      if (!n) continue;
      if (n.nodeType === 3) {
        total += (n.nodeValue || '').length;
        if (total > cap) return total;
        continue;
      }
      var kids = n.childNodes || [];
      for (var i = kids.length - 1; i >= 0; i--) stack.push(kids[i]);
    }
    return total;
  }

  /* Cloud-PC takeover (Doubao): a large cloud screen/canvas/iframe means
     the page is a remote desktop -- canvas/cross-origin iframe cannot be
     scraped, so native must say so and show the web layer, never fake a
     native transcript. CFG.cloudSelectors opts in; size gate avoids
     matching small badges/buttons. */
  function cloudMode() {
    if (!CFG.cloudSelectors || !CFG.cloudSelectors.length) return false;
    var els = qAllUnion(CFG.cloudSelectors);
    for (var i = 0; i < els.length; i++) {
      var r = els[i].getBoundingClientRect ? els[i].getBoundingClientRect()
                                           : { width: 0, height: 0 };
      if (r.width > 200 && r.height > 150) return true;
    }
    return false;
  }
  function checkCloud() {
    var c = cloudMode();
    if (c !== lastCloud) { lastCloud = c; post('cloud', { on: c }); }
    return c;
  }
  /* Sidebar mirror: every clickable short row in the page sidebar, keyed
     back to its element for clickSide. Left-side features must not be
     dropped just because native has no dedicated button for them
     (Doubao 左侧功能一个不少). CFG.sideSelectors opts in. */
  function sideRoot() {
    var cache346 = window.__daSideRoot346;
    if (cache346 && cache346.el && document.contains(cache346.el) &&
        Date.now() - cache346.at < 2000) return cache346.el;
    var best = null, bestN = -1;
    qAllUnion(CFG.sideSelectors || []).forEach(function (el) {
      var n = el.querySelectorAll ? el.querySelectorAll('*').length : 0;
      if (n > bestN) { bestN = n; best = el; }
    });
    window.__daSideRoot346 = { el: best, at: Date.now() };
    return best;
  }
  function scrapeSideItems(force) {
    if (!CFG.sideSelectors || !CFG.sideSelectors.length) return [];
    var root = sideRoot();
    var out = [], seenKind = {};
    sideIndex = {};
    if (root && root.querySelectorAll) {
      var noise = CFG.sideNoiseWords || [];
      var nodes = root.querySelectorAll('a, button, [role="button"], [tabindex], [class*="item"], [class*="tab"]');
      for (var i = 0; i < nodes.length; i++) {
        var el = nodes[i];
        if (el.querySelector && el.querySelector('a, button') &&
            !/item|tab/.test(String(el.className || ''))) continue;
        var labelEl = el.querySelector
          ? el.querySelector('[class*="title"], [class*="name"], [data-testid*="title"]') : null;
        var label = txt(labelEl || el).replace(/\n+/g, ' ').trim().slice(0, 40);
        label = label.split(/[⌘⇧⌥⌃]/)[0].trim(); /* 快捷键后缀不进标签 */
        if (!label && el.getAttribute)
          label = String(el.getAttribute('aria-label') ||
                         el.getAttribute('title') || '').trim().slice(0, 40);
        if (!label || label.length > 30) continue;
        if (noise.indexOf(label) >= 0) continue;
        var kind346 = daSideKind346(label, el); /* build346 白名单四类(+豆包云电脑内部) */
        if (!kind346) continue;
        var href0 = (el.getAttribute && el.getAttribute('href')) || '';
        if (/\/(c|chat|app)\//.test(href0) && kind346 !== 'history') continue;
        if (el.getAttribute && el.getAttribute('target') === '_blank' &&
            kind346 !== 'cloud') continue;
        var r346 = el.getBoundingClientRect ? el.getBoundingClientRect() : null;
        var vis346 = !!(r346 && r346.width >= 8 && r346.height >= 8);
        var key = 's' + hash(label);
        if (seenKind[kind346]) {
          /* 同类只留一条:先收的隐藏副本被后来的可见入口替换 */
          if (seenKind[kind346].vis || !vis346) continue;
          delete sideIndex[out[seenKind[kind346].idx].key];
          out[seenKind[kind346].idx] = { key: key, label: label, kind: kind346 };
          sideIndex[key] = el;
          seenKind[kind346].vis = true;
          continue;
        }
        seenKind[kind346] = { idx: out.length, vis: vis346 };
        sideIndex[key] = el;
        out.push({ key: key, label: label, kind: kind346 });
        if ((out.length >= 5 || (out.length >= 4 && CFG.name !== '豆包')) &&
            Object.keys(seenKind).every(function (k) {
              return seenKind[k].vis; })) break; /* 四类齐且可见,停扫 */
      }
    }
    var h = hash(JSON.stringify(out));
    if (force || h !== lastSideHash) { lastSideHash = h; post('sideItems', out); }
    return out;
  }
  /* build422 历史时间分组:侧栏分组头(今天/昨天/过去7天…)在会话行
     之前出现,取行前最近的分组头原文随会话上报,网页层按组渲染;
     刮不到分组头回空,网页层不编造时间。800ms缓存防逐行全扫。 */
  var daGroupCache422 = null, daGroupAt422 = 0;
  function daGroup422(el) {
    try {
      if (!el || !document.body) return '';
      var now = Date.now();
      if (!daGroupCache422 || now - daGroupAt422 > 800) {
        daGroupAt422 = now; daGroupCache422 = [];
        var words422 = { '今天':1,'昨天':1,'过去7天':1,'过去 7 天':1,
          '过去30天':1,'过去 30 天':1,'更早':1,'本周':1,'本月':1,
          'Today':1,'Yesterday':1,'Previous 7 days':1,'Previous 30 days':1,
          'Last 7 days':1,'Last 30 days':1,'Earlier':1,'This week':1,
          'This month':1 };
        var roots422 = document.querySelectorAll('nav, aside');
        var scopes422 = roots422.length ? roots422 : [document.body];
        for (var si = 0; si < scopes422.length; si++) {
          var nodes422 = scopes422[si].querySelectorAll(
            'div, span, p, h2, h3, h4, li');
          for (var ni = 0; ni < nodes422.length && ni < 4000; ni++) {
            var nd = nodes422[ni];
            if (nd.querySelector && nd.querySelector('a[href]')) continue;
            var tx = (nd.innerText || nd.textContent || '').trim()
              .replace(/[:：]$/, '');
            if (!words422[tx]) continue;
            if (!nd.getClientRects || !nd.getClientRects().length) continue;
            daGroupCache422.push({ el: nd, group: tx });
          }
        }
      }
      var best = '';
      for (var gi = 0; gi < daGroupCache422.length; gi++) {
        var h = daGroupCache422[gi];
        if (h.el === el || (h.el.contains && h.el.contains(el))) continue;
        if (el.compareDocumentPosition &&
            (el.compareDocumentPosition(h.el) & 2)) best = h.group;
      }
      return best;
    } catch (e422) { return ''; }
  }
  function scrapeConversations(force) {
    var found = qAll(CFG.convSelectors);
    var seen = {}, list = [];
    for (var i = 0; i < found.els.length; i++) {
      var el = found.els[i];
      var a = el.tagName === 'A' ? el : el.querySelector('a[href]');
      var href = a ? (a.getAttribute('href') || '') : (el.getAttribute('data-id') || '');
      var title = txt(el).split('\n')[0].trim().slice(0, 90);
      /* 真实会话标题恰为新对话/DeepSeek时不跳过,只跳非会话入口 */
      if (!title || (CFG.convSkip.indexOf(title) >= 0 &&
                     href.indexOf('/a/chat/s/') < 0)) continue;
      var id = href || ('idx_' + i + '_' + title);
      if (seen[id]) continue;
      seen[id] = 1;
      var cls = (el.className || '') + ' ' + (a ? a.className || '' : '');
      list.push({ id: id, title: title, group: daGroup422(el), active: /active|selected|current/.test(cls) || daPathHasSeg347(location.pathname, id) && id.length > 8 /*347 路径段相等*/ });
    }
    var h = hash(JSON.stringify(list));
    if (force || h !== lastConvHash) { lastConvHash = h; post('conversations', list); }
    return list;
  }

  /* build337 思考刮全:旧版q()只取第一个命中选择器的第一个元素,
     折叠头/空副本排前面就刮空;且toMarkdown跳display:none,
     折叠态思考整段丢。改:全部思考元素并集去嵌套,keepHidden提取
     (折叠/展开两种DOM都刮),头行(已思考用时/深度思考中)剥离,
     多块互含去重,超长保尾(最新思考)防巨型消息。 */
  function cleanThink337(t) {
    t = String(t || '').trim();
    for (var i = 0; i < 3; i++) {
      /* 裸头词必须有分隔(换行/双空格/结尾),防思考正文以
         「深度思考是…」「思考过程如下」开头被剥掉头词;
         带括号/用时/省略号的完整头行可与正文无缝相连 */
      var m = t.match(/^(?:已思考(?:（[^）]{0,24}）|\([^)]{0,24}\)|用时[^\n]{0,16})|深度思考中[…\.]+|思考中[…\.]+|正在思考[…\.]+)(?:\n+|\s{2,}|(?=[^\s])|$)/i) ||
              t.match(/^(?:已思考|深度思考|思考过程|思考已完成|Thinking(?:\s+for[^\n]{0,24})?|Thought(?:\s+for[^\n]{0,24})?)(?:\n+|\s{2,}|$)/i);
      if (!m) break;
      var rest = t.slice(m[0].length).trim();
      if (!rest) return '';
      t = rest;
    }
    return t;
  }
  /* build433 轮次隔离(真机build432:发「写一个五子棋」新气泡思考
     正确、正文却是上一轮「你好！很高兴见到你…」原文):新轮思考期
     正文节点未出现,thinkingNear337向祖先扩围时「多组/多正文」守卫
     都不触发(新组/新正文还不存在),新思考被挂到上一轮助手条,
     该条随之变脏被原生当新回复渲染=思考+旧正文同泡。修:思考/
     代码节点与本条正文之间隔着用户节点即属另一轮,一律不挂;
     组内多正文取最新一轮;末条正文与上一轮逐字相同且思考在
     流式变化时正文置空(见scrapeMessages build433守卫)。 */
  var dsUserNodes433 = { at: 0, els: [] };
  var dsThinkSig433 = { sig: '', at: 0 }; /* build433 末条思考流式变化时刻 */
  /* build433 条数抖动迟滞(日志:消息数1<->2交替):虚拟列表窗口/
     思考节点时挂时卸/entryOf全空丢条,使思考-only末条或旧条在
     相邻刮取轮次间消失又回来;原生计数口径(空正文+空思考不计
     条、latest回退上一轮)再把抖动放大成turnNew/thinkNew翻转,
     界面闪烁且增量被当已推送吞掉。修:与上一轮已接受列表比对
     身份,缺失条先保持原位补回(条数/下标/messageId不变),生成
     证据在时最长保持45s,闲置须连续缺失>=6轮且>=3s才接受删除
     (真删除/切会话靠cid变化与新用户条立即放行,不复活旧条);
     末条思考/正文截断帧回退(新文是旧文子串)生成期取长不取短,
     思考单调不回退。保持到期无新mutation时定时补刮一轮收尾。 */
  var dsStab433 = { cid: '', prev: [], prevUserN: 0,
                    missSince: 0, missRounds: 0, timer: null };
  var dsGuardLatch433 = null; /* build433 旧正文隔离锁存,见终守卫 */
  /* build433 性能:mutation版本号+稳定轮次自适应节流。旧版每
     50ms mutation尾随全刮一轮(组/块双路+逐条entryOf),DOM没变
     的重复调用(diagnostic/钉底环)也全刮;现无mutation且gen
     未翻转直接回缓存,流式有增量保持50ms刮+150ms post合并
     (感知<=200ms),生成期稳定轮次退到120ms,闲置稳定退到
     300ms,首个新mutation最迟300ms+post即时,不拖流式首字 */
  var dsPerf433 = { mutVer: 0, scrapedVer: -1, stableRounds: 0,
                    lastHash: '', lastCount: 0, lastDiag: '',
                    lastGen: false, lastScrapeAt: 0, cid: '' };
  function dsSampleHash433(s) {
    s = String(s || '');
    if (s.length <= 1024) return hash(s);
    return hash(s.slice(0, 256) + s.slice(-256)) + ':' + s.length;
  }
  function dsCloneMsg433(m) {
    var c = {}, k;
    for (k in m) if (k !== 'messageId') c[k] = m[k];
    c.attachments = (m.attachments || []).slice();
    c.sources = (m.sources || []).slice();
    return c;
  }
  function dsEntryKey433(m) {
    var body = String(m.content || '').replace(/\s+/g, '');
    var att = (m.attachments || []).map(function (a) {
      return a.kind + '/' + (a.name || '') + '/' +
             String(a.url || a.cover || a.link || '').length;
    }).join(',');
    /* 带正文助手条身份只认正文+附件:思考流式增长不算条消失;
       思考-only条认思考(末条增长另有豁免);用户条认正文+附件 */
    var sig = body ? hash(body) + '|' + att
      : (m.role === 'assistant'
          ? 'think:' + hash(String(m.thinking || '')) + '|' + att
          : 'empty:' + att);
    return m.role + '|' + sig;
  }
  function dsStabilize433(entries, genEvidence, now, diagParts) {
    var cid = location.pathname;
    var st = dsStab433;
    if (st.cid !== cid) {
      /* 新对话首发 /->/a/chat/s/id 不是切会话,保留保持态 */
      var firstSend433 = st.cid.length <= 1 &&
        cid.indexOf('/a/chat/s/') === 0;
      if (!firstSend433) {
        st.prev = []; st.prevUserN = 0;
        st.missSince = 0; st.missRounds = 0;
        dsGuardLatch433 = null;
      }
      st.cid = cid;
    }
    var userN = 0, asstN = 0;
    entries.forEach(function (e) {
      if (e.msg.role === 'user') userN++; else asstN++;
    });
    if (!entries.length && cid.indexOf('/a/chat/s/') !== 0) {
      st.prev = []; st.prevUserN = 0; /* 空会话不保持旧条 */
      st.missSince = 0; st.missRounds = 0;
      return entries;
    }
    if (st.prev.length && userN > st.prevUserN) {
      /* 新用户轮次:上一轮快照作废,旧思考不许补到新用户之后 */
      st.prev = []; st.missSince = 0; st.missRounds = 0;
      dsGuardLatch433 = null;
    }
    if (st.prev.length) {
      var curKeys = {};
      entries.forEach(function (e) {
        var k = dsEntryKey433(e.msg);
        curKeys[k] = (curKeys[k] || 0) + 1;
      });
      var prevAsstN = 0;
      st.prev.forEach(function (m) { if (m.role !== 'user') prevAsstN++; });
      var missing = [];
      st.prev.forEach(function (m, i) {
        var k = dsEntryKey433(m);
        if (curKeys[k] > 0) { curKeys[k]--; return; }
        missing.push({ msg: m, at: i });
      });
      /* 末条助手仍在只是内容增长/被新正文接管:旧快照不是消失 */
      var prevLast = st.prev[st.prev.length - 1];
      var curLast = entries[entries.length - 1];
      if (prevLast && prevLast.role !== 'user' && curLast &&
          curLast.msg.role !== 'user')
        missing = missing.filter(function (x) {
          return x.at !== st.prev.length - 1;
        });
      /* 助手条数没掉时思考-only旧快照已被正文条接管,不补回 */
      if (asstN >= prevAsstN)
        missing = missing.filter(function (x) {
          return !(x.msg.role !== 'user' &&
                   !String(x.msg.content || '').trim());
        });
      if (missing.length && missing.length <= 3) {
        if (!st.missSince) { st.missSince = now; st.missRounds = 1; }
        else st.missRounds++;
        var heldMs = now - st.missSince;
        var acceptDrop = genEvidence ? heldMs >= 45000
          : (st.missRounds >= 6 && heldMs >= 3000);
        if (!acceptDrop) {
          var out = entries.slice();
          missing.forEach(function (x) {
            var at = Math.min(x.at, out.length);
            var nb = out[at] || out[out.length - 1];
            out.splice(at, 0, { el: nb ? nb.el : null,
                                blk: nb ? nb.blk : null,
                                msg: dsCloneMsg433(x.msg) });
          });
          entries = out;
          if (diagParts) diagParts.push('build433条数保持' + missing.length);
          if (!st.timer && typeof setTimeout === 'function') {
            st.timer = setTimeout(function () {
              st.timer = null;
              try { scrapeMessages(true); } catch (eT433) {}
            }, genEvidence ? 46000 : 3200);
          }
        } else {
          st.missSince = 0; st.missRounds = 0;
          if (st.timer && typeof clearTimeout === 'function') {
            clearTimeout(st.timer); st.timer = null;
          }
          if (diagParts) diagParts.push('build433条数下降接受');
        }
      } else {
        st.missSince = 0; st.missRounds = 0;
        if (st.timer && typeof clearTimeout === 'function') {
          clearTimeout(st.timer); st.timer = null;
        }
      }
    }
    /* 末条单调保持:截断帧让思考/正文变短(新文为旧文子串)时
       生成期取上一轮长文,不让已上屏增量回退闪烁;思考被刮空
       而正文未出时补回上一轮思考,思考-only条身份稳定 */
    var lastE = entries[entries.length - 1];
    var prevTail = st.prev[st.prev.length - 1];
    if (genEvidence && lastE && prevTail &&
        lastE.msg.role !== 'user' && prevTail.role !== 'user' &&
        userN === st.prevUserN) {
      var ct = String(lastE.msg.thinking || '');
      var pt = String(prevTail.thinking || '');
      if (pt && ct !== pt && (!ct || pt.indexOf(ct) >= 0) &&
          !String(lastE.msg.content || '').trim()) {
        lastE.msg.thinking = pt;
        if (diagParts) diagParts.push('build433思考保持');
      } else if (pt && ct && ct.length < pt.length &&
                 pt.indexOf(ct) >= 0) {
        lastE.msg.thinking = pt;
        if (diagParts) diagParts.push('build433思考保持');
      }
      var cb = String(lastE.msg.content || '');
      var pb = String(prevTail.content || '');
      if (cb.length >= 20 && pb.length > cb.length &&
          pb.indexOf(cb) === 0) {
        lastE.msg.content = pb;
        if (diagParts) diagParts.push('build433正文截断保持');
      }
    }
    st.prev = entries.map(function (e) { return dsCloneMsg433(e.msg); });
    st.prevUserN = entries.filter(function (e) {
      return e.msg.role === 'user';
    }).length;
    return entries;
  }
  function dsAfter433(a, b) { /* a在DOM序位于b之后 */
    if (!a || !b || a === b || !a.compareDocumentPosition) return false;
    try { return !!(a.compareDocumentPosition(b) & 2); } catch (e) { return false; }
  }
  function dsUserBetween433(x, y) {
    if (!x || !y || x === y) return false;
    var now433 = Date.now();
    if (now433 - dsUserNodes433.at > 120) {
      dsUserNodes433 = { at: now433,
        els: pruneNested(qAllUnion(CFG.userSelectors || [])) };
    }
    return dsUserNodes433.els.some(function (u) {
      if (u === x || u === y) return false;
      if (u.contains && (u.contains(x) || u.contains(y))) return false;
      return (dsAfter433(u, x) && dsAfter433(y, u)) ||
             (dsAfter433(u, y) && dsAfter433(x, u));
    });
  }
  function thinkingOf(aiEl, refEl433) {
    if (!aiEl) return '';
    var els = matchesAny(aiEl, CFG.thinkingSelectors)
      ? [aiEl] : outermost(qAllUnion(CFG.thinkingSelectors, aiEl));
    if (refEl433) els = els.filter(function (te) {
      return !dsUserBetween433(refEl433, te); /* build433 不跨用户轮次挂思考 */
    });
    var parts = [];
    domSort(els).forEach(function (el) {
      var t = cleanThink337(toMarkdown(el, true));
      if (!t) return;
      for (var i = 0; i < parts.length; i++) {
        if (parts[i].indexOf(t) >= 0) return;
        if (t.indexOf(parts[i]) >= 0) { parts[i] = t; return; }
      }
      parts.push(t);
    });
    var out = normalizeFences337(parts.join('\n\n'));
    if (out.length > 100000) out = '…\n' + out.slice(-100000);
    return out;
  }
  /* build337 思考常是正文的兄弟节点,blockAncestor爬不到组容器时
     blk=正文本体,thinkingOf(blk)恒空。向祖先扩围找思考,但不跨
     多组/多正文(防串上一轮),思考元素自带组祖先时须含本条正文。 */
  function thinkingNear337(el, blk) {
    var t = thinkingOf(blk, el); /* build433 blk跨轮时只取本轮思考 */
    if (t) return t;
    var n = blk && blk.parentElement ? blk.parentElement
          : (el ? el.parentElement : null);
    for (var up = 0; up < 10 && n && n !== document.body; up++) {
      /* 同组嵌套命中(ds-message+内层哈希组)只算一组,原始计数
         >1会误判跨轮直接放弃找兄弟思考 */
      if (innermost(qAllUnion(CFG.groupSelectors, n)).length > 1) break;
      if (n.querySelectorAll &&
          n.querySelectorAll('.ds-assistant-message-main-content').length > 1)
        break;
      var els = outermost(qAllUnion(CFG.thinkingSelectors, n))
        .filter(function (te) {
          if (dsUserBetween433(el, te)) return false; /* build433 隔用户节点=下一轮思考,不挂本条 */
          var g = te;
          for (var d = 0; d < 8 && g; d++) {
            if (matchesAny(g, CFG.groupSelectors))
              return !el || g.contains(el) || g === blk;
            g = g.parentElement;
          }
          return true;
        });
      var parts = [];
      domSort(els).forEach(function (te) {
        var tt = cleanThink337(toMarkdown(te, true));
        if (tt && !parts.some(function (x) { return x.indexOf(tt) >= 0; }))
          parts.push(tt);
      });
      if (parts.length) return normalizeFences337(parts.join('\n\n'));
      n = n.parentElement;
    }
    return '';
  }
  /* build337 思考头已出现但正文未流出:生成期给占位思考,原生先出
     思考区气泡边想边显;非生成期不造占位防历史污染。 */
  function thinkHeaderActive337(scope) {
    if (!scope || !scope.querySelectorAll) return false;
    var els = qAllUnion(CFG.thinkingSelectors, scope);
    for (var i = 0; i < els.length; i++) {
      var first = String(els[i].textContent || '').trim().split('\n')[0];
      if (/^(深度思考中|思考中|正在思考|Thinking)/i.test(first)) return true;
    }
    return false;
  }
  /* Search status ("搜索到 4 个网页") is citation info, not body text. */
  function searchInfoOf(aiEl) {
    try {
      var els = aiEl.querySelectorAll('div, span, p, a, button');
      for (var i = 0; i < els.length; i++) {
        if (cappedTextLen337(els[i], 40) > 40) continue;
        var t = txt(els[i]);
        if (t.length > 40) continue;
        var m = t.match(/搜索到\s*(\d+)\s*个网页/) || t.match(/^(\d+)\s*个网页$/) ||
                t.match(/Found\s+(\d+)\s+(?:web\s*)?(?:pages|results|sources)/i);
        if (m) return '搜索到 ' + m[1] + ' 个网页';
      }
    } catch (e) {}
    return '';
  }
  /* 网页长按菜单/浮层(chrome)排除:截图实锤 Muse 网页长按菜单
     「今天12:18 👍❤️😂😮😢🙏+ 回复 复制」被刮成原生气泡「回复」
     ——菜单不是消息。两层:①浮层祖先整树排除(role=menu/dialog/
     tooltip、aria-modal、class/testid/id 含 menu/popover/dropdown/
     context-menu/overlay/modal/toast/reaction 等,或 fixed+高
     z-index 小浮层);②文本兜底:整条只由菜单词/表情反应/时间戳
     拼合=chrome(哈希类名无语义标记时靠这层)。只认整条拼合,
     真消息长文含这些词不受影响;单菜单词只在助手侧丢,用户
     真发「回复」保留。 */
  var MENU_CHROME_WORDS = ['回复', '引用', '复制', '转发', '删除', '撤回',
    '多选', '收藏', '置顶', '举报', '翻译', '朗读', '分享', '编辑',
    '重新生成', '点赞', '点踩', '赞', '踩', '好评', '差评', '更多',
    '思考已完成', 'Reply', 'Quote', 'Copy', 'Forward', 'Delete',
    'Recall', 'Pin', 'Report', 'Translate', 'Read aloud', 'Share',
    'Edit', 'Regenerate', 'More'];
  function inMenuOverlay(el, semanticOnly) {
    var n = el, depth = 0;
    while (n && n !== document.body && depth < 12) {
      var role = (n.getAttribute && n.getAttribute('role')) || '';
      if (/^(menu|menuitem|menubar|listbox|dialog|alertdialog|tooltip)$/i
            .test(role)) return true;
      if (n.getAttribute && n.getAttribute('aria-modal') === 'true')
        return true;
      var cls = (n.className && n.className.baseVal !== undefined)
        ? n.className.baseVal : (n.className || '');
      var hint = String(cls) + ' ' +
        ((n.getAttribute && n.getAttribute('data-testid')) || '') +
        ' ' + (n.id || '');
      if (/(context-?menu|menu-?item|menubar|popover|dropdown|drop-down|action-?sheet|emoji-?picker|reaction|long-?press|press-?menu|tooltip|toast|(^|[\s_-])(menu|overlay|modal|popup)([\s_-]|$))/i
            .test(hint)) return true;
      /* fixed+高z小浮层(哈希类名菜单):子树文本短才算浮层,含
         输入框的整页 shell 不算;克隆节点不在文档内传
         semanticOnly 跳过这层 */
      if (!semanticOnly) {
        try {
          var cs = daStyle346(n);
          if (cs && cs.position === 'fixed' &&
              parseInt(cs.zIndex, 10) >= 100 &&
              String(n.textContent || '').length <= 600 &&
              !(n.querySelector &&
                n.querySelector('textarea, [contenteditable="true"]')))
            return true;
        } catch (e) {}
      }
      n = n.parentElement; depth++;
    }
    return false;
  }
  function isMenuChromeWord(s) {
    return MENU_CHROME_WORDS.indexOf(String(s || '').trim()) >= 0;
  }
  /* 整条=菜单拼合:时间戳+表情反应行+菜单词任意组合。纯表情
     至少两个才算反应行(单表情可能是真回复);allowEmojiOnly
     为假时纯表情不丢(用户真发表情保留),菜单词拼合照丢 */
  function isMenuChromeCombo(s, allowEmojiOnly) {
    if (/^(?:选项\s*)?[A-Ha-h]\s*[.、)）:：]\s*\S/m.test(String(s || '')))
      return false; /* 选项行保护,不作菜单chrome丢 */
    var c = String(s || '').replace(/\s+/g, '');
    if (!c || c.length > 120) return false;
    var noTime = c.replace(/(今天|昨天|星期.|周.)?\d{1,2}:\d{2}(:\d{2})?/g, '');
    var emojiCount = (noTime.match(
      /[\uD83C-\uDBFF][\uDC00-\uDFFF]|[\u2600-\u27BF]/g) || []).length;
    var rest = noTime.replace(
      /[\uD83C-\uDBFF][\uDC00-\uDFFF]|[\u2600-\u27BF\uFE0F+＋]/g, '');
    if (!rest)
      return emojiCount >= 2 && (!!allowEmojiOnly || noTime !== c);
    var words = MENU_CHROME_WORDS.slice()
      .sort(function (a, b) { return b.length - a.length; });
    var hits = 0;
    while (rest.length) {
      var w = null;
      for (var i = 0; i < words.length; i++)
        if (rest.indexOf(words[i]) === 0) { w = words[i]; break; }
      if (!w) return false;
      hits++; rest = rest.slice(w.length);
    }
    return hits >= 2 || noTime !== c || emojiCount > 0;
  }
  /* Whole content made only of action words (编辑分享 / 分享 / 思考已完成)
     is chrome, not a message (Kimi build177). */
  function isActionOnly(s) {
    if (/^(?:选项\s*)?[A-Ha-h]\s*[.、)）:：]\s*\S/m.test(String(s || '')))
      return false; /* 选项行保护 */
    var c = (s || '').replace(/\s+/g, '');
    if (!c) return false;
    var words = (CFG.actionWords || []).concat(MENU_CHROME_WORDS).slice().sort(function (a, b) { return b.length - a.length; });
    if (!words.length) return false;
    var hit = false;
    while (c.length) {
      var w = null;
      for (var i = 0; i < words.length; i++)
        if (c.indexOf(words[i]) === 0) { w = words[i]; break; }
      if (!w) return false;
      hit = true; c = c.slice(w.length);
    }
    return hit;
  }
  /* Nested copies joined without separator (你好你好你好你好你好):
     collapse exact repetition of a >=2-char unit repeated >=3 times. */
  function collapseRepeat(s) {
    var c = (s || '').trim();
    if (c.length < 6 || /\s/.test(c)) return s;
    for (var u = 2; u <= c.length / 3; u++) {
      if (c.length % u) continue;
      var unit = c.slice(0, u), ok = true;
      for (var i = u; i < c.length; i += u)
        if (c.slice(i, i + u) !== unit) { ok = false; break; }
      if (ok) return unit;
    }
    return s;
  }
  function stripJunk(clone) {
    function drop(el) {
      var p = el.parentNode || el.parentElement;
      if (p && p.removeChild) p.removeChild(el);
    }
    qAllUnion(CFG.thinkingSelectors, clone).forEach(drop);
    /* build172 思考原文漏正文:思考内容常与正文同为 markdown 类,
       选择器只命中思考头。按思考头文本找容器整块摘除(不摘根)。 */
    try {
      var ths = clone.querySelectorAll('div, span, p, button');
      for (var ti = 0; ti < ths.length; ti++) {
        /* build337 思考头是叶子小元素:大子树/含代码不走txt()布局,
           代码注释以已思考开头也不误删代码容器 */
        if (ths[ti].children && ths[ti].children.length > 4) continue;
        if (ths[ti].querySelector && ths[ti].querySelector('pre, code')) continue;
        if (cappedTextLen337(ths[ti], 60) > 60) continue;
        var tt = txt(ths[ti]);
        if (tt.length > 60 || !/^(已思考|深度思考|思考过程|思考已完成|思考中|正在思考|Thinking|Thought)/.test(tt)) continue; /* build433 思考中头也要剥,防思考原文漏正文 */
        var anc = ths[ti];
        for (var up = 0; up < 3 && anc.parentElement && anc.parentElement !== clone; up++) {
          anc = anc.parentElement;
          if (anc.querySelector && anc.querySelector('[class*="markdown"]')) break;
        }
        if (anc !== clone && anc.parentElement &&
            !(anc.querySelector && anc.querySelector('[class*="main-content"]'))) drop(anc);
      }
    } catch (e) {}
    /* reference/citation containers are a separate slot (sourcesOf),
       never body text (Doubao refs) */
    qAllUnion(CFG.refsSelectors || [], clone).forEach(drop);
    /* source-list / search-result containers duplicate the sources area;
       citation chips inside the body stay (class ...-cite, not -list) */
    try {
      var all = clone.querySelectorAll('div, section, aside, ul, ol');
      for (var i = all.length - 1; i >= 0; i--) {
        var el = all[i];
        var cls = String(el.className || '');
        if (/(source-list|sources-list|reference-list|references-list|citation-list|search-results|search-result-list)/i.test(cls))
          { drop(el); continue; }
        if (cappedTextLen337(el, 160) > 160) continue;
        var t = txt(el);
        if (t.length <= 40 && /^(搜索到\s*\d+\s*个网页|\d+\s*个网页|参考来源|引用来源|Sources?|References?)$/.test(t))
          drop(el);
        /* action icon row labels (朗读/复制/重新生成/分享/赞/踩) are
           chrome inside the assistant turn, not body text */
        if (inMenuOverlay(el, true) || isActionOnly(t) ||
            isMenuChromeCombo(t, true)) drop(el);
      }
    } catch (e) {}
  }
  function contentOf(aiEl) {
    if (!aiEl.cloneNode) return toMarkdown(aiEl);
    var clone = aiEl.cloneNode(true);
    stripJunk(clone);
    /* build431 代码块回复卡住/不显示:含 pre 时整段直出,不再逐块
       二次 toMarkdown 双走(慢刮+块吞并致流式增量到不了网页层) */
    if (clone.querySelector && clone.querySelector('pre'))
      return toMarkdown(clone);
    /* Long replies split into several markdown blocks with code blocks
       between them; taking only the first .ds-markdown truncated the
       reply (1.1.5), and innermost() kept only citation/code fragments
       (1.1.6). Join every OUTERMOST content block in DOM order; if the
       blocks cover only a fragment of the whole, fall back to the whole
       cleaned clone so no paragraph/list/code can be silently dropped. */
    var whole = normalizeFences337(toMarkdown(clone));
    var blocks = outermost(qAllUnion(CFG.contentSelectors, clone));
    blocks = blocks.filter(function (b) { return b !== clone; });
    if (blocks.length) {
      var parts = domSort(blocks).map(function (b) { return toMarkdown(b); })
        .filter(function (t) { return t; });
      if (parts.length) {
        var joined = normalizeFences337(parts.join('\n\n'));
        /* build337 代码块常是markdown块的兄弟(不在.ds-markdown内),
           joined只拼markdown块,长度够60%就返回=代码整段被吞,
           html块刮不到/运行无代码根因。whole含围栏而joined缺任一
           围栏代码时必须回whole,长度门不许吞代码。 */
        var fenceRe337 = /`{3,}[^\n]*\n([\s\S]*?)(?:\n`{3,}|$)/g, fm337;
        while ((fm337 = fenceRe337.exec(whole))) {
          var code337 = fm337[1].trim();
          if (!code337) continue;
          var probe337 = code337.slice(0, 80);
          /* 同一代码出现两次时只查存在会漏掉缺失的第二份,比次数 */
          if (joined.split(probe337).length < whole.split(probe337).length)
            return whole;
        }
        /* 选项专项:问题/选项/列表行在markdown块外(块的兄弟)
           时joined够60%也会整段吞掉选项,同围栏口径回whole */
        if (dsOptionLinesMissing443(whole, joined)) return whole;
        if (joined.length >= whole.length * 0.6) return joined;
      }
    }
    if (whole.length > 600000)
      whole = whole.slice(0, 300000) + '\n…\n' + whole.slice(-300000);
    return whole;
  }
  /* build182 来源全量:结构化卡(站点/日期/标题/摘要/URL/图标),
     不只域名三条;面板卡与气泡内链接统一解析,上限40 */
  function hostOf(u){ try{return new URL(u).hostname;}catch(e){return '';} }
  function parseSourceCard(card, href) {
    var lines = txt(card).split('\n').map(function(s){return s.trim();}).filter(Boolean);
    var site='', date='', title='', snippet='';
    var img = card.querySelector ? card.querySelector('img[src]') : null;
    var icon = img ? (img.currentSrc || img.src || '') : '';
    if (icon.length > 512) icon = '';
    if (lines.length === 1) { /* 正文内联链接:标题=链接文,站点=域名 */
      return { title: lines[0].slice(0,160), url: href,
               site: hostOf(href).slice(0,60), date: '', snippet: '',
               icon: icon };
    }
    lines.forEach(function(ln){
      var dm = ln.match(/(\d{4}[\/\-]\d{1,2}[\/\-]\d{1,2})/);
      if (!date && dm) { date = dm[1]; ln = ln.replace(dm[0],'').replace(/[|·\s]+$/,'').trim(); }
      if (!site && ln && ln.length <= 40 && !title) { site = ln.replace(/\s*\|.*$/,'').trim(); return; }
      if (!title && ln.length >= 4) { title = ln; return; }
      if (ln.length >= 8 && snippet.length < 300) snippet += (snippet?' ':'') + ln;
    });
    if (!site) site = hostOf(href);
    if (!title) title = site;
    return { title: title.slice(0,160), url: href, site: site.slice(0,60),
             date: date, snippet: snippet.slice(0,300), icon: icon };
  }
  function sourceCardsIn(root) {
    var out=[], seen={};
    if (!root || !root.querySelectorAll) return out;
    var links = root.querySelectorAll('a[href^="http"]');
    for (var i=0;i<links.length && out.length<40;i++){
      var href = links[i].href || '';
      if (!href || href.indexOf(location.host)>=0 || seen[href]) continue;
      /* 爬到卡片容器:含多行文本的祖先(站点/日期/标题/摘要同卡) */
      var card = links[i], best = links[i];
      var inBody = links[i].closest &&
        links[i].closest('.ds-assistant-message-main-content, .ds-markdown');
      for (var d=0; !inBody && d<6 && card.parentElement; d++){
        card = card.parentElement;
        /* 爬进正文容器(main-content/markdown)就不是来源卡:
           引用角标/内联链接会把整段回复误作来源标题摘要 */
        if (card.querySelector &&
            card.querySelector('.ds-assistant-message-main-content, .ds-markdown'))
          break;
        var lt = txt(card);
        if (lt.length > 24 && lt.length < 900 && lt.indexOf('\n')>=0) best = card;
        if (lt.length >= 900) break;
      }
      var label = txt(links[i]).replace(/\s+/g,' ').trim();
      var chip = /^-?\[?\d{1,3}\]?$/.test(label);
      if (chip && best === links[i]) continue; /* 纯引用角标无卡不算来源 */
      seen[href]=1;
      out.push(parseSourceCard(best, href));
    }
    return out;
  }
  function sourcesOf(aiEl) {
    var out = sourceCardsIn(aiEl);
    qAllUnion(CFG.refsSelectors || [], aiEl).forEach(function (el) {
      if (out.length >= 40) return;
      var t = txt(el).split('\n')[0].trim();
      if (!t || t.length < 2 || t.length > 120) return;
      if (out.some(function (s) { return s.title === t; })) return;
      out.push({ title: t, url: '', site: '', date: '', snippet: '', icon: '' });
    });
    return out;
  }
  /* build182 点胶囊:点开网页「N个网页」面板全量刮回再关面板 */
  function fetchSources(idx) {
    var entry = lastEntries[idx];
    var blk = entry ? blockAncestor(entry.el) : document.body;
    function panelCards(){
      var roots = document.querySelectorAll('[class*="search-result"],[class*="reference"],[class*="sources"],[role="dialog"],[class*="drawer"],[class*="sheet"],[class*="panel"]');
      var best=[];
      for (var i=0;i<roots.length;i++){
        if (!visible(roots[i])) continue;
        var cards = sourceCardsIn(roots[i]);
        var rich = cards.filter(function(c){return c.snippet||c.date;}).length;
        if (cards.length>best.length && rich>0) best=cards;
      }
      return best;
    }
    var pre = panelCards();
    if (pre.length) { post('sourcesDetail',{index:idx,sources:pre}); return; }
    var chip=null, chipArea=1e18, els=blk.querySelectorAll('div,span,button,a');
    for (var i=0;i<els.length;i++){
      var tx=txt(els[i]);
      if (tx.length<=40 && /(\d+\s*个网页|搜索到\s*\d+|参考来源|引用来源)/.test(tx)) {
        /* 取最小命中元素:点祖先容器事件不向下传到胶囊处理器 */
        var rr=els[i].getBoundingClientRect(), area=rr.width*rr.height;
        if (area>0 && area<chipArea) { chipArea=area; chip=els[i]; }
      }
    }
    if (!chip) { post('sourcesDetail',{index:idx,sources:sourcesOf(blk)}); return; }
    clickEl(chip);
    var tries=0;
    (function poll(){
      var cards=panelCards();
      if (cards.length || ++tries>10){
        post('sourcesDetail',{index:idx,sources:cards.length?cards:sourcesOf(blk)});
        /* 关面板:搜索结果标题旁关闭钮/× */
        var btns=document.querySelectorAll('button,[role="button"]');
        for (var j=0;j<btns.length;j++){
          var bt=txt(btns[j]), ba=(btns[j].getAttribute&&btns[j].getAttribute('aria-label'))||'';
          if (/^(×|✕|关闭)$/.test(bt)||/close|关闭/i.test(ba)){ clickEl(btns[j]); break; }
        }
        return;
      }
      setTimeout(poll,300);
    })();
  }
  /* Attachments from real DOM nodes (Doubao audit): video takes its true
     stream (currentSrc/source) with poster kept separate as cover --
     cover never stands in for the video itself. blob:/MSE streams cannot
     play outside the page, so they are flagged blob and native routes
     the tap to playMsg (in-page playback, web layer shown). Images drop
     avatar/icon/emoji/logo and tiny chrome; giant data: URLs are skipped
     so scrape payloads stay small. */
  var imgDataCache = {};
  function convertImg(img, src) {
    var _c334=imgDataCache[src]; if (_c334 && !(_c334.indexOf && _c334.indexOf('fail:')===0 && Date.now()-parseInt(_c334.slice(5),10)>8000)) return; /* build334 失败隔轮重试不永久灰 */
    daImgPut346(src, 'pending');
    function done(d) { daImgPut346(src, d || ('fail:'+Date.now())); if (d) schedule(); } /* oversized: 前缀同 d 入缓存 */
    try {
      /* 只认natural尺寸:图未加载完时client尺寸画出空白canvas
         并缓存成真图,预览永久白图不再重试 */
      var w = img.naturalWidth || 0, h = img.naturalHeight || 0;
      if (w && h) {
        var sc = Math.min(1, 1280 / Math.max(w, h));
        var cv = document.createElement('canvas');
        cv.width = Math.max(1, Math.round(w * sc)); cv.height = Math.max(1, Math.round(h * sc));
        cv.getContext('2d').drawImage(img, 0, 0, cv.width, cv.height);
        done(cv.toDataURL('image/jpeg', 0.82)); return;
      }
    } catch (e) {}
    try {
      fetch(src, { credentials: 'include' }).then(function (r) { return r.blob(); })
        .then(function (b) {
          if (b.size > 3000000) {
            /* 大图先 canvas 缩图内嵌,缩不了标 oversized 明示 */
            try {
              var ou460 = URL.createObjectURL(b);
              var im460 = new Image();
              im460.onload = function () {
                try {
                  var sc460 = Math.min(1, 1280 /
                    Math.max(im460.naturalWidth, im460.naturalHeight));
                  var cv460 = document.createElement('canvas');
                  cv460.width = Math.max(1, Math.round(
                    im460.naturalWidth * sc460));
                  cv460.height = Math.max(1, Math.round(
                    im460.naturalHeight * sc460));
                  cv460.getContext('2d').drawImage(im460, 0, 0,
                    cv460.width, cv460.height);
                  URL.revokeObjectURL(ou460);
                  done(cv460.toDataURL('image/jpeg', 0.82));
                } catch (e460) { done('oversized:' + b.size); }
              };
              im460.onerror = function () {
                URL.revokeObjectURL(ou460);
                done('oversized:' + b.size);
              };
              im460.src = ou460;
            } catch (e461) { done('oversized:' + b.size); }
            return;
          }
          var fr = new FileReader();
          fr.onload = function () { done(fr.result); };
          fr.onerror = function () { done(''); };
          fr.readAsDataURL(b);
        }).catch(function () { done(''); });
    } catch (e) { done(''); }
  }
  /* build340 媒体按发送方归属(豆包截图:用户发的图挂到上一条助手
     回复气泡带复制/朗读/运行,用户文字单独一条)。根因:blk 组容器
     常同时含上一轮助手与本轮用户媒体,attachmentsOf(blk) 不分
     发送方全收,谁的 blk 爬得高谁带走。修:媒体节点先认最近的
     发送方标记祖先(send/receive、user/assistant 类与 data-role、
     user-query/model-response 标签、CFG 角色选择器),标记与条
     角色冲突不收;无标记按几何保守判(明显右对齐不进助手条、
     明显左窄不进用户条);正文块没带到自有媒体时向上找同发送方
     标记的兄弟媒体(不跨同角色轮次),用户图/视频回用户条。
     scrapeMessages 后处理再兜底:同一附件用户条与助手条都有时
     用户条为准,助手条剥掉,剥空的助手条丢弃。六家同口径。 */
  function mediaSender340(node, root) {
    var chain = [], n = node;
    for (var i = 0; i < 12 && n; i++) {
      chain.push(n);
      if (n === root) break;
      n = n.parentElement;
    }
    for (var a = 0; a < chain.length; a++) {
      var e = chain[a];
      var tag = String(e.tagName || '').toUpperCase();
      if (tag === 'USER-QUERY') return 'user';
      if (tag === 'MODEL-RESPONSE') return 'assistant';
      var cls = (e.className && e.className.baseVal !== undefined)
        ? e.className.baseVal : (e.className || '');
      var sig = cls + ' ' + (e.getAttribute ? (
        (e.getAttribute('data-role') || '') + ' ' +
        (e.getAttribute('data-testid') || '') + ' ' +
        (e.getAttribute('data-message-author-role') || '') + ' ' +
        (e.getAttribute('data-author') || '') + ' ' +
        (e.getAttribute('data-sender') || '')) : '');
      if (/send-message|sent-message|user-message|message-user|from-me|outgoing|self-message|my-message|human-message|(^|[-_\s])(user|human|mine)([-_\s]|$)/i
            .test(sig)) return 'user';
      if (/receive-message|received-message|assistant-message|message-assistant|from-ai|from-assistant|incoming|bot-message|ai-message|(^|[-_\s])(assistant|bot)([-_\s]|$)/i
            .test(sig)) return 'assistant';
    }
    for (var b = 0; b < chain.length; b++) {
      var e2 = chain[b];
      try {
        if (matchesAny(e2, CFG.userSelectors)) return 'user';
        /* 共用正文类(message_text_content)用户助手都有,不作助手证据 */
        if (!/message_text_content/.test(String(e2.className || '')) &&
            matchesAny(e2, CFG.aiSelectors)) return 'assistant';
      } catch (err) {}
    }
    return '';
  }
  function mediaOwns340(node, root, role, strict) {
    if (!role) return true;
    var s = mediaSender340(node, root);
    if (s) return s === role;
    if (strict) return false;
    try {
      var r = node.getBoundingClientRect(), vw = window.innerWidth || 430;
      if (r.width > 0 && role === 'assistant' && r.left >= vw * 0.42)
        return false; /* 明显右对齐=用户发的,不进助手条 */
      if (r.width > 0 && role === 'user' && r.left <= vw * 0.08 &&
          r.right <= vw * 0.58)
        return false; /* 明显左窄=助手发的,不进用户条 */
    } catch (e) {}
    return true;
  }
  function ownAttachments340(el, blk, role) {
    var atts = attachmentsOf(blk, role);
    if (atts.length) return atts;
    /* 正文块没带到媒体:向上找同发送方标记的兄弟媒体(用户图常与
       文字分开两个容器),只认严格标记,不跨同角色的另一轮 */
    var n = blk ? blk.parentElement : null;
    for (var d = 0; d < 5 && n && n !== document.body; d++) {
      var others = qAllUnion(CFG.groupSelectors || [], n).filter(
        function (g) {
          return g !== blk && !(g.contains && el && g.contains(el)) &&
            !(el && el.contains && el.contains(g)) &&
            roleOf(g) === role;
        });
      if (others.length) break;
      var cand = attachmentsOf(n, role, true);
      if (cand.length) return cand;
      n = n.parentElement;
    }
    return atts;
  }
  /* build337 附件不串轮:blk组容器常同时含用户附件(ID库文件)与
     助手回复,旧版attachmentsOf(blk)把用户文件挂到助手气泡,
     代码又被吞=附件气泡无码。excludeEl=对侧角色元素,其子树内
     附件不收。 */
  function attachmentsOf(el, role, strict340) {
    var out = [], seenA = {}, fileOcc443 = {}, fileEls443 = [];
    function push(a) {
      /* DS用户多图预览是blob:地址,url置空后旧键kind|name把
         多张图/多个视频/同名文件卡塌成一份;id(blob地址哈希/
         文件卡文案+序次)进键并随附件上送,宿主stableAttToken
         认id,转换前后身份不变 */
      var k = a.kind + '|' + (a.id || a.url || a.name || '');
      if (seenA[k]) return; seenA[k] = 1; out.push(a);
    }
    var vids = el.querySelectorAll('video');
    for (var v = 0; v < vids.length && out.length < 10; v++) {
      var vd = vids[v];
      if (inMenuOverlay(vd) || !mediaOwns340(vd, el, role, strict340)) continue;
      var vsrc = vd.currentSrc || vd.src || vd.getAttribute('data-src') || '';
      if (!vsrc && vd.querySelector) {
        var sEl = vd.querySelector('source');
        if (sEl) vsrc = sEl.src || sEl.getAttribute('src') || '';
      }
      var blob = /^(blob|data):/i.test(vsrc);
      push({ kind: 'video', name: (vd.getAttribute && vd.getAttribute('title')) || '视频',
             url: blob ? '' : vsrc, cover: vd.poster || vd.getAttribute('poster') || '', blob: blob,
             id: blob ? 'ds-vid-' + hash(vsrc) : '' });
    }
    var imgs = el.querySelectorAll('img[src], img[data-src]');
    for (var i = 0; i < imgs.length && out.length < 10; i++) {
      var im = imgs[i];
      if (inMenuOverlay(im) || !mediaOwns340(im, el, role, strict340)) continue;
      var src = im.currentSrc || im.src || im.getAttribute('data-src') || '';
      /* data:图本身就是内容,8192门会把DS内联图整张丢掉
         (下方data分支永不可达);data/blob放行走转换降采样,
         超长http签名链仍丢 */
      if (!src || (src.length > 8192 && !/^(data|blob):/i.test(src))) continue;
      var cls = (im.className && im.className.baseVal !== undefined) ? im.className.baseVal : (im.className || '');
      if (/avatar|emoji|logo/i.test(cls) || /\/avatar/i.test(src) ||
          /^(logo|deepseek)$/i.test((im.getAttribute('alt') || '').trim())) continue;
      var rect = im.getBoundingClientRect ? im.getBoundingClientRect() : { width: 0, height: 0 };
      if (rect.width && rect.width < 32 && rect.height < 32) continue;
      if (/^(data|blob):/i.test(src)) {
        var imgId443 = 'ds-img-' + hash(src.slice(0, 4096) + '|' + src.length);
        if (/^data:/i.test(src) && src.length < 1500000) {
          push({ kind: 'image', name: im.getAttribute('alt') || '图片', url: src, cover: '', id: imgId443 });
        } else {
          var cached = imgDataCache[src];
          if (cached && cached !== 'pending' && cached.indexOf('fail')!==0 && cached.indexOf('oversized:')!==0)
            push({ kind: 'image', name: im.getAttribute('alt') || '图片', url: cached, cover: '', id: imgId443 });
          else { convertImg(im, src);
                 push({ kind: 'image', name: im.getAttribute('alt') || '图片', url: '', cover: '', blob: true, id: imgId443 }); }
        }
        continue;
      }
      push({ kind: 'image', name: im.getAttribute('alt') || '图片', url: src, cover: '' });
    }
    var files = el.querySelectorAll('a[download], a[href], [class*="file-card"], [data-testid*="file"], [class*="attachment"], [data-url], [data-href]');
    for (var j = 0; j < files.length && out.length < 10; j++) {
      var fe = files[j];
      if (inMenuOverlay(fe) || !mediaOwns340(fe, el, role, strict340)) continue;
      /* build337 代码头栏下载钮/代码容器内链接不是附件,不串气泡 */
      if (fe.closest && fe.closest('pre, code')) continue;
      var href = fe.href || fe.getAttribute('data-url') || fe.getAttribute('data-href') || '';
      var dl = fe.getAttribute && fe.getAttribute('download');
      /* DS正文内联链接指向pdf/docx是引用来源(sourcesOf已收),
         不是附件;无download属性的正文链接不进附件气泡重复显 */
      if ((dl === null || dl === undefined) && fe.closest &&
          fe.closest('.ds-assistant-message-main-content, .ds-markdown'))
        continue;
      var isFile = dl !== null && dl !== undefined ||
        /\.(pdf|docx?|xlsx?|pptx?|zip|rar|7z|txt|md|csv|mp3|wav|m4a|mp4|mov|png|jpe?g|gif|webp)(\?|#|$)/i.test(href) ||
        /file-card|attachment/i.test(fe.className || '');
      if (!isFile) continue;
      /* 文件卡div与其内层链接是同一附件,祖先已收内层不重收
         (同名序次id只分兄弟卡,不分嵌套副本) */
      if (fileEls443.some(function (o) {
            return o !== fe && o.contains && o.contains(fe); }))
        continue;
      var t = dl || txt(fe).split('\n')[0];
      if (!t) continue;
      /* DS文件卡常是无href的div(名+大小),blob:下载链宿主也
         打不开:url置空+blob标记诚实上报,不把死链当可下载;
         id用卡文案+同文序次,同名两文件不塌成一份 */
      var fileBlob443 = /^(blob|data):/i.test(href);
      var fileId443 = '';
      if (!href || fileBlob443) {
        var occKey443 = txt(fe).slice(0, 120) + '|' + href.length;
        fileOcc443[occKey443] = (fileOcc443[occKey443] || 0) + 1;
        fileId443 = 'ds-file-' + hash(occKey443) + '-' + fileOcc443[occKey443];
      }
      fileEls443.push(fe);
      push({ kind: 'file', name: t.slice(0, 60),
             url: fileBlob443 ? '' : href, cover: '',
             blob: fileBlob443, id: fileId443 });
    }
    return out;
  }
  function likeState(aiEl) {
    /* DS操作行纯图标无文字,文字兜底只会误认正文里含赞/有用
       的链接;只认aria选择器,认不到报未赞不假报 */
    var like = qVisible(CFG.likeSelectors, aiEl),
        dislike = qVisible(CFG.dislikeSelectors, aiEl);
    function on(b) {
      if (!b) return false;
      if (b.getAttribute && b.getAttribute('aria-pressed') === 'true')
        return true;
      var c = ' ' + ((b.className && b.className.baseVal !== undefined
        ? b.className.baseVal : b.className) || '') + ' ';
      /* inactive含active子串,须词段匹配 */
      return /[\s_-](active|selected|is-on|on)([\s_-]|$)/i.test(c);
    }
    return { liked: on(like), disliked: on(dislike) };
  }

  function roleOf(el) {
    /* 豆包用户/助手正文同为 message_text_content,先查祖先 send/receive
       标记再查正文选择器,否则用户历史全误判助手(全宽左气泡+底排) */
    var n0 = el;
    for (var i0 = 0; i0 < 10 && n0; i0++) {
      var sig0 = ((n0.className || '') + ' ' +
        (n0.getAttribute ? ((n0.getAttribute('data-role') || '') + ' ' +
          (n0.getAttribute('data-testid') || '')) : ''));
      if (/send-message|user-message|from-me/i.test(sig0)) return 'user';
      if (/receive-message|assistant-message/i.test(sig0)) return 'assistant';
      n0 = n0.parentElement;
    }
    if (matchesAny(el, CFG.userSelectors)) return 'user';
    /* build173 历史role:正文选择器(message_text_content等)用户助手共用,
       祖先标记查不到时按几何:右对齐窄气泡=用户,左全宽=助手。
       旧版直接按正文选择器判助手,用户历史全宽靠左+底排。 */
    try {
      var rr = el.getBoundingClientRect(), vw0 = window.innerWidth || 430;
      if (rr.width > 0 && rr.left >= vw0 * 0.30 && rr.right >= vw0 * 0.80 &&
          rr.width <= vw0 * 0.82) return 'user';
    } catch (e) {}
    if (matchesAny(el, CFG.aiSelectors)) return 'assistant';
    /* walk ancestors: the role marker often sits on the wrapper, not the
       text node itself (Doubao send-message/receive-message wrappers) */
    var n = el;
    for (var i = 0; i < 8 && n; i++) {
      var sig = (n.className || '') + ' ' + (n.tagName || '') + ' ' +
        (n.getAttribute ? (n.getAttribute('data-message-author-role') || '') +
                          ' ' + (n.getAttribute('data-role') || '') : '');
      if (CFG.userClassRe.test(sig)) return 'user';
      if (CFG.aiClassRe.test(sig)) return 'assistant';
      n = n.parentElement;
    }
    if (matchesAny(el, CFG.contentSelectors)) return 'assistant';
    return '';
  }
  /* Thinking/refs/attachments often sit OUTSIDE the text node but inside
     the message block (Doubao: message_text_content + sibling video).
     Climb to the group ancestor for those slots; body stays el's. */
  function blockAncestor(el) {
    var n = el;
    /* build337 深嵌套正文爬10层找组容器,思考/代码兄弟不因层数丢 */
    for (var i = 0; i < 10 && n; i++) {
      if (matchesAny(n, CFG.groupSelectors)) return n;
      n = n.parentElement;
    }
    n = el.parentElement;
    for (var j = 0; j < 4 && n; j++) {
      if (n !== document.body && n.querySelector && n.querySelector('video, img')) return n;
      n = n.parentElement;
    }
    return el;
  }
  function assistantEntry(aIdx) {
    var seen = (typeof daMergeAsstOffset460 === 'number' ? daMergeAsstOffset460 : 0) - 1;
    for (var i = 0; i < lastEntries.length; i++) {
      if (lastEntries[i].msg && lastEntries[i].msg.role !== 'user') {
        seen++; if (seen === aIdx) return lastEntries[i];
      }
    }
    return null;
  }
  /* build337 代码块在正文元素外(组内兄弟)时补刮围栏:pre不在el内、
     不在思考/用户子树内、代码未进正文的,按其代码容器toMarkdown
     (保lang/run头栏)追加。html块刮全、运行可跑。 */
  function missingCode337(el, blk, ac) {
    if (!blk || blk === el || !blk.querySelectorAll) return ac;
    var userEl337 = q(CFG.userSelectors, blk);
    var extra337 = [];
    var pres337 = blk.querySelectorAll('pre');
    for (var i = 0; i < pres337.length; i++) {
      var pre337 = pres337[i];
      if (el.contains && el.contains(pre337)) continue;
      if (userEl337 && userEl337.contains && userEl337.contains(pre337)) continue;
      if (isThinkingEl(pre337)) continue;
      if (dsUserBetween433(el, pre337)) continue; /* build433 隔用户节点的代码属另一轮,不补进本条正文 */
      var codeTxt337 = String(pre337.textContent || '').trim();
      if (!codeTxt337 || ac.indexOf(codeTxt337.slice(0, 80)) >= 0) continue;
      var box337 = pre337, n337 = pre337.parentElement;
      for (var up337 = 0; up337 < 3 && n337 && n337 !== blk; up337++) {
        var cls337 = String(n337.className || '');
        if (/code/i.test(cls337) ||
            (n337.querySelector && n337.querySelector('pre') === pre337 &&
             cappedTextLen337(n337, codeTxt337.length + 80) <=
               codeTxt337.length + 80))
          box337 = n337;
        n337 = n337.parentElement;
      }
      var fenced337 = normalizeFences337(toMarkdown(box337, true));
      var fenceAt337 = fenced337.indexOf('```');
      if (fenceAt337 > 0) fenced337 = fenced337.slice(fenceAt337);
      if (fenced337.indexOf('```') >= 0 &&
          !extra337.some(function (x) { return x.indexOf(codeTxt337.slice(0, 80)) >= 0; }))
        extra337.push(fenced337);
    }
    return extra337.length
      ? (ac ? ac + '\n\n' + extra337.join('\n\n') : extra337.join('\n\n'))
      : ac;
  }
  var daEntryCache460 = (typeof WeakMap !== 'undefined')
    ? new WeakMap() : null;
  function entryOf(el, role) {
    /* 增量刮取:签名未变的条目复用解析结果,流式末条长度变即重算 */
    if (!daEntryCache460 || !el) return entryOfRaw460(el, role);
    var sig460 = '';
    try {
      var tc460 = el.textContent || '';
      sig460 = role + '|' + tc460.length + '|' +
        el.childElementCount + '|' +
        el.querySelectorAll('img,video,a[download]').length + '|' +
        el.querySelectorAll('[aria-pressed="true"]').length + '|' +
        tc460.slice(0, 80) + '|' + tc460.slice(-80);
    } catch (e) { return entryOfRaw460(el, role); }
    var hit460 = daEntryCache460.get(el);
    if (hit460 && hit460.sig === sig460) {
      var m460 = hit460.entry.msg;
      return { el: el, blk: hit460.entry.blk,
        msg: { role: m460.role, content: m460.content,
          thinking: m460.thinking,
          sources: (m460.sources || []).slice(),
          attachments: (m460.attachments || []).slice(),
          messageId: m460.messageId, liked: m460.liked,
          disliked: m460.disliked } };
    }
    var fresh460 = entryOfRaw460(el, role);
    if (fresh460 && fresh460.msg)
      daEntryCache460.set(el, { sig: sig460, entry: fresh460 });
    return fresh460;
  }
  function entryOfRaw460(el, role) {
    var blk = blockAncestor(el);
    if (role === 'user') {
      var uc = CFG.noCollapseRepeat ? toMarkdown(el)
                                   : collapseRepeat(toMarkdown(el));
      var uatt = ownAttachments340(el, blk, 'user');
      if (!uc && !uatt.length) return null; /* attachment-only turns stay */
      return { el: el, blk: blk, msg: { role: 'user', content: uc, thinking: '', sources: [],
                              attachments: uatt } };
    }
    if (isThinkingEl(el)) return null; /* build179 思考块不作正文 */
    var ac = missingCode337(el, blk, contentOf(el));
    /* avatar name row scraped into body (Kimi): leading exact-name line
       is chrome; name-only content drops in scrapeMessages filter */
    if (CFG.name && ac.indexOf(CFG.name + '\n') === 0)
      ac = ac.slice(CFG.name.length + 1).trim();
    /* build337 思考只算一遍(旧版thinkingOf/attachmentsOf各算2-3遍,
       生成期每50ms重复toMarkdown思考DOM),扩围找兄弟思考 */
    var think337 = thinkingNear337(el, blk);
    /* build433 思考只进thinking字段:正文以思考原文整段开头
       (stripJunk没剥净的漏网)时剥掉该前缀,正文只留最终回答;
       正文与思考逐字相同=尚无正文,置空。代码在思考与正文各
       出现一份不算整段前缀,不误删(build431围栏不回退) */
    if (ac && think337) {
      var acT433 = ac.trim(), thT433 = think337.trim();
      if (acT433 === thT433) ac = '';
      else if (thT433.length >= 20 && acT433.indexOf(thT433) === 0)
        ac = acT433.slice(thT433.length).replace(/^\s+/, '');
    }
    var atts337 = ownAttachments340(el, blk, 'assistant');
    if (!ac && !think337 && !atts337.length) return null;
    var st = likeState(blk);
    return { el: el, blk: blk, msg: { role: 'assistant', content: ac, thinking: think337,
                            sources: sourcesOf(blk), searchInfo: searchInfoOf(blk),
                            attachments: (function(){ var at=atts337;
                              var mm, re=/!\[[^\]]*\]\((https?:[^)\s]+)\)/g;
                              while ((mm=re.exec(ac)) && at.length<10)
                                if (!at.some(function(x){return x.url===mm[1];}))
                                  at.push({kind:'image',name:'图片',url:mm[1],cover:''});
                              return at; })(),
                            liked: st.liked, disliked: st.disliked } };
  }
  /* Structural bubble fallback (all providers): mobile layouts rename
     hashed classes, but chat bubbles keep their geometry -- user right-
     aligned tinted pill, assistant left-aligned tinted bubble (Muse
     muse.ai: pink right / grey left, neither matched the old Anthropic
     selectors, so native stayed blank, 1.1.10). Used for whichever role
     selector scraping missed. Excluded: sidebar/nav/header, composer
     area, timestamps, "..." menus, near-white chrome (nav/input pills). */
  function tintedBg(el) {
    var bg = '';
    try { bg = daStyle346(el).backgroundColor || ''; } catch (e) {}
    var m = bg.match(/rgba?\((\d+),\s*(\d+),\s*(\d+)(?:,\s*([\d.]+))?\)/);
    if (!m) return false;
    if (m[4] !== undefined && parseFloat(m[4]) < 0.05) return false;
    /* near-white = page chrome (bottom nav, input bar, avatar pill) */
    if (+m[1] > 248 && +m[2] > 248 && +m[3] > 248) return false;
    return true;
  }
  function structuralBubbles() {
    var out = [];
    try {
      var c = composer();
      if (!document.querySelectorAll) return out;
      var vw = window.innerWidth || 430;
      var divs = document.querySelectorAll('div, section, article');
      var skipWords = (CFG.convSkip || []).concat(['深度思考', '智能搜索', '联网搜索',
        '下载应用', '登录', '新对话', '开启新对话', '消息', '发送消息',
        '分享', '朗读', '复制', '重新生成', '快速', '进阶', '思考已完成'],
        CFG.actionWords || []);
      for (var i = 0; i < divs.length && i < 8000; i++) {
        var el = divs[i];
        if (!el.getBoundingClientRect || !visible(el)) continue;
        var t = txt(el);
        if (!t || t.length > 60000 || skipWords.indexOf(t) >= 0) continue; /*build352 长代码回复>20000不整条丢*/
        if (t === CFG.name) continue;
        if (/^[.…·\s]+$/.test(t)) continue;              /* "..." menu */
        if (/^\d{1,2}:\d{2}(:\d{2})?$/.test(t)) continue; /* timestamp */
        var r = el.getBoundingClientRect();
        if (r.width < 28 || r.width > vw * 0.90 || r.height < 18 || r.height > 16000) continue; /*build352 长代码气泡高>4000不丢*/
        var rLeft = r.left !== undefined ? r.left : r.x;
        var rRight = r.right !== undefined ? r.right : r.x + r.width;
        var role = '';
        if (rRight >= vw * 0.82 && rLeft >= vw * 0.15) role = 'user';
        else if (rLeft <= vw * 0.18 && rRight <= vw * 0.94) role = 'assistant';
        else continue;
        if (el.closest && el.closest('aside, nav, header, form')) continue;
        if (el.contains && c && el.contains(c)) continue;
        if (c && c.contains && c.contains(el)) continue;
        /* labelled buttons: bubble chrome only when they ARE the content
           (widget cards inside a real bubble keep the bubble) */
        var btnTextLen = 0;
        var btns = el.querySelectorAll ? el.querySelectorAll('button, [role="button"]') : [];
        for (var j = 0; j < btns.length; j++) btnTextLen += txt(btns[j]).length;
        if (btnTextLen && t.length <= btnTextLen + 4) continue;
        if (!tintedBg(el)) continue;
        if (inMenuOverlay(el)) continue;
        if (role !== 'user' && (isMenuChromeWord(t) ||
            isMenuChromeCombo(t, true))) continue;
        if (role === 'user' && isMenuChromeCombo(t, false)) continue;
        out.push({ el: el, role: role });
      }
      /* innermost wins when a wrapper and its bubble both qualify */
      out = out.filter(function (x) {
        return !out.some(function (o) {
          return o !== x && x.el.contains && x.el.contains(o.el) &&
                 txt(o.el).length >= txt(x.el).length * 0.8;
        });
      });
      out.sort(function (a, b) { return visualCmp(a.el, b.el); });
    } catch (e) {}
    return out;
  }
  /* Text-block fallback (Muse muse.ai, build177): tinted-bubble
     geometry never matched on device (history blank, send verify
     false-failed while web reply existed). Leaf text blocks in the
     main column, role by horizontal position (user right / assistant
     left), chrome excluded (header/nav/composer/buttons/timestamps). */
  function textBlockEntries() {
    var out = [];
    if (!CFG.textBlocks || !document.querySelectorAll) return out;
    try {
      var vw = window.innerWidth || 430, vh = window.innerHeight || 932;
      var c = composer();
      var skip = (CFG.convSkip || []).concat(['深度思考', '智能搜索', '联网搜索',
        '下载应用', '登录', '新对话', '消息', '发送消息', '快速', '进阶']);
      var els = document.querySelectorAll('main div, main p, main span, main li, div, p, span, li');
      var seen = [];
      for (var i = 0; i < els.length && i < 12000; i++) {
        var el = els[i];
        if (seen.indexOf(el) >= 0) continue; seen.push(el);
        /* leaf-ish: direct text node with real text */
        var own = '';
        for (var j = 0; j < el.childNodes.length; j++)
          if (el.childNodes[j].nodeType === 3) own += el.childNodes[j].nodeValue;
        own = own.replace(/\s+/g, ' ').trim();
        if (!own || own.length > 30000) continue; /*build352 长代码叶子>4000不丢*/
        if (skip.indexOf(own) >= 0 || own === CFG.name) continue;
        if (/^[.…·\s]+$/.test(own)) continue;
        if (/^\d{1,2}:\d{2}(:\d{2})?$/.test(own)) continue;
        if (!visible(el)) continue;
        if (el.closest && el.closest('aside, nav, header, footer, form, button, a')) continue;
        if (c && (el.contains(c) || c.contains(el))) continue;
        var r = el.getBoundingClientRect();
        if (r.width < 12 || r.height < 12) continue;
        if (r.bottom < 64) continue;                 /* fixed header zone */
        if (r.top > vh - 96) continue;               /* composer/bottom nav */
        var fs = 16;
        try { fs = parseFloat(daStyle346(el).fontSize) || 16; } catch (e) {}
        if (fs < 12.5) continue;                     /* captions/meta */
        var cx = (r.left + r.right) / 2;
        var role = cx > vw * 0.58 ? 'user' : 'assistant';
        if (inMenuOverlay(el)) continue;
        if (role !== 'user' && (isMenuChromeWord(own) ||
            isMenuChromeCombo(own, true))) continue;
        if (role === 'user' && isMenuChromeCombo(own, false)) continue;
        out.push({ el: el, role: role, text: own });
      }
      /* innermost wins: drop ancestor whose text is covered by child */
      out = out.filter(function (x) {
        return !out.some(function (o) {
          return o !== x && x.el.contains && x.el.contains(o.el);
        });
      });
      out.sort(function (a, b) { return visualCmp(a.el, b.el); });
      /* merge adjacent same-role blocks (multi-paragraph reply) */
      var merged = [];
      out.forEach(function (x) {
        var last = merged[merged.length - 1];
        if (last && last.role === x.role) last.text += '\n' + x.text;
        else merged.push({ el: x.el, role: x.role, text: x.text });
      });
      return merged;
    } catch (e) { return out; }
  }
  function structuralUserBubbles() {
    return structuralBubbles().filter(function (x) { return x.role === 'user'; })
      .map(function (x) { return x.el; });
  }
  /* Send-verification snapshot: selector texts PLUS structural bubbles,
     so a site whose classes we cannot name (Muse) still verifies. */
  function messageSnapshot() {
    var users = [], assistants = [];
    var uf = pruneNested(qAllUnion(CFG.userSelectors || []));
    uf.forEach(function (el) {
      if (!inMenuOverlay(el)) users.push(txt(el)); });
    /* ai选择器并集含思考markdown与用户气泡内markdown,且同一
       回复main/f9/markdown三重计数:发送验证的助手计数/末条
       比较会被思考出现误触发,先剔思考/用户子树再去嵌套 */
    var af = pruneNested(qAllUnion(CFG.aiSelectors || []).filter(
      function (el) {
        if (isThinkingEl(el)) return false;
        if (el.closest && el.closest('[class*="fa81"]')) return false;
        return true;
      }));
    af.forEach(function (el) {
      if (!inMenuOverlay(el)) assistants.push(txt(el)); });
    if (!users.length || !assistants.length) {
      var needUsers = !users.length, needAssistants = !assistants.length;
      textBlockEntries().forEach(function (x) {
        if (x.role === 'user' && needUsers) users.push(x.text);
        if (x.role === 'assistant' && needAssistants) assistants.push(x.text);
      });
      if (users.length && assistants.length)
        return { users: users, assistants: assistants, generating: isGenerating() };
      structuralBubbles().forEach(function (x) {
        if (x.role === 'user' && needUsers) users.push(txt(x.el));
        if (x.role === 'assistant' && needAssistants) assistants.push(txt(x.el));
      });
    }
    return { users: users, assistants: assistants, generating: isGenerating() };
  }

  function scrapeMessages(force) {
    /* build433 DOM无mutation且gen未翻转:回缓存,不全刮 */
    var verAtStart433 = dsPerf433.mutVer;
    if (!force && dsPerf433.lastDiag &&
        dsPerf433.scrapedVer === verAtStart433 &&
        dsPerf433.cid === location.pathname &&
        Date.now() - dsPerf433.lastScrapeAt < 1500 &&
        isGenerating() === dsPerf433.lastGen)
      return { count: dsPerf433.lastCount, diag: dsPerf433.lastDiag };
    var entries = [], diagParts = [];
    /* path 1: message groups (union of group selectors, DOM order) */
    var groupEls = visualSort(innermost(qAllUnion(CFG.groupSelectors)));
    var groupEntries = [];
    groupEls.forEach(function (g) {
      var userEl = matchesAny(g, CFG.userSelectors) ? g : q(CFG.userSelectors, g);
      var aiEl = matchesAny(g, CFG.aiSelectors) ? g : q(CFG.aiSelectors, g);
      if (!userEl && !aiEl) {
        var r0 = roleOf(g);
        if (r0 === 'user') userEl = g; else if (r0 === 'assistant') aiEl = g;
      }
      /* build173 组内正文节点先过roleOf:共用正文选择器命中的可能是
         用户气泡,不能因aiSelectors命中就判助手 */
      if (aiEl && isThinkingEl(aiEl)) {
        var cands = qAllUnion(CFG.aiSelectors, g).filter(function (c) { return !isThinkingEl(c); });
        aiEl = cands.length ? cands[0] : null;
      }
      /* build433 组容器跨轮(虚拟列表包裹层)时q()取首个正文=
         上一轮回复,新思考再挂上去即旧正文串新泡。组内多个
         main-content取DOM序最后一个(最新轮),优先用户节点之后者 */
      try {
        var mains433 = domSort(Array.prototype.slice.call(
          g.querySelectorAll('.ds-assistant-message-main-content'))
          .filter(function (c) { return !isThinkingEl(c); }));
        if (mains433.length > 1) {
          var afterUser433 = userEl ? mains433.filter(function (c) {
            return dsAfter433(c, userEl); }) : [];
          aiEl = afterUser433.length ? afterUser433[afterUser433.length - 1]
                                     : mains433[mains433.length - 1];
        }
      } catch (e433) {}
      if (aiEl && roleOf(aiEl) === 'user') { if (!userEl) userEl = aiEl; aiEl = null; }
      if (userEl && roleOf(userEl) === 'assistant' && !aiEl) { aiEl = userEl; userEl = null; }
      if (userEl && aiEl && userEl === aiEl) aiEl = null;
      if (userEl && aiEl && userEl.contains && userEl.contains(aiEl)) aiEl = null;
      if (userEl && aiEl && aiEl.contains && aiEl.contains(userEl)) userEl = null;
      if (userEl) { var ue = entryOf(userEl, 'user'); if (ue) groupEntries.push(ue); }
      var ae337 = aiEl ? entryOf(aiEl, 'assistant') : null;
      if (ae337) groupEntries.push(ae337);
      /* build337 深度思考期正文未出现:旧版aiEl只命中思考内markdown
         被isThinkingEl过滤后整条助手不存在,思考流式永不进原生,
         思考完正文出现才整段蹦出。组内有思考文本(或生成期思考头)
         即建content空+thinking的助手条,边想边显;正文长出后同组
         entryOf接管同一位置。 */
      if (!ae337 || !(ae337.msg.thinking || '').trim()) {
        var gThink337 = thinkingOf(g, aiEl || userEl); /* build433 组跨轮不把新思考挂旧正文 */
        if (!gThink337 && (dsExpectGen336 || dsGrowGen337) &&
            thinkHeaderActive337(g))
          gThink337 = '深度思考中…';
        if (gThink337 && ae337) ae337.msg.thinking = gThink337;
        else if (gThink337)
          groupEntries.push({ el: g, blk: g, msg: { role: 'assistant',
            content: '', thinking: gThink337, sources: [],
            searchInfo: '', attachments: [], liked: false,
            disliked: false } });
      }
    });
    /* path 2: standalone blocks, union of block+user+ai selectors, DOM order */
    var blockEls = visualSort(pruneNested(qAllUnion(
      (CFG.blockSelectors || []).concat(CFG.userSelectors || [], CFG.aiSelectors || []))));
    var blockEntries = [];
    blockEls.forEach(function (el) {
      if (isThinkingEl(el)) return; /* build179 */
      var role = roleOf(el) || 'assistant';
      var e = entryOf(el, role);
      if (e) blockEntries.push(e);
    });
    function roles(list) {
      var u = 0, a = 0;
      list.forEach(function (e) { if (e.msg.role === 'user') u++; else a++; });
      return { u: u, a: a };
    }
    var gr = roles(groupEntries), br = roles(blockEntries);
    /* prefer whichever path sees both roles / more turns; ties keep groups */
    if (br.u > gr.u || (br.u === gr.u && blockEntries.length > groupEntries.length)) entries = blockEntries;
    else entries = groupEntries;
    diagParts.push('组' + groupEls.length + '(U' + gr.u + '/A' + gr.a + ')');
    diagParts.push('块' + blockEls.length + '(U' + br.u + '/A' + br.a + ')');
    /* build337 组选择器全miss时思考兜底:末条是用户(或无助手)且
       页面有思考文本/生成期思考头,补一条thinking助手条,不让
       思考期整表只有用户条触发结构扫描+原生空白。已有助手条
       不补,防思考串成独立气泡。 */
    (function () {
      var lastE337 = entries[entries.length - 1];
      if (lastE337 && lastE337.msg.role !== 'user' &&
          ((lastE337.msg.content || '').trim() ||
           (lastE337.msg.thinking || '').trim())) return;
      var thinkEls337 = outermost(qAllUnion(CFG.thinkingSelectors));
      if (!thinkEls337.length) return;
      var te337 = thinkEls337[thinkEls337.length - 1];
      if (inMenuOverlay(te337)) return;
      var tt337 = thinkingOf(te337);
      if (!tt337 && (dsExpectGen336 || dsGrowGen337 || stopButton()) &&
          thinkHeaderActive337(document.body))
        tt337 = '深度思考中…';
      if (!tt337) return;
      if (entries.some(function (e) {
            return (e.msg.thinking || '').indexOf(tt337.slice(0, 60)) >= 0;
          })) return;
      entries.push({ el: te337, blk: blockAncestor(te337),
        msg: { role: 'assistant', content: '', thinking: tt337,
               sources: [], searchInfo: '', attachments: [],
               liked: false, disliked: false } });
      diagParts.push('build337思考兜底条');
    })();
    /* build431 新对话空会话:根路径(无/a/chat/s/id)且组/块路
       都没刮到消息=空会话,结构兜底不许把欢迎语/建议词刮成
       助手条,旧会话更不许靠结构路复活。 */
    var dsEmptyPage431 = !/\/a\/chat\/s\//.test(location.pathname);
    var dsEmptySession431 = dsEmptyPage431 && !entries.length;
    /* path 3: structural bubbles for whichever role selectors missed
       (Muse: both -- pink right user / grey left assistant) */
    var er = roles(entries);
    var structural = [], sUser = 0, sAi = 0;
    if (CFG.textBlocks && (er.u === 0 || er.a === 0)) {
      textBlockEntries().forEach(function (x) {
        if (x.role === 'user' && er.u > 0) return;
        if (x.role === 'assistant' && er.a > 0) return;
        entries.push({ el: x.el, msg: { role: x.role, content: x.text,
          thinking: '', sources: [], attachments: [] } });
        if (x.role === 'user') sUser++; else sAi++;
      });
      if (sUser || sAi) {
        entries = entries.slice().sort(function (x, y) {
          return visualCmp(x.el, y.el);
        });
        er = roles(entries);
      }
    }
    /* build337 结构扫描限流:全文档8000div+rect/computedStyle/
       innerText,缺角色时旧版生成期每50ms全扫=闪退。1s一次。
       build443 force(终刮/看门狗拉刮)不再绕限流——旧版绕过
       使force轮"结构用户1"、非force轮限流跳过"0·0+条数保持"
       反复跳;限流窗内复用上次结构条目(entryOf现刮内容不
       陈旧),新扫描与仍挂载的旧条目合并防虚拟列表抖动掉条,
       切会话cid不符立即重扫不复用旧会话条目。 */
    if (dsEmptySession431) dsStructCache443 = { cid: location.pathname, items: [] };
    if ((er.u === 0 || er.a === 0) && !dsEmptySession431) {
      if (Date.now() - dsStructAt337 >= 1000 ||
          dsStructCache443.cid !== location.pathname) {
        dsStructAt337 = Date.now();
        var scanned443 = structuralBubbles();
        var kept443 = dsStructCache443.cid === location.pathname
          ? dsStructCache443.items.filter(function (x) {
              return x.el && x.el.isConnected !== false &&
                !scanned443.some(function (y) { return y.el === x.el; });
            }) : [];
        structural = scanned443.concat(kept443).slice(-64);
        dsStructCache443 = { cid: location.pathname,
                             items: structural.slice() };
      } else {
        structural = dsStructCache443.items.filter(function (x) {
          return x.el && x.el.isConnected !== false;
        });
      }
      structural.forEach(function (x) {
        if (x.role === 'user' && er.u > 0) return;
        if (x.role === 'assistant' && er.a > 0) return;
        if (entries.some(function (e) { return e.el === x.el; })) return;
        var e = entryOf(x.el, x.role);
        if (e) { entries.push(e); if (x.role === 'user') sUser++; else sAi++; }
      });
      if (sUser || sAi) {
        entries = entries.slice().sort(function (x, y) {
          return visualCmp(x.el, y.el);
        });
      }
    }
    diagParts.push('结构用户' + sUser + '·结构助手' + sAi);
    /* build431 DS无visibleOnly:切新对话后旧.ds-message常留
       在DOM里隐藏,旧版照刮,新页仍显上一会话。条目与组容器
       都不可见(零尺寸/display:none)即隐藏副本,整条丢;
       虚拟列表屏外条仍有尺寸不受影响。 */
    entries = entries.filter(function (e) {
      if (visible(e.el)) return true;
      return !!(e.blk && e.blk !== e.el && visible(e.blk) &&
        ((e.msg.content || '').trim() ||
         (e.msg.thinking || '').trim() ||
         (e.msg.attachments || []).length));
    });
    /* action-row chrome scraped as a message (Kimi 分享 bubble): a turn
       whose whole content is one action word is not a message */
    entries = entries.filter(function (e) {
      var c = (e.msg.content || '').trim();
      if (e.el && inMenuOverlay(e.el)) return false;
      if (e.msg.role !== 'user' &&
          (isActionOnly(c) || isMenuChromeCombo(c, true))) return false;
      if (e.msg.role === 'user' && isMenuChromeCombo(c, false))
        return false;
      if (CFG.name && c === CFG.name) return false; /* avatar name row */
      return true;
    });
    /* build179 整表替换前按视觉序定版:组内 user/ai 先后、结构补入
       位置全按屏幕上下,baseline 坐标与此一致 */
    entries = entries.slice().sort(function (x, y) { return visualCmp(x.el, y.el); });
    /* adjacent duplicates + repetition-of-previous (nested copies):
       same role, same text, or text = previous text repeated -> drop.
       Non-adjacent same text (real repeated sends) stays. */
    /* build222 视频多加载一个:正文气泡已带视频卡,卡又被刮成空正文
       重复气泡(旧去重只比正文,空正文直接放行)。相邻同角色:空正文
       条的附件与相邻条附件同 kind+link/url/name 即重复,丢空条;
       两条都空正文且附件全同也丢后条。真多视频(附件不同)保留。 */
    function attKeys222(m) {
      return (m.attachments || []).map(function (x) {
        return (x.kind || '') + '|' + (x.link || x.url || x.name || '');
      });
    }
    entries = entries.filter(function (e, i) {
      if (!i) return true;
      var prev = entries[i - 1];
      if (prev.msg.role !== e.msg.role) return true;
      var a = (prev.msg.content || '').replace(/\s+/g, '');
      var b = (e.msg.content || '').replace(/\s+/g, '');
      if (!b && (e.msg.attachments || []).length) {
        var pk = attKeys222(prev.msg);
        if (attKeys222(e.msg).every(function (k) { return pk.indexOf(k) >= 0; }))
          return false;
      }
      if (!a || !b) return true;
      if (a === b) return false;
      if (b.length > a.length && b.length % a.length === 0 &&
          b.split(a).join('') === '') return false;
      return true;
    });
    /* build233 图片仍重复:同一张图隔着新一轮对话又在末尾多一条空正文
       图片气泡,相邻去重管不到。空正文助手条的图片(URL长token比对,
       缩略/原图不同query/尺寸仍共享hash)已出现在任一带正文助手条
       或更早空正文条里,整条丢弃;带正文真回复永不丢。 */
    function imgToks233(at) {
      if (!at || at.kind !== 'image') return null;
      var u = at.url || at.cover || '';
      if (!u) return null;
      if (/^data:/i.test(u)) return ['data:' + u.length + ':' + u.slice(64, 160)];
      var path = u.split(/[?#]/)[0];
      var toks = path.split(/[\/~_.\-]/).map(function (t) { return t.toLowerCase(); })
                     .filter(function (t) { return t.length >= 12; });
      return toks.length ? toks : (path.length > 12 ? [path.toLowerCase()] : null);
    }
    function imgSame233(a, b) {
      if (!a || !b) return false;
      return a.some(function (t) { return b.indexOf(t) >= 0; });
    }
    var bodyImg233 = [];
    entries.forEach(function (e) {
      if (e.msg.role !== 'assistant' || !(e.msg.content || '').trim()) return;
      (e.msg.attachments || []).forEach(function (at) {
        var tk = imgToks233(at); if (tk) bodyImg233.push(tk);
      });
    });
    var emptyImg233 = [];
    entries = entries.filter(function (e) {
      if (e.msg.role !== 'assistant' || (e.msg.content || '').trim() ||
          (e.msg.thinking || '').trim() || !(e.msg.attachments || []).length)
        return true;
      var drop = e.msg.attachments.every(function (at) {
        var tk = imgToks233(at);
        if (!tk) return false;
        return bodyImg233.some(function (b) { return imgSame233(tk, b); }) ||
               emptyImg233.some(function (b) { return imgSame233(tk, b); });
      });
      if (!drop) e.msg.attachments.forEach(function (at) {
        var tk = imgToks233(at); if (tk) emptyImg233.push(tk);
      });
      return !drop;
    });
    /* build294 气泡拆分根因:生成图回复在网页里是「文-图-文」一轮,
       刮取按正文块切成两条助手条,两段 blockAncestor 爬到同一组容器,
       attachmentsOf(blk) 把同一张图各带一份,原生显两个气泡各挂同图。
       修:相邻助手条同 blk(同一轮容器)或共享同一张图(imgSame233
       长token判同,缩略/原图不同query也算)即合并为一个气泡:正文按
       序拼接(互含取长防重复),附件并集去重图只留一份,思考/来源并集。
       不同轮次(中间隔用户条)不合并,真多图(附件不同且不同容器)保留。 */
    function attSame294(a, b) {
      if (!a || !b || a.kind !== b.kind) return false;
      var ka = a.link || a.url || '', kb = b.link || b.url || '';
      if (ka && kb && ka.split(/[?#]/)[0] === kb.split(/[?#]/)[0]) return true;
      if (a.kind === 'image' && imgSame233(imgToks233(a), imgToks233(b))) return true;
      return !ka && !kb && !!a.name && a.name === b.name;
    }
    function shareImg294(m1, m2) {
      return (m1.attachments || []).some(function (a) {
        return a.kind === 'image' && (m2.attachments || []).some(function (b) {
          return attSame294(a, b); });
      });
    }
    var merged294 = [];
    entries.forEach(function (e) {
      var prev = merged294[merged294.length - 1];
      /* build337 思考-only条(下一轮思考)不并入上一条已完成回复;
         文件附件-only条(ID库)不并入代码回复,附件气泡不串代码 */
      var thinkOnly337 = !(e.msg.content || '').trim() &&
                         (e.msg.thinking || '').trim() &&
                         prev && (prev.msg.content || '').trim();
      var fileOnly337 = prev && (!(prev.msg.content || '').trim() &&
          (prev.msg.attachments || []).some(function (a) { return a.kind === 'file'; }) ||
          !(e.msg.content || '').trim() &&
          (e.msg.attachments || []).some(function (a) { return a.kind === 'file'; }));
      if (prev && prev.msg.role === 'assistant' && e.msg.role === 'assistant' &&
          !thinkOnly337 && !fileOnly337 &&
          ((prev.blk && e.blk && prev.blk === e.blk) || shareImg294(prev.msg, e.msg))) {
        var pa = (prev.msg.content || '').trim(), pb = (e.msg.content || '').trim();
        var na = pa.replace(/\s+/g, ''), nb = pb.replace(/\s+/g, '');
        if (pb && na.indexOf(nb) < 0)
          prev.msg.content = (pa && nb.indexOf(na) >= 0) ? pb : (pa ? pa + '\n\n' + pb : pb);
        (e.msg.attachments || []).forEach(function (at) {
          if (!(prev.msg.attachments || []).some(function (x) { return attSame294(x, at); }))
            (prev.msg.attachments = prev.msg.attachments || []).push(at);
        });
        var ta = (prev.msg.thinking || '').trim(), tb = (e.msg.thinking || '').trim();
        if (tb && ta.indexOf(tb) < 0) prev.msg.thinking = ta ? ta + '\n\n' + tb : tb;
        (e.msg.sources || []).forEach(function (s) {
          if (!(prev.msg.sources || []).some(function (x) { return x.url === s.url; }))
            (prev.msg.sources = prev.msg.sources || []).push(s);
        });
        prev.msg.liked = prev.msg.liked || e.msg.liked;
        prev.msg.disliked = prev.msg.disliked || e.msg.disliked;
        diagParts.push('build294同轮合并');
        return;
      }
      merged294.push(e);
    });
    entries = merged294;
    /* build340 媒体按发送方归属兜底:同一附件同时挂用户条与助手
       条(组容器爬取两边都带)时用户条为准,助手条剥掉,用户发的
       图/附件视频不串到对方回复处;剥空的助手条丢弃不留空气泡。 */
    (function () {
      var userAtts340 = [];
      entries.forEach(function (e) {
        if (e.msg.role === 'user')
          (e.msg.attachments || []).forEach(function (at) {
            userAtts340.push(at);
          });
      });
      if (userAtts340.length) {
        entries.forEach(function (e) {
          if (e.msg.role !== 'assistant') return;
          var before340 = (e.msg.attachments || []).length;
          e.msg.attachments = (e.msg.attachments || []).filter(
            function (at) {
              return !userAtts340.some(function (x) {
                return attSame294(x, at);
              });
            });
          if (e.msg.attachments.length < before340)
            diagParts.push('build340用户媒体去串');
        });
        entries = entries.filter(function (e) {
          return e.msg.role === 'user' ||
            (e.msg.content || '').trim() ||
            (e.msg.thinking || '').trim() ||
            (e.msg.attachments || []).length;
        });
      }
    })();
    /* build307 连续两个回复都有图片会串:上一回复的附件(视频卡/图)
       被附件容器爬取带进下一回复,下一回复自有图片之外多挂一份
       上一条的。修:与上一条助手回复比对附件身份(attSame294),
       本条有自有附件时,重复的上条附件剥掉只留自有;本条只有
       重复附件(真重复发送/同轮拆分)不剥,防误删。六桥统一。 */
    var lastAsst307 = null;
    entries.forEach(function (e) {
      if (e.msg.role !== 'assistant') return;
      var atts307 = e.msg.attachments || [];
      if (lastAsst307 && atts307.length > 1) {
        var prevAtts307 = lastAsst307.msg.attachments || [];
        var own307 = atts307.filter(function (at) {
          return !prevAtts307.some(function (x) { return attSame294(x, at); });
        });
        if (own307.length && own307.length < atts307.length) {
          e.msg.attachments = own307;
          diagParts.push('build307连续图片去串');
        }
      }
      lastAsst307 = e;
    });
    /* build433 轮次隔离终守卫:末条助手正文与上一轮助手逐字相同、
       中间隔着用户条、本条思考与上一轮不同,且(生成预期中或思考
       刚流式变化)=新轮正文未出、旧正文被误挂,正文置空只留思考,
       不把上一轮答案重发成新泡。生成结束思考静止>4s后不再置空,
       真·逐字重复回答(连发你好)恢复显示,不永久误删。同一DOM
       节点被两轮共用(el相同)无条件置空。条数不变,regenerate
       的assistantEntry下标与历史条不受影响。 */
    (function () {
      var last433 = entries[entries.length - 1];
      if (!last433 || last433.msg.role !== 'assistant') return;
      var body433 = (last433.msg.content || '').trim();
      var think433 = (last433.msg.thinking || '').trim();
      if (!body433) return; /* build433 思考被刮空时锁存仍须压住旧正文 */
      var prevAsst433 = null, sawUser433 = false;
      for (var i433 = entries.length - 2; i433 >= 0; i433--) {
        if (entries[i433].msg.role === 'user') { sawUser433 = true; continue; }
        if (sawUser433) { prevAsst433 = entries[i433]; break; }
      }
      if (!prevAsst433) return;
      var norm433 = function (s) { return String(s || '').replace(/\s+/g, ''); };
      if (norm433(body433) !== norm433(prevAsst433.msg.content)) return;
      if (think433 &&
          norm433(think433) === norm433(prevAsst433.msg.thinking)) return;
      if (think433) {
        var sig433 = hash(think433);
        if (sig433 !== dsThinkSig433.sig)
          dsThinkSig433 = { sig: sig433, at: Date.now() };
      }
      var active433 = dsExpectGen336 || dsGrowGen337 ||
        (!dsDoneLatched443() && stopButton()) || /* build443 定稿后残留停止钮不续旧正文隔离 */
        Date.now() - dsThinkSig433.at < 4000 ||
        (last433.el && prevAsst433.el && last433.el === prevAsst433.el);
      /* build433 隔离锁存:生成证据在思考停顿期会抖动熄灭
         (dsGrowGen靠2.7s增长窗),旧版active一灭旧正文就回来、
         思考再动又置空,正文与原生计数随之翻转。本轮已判定
         误挂后锁存到正文真变/新用户轮次,或生成停且思考静止
         >=8s才释放(真逐字重复回答仍恢复,不永久误删) */
      var userN433 = entries.filter(function (e) {
        return e.msg.role === 'user';
      }).length;
      var latch433 = dsGuardLatch433 &&
        dsGuardLatch433.cid === location.pathname &&
        dsGuardLatch433.userN === userN433 &&
        dsGuardLatch433.body === hash(norm433(body433));
      if (latch433 && think433 && !active433 &&
          Date.now() - dsThinkSig433.at >= 8000) {
        dsGuardLatch433 = null; latch433 = false;
      }
      if (active433 || latch433) {
        last433.msg.content = '';
        dsGuardLatch433 = { cid: location.pathname, userN: userN433,
                            body: hash(norm433(body433)) };
        diagParts.push('build433旧正文隔离');
      }
    })();
    /* build433 条数迟滞+末条单调保持,见dsStabilize433 */
    entries = dsStabilize433(entries,
      /* build443 定稿锁存窗内残留停止钮不算生成证据,否则条数
         保持被拉到45s+46s定时重刮,定稿后无谓看门狗 */
      !dsDoneLatched443() &&
        (dsExpectGen336 || dsGrowGen337 || !!stopButton()),
      Date.now(), diagParts);
    lastEntries = entries;
    var messages = entries.map(function (e, i) {
      e.msg.messageId = (e.msg.role === 'user' ? 'u_' : 'a_') + i;
      return e.msg;
    });
    /* build337 切到另一条已存对话才清生成预期(新对话发送后cid由
       /变/a/chat/s/不算切换,不误杀本轮生成态) */
    if (dsLastCid337 && dsLastCid337 !== location.pathname &&
        !(dsLastCid337.length <= 1 &&
          location.pathname.indexOf('/a/chat/s/') === 0)) {
      /* 切到另一会话/回根路径空会话都清;唯新对话首发
         /->/a/chat/s/id不清本轮生成预期 */
      dsExpectGen336 = false; dsGrowGen337 = false;
      dsSigRing337 = []; dsMaxSigLen337 = 0; dsLastGrowText337 = '';
      dsPendingPost337 = null;
      dsThinkSig433 = { sig: '', at: 0 }; /* build433 切会话清思考签名,不跨会话误判 */
    }
    dsLastCid337 = location.pathname;
    /* build336/337 末条助手签名变化=流式增长,续生成态+重置终刮
       计时。337扩:①思考-only条也算增长(旧版思考期无助手条,
       dsExpectGen 1.7s过期gen翻0,原生提前定案);②网页直发靠
       前缀增长置dsGrowGen337;③A/B截断帧翻转(签名在近6轮环内
       且不更长)不续期,防终刮/钉底环永不收尾死循环。 */
    /* build443 网页直发新一轮:用户条数超定稿时即逃逸锁存
       (末条还是用户、助手未出时也要逃逸,不能等增长判定) */
    var userN443 = messages.filter(function (m) {
      return m.role === 'user';
    }).length;
    if (dsDoneLatched443() && userN443 > dsDone443.userN)
      dsNewRound443();
    if (messages.length &&
        messages[messages.length - 1].role !== 'user') {
      var last336 = messages[messages.length - 1];
      /* 智能搜索阶段正文/思考不动但searchInfo/来源在变,也算增长续期 */
      var growText337 = (last336.content || '') + '|' +
                        (last336.thinking || '') + '|' +
                        (last336.searchInfo || '') + '|' +
                        ((last336.sources || []).length);
      var sig336 = hash(growText337);
      if (sig336 !== dsLastAsstSig336) {
        var flip337 = dsSigRing337.indexOf(sig336) >= 0 &&
                      growText337.length <= dsMaxSigLen337;
        var prefixGrow337 = dsLastGrowText337.length > 0 &&
          growText337.length > dsLastGrowText337.length &&
          growText337.indexOf(dsLastGrowText337.slice(0, 200)) === 0;
        dsSigRing337.push(sig336);
        while (dsSigRing337.length > 6) dsSigRing337.shift();
        if (growText337.length > dsMaxSigLen337)
          dsMaxSigLen337 = growText337.length;
        dsLastAsstSig336 = sig336;
        dsLastGrowText337 = growText337;
        /* build443 定稿锁存窗内:结构抖动截断帧回满帧等非实质
           变化不续期、不重arm终刮、不拉回gen=1(内容变化仍
           照常post);超定稿最大长64字=真有新内容在长,逃逸
           恢复正常生成判定。flip环只有6轮,抖动签名出环后
           回满帧旧版会被当prefixGrow误判续期,此守卫兜底。 */
        var latched443 = dsDoneLatched443();
        if (latched443 && growText337.length > dsDone443.maxLen + 64) {
          dsClearDone443(); latched443 = false;
        }
        if (latched443) {
          dsExpectGen336 = false; dsGrowGen337 = false;
        } else if (!flip337 && (dsExpectGen336 || dsGrowGen337 || prefixGrow337)) {
          if (prefixGrow337) dsGrowGen337 = true;
          dsLastGrowAt336 = Date.now();
          dsArmFinalScrape336();
        }
      }
    }
    var gen = isGenerating();
    /* build443 定稿帧(gen真->假且末条助手,同原生done判定)
       置12s锁存并清生成预期;锁存窗内gen恒假不重复刷新锁存,
       到期后残留指示若还在才恢复旧判定 */
    if (dsPrevGen443 && !gen && messages.length &&
        messages[messages.length - 1].role !== 'user') {
      dsDone443 = { at: Date.now(), cid: location.pathname,
                    userN: userN443,
                    maxLen: Math.max(dsMaxSigLen337,
                                     dsLastGrowText337.length) };
      dsExpectGen336 = false; dsGrowGen337 = false;
    }
    dsPrevGen443 = gen;
    if (dsDoneLatched443()) diagParts.push('build443定稿锁存');
    diagParts.push('gen' + (gen ? 1 : 0));
    daNormAtts460(messages);
    var payload = { list: messages, conversationId: location.pathname, generating: gen,
                    cloud: checkCloud() };
    /* build337 签名不再JSON.stringify全表(含附件base64巨串每50ms
       拼一遍):逐条role/正文思考长+哈希/附件身份拼签名,变化
       判定不变,内存峰值大降。 */
    /* 签名须覆盖全文/来源标题链/附件cover与id:旧版正文只
       采样头尾256字,同长中段改动(选项/代码中段)被哈希吞;
       来源只数个数,同数来源标题/链接补齐不发;附件不含
       cover,视频封面迟到不发。hash()全文O(n)远低于刮取本身 */
    var h = hash(payload.conversationId + '|' + (gen ? 1 : 0) + '|' +
      messages.map(function (m) {
        return m.role + ':' + hash(m.content || '') + ':' +
          hash(m.thinking || '') + ':' +
          (m.searchInfo || '') + ':' +
          (m.attachments || []).map(function (a) {
            var u = a.url || '';
            var cv443 = a.cover || '';
            return a.kind + '/' + (a.name || '') + '/' + (a.id || '') +
                   '/' + u.length + '/' +
                   hash(u.slice(0, 64) + u.slice(-64)) + '/' +
                   cv443.length + '/' +
                   hash(cv443.slice(0, 64) + cv443.slice(-64)) +
                   '/' + (a.blob ? 1 : 0);
          }).join(',') + ':' +
          (m.sources || []).map(function (s) {
            return hash((s.title || '') + '|' + (s.url || '') + '|' +
                        (s.site || ''));
          }).join(',') + ':' +
          (m.liked ? 1 : 0) + (m.disliked ? 1 : 0);
      }).join(';'));
    /* build337 提交限流防重复/巨型连发:生成期非force最多150ms
       一发(最新payload暂存到点发,不丢尾);force同签名120ms内
       重复终刮不重发整表(原生零提交也省一轮全表处理)。 */
    var nowPost337 = Date.now();
    /* build431 空会话信号不许被哈希/限流吞:会话id变了或
       根路径空表,强制发整表(含空list),原生才清旧会话。 */
    var dsCidChanged431 = !!window.__daDsPostedCid431 &&
      window.__daDsPostedCid431 !== location.pathname;
    if (dsCidChanged431 ||
        (dsEmptyPage431 && messages.length === 0 &&
         window.__daDsPostedCid431 !== location.pathname))
      force = true;
    if (h !== lastMsgHash || force) {
      if (!force && gen && nowPost337 - dsPostAt337 < 150) {
        dsPendingPost337 = { payload: payload, h: h };
        if (!dsPendingTimer337) {
          dsPendingTimer337 = setTimeout(function () {
            dsPendingTimer337 = null;
            var pp337 = dsPendingPost337; dsPendingPost337 = null;
            if (pp337 && pp337.h !== lastMsgHash &&
                pp337.payload.conversationId === location.pathname) {
              lastMsgHash = pp337.h; dsPostAt337 = Date.now();
              window.__daDsPostedCid431 = pp337.payload.conversationId;
              post('messages', pp337.payload);
            }
          }, 160);
        }
      } else if (!(force && h === lastMsgHash &&
                   (nowPost337 - dsPostAt337 < 120 ||
                    /* build443 定稿锁存窗内同签名force刮(看门狗/
                       终刮重复轮)不重发整表;内容真变h不同照发,
                       切会话信号dsCidChanged431不压 */
                    (!dsCidChanged431 && dsDoneLatched443())))) {
        dsPendingPost337 = null;
        lastMsgHash = h; dsPostAt337 = nowPost337;
        window.__daDsPostedCid431 = location.pathname;
        post('messages', payload);
      }
    }
    var diag = CFG.name + ' 刮取 ' + diagParts.join(' · ') +
      ' · 消息' + messages.length + ' · 输入框' + (composer() ? '有' : '无') +
      ' · 登录拦截' + (loginBlocked() ? '有' : '无') + ' · ' + location.pathname;
    if (diag !== lastDiag) { lastDiag = diag; post('diagnostic', diag); }
    /* build433 性能状态:稳定轮次驱动schedule自适应间隔 */
    dsPerf433.stableRounds = (h === dsPerf433.lastHash)
      ? dsPerf433.stableRounds + 1 : 0;
    dsPerf433.lastHash = h;
    dsPerf433.scrapedVer = verAtStart433;
    dsPerf433.lastCount = messages.length;
    dsPerf433.lastDiag = diag;
    dsPerf433.lastGen = gen;
    dsPerf433.lastScrapeAt = Date.now();
    dsPerf433.cid = location.pathname;
    return { count: messages.length, diag: diag };
  }

  function loginBlocked() {
    var words = CFG.loginBlockedWords || [];
    if (!document.body) return false;
    var text = document.body.innerText || document.body.textContent || '';
    var hit = false; window.__daBlockHint422 = '';
    for (var i = 0; i < words.length; i++) if (text.indexOf(words[i]) >= 0) { hit = true; break; }
    /* build422 验证码单独分类:无输入框时页面出现验证码/人机验证,
       原生与网页层明示去登录层手动完成,不再笼统卡三点 */
    if (!hit && /验证码|人机验证|captcha|verify you are human|are you a robot/i.test(text)) {
      hit = true;
      window.__daBlockHint422 = '网页版出现验证码，请展开网页版手动完成';
    }
    if (!hit) return false;
    /* only when actually stuck on a login page, not a usable chat (Gemini anon) */
    return !composer() || /accounts\.google\.com|auth/.test(location.host + location.pathname);
  }
  function checkLoginBlocked() {
    /* 降噪:loginBlocked只在状态翻转为拦截时post一次,不再8秒重发 */
    if (!loginBlocked()) { lastBlockedPost = 0; return false; }
    if (!lastBlockedPost) {
      lastBlockedPost = 1;
      post('loginBlocked', window.__daBlockHint422 || CFG.loginBlockedHint || '网页版登录被拦截');
    }
    return true;
  }
  function checkLogin() {
    if (checkLoginBlocked()) return true;
    /* build286 登录态统一六家:Muse口径推广。旧五家页面残留
       「登录」字样按钮+气泡未刮到就判needLogin(豆包已登录显
       未登录),且composer()拿隐藏副本也算有输入框。改:只认可
       见输入框;有可见输入框无可见密码=已登录,登录字样不挡;
       无可见输入框且(密码框/登录页/登录钮)才needLogin。 */
    var comp286 = composer();
    var hasComposer = !!(comp286 && visible(comp286));
    var pwd = null;
    var pwds = document.querySelectorAll('input[type="password"]');
    for (var pi = 0; pi < pwds.length; pi++) if (visible(pwds[pi])) { pwd = pwds[pi]; break; }
    var loginBtn = findByText(CFG.loginWords);
    /* DS登录路径是/sign_in,旧正则sign-in/signin都匹配不上 */
    var onLoginPage = /login|sign[-_]?in|auth/.test(location.pathname);
    /* build289 登录证据:输入框一时认不到时,可见发送/停止钮或
       已渲染消息气泡同样是已进对话实证,不许残留登录字样把
       已登录打回needLogin并连刮取一起拦掉(schedule见0即return) */
    var chatEv289 = hasComposer;
    if (!chatEv289 && !pwd) {
      try { chatEv289 = !!(qVisible(CFG.sendSelectors) ||
                           qVisible(CFG.stopSelectors)); } catch (e289b) {}
    }
    if (!chatEv289 && !pwd) {
      try {
        var blocks289 = qAllUnion((CFG.groupSelectors || [])
          .concat(CFG.userSelectors || []).concat(CFG.aiSelectors || []));
        for (var bi289 = 0; bi289 < blocks289.length; bi289++)
          if (visible(blocks289[bi289]) && txt(blocks289[bi289]).length > 0) {
            chatEv289 = true; break;
          }
      } catch (e289c) {}
    }
    /* 登录页上即使有类输入框元素,只要密码框/登录钮在场就是
       未登录,不许composer证据覆盖 */
    /* DS会话过期常在对话页上弹登录层(密码框+登录钮同现,
       输入框还在):旧版判-1确认中永不needLogin,schedule还
       照刮旧会话。密码框与登录钮同现即未登录,不看路径 */
    var state286 = ((onLoginPage && (pwd || loginBtn)) ||
                    (pwd && loginBtn)) ? 0
      : ((hasComposer || chatEv289) && !pwd) ? 1
      : ((!hasComposer && !chatEv289 && (pwd || onLoginPage || loginBtn)) ? 0 : -1);
    /* 降噪:diag/needLogin/loggedIn只在登录态翻转时post,
       不再loggedIn每3秒/needLogin每8秒重发刷原生日志 */
    var flipped286 = window.__daLoginState286 !== state286;
    if (flipped286) {
      window.__daLoginState286 = state286;
      post('diagnostic', 'build286 登录态判定 ' + CFG.name + ' state=' + state286 +
        ' composer=' + (hasComposer ? 1 : 0) + ' ev289=' + (chatEv289 ? 1 : 0) + ' pwd=' + (pwd ? 1 : 0) +
        ' loginBtn=' + (loginBtn ? 1 : 0) + ' path=' + location.pathname);
    }
    if (state286 === 0) {
      daEnsureLoginPoll347(); /*347 未登录恢复轮询*/
      if (flipped286) post('needLogin', {});
      return true;
    }
    if (state286 === 1) { daStopLoginPoll347(); if (flipped286) post('loggedIn', {}); } /*347 登录后清理轮询*/
    return false;
  }

  function diagnostic() {
    var conv = qAll(CFG.convSelectors);
    var r = scrapeMessages(false);
    var side = scrapeSideItems(false);
    post('diagnostic', CFG.name + ' 网页桥：会话 ' + conv.els.length +
      '（' + (conv.sel || '未命中') + '）· 左侧功能 ' + side.length +
      ' · 云电脑 ' + (cloudMode() ? '开' : '关') + ' · ' + r.diag);
    /* sync native toggle buttons with actual web state on load */
    dsToggleSync(true);
  }

  function schedule(records433) {
    /* build433 mutation版本号:无变化重复调用靠它跳过全刮;
       无参调用(图片下载完成等显式请求)强制失效缓存 */
    if (records433 && records433.length)
      dsPerf433.mutVer += records433.length;
    else if (!records433) dsPerf433.mutVer++;
    /* build311 接收延迟不一致根因(2026-12-29真机录屏:有时迟迟不来
       有时整段蹦):豆包build232已修50ms节流,其余五家仍是旧
       debounce——每来mutation就clearTimeout重置250ms,流式输出
       mutation不断,刮取被饿到900ms才放行一轮,增量攒成一截一截
       到原生;生成停顿>250ms时又立刻刮到,所以快慢全看相位。
       六桥统一豆包口径:50ms尾随节流,已排队不重置,到点刮最新
       DOM;生成中只刮消息,不刮会话/侧栏/登录/cloud全扫。 */
    if (timer) return; /*347 schedule合并节流:尾随不重置防饿死,等待期mutation合并一轮*/
    if (window.__daSched347 && Date.now() - window.__daSched347 < 50) return; /*347 重注入双闭包合并*/
    window.__daSched347 = Date.now(); /*347*/
    scheduleSince = Date.now();
    /* build433 自适应间隔:有增量50ms(流式感知不变),生成期
       稳定退120ms,闲置稳定退300ms;增量一到stableRounds清零
       下一轮回50ms。旧版恒50ms */
    var genProxy433 = dsExpectGen336 || dsGrowGen337 || wasGenerating;
    var delay433 = dsPerf433.stableRounds === 0 ? 50
      : genProxy433 ? 120 : 300;
    timer = setTimeout(function () {
      timer = null; scheduleSince = 0; window.__daSched347 = null; /*347*/
      var gen0 = isGenerating();
      if (!gen0) { checkCloud(); if (checkLogin()) return; }
      /* build337 生成期每轮刮前钉底+400ms钉底环兜底(无mutation时
         尾部也不脱离底部);非生成期停环不抢翻历史 */
      if (gen0 || dsExpectGen336) { dsPinLoop337(true); dsScrollBottom337(false); }
      else dsPinLoop337(false);
      scrapeMessages(false);
      if (!gen0 && Date.now() - (schedule._sideAt346 || 0) > 800) {
        schedule._sideAt346 = Date.now(); /* build346 会话/侧栏全扫800ms节流同豆包 */
        try { scrapeConversations(false); } catch (e351) { post('diagnostic','build351 历史刮取异常 '+(e351&&e351.message)); }
            try { scrapeSideItems(false); } catch (e351) {} /* build351 左卡不因单路异常空白 */
        try { dsToggleSync(false); } catch (e351) {} /* 网页手动切开关回读原生 */
      }
      var gen = isGenerating();
      if (wasGenerating && !gen) {
        /* generation ended: final full scrape (forced, twice) so long
           replies/code blocks are not left at a truncated streaming frame */
        /* build337 终刮前滚底等尾部渲染,防截断帧定案 */
        daLater346('final250', function () { dsScrollBottom337(true); scrapeMessages(true); }, 250); /* build311 终局补刮900/2400->250/900同豆包,回复收尾不等 */
        daLater346('final900', function () { dsScrollBottom337(true); scrapeMessages(true); }, 900);
      }
      wasGenerating = gen;
    }, delay433);
  }
  function startObserver() {
    if (!document.body) return;
    if ((observer || window.__daObserver347) && window.__daObsBody346 === document.body) { daEnsureLoginPoll347(); return; } /*347 Observer单例守卫*/
    if (observer) { try { observer.disconnect(); } catch (e346) {} observer = null; }
    if (window.__daObserver347) { try { window.__daObserver347.disconnect(); } catch (e347) {} window.__daObserver347 = null; } /*347*/
    window.__daObsBody346 = document.body;
    observer = new MutationObserver(schedule);
    window.__daObserver347 = observer; /*347*/
    observer.observe(document.body, { childList: true, subtree: true, characterData: true });
    /* 生成心跳:长生图/长思考无 DOM 变异时 MutationObserver
       不触发,原生只见旧 generating 标志。生成中每 4 秒补刮
       一轮(哈希去重不刷屏)+报进展心跳,长回复看门狗按
       「距上次进展」判活,不按总时长硬杀。 */
    if (!window.__daGenBeat443) {
      window.__daGenBeat443 = setInterval(function () {
        try {
          if (isGenerating()) {
            post('genProgress443', { generating: true, at: Date.now() });
            scrapeMessages(false);
          }
        } catch (e443) {}
      }, 4000);
    }
    if (!window.__daDsBlur431) {
      window.__daDsBlur431 = 1;
      document.addEventListener('visibilitychange', function () {
        if (document.hidden) dsBlurComposer431();
      });
    }
    /* build286 登录态5秒复查:登录完成/输入框迟到时页面可能无变异,
       只靠MutationObserver永远等不到下一次判定 */
    daEnsureLoginPoll347(); /*347 登录轮询单例,登录后清理*/
  }

  function clickConv(id) {
    var links = document.querySelectorAll('a[href]');
    for (var i = 0; i < links.length; i++) {
      if ((links[i].getAttribute('href') || '') === id) { links[i].click(); return true; }
    }
    var found = qAll(CFG.convSelectors);
    for (var j = 0; j < found.els.length; j++) {
      var title347 = String(id).replace(/^idx_\d+_/, '');
      var line347 = txt(found.els[j]).split('\n')[0].trim();
      if (line347 === title347 || (title347.length >= 90 && line347.indexOf(title347) === 0)) { found.els[j].click(); return true; } /*347 标题精确相等*/
    }
    return false;
  }
  /* build340 六家删除真生效。build339 真机 DeepSeek
     stage=menu-no-item 试=contextmenu,longpress:more 路根本没生成,
     即行内更多钮没被定位到。339 的 more339 只认行内
     button/icon/svg 且要求尺寸>=8、中心在行右55%、单次扫描:
     钮在 <a> 外的同行兄弟节点、hover 才露(display:none/零尺寸,
     合成 hover 无坐标且触发不了 CSS :hover)、哈希类名 div 图标钮
     全被过滤;豆包/Muse 同类菜单没找到删除。340 改:
     ①不点开会话:行域向上扩到不含别会话的最高祖先(钮常是链接的
       兄弟),标记行域注入 reveal 样式拉回 opacity/visibility;
       候选多路:标签/aria-haspopup/选择器/elementFromPoint 行右端/
       svg 图标/行内任意小方块(cursor:pointer),零尺寸隐藏钮也收
       (合成点击对 display:none 元素照样触发 React 处理器),
       按最右优先排序,前三个候选逐个试,不只试第一个。
     ②真实指针序列:带坐标 hover(pointerover/mouseover/mouseenter/
       pointermove/mousemove 到行右端+祖先链)后轮询等钮露出来再扫;
       点击 pointerdown/mousedown/pointerup/mouseup/click 全序列
       (PointerEvent+坐标+buttons),另备 touch 序列与纯 click 路;
       contextmenu/longpress 带坐标打在行域上;点击 capture 阶段
       preventDefault 挡住钮在 <a> 内时冒泡导航点开会话(不 stop,
       菜单处理器照常收到)。
     ③菜单 portal 轮询:容器含 role=menu/listbox、menu/dropdown/
       popover/popup/portal/overlay 类、Radix popper、body 末尾直子
       portal 与行域本身;菜单项只认精确白名单(删除/删掉/Delete
       及删除对话/移入回收站等整词,逐行文本比对防快捷键后缀),
       开菜单前快照排除全局同名,残留菜单贴近本行才认;别会话行内
       同名元素不点。每路等 1.5s 轮询,路间 Escape 关残留。
     ④确认弹窗限定 daConfirmDelete340:只点删除类弹窗(dialog/
       alertdialog/aria-modal/modal 类,或含删除文案且有取消钮的
       popconfirm/portal)内的精确白名单钮,轮询等弹窗,不全局找。
     ⑤回读行消失才成功:daDeleteOne334 连续两轮列表无此行(同 id
       归一比对)且删前在列表/请求2xx/确认已点之一才报成功。
     主聊天 muse-main 入口即拒,不碰。诊断 stage 保留
     (row-not-found/menu-no-item)+试过的路+钮数+菜单文本样本。 */
  /* build347 只删真实cid/去重节流/发送幂等共用件(六桥同口径)。
     虚拟键local:无真实cid不开菜单;id只认精确相等或路径段相等,
     不用endsWith/includes后缀误判;pendingDelete防重入;
     发送同文本+附件签名3s短窗只发一次;登录轮询单例登录后清理。 */
  function daIsVirtual347(id) { /*347*/
    return /^local:/i.test(String(id || ''));
  }
  function daSeg347(s) { /*347 路径末段(裸cid即本身) */
    s = String(s == null ? '' : s).replace(/^muse-row:/, '');
    try { s = new URL(s, location.href).pathname; } catch (e) {}
    s = s.replace(/[?#].*$/, '').replace(/\/+$/, '');
    var parts = s.split('/').filter(function (p) { return p; });
    var seg = parts.length ? parts[parts.length - 1] : '';
    try { seg = decodeURIComponent(seg); } catch (e2) {}
    return seg;
  }
  function daExactId347(a, b) { /*347 精确/路径段相等,后缀不算 */
    if (a == null || b == null) return false;
    var sa = String(a), sb = String(b);
    if (!sa || !sb) return false;
    if (daIsVirtual347(sa) || daIsVirtual347(sb)) return sa === sb;
    if (sa === sb) return true;
    var na = daIdNorm340(sa), nb = daIdNorm340(sb);
    if (na && na === nb) return true;
    var ga = daSeg347(sa), gb = daSeg347(sb);
    if (!ga || ga !== gb) return false;
    if (/^(chat|c|app|main|new|home|index)$/i.test(ga)) return false;
    return sa.indexOf('/') >= 0 || sb.indexOf('/') >= 0 ||
      /^muse-row:/.test(sa) || /^muse-row:/.test(sb);
  }
  function daPathHasSeg347(path, id) { /*347 路径段集合查id */
    var seg = daSeg347(id);
    if (!seg) return false;
    var set = new Set(String(path || '').split('/').filter(Boolean));
    return set.has(seg);
  }
  function daPendingSet347() { /*347 pendingDelete集合 */
    if (!window.__daPendingDelete347)
      window.__daPendingDelete347 = new Set();
    return window.__daPendingDelete347;
  }
  function daPendingAdd347(id) { /*347 已在删/排队返回false防重入 */
    var s = daPendingSet347(), k = String(id || '');
    if (s.has(k)) return false;
    s.add(k); return true;
  }
  function daPendingDel347(id) { /*347 */
    try { daPendingSet347().delete(String(id || '')); } catch (e) {}
  }
  function daAttachSig347(files) { /*347 附件签名:名/类型/长度/首尾哈希 */
    return (files || []).map(function (f) {
      var b = String((f && (f.b64 || f.data)) || '');
      var h = 0, sample = b.slice(0, 64) + b.slice(-64);
      for (var i = 0; i < sample.length; i++)
        h = ((h << 5) - h + sample.charCodeAt(i)) | 0;
      return [(f && f.name) || '', (f && (f.mime || f.type)) || '',
        b.length, h].join(':');
    }).join('|');
  }
  function daSendOnce347(key) { /*347 同键3s短窗只发一次 */
    var now = Date.now();
    var m = window.__daSendOnce347 ||
      (window.__daSendOnce347 = new Map());
    if (m.has(key) && now - m.get(key) < 3000) return false;
    m.set(key, now);
    if (m.size > 64) m.forEach(function (at, k) {
      if (now - at >= 3000) m.delete(k);
    });
    return true;
  }
  function daSendRelease347(key) { /*347 明确未发出时释放幂等键*/
    try { if (window.__daSendOnce347) window.__daSendOnce347.delete(key); }
    catch (e) {}
  }
  function daStopLoginPoll347() { /*347 登录后清理轮询 */
    if (window.__daLoginPoll347) clearInterval(window.__daLoginPoll347);
    if (window.__daLoginPoll286) clearInterval(window.__daLoginPoll286);
    window.__daLoginPoll347 = null;
    window.__daLoginPoll286 = null;
  }
  function daEnsureLoginPoll347() { /*347 登录轮询单例 */
    if (window.__daLoginPoll347 || window.__daLoginPoll286) return;
    if (window.__daLoginState286 === 1) return;
    try {
      if (typeof lastLoginState !== 'undefined' &&
          lastLoginState === 'in') return;
    } catch (e) {}
    window.__daLoginPoll347 = setInterval(function () {
      try {
        var need347 = checkLogin();
        var logged347 = window.__daLoginState286 === 1;
        try {
          if (typeof lastLoginState !== 'undefined' &&
              lastLoginState === 'in') logged347 = true;
        } catch (e2) {}
        if (!need347 && logged347) daStopLoginPoll347(); /*347*/
      } catch (e3) {}
    }, 5000);
  }
  function daNorm340(s) {
    return String(s == null ? '' : s).replace(/\s+/g, '')
      .replace(/[›»>…·]+$/, '');
  }
  function daText340(el) {
    return el ? (el.innerText || el.textContent || '') : '';
  }
  function daRect340(el) {
    try { return el.getBoundingClientRect(); }
    catch (e) {
      return { left: 0, top: 0, right: 0, bottom: 0, width: 0, height: 0 };
    }
  }
  function daVis340(el) {
    if (!el) return false;
    var r = daRect340(el);
    if (r.width <= 0 || r.height <= 0) return false;
    try {
      var st = daStyle346(el);
      if (st.display === 'none' || st.visibility === 'hidden') return false;
    } catch (e) {}
    return true;
  }
  /* build341 DeepSeek删除要点补齐:清空全部类永不点(菜单/确认同) */
  function daBadWord341(t) {
    return /清空全部|清空所有|删除全部|删除所有|全部删除|全部清空|clear\s*all|delete\s*all/i
      .test(String(t || ''));
  }
  function daWords340(words) {
    var w = (words || []).slice(), j = w.join('|');
    if (/删除|删掉|Delete/i.test(j))
      w = w.concat(['删除', '删掉', '删除对话', '删掉对话', '删除聊天',
        '删除会话', '删除此对话', '删除这个对话', '删除该对话',
        '删除这条对话', '删除此聊天', '移入回收站', '移到回收站',
        '放入回收站', 'Delete', 'Delete chat', 'Delete conversation',
        'Move to trash']);
    if (/重命名|Rename/i.test(j))
      w = w.concat(['修改名称', '编辑名称', 'Rename chat', 'Edit name']);
    var seen = {}, out = [];
    w.forEach(function (x) {
      var k = daNorm340(x).toLowerCase();
      if (k && !seen[k]) { seen[k] = 1; out.push(x); }
    });
    return out;
  }
  function daIdNorm340(s) {
    s = String(s == null ? '' : s);
    try {
      var u = new URL(s, location.href);
      s = u.pathname + u.search;
    } catch (e) {}
    return s.replace(/\/+$/, '');
  }
  function daSameConv340(c, id) { /*347 精确id/路径段,不后缀误判 */
    if (!c || c.id == null) return false;
    return daExactId347(c.id, id) ||
      !!(c.href && daExactId347(c.href, id));
  }
  function daEv340(el, type, x, y, button, pointerType) {
    var down = /down|contextmenu/.test(type);
    var opts = { bubbles: true, cancelable: true, view: window,
      clientX: x, clientY: y, screenX: x, screenY: y,
      button: button || 0,
      buttons: down ? (button === 2 ? 2 : 1) : 0,
      pointerId: 1, pointerType: pointerType || 'mouse',
      isPrimary: true, detail: type === 'click' ? 1 : 0 };
    try {
      el.dispatchEvent((type.indexOf('pointer') === 0 && window.PointerEvent)
        ? new PointerEvent(type, opts) : new MouseEvent(type, opts));
    } catch (e) {
      try { el.dispatchEvent(new MouseEvent(type, opts)); } catch (e2) {}
    }
  }
  function daHover340(el, x, y) {
    if (!el) return;
    var r = daRect340(el);
    if (x == null) x = r.left + r.width / 2;
    if (y == null) y = r.top + r.height / 2;
    var n = el;
    for (var i = 0; i < 7 && n && n !== document.body; i++) {
      ['pointerover', 'mouseover', 'pointerenter', 'mouseenter',
       'pointermove', 'mousemove'].forEach(function (t) {
        daEv340(n, t, x, y, 0, 'mouse'); });
      n = n.parentElement;
    }
  }
  /* 真实指针全序列;mode: mouse / touch / click(纯 el.click) */
  function daPress340(el, mode, fx, fy) {
    if (!el) return;
    var r = daRect340(el);
    var x = r.width > 0 ? r.left + r.width / 2 : (fx != null ? fx : r.left);
    var y = r.height > 0 ? r.top + r.height / 2 : (fy != null ? fy : r.top);
    daHover340(el, x, y);
    if (mode === 'click') { try { el.click(); } catch (e) {} return; }
    var pt = mode === 'touch' ? 'touch' : 'mouse';
    if (mode === 'touch') {
      try {
        el.dispatchEvent(new TouchEvent('touchstart', { bubbles: true,
          cancelable: true, touches: [new Touch({ identifier: 1,
            target: el, clientX: x, clientY: y })] }));
      } catch (e) {}
    }
    ['pointerdown', 'mousedown', 'pointerup', 'mouseup', 'click']
      .forEach(function (t) { daEv340(el, t, x, y, 0, pt); });
    if (mode === 'touch') {
      try {
        el.dispatchEvent(new TouchEvent('touchend', { bubbles: true,
          cancelable: true, touches: [] }));
      } catch (e) {}
    }
  }
  function daEscape340() {
    daRoots346().forEach(function (r346) {
      var d346 = r346.body ? r346 : (r346.host ? r346.host.ownerDocument : null);
      if (!d346 || !d346.dispatchEvent) return;
      try {
        d346.dispatchEvent(new KeyboardEvent('keydown',
          { key: 'Escape', code: 'Escape', keyCode: 27, bubbles: true }));
        d346.dispatchEvent(new KeyboardEvent('keyup',
          { key: 'Escape', code: 'Escape', keyCode: 27, bubbles: true }));
      } catch (e) {}
    });
  }

  /* build346 侧栏白名单/跨根菜单/删除取消/缓存上限共用件(六桥同口径)。
     sideItems只留新建/搜索/历史/账号设置;探索智能体模型插件项目
     帮助升级下载会员推广等一律不进。豆包云电脑是胶囊定位内部入口
     (原生不上左卡),保留kind=cloud防砍功能,其余五家不收。 */
  function daSideKind346(label, el) {
    var lab = String(label || '').replace(/\s+/g, '');
    var hint = lab;
    try {
      hint += ' ' + ((el && el.getAttribute && (el.getAttribute('aria-label') || '')) || '') +
        ' ' + ((el && el.getAttribute && (el.getAttribute('title') || '')) || '') +
        ' ' + ((el && el.getAttribute && (el.getAttribute('data-testid') || '')) || '') +
        ' ' + ((el && el.getAttribute && (el.getAttribute('href') || '')) || '');
    } catch (e) {}
    if (/云电脑/.test(lab)) {
      try { if (typeof CFG !== 'undefined' && CFG.name === '豆包') return 'cloud'; } catch (e2) {}
      return '';
    }
    if (/探索|发现|智能体|插件|模型|项目|帮助|升级|下载|会员|推广|活动|广场|充值|订阅|付费|邀请|反馈|客服|工作区|文件管理|导出|导入|创作中心|工具箱|应用中心|GPTs|Explore|Discover|Agent|Plugin|Model|Project|Help|Upgrade|Download|Premium|Subscribe|Billing|Plus/i.test(lab)) return '';
    if (/新对话|新建对话|新建会话|新聊天|新建聊天|开启新对话|开始新对话|^新建$|Newchat|Newconversation/i.test(lab) ||
        /create-new-chat|new-chat|new_conversation/i.test(hint)) return 'new';
    if (/搜索|Search/i.test(lab) || /search-chats|search_chats/i.test(hint)) return 'search';
    if (/历史对话|历史记录|对话历史|聊天记录|查看历史|全部对话|最近对话|^历史$|History/i.test(lab)) return 'history';
    if (/账号设置|账户设置|账号|账户|个人中心|个人设置|^设置$|Settings|Account|Profile/i.test(lab) ||
        /\/(settings|account)(\/|$|\?)/i.test(hint)) return 'account';
    return '';
  }
  /* 主聊天/无真实cid合成主行不可删(deleteAll与单删同口径) */
  function daIsMainConv346(id, title) {
    /* 主聊天只认稳定 id/路径,不认标题:真对话叫主聊天可删可切 */
    var s = String(id || '');
    if (daIsVirtual347(s)) return true; /*347 local:虚拟键不可删 */
    var p = s.replace(/^[a-z]+:\/\/[^/]+/i, '').replace(/[?#].*$/, '').replace(/\/+$/, '');
    return !s || s === 'muse-main' || s === '/' || s === 'main' ||
      /^[^/]+-main$/.test(s) ||
      ['', '/home', '/index', '/new', '/chat', '/c', '/app', '/main',
       'home', 'index', 'new', 'chat', 'app'].indexOf(p) >= 0;
  }
  function daStyle346(el) {
    try {
      var w = (el && el.ownerDocument && el.ownerDocument.defaultView) || window;
      return w.getComputedStyle(el);
    } catch (e) {
      return { display: '', visibility: '', opacity: '1', position: '',
               cursor: '', zIndex: '0' };
    }
  }
  /* 删除菜单跨document/同源iframe/shadowRoot查找:根集900ms缓存,
     菜单轮询(140ms)不每轮全量扫宿主;跨域iframe不可达跳过不假装。 */
  var daRootsCache346 = { at: 0, roots: null };
  function daRoots346() {
    var now = Date.now();
    if (daRootsCache346.roots && now - daRootsCache346.at < 900)
      return daRootsCache346.roots;
    var roots = [], docs = [document], seenDoc347 = new Set([document]), seenRoot347 = new Set(); /*347 Set索引避O(n^2)*/
    for (var di = 0; di < docs.length && di < 8; di++) {
      var doc = docs[di];
      roots.push(doc); seenRoot347.add(doc); /*347*/
      var frames = [];
      try { frames = doc.querySelectorAll('iframe'); } catch (e) {}
      for (var fi = 0; fi < frames.length && docs.length < 8; fi++) {
        try {
          var fd = frames[fi].contentDocument;
          if (fd && !seenDoc347.has(fd)) { seenDoc347.add(fd); docs.push(fd); } /*347*/
        } catch (e2) {}
      }
    }
    var queue = roots.slice();
    for (var qi = 0; qi < queue.length && roots.length < 32; qi++) {
      var els = [];
      try { els = queue[qi].querySelectorAll('*'); } catch (e3) {}
      for (var ei = 0; ei < els.length && ei < 6000 && roots.length < 32; ei++) {
        var sr = null;
        try { sr = els[ei].shadowRoot; } catch (e4) {}
        if (sr && !seenRoot347.has(sr)) { seenRoot347.add(sr); roots.push(sr); queue.push(sr); } /*347*/
      }
    }
    daRootsCache346 = { at: now, roots: roots };
    return roots;
  }
  function daQueryAll346(sel) {
    var out = [], seen347 = new Set(); /*347 Set去重避全扫O(n^2)*/
    daRoots346().forEach(function (r) {
      if (out.length >= 4000 || !r.querySelectorAll) return;
      try {
        var els = r.querySelectorAll(sel);
        for (var i = 0; i < els.length && out.length < 4000; i++)
          if (!seen347.has(els[i])) { seen347.add(els[i]); out.push(els[i]); } /*347*/
      } catch (e) {}
    });
    return out;
  }
  /* imgDataCache上限36条LRU淘汰(pending30s内不淘汰),防dataURL无限涨 */
  var daImgMeta346 = {};
  function daImgPut346(src, val) {
    imgDataCache[src] = val;
    daImgMeta346[src] = Date.now();
    var keys = Object.keys(imgDataCache);
    if (keys.length <= 36) return;
    keys.sort(function (a, b) {
      return (daImgMeta346[a] || 0) - (daImgMeta346[b] || 0);
    });
    for (var i = 0; i < keys.length; i++) {
      if (Object.keys(imgDataCache).length <= 36) break;
      var k = keys[i];
      if (imgDataCache[k] === 'pending' &&
          Date.now() - (daImgMeta346[k] || 0) < 30000) continue;
      delete imgDataCache[k]; delete daImgMeta346[k];
    }
  }
  /* 终局补刮等延时任务单例:同key只留最新一条,不叠timer */
  function daLater346(key, fn, ms) {
    var m = window.__daLater346 || (window.__daLater346 = {});
    if (m[key]) clearTimeout(m[key]);
    m[key] = setTimeout(function () { m[key] = null; fn(); }, ms);
  }
  function daProvider346() {
    try { if (typeof CFG !== 'undefined' && CFG.name) return CFG.name; } catch (e) {}
    return 'Muse';
  }
  /* 一键删取消:provider隔离=每桥独立闭包/独立handler,进度带provider;
     正在删的一条等菜单/确认/回读收尾后停,不中途掐断致状态不明。
     ack用running不终结原生任务队列,终态cancelled由deleteAll收尾发。 */
  var daClearCancel346 = false;
  function daCancelDeleteAll346() {
    daClearCancel346 = true;
    (window.__daDelQueue341 || []).forEach(function (q347) { daPendingDel347(q347); }); /*347 取消排队释放pending*/
    window.__daDelQueue341 = []; /* 排队未跑的单删一并取消 */
    var running = false;
    try { running = !!clearAllRunning; } catch (e) {}
    post('clearAllProgress', {
      state: running ? 'running' : 'cancelled',
      done: 0, total: 0, remaining: -1, failed: 0,
      provider: daProvider346(),
      message: running ? '正在取消清除（当前一条删完即停）…'
                       : '已取消清除' });
  }

  /* 确认弹窗:只点删除类弹窗内精确白名单钮,轮询;无弹窗超时
     cb(false)(直删无确认由删后列表回读判定,不假报确认已点)。 */
  function daConfirmDelete340(cb, maxMs) {
    var order = ['确认删除', '确定删除', '确认删除对话', '删除对话',
      '删除', '删掉', '确定', '确认', 'Confirm delete', 'Delete',
      'Confirm'];
    var want = {};
    order.forEach(function (w, i) { want[daNorm340(w).toLowerCase()] = i; });
    var waited = 0;
    (function poll() {
      var conts = [], seenC347 = new Set(); /*347*/
      function addC(c) {
        if (c && !seenC347.has(c)) { seenC347.add(c); conts.push(c); }
      }
      try {
        daQueryAll346('[role="alertdialog"],[role="dialog"],' +
          '[aria-modal="true"],[class*="modal"],[class*="Modal"],' +
          '[class*="dialog"],[class*="Dialog"],[class*="popconfirm"],' +
          '[class*="Popconfirm"],[class*="popover"],[class*="Popover"],' +
          '[class*="confirm" i],[class*="alert" i]')
          .forEach(addC);
      } catch (e) {}
      try {
        daRoots346().forEach(function (r346) {
          var kids = r346.body ? r346.body.children : (r346.children || []);
          for (var ki = Math.max(0, kids.length - 12); ki < kids.length; ki++)
            addC(kids[ki]);
        });
      } catch (e) {}
      var best = null, bestRank = 99, bestWord = '';
      conts.forEach(function (c) {
        if (!c.querySelectorAll || !daVis340(c)) return;
        var cr = daRect340(c);
        if (cr.width < 120 || cr.height < 48) return;
        var ctext = daText340(c);
        if (daBadWord341(ctext)) return; /* build341 清空全部弹窗不点 */
        if (!/删除|删掉|回收站|delete|trash/i.test(ctext)) return;
        var dialogish = /dialog|modal/i.test(
          (c.getAttribute && (c.getAttribute('role') || '')) + ' ' +
          (typeof c.className === 'string' ? c.className : '') + ' ' +
          ((c.getAttribute && c.getAttribute('aria-modal')) || ''));
        var hasCancel = /取消|Cancel/i.test(ctext);
        if (!dialogish && !hasCancel) return;
        var els = c.querySelectorAll(
          'button,[role="button"],a,[class*="btn"],div,span');
        for (var i = 0; i < els.length; i++) {
          var el = els[i];
          if (!daVis340(el)) continue;
          var lines = daText340(el).split('\n');
          var rank = 99, word = '';
          lines.forEach(function (ln) {
            var k = daNorm340(ln).toLowerCase();
            if (want[k] !== undefined && want[k] < rank) {
              rank = want[k]; word = order[want[k]];
            }
          });
          var lab = daNorm340((el.getAttribute &&
            el.getAttribute('aria-label')) || '').toLowerCase();
          if (want[lab] !== undefined && want[lab] < rank) {
            rank = want[lab]; word = order[want[lab]];
          }
          if (rank >= 99) continue;
          var inner = false;
          if (el.children)
            for (var k2 = 0; k2 < el.children.length; k2++)
              if (daNorm340(daText340(el.children[k2])) ===
                  daNorm340(daText340(el))) { inner = true; break; }
          if (inner) continue;
          var er = daRect340(el);
          if (er.height < 18 || er.height > 84 || er.width < 32) continue;
          /* 真按钮优先于同名标题div(「删除对话」标题rank高于
             「删除」按钮时旧版点标题祖先,确认永远点不中) */
          var effRank = rank + ((el.tagName === 'BUTTON' ||
            (el.getAttribute && el.getAttribute('role') === 'button'))
            ? 0 : 20);
          if (effRank < bestRank) { bestRank = effRank; best = el; bestWord = word; }
        }
      });
      if (best) {
        var target = best;
        for (var d = 0; d < 3 && target.parentElement; d++) {
          if (target.tagName === 'BUTTON' || (target.getAttribute &&
              target.getAttribute('role') === 'button')) break;
          var cur = '';
          try { cur = daStyle346(target).cursor; } catch (e) {}
          if (cur === 'pointer') break;
          target = target.parentElement;
        }
        daPress340(target, 'mouse');
        try {
          post('diagnostic', 'build341 删除确认弹窗内 点「' + bestWord + '」');
        } catch (e) {}
        cb(true, bestWord);
        return;
      }
      waited += 180;
      if (waited < (maxMs || 3000)) { setTimeout(poll, 180); return; }
      cb(false, '');
    })();
  }
  function convMenuAction(id, words, done, fail) {
    var isDelete = /删除|删掉|Delete/i.test((words || []).join('|'));
    var tried = [], finished = false, btnInfo = 'none/0', lastSample = '';
    if (daIsVirtual347(id)) { /*347 虚拟键不开菜单 */
      var mv347 = '本地虚拟条目无真实cid，未开菜单（build347 stage=unsupported reason=already-gone）';
      if (fail) fail(mv347); else post('error', mv347);
      return;
    }
    if (daIsMainConv346(id, '')) { /* build346 主聊天不可删/重命名 */
      var m0 = '主聊天不支持删除/重命名（build340 stage=unsupported）';
      if (fail) fail(m0); else post('error', m0);
      return;
    }
    var want = {};
    daWords340(words).forEach(function (w) {
      want[daNorm340(w).toLowerCase()] = w;
    });
    function convSels340() {
      try {
        if (typeof CFG !== 'undefined' && CFG.convSelectors)
          return CFG.convSelectors;
      } catch (e) {}
      return [];
    }
    function findAnchor340() {
      try {
        if (typeof convIndex333 !== 'undefined' && convIndex333[id])
          return convIndex333[id];
      } catch (e) {}
      if (/^muse-row:/.test(id)) {
        try {
          if (typeof collectConversations333 === 'function') {
            collectConversations333();
            if (typeof convIndex333 !== 'undefined' && convIndex333[id])
              return convIndex333[id];
          }
        } catch (e) {}
      }
      var links = daQueryAll346('a[href]');
      for (var i = 0; i < links.length; i++) {
        var h = links[i].getAttribute('href') || '';
        if (daExactId347(h, id)) return links[i]; /*347*/
      }
      var bare = String(id).replace(/^muse-row:/, '');
      var byData = daQueryAll346('[data-id],' +
        '[data-conversation-id],[data-chat-id],[data-thread-id],' +
        '[data-session-id]');
      for (var j = 0; j < byData.length; j++) {
        var e = byData[j];
        if (e.getAttribute('data-id') === id ||
            e.getAttribute('data-id') === bare || /*347 精确相等*/
            e.getAttribute('data-conversation-id') === id ||
            e.getAttribute('data-conversation-id') === bare ||
            e.getAttribute('data-chat-id') === bare ||
            e.getAttribute('data-thread-id') === bare ||
            e.getAttribute('data-session-id') === bare) return e;
      }
      var title = String(id).replace(/^idx_\d+_/, '');
      var sels = convSels340().concat(
        ['[data-testid*="conversation-item"]',
         '[class*="conversation-item"]', '[class*="conv-item"]',
         '[class*="history-chat-item"]']);
      var seenE347 = new Set(); /*347*/
      for (var s = 0; s < sels.length; s++) {
        var els = [];
        try { els = daQueryAll346(sels[s]); } catch (e2) {}
        for (var k = 0; k < els.length; k++) {
          var el = els[k];
          if (seenE347.has(el)) continue;
          seenE347.add(el); /*347*/
          var a = el.tagName === 'A' ? el
            : (el.querySelector ? el.querySelector('a[href]') : null);
          if (a && daExactId347(a.getAttribute('href') || '', id))
            return el; /*347*/
          var line347 = daText340(el).trim().split('\n')[0].trim();
          if ((el.getAttribute && el.getAttribute('data-id') === id) ||
              (title && title !== id && (line347 === title ||
               (title.length >= 90 && line347.indexOf(title) === 0))))
            return el; /*347 标题精确相等,截断标题才前缀*/
        }
      }
      return null;
    }
    function hasOtherConv340(node, anchor) {
      var as = node.querySelectorAll ? node.querySelectorAll('a[href]') : [];
      for (var i = 0; i < as.length; i++) {
        var h = as[i].getAttribute('href') || '';
        if (!daExactId347(h, id) && /*347*/
            /\/chat\/|\/c\/|\/app\/|\/a\/chat\/|\/s\//.test(h)) return true;
      }
      try {
        if (typeof convIndex333 !== 'undefined') {
          for (var ck in convIndex333) {
            var crow = convIndex333[ck];
            if (crow && crow !== anchor && node.contains &&
                node.contains(crow) &&
                !(anchor && anchor.contains && anchor.contains(crow)))
              return true;
          }
        }
      } catch (e) {}
      var sels = convSels340();
      for (var s = 0; s < sels.length; s++) {
        var els = [];
        try { els = node.querySelectorAll(sels[s]); } catch (e) {}
        for (var k = 0; k < els.length; k++) {
          var el = els[k];
          if (el === anchor) continue;
          if (el.contains && anchor && el.contains(anchor)) continue;
          if (anchor && anchor.contains && anchor.contains(el)) continue;
          return true;
        }
      }
      return false;
    }
    /* 行域:不含别会话的最高祖先,更多钮常是链接的兄弟节点 */
    function scopeOf340(anchor) {
      var scope = anchor, n = anchor ? anchor.parentElement : null;
      for (var u = 0; u < 8 && n && n !== document.body; u++) {
        if (hasOtherConv340(n, anchor)) break;
        var r = daRect340(n);
        if (r.height > 320) break;
        if (r.height > 0 && r.height <= 220 && r.width <= 960) scope = n;
        n = n.parentElement;
      }
      return scope;
    }
    function markScope340(scope) {
      try {
        if (!document.getElementById('da340-reveal')) {
          var st = document.createElement('style');
          st.id = 'da340-reveal';
          st.textContent = '.da340row button,.da340row [role="button"],' +
            '.da340row [aria-haspopup],.da340row [class*="icon" i],' +
            '.da340row [class*="btn" i],.da340row [class*="more" i],' +
            '.da340row [class*="ellipsis" i],.da340row svg,' +
            '.da340row .da341hot{' +
            'opacity:1!important;visibility:visible!important;' +
            'pointer-events:auto!important}' +
            '.da340row .da341hot{display:inline-flex!important;' +
            'min-width:24px!important;min-height:24px!important;' +
            'align-items:center!important;justify-content:center!important}';
          (document.head || document.documentElement).appendChild(st);
        }
        try {
          var rn346 = scope && scope.getRootNode ? scope.getRootNode() : null;
          if (rn346 && rn346 !== document && rn346.appendChild &&
              !(rn346.querySelector && rn346.querySelector('#da340-reveal'))) {
            var st346 = document.createElement('style');
            st346.id = 'da340-reveal';
            st346.textContent = document.getElementById('da340-reveal')
              ? document.getElementById('da340-reveal').textContent : '';
            rn346.appendChild(st346);
          }
        } catch (e346b) {}
        if (scope && scope.classList) scope.classList.add('da340row');
      } catch (e) {}
    }
    function unmark340() {
      try {
        daQueryAll346('.da340row').forEach(function (e) {
          e.classList.remove('da340row');
        });
        daQueryAll346('.da341hot').forEach(function (e) {
          e.classList.remove('da341hot');
        });
      } catch (e) {}
    }
    function candidates340(scope, anchor) {
      if (!scope || !scope.querySelectorAll) return [];
      var sr = daRect340(scope), ar = daRect340(anchor || scope);
      var midY = ar.height > 0 ? ar.top + ar.height / 2
                               : sr.top + sr.height / 2;
      var cand = [], seen347 = new Map(); /*347 Map索引*/
      function consider(el, score, why) {
        if (!el || el === scope || el === anchor) return;
        if (el.contains && anchor && el.contains(anchor) &&
            el !== anchor) return; /* 包住标题的壳不是钮 */
        var lab = ((el.getAttribute && (el.getAttribute('aria-label') ||
          el.getAttribute('title') || el.getAttribute('data-testid'))) ||
          '') + ' ' + daText340(el);
        if (/分享|置顶|收藏|重命名|编辑|删除|删掉|share|pin|rename|edit|delete/i
            .test(lab) &&
            !/更多|选项|菜单|more|options|menu/i.test(lab)) return;
        if (daNorm340(daText340(el)).length > 6) return;
        var r = daRect340(el);
        if (r.width > 76 || r.height > 76) return;
        var s = score;
        if (r.width >= 8 && r.height >= 8) {
          var cx = r.left + r.width / 2, cy = r.top + r.height / 2;
          /* 钮中心须与本行同带,防行域含邻行时点到别行更多钮 */
          if (ar.height >= 18) {
            if (cy < ar.top - 12 || cy > ar.bottom + 12) return;
          } else if (r.bottom < sr.top - 6 || r.top > sr.bottom + 6)
            return;
          if (sr.width > 80 && cx < sr.left + sr.width * 0.4) return;
          s += cx / 8 - Math.abs(cy - midY);
          try {
            var st = daStyle346(el);
            if (st.display === 'none' || st.visibility === 'hidden')
              s -= 160;
            else if (parseFloat(st.opacity) > 0.05) s += 60;
          } catch (e) {}
        } else {
          /* hover 才露的零尺寸钮:只收有明确信号的,且须在标题之后 */
          if (!/label|haspopup|selector|svg|point/.test(why)) return;
          var after = anchor && anchor.contains && anchor.contains(el);
          if (!after && anchor && el.compareDocumentPosition) {
            try {
              after = !!(anchor.compareDocumentPosition(el) &
                Node.DOCUMENT_POSITION_FOLLOWING);
            } catch (e) {}
          }
          if (!after) return;
          try {
            if (typeof convIndex333 !== 'undefined') {
              for (var ck2 in convIndex333) {
                var crow2 = convIndex333[ck2];
                if (crow2 && crow2 !== anchor && crow2.contains &&
                    crow2.contains(el)) return;
              }
            }
          } catch (e) {}
          s -= 140;
        }
        if (el.tagName === 'BUTTON' || (el.getAttribute &&
            el.getAttribute('role') === 'button')) s += 60;
        if (el.getAttribute && el.getAttribute('aria-haspopup')) s += 80;
        var idx = seen347.has(el) ? seen347.get(el) : -1; /*347*/
        if (idx >= 0) {
          if (s > cand[idx].score) {
            cand[idx].score = s; cand[idx].why = why;
          }
          return;
        }
        seen347.set(el, cand.length); /*347*/
        /* build341 零/小尺寸钮强制24热区+可见性提升(CSS在markScope) */
        try {
          if ((r.width < 24 || r.height < 24) && el.classList)
            el.classList.add('da341hot');
        } catch (e) {}
        cand.push({ el: el, score: s, why: why });
      }
      var labeled = scope.querySelectorAll(
        'button,[role="button"],[aria-label],[title],[data-testid]');
      for (var i = 0; i < labeled.length; i++) {
        var b = labeled[i];
        var l = ((b.getAttribute && (b.getAttribute('aria-label') ||
          b.getAttribute('title') || b.getAttribute('data-testid'))) ||
          '') + ' ' + daText340(b);
        if (/更多|选项|菜单|more|options|menu|⋯|…|\.\.\./i.test(l))
          consider(b, 1000, 'label');
        else if (b.getAttribute && b.getAttribute('aria-haspopup'))
          consider(b, 900, 'haspopup');
      }
      ['[aria-haspopup="menu"]', '[aria-haspopup="true"]',
       '[aria-expanded]', '[data-testid*="more" i]',
       '[data-testid*="menu" i]', '[data-testid*="option" i]',
       '[class*="more" i]', '[class*="ellipsis" i]',
       '[class*="menu-btn" i]', '[class*="option" i]'].forEach(
        function (sel) {
          var els = [];
          try { els = scope.querySelectorAll(sel); } catch (e) {}
          for (var k = 0; k < els.length; k++)
            consider(els[k], 800, 'selector');
        });
      /* 行右端命中测试:绝对定位的钮不在行 DOM 内也能抓到 */
      if (document.elementFromPoint && sr.width > 0 &&
          scope.ownerDocument === document) {
        [10, 18, 26, 38, 54].forEach(function (off) {
          var hit = null;
          try {
            hit = document.elementFromPoint(sr.right - off, midY);
          } catch (e) {}
          var n = hit;
          for (var up = 0; up < 4 && n && n !== scope; up++) {
            if (scope.contains && scope.contains(n))
              consider(n, 700 - off, 'point');
            n = n.parentElement;
          }
        });
      }
      var icons = scope.querySelectorAll(
        'button,[role="button"],[class*="icon" i],[class*="btn" i],svg');
      for (var g = 0; g < icons.length; g++) {
        var e2 = icons[g];
        if (String(e2.tagName).toLowerCase() === 'svg') {
          var p = e2.parentElement;
          for (var up2 = 0; up2 < 3 && p && p !== scope; up2++) {
            var pr = daRect340(p);
            if (pr.width >= 10 && pr.width <= 76 &&
                pr.height >= 10 && pr.height <= 76) { e2 = p; break; }
            p = p.parentElement;
          }
          consider(e2, 420, 'svg');
        } else consider(e2, 380, 'geo');
      }
      /* 哈希类名小方块:行内任意小元素带 svg 或 cursor:pointer */
      var all = scope.querySelectorAll('*');
      for (var v = 0; v < all.length && v < 400; v++) {
        var dv = all[v], dr = daRect340(dv);
        if (dr.width < 10 || dr.width > 64 ||
            dr.height < 10 || dr.height > 64) continue;
        var hasSvg = dv.querySelector && dv.querySelector('svg');
        var cur = '';
        try { cur = daStyle346(dv).cursor; } catch (e3) {}
        if (hasSvg || cur === 'pointer')
          consider(dv, 320, hasSvg ? 'svg' : 'geo');
      }
      cand.sort(function (a, b2) { return b2.score - a.score; });
      var out = [];
      cand.forEach(function (c) {
        var nested = out.some(function (o) {
          return o.el !== c.el && o.el.contains && o.el.contains(c.el);
        });
        if (!nested) out.push(c);
      });
      return out;
    }
    function menuContainers340(scope) {
      var out = [], seen347 = new Set(); /*347*/
      function add(c) {
        if (c && !seen347.has(c)) { seen347.add(c); out.push(c); }
      }
      try {
        daQueryAll346('[role="menu"],[role="listbox"],' +
          '[class*="menu" i],[class*="dropdown" i],[class*="popover" i],' +
          '[class*="popup" i],[class*="portal" i],[class*="overlay" i],' +
          '[data-radix-popper-content-wrapper],[data-testid*="menu" i]')
          .forEach(add);
      } catch (e) {}
      try {
        daRoots346().forEach(function (r346) {
          var kids = r346.body ? r346.body.children : (r346.children || []);
          for (var ki = Math.max(0, kids.length - 15); ki < kids.length; ki++)
            add(kids[ki]);
        });
      } catch (e) {}
      if (scope) add(scope);
      return out;
    }
    function menuHits340(before, scope) {
      var sr = scope ? daRect340(scope)
                     : { right: 0, top: 0, height: 0 };
      var ax = sr.right, ay = sr.top + sr.height / 2;
      var hits = [], seenEl347 = new Set(); /*347*/
      var beforeSet347 = before ? new Set(before) : null; /*347 快照Set查*/
      menuContainers340(scope).forEach(function (c) {
        if (!c.querySelectorAll) return;
        if (c !== scope && !daVis340(c)) return;
        var cr = daRect340(c);
        if (c !== scope && (cr.width < 40 || cr.width > 720 ||
            cr.height < 18 || cr.height > 760)) return;
        var els = c.querySelectorAll(
          '[role="menuitem"],button,a,li,div,span,[aria-label]');
        for (var i = 0; i < els.length; i++) {
          var el = els[i];
          if (seenEl347.has(el)) continue; /*347*/
          if (!daVis340(el)) continue;
          var word = null;
          daText340(el).split('\n').forEach(function (ln) {
            var w = want[daNorm340(ln).toLowerCase()];
            if (w && !word) word = w;
          });
          if (!word) {
            var lab = daNorm340((el.getAttribute &&
              el.getAttribute('aria-label')) || '').toLowerCase();
            word = want[lab] || null;
          }
          if (!word || daBadWord341(daText340(el))) continue;
          var inner = false;
          if (el.children)
            for (var k = 0; k < el.children.length; k++) {
              var ct = daNorm340(daText340(el.children[k]));
              if (ct && want[ct.toLowerCase()] === word) {
                inner = true; break;
              }
            }
          if (inner) continue;
          var r = daRect340(el);
          if (r.height < 14 || r.height > 92 || r.width < 28) continue;
          var link = el.closest ? el.closest('a[href]') : null;
          if (link && !daExactId347(link.getAttribute('href') || '', id) && /*347*/
              /\/chat\/|\/c\/|\/app\/|\/a\/chat\//.test(
                link.getAttribute('href') || '')) continue;
          var dx = (r.left + r.width / 2) - ax;
          var dy = (r.top + r.height / 2) - ay;
          var dist = Math.sqrt(dx * dx + dy * dy);
          /* 开菜单前已可见的同名项一律排除:可能是别行残留菜单,
             认了会误删别对话;本行菜单被toggle关掉后后续路重开,
             那时快照里没有它,照样能命中 */
          if (beforeSet347 && beforeSet347.has(el)) continue; /*347*/
          seenEl347.add(el); /*347*/
          var bonus = (el.getAttribute &&
            el.getAttribute('role') === 'menuitem') ? -120 : 0;
          if (c === scope) bonus += 200;
          hits.push({ el: el, word: word, dist: dist + bonus,
                      portal: !(scope && scope.contains &&
                                scope.contains(el)) });
        }
      });
      /* build341 菜单扫描不只role=menu/portal容器:全局可见短文本
         最内层精确命中兜底(无role的fixed菜单);开菜单前快照
         (before)排除既有同名,清空全部排除,别会话行内不点,
         须fixed/absolute或贴近本行,防点到设置页删除类入口 */
      if (!hits.length) try { /* build346 容器已命中不跑全局全扫 */
        var all341 = daQueryAll346(
          'button,a,li,[role="menuitem"],[role="button"],div,span');
        for (var gi = 0; gi < all341.length; gi++) {
          var gel = all341[gi];
          if (seenEl347.has(gel)) continue; /*347*/
          if (beforeSet347 && beforeSet347.has(gel)) continue; /*347*/
          if (gel.children && gel.children.length > 4) continue;
          var graw = gel.textContent || '';
          if (graw.length > 40) continue;
          var gword = null;
          graw.split('\n').forEach(function (ln) {
            var gw = want[daNorm340(ln).toLowerCase()];
            if (gw && !gword) gword = gw;
          });
          if (!gword) {
            var glab = daNorm340((gel.getAttribute &&
              gel.getAttribute('aria-label')) || '').toLowerCase();
            gword = want[glab] || null;
          }
          if (!gword || daBadWord341(graw)) continue;
          var ginner = false;
          if (gel.children)
            for (var gk = 0; gk < gel.children.length; gk++) {
              var gct = daNorm340(daText340(gel.children[gk]));
              if (gct && want[gct.toLowerCase()] === gword) {
                ginner = true; break;
              }
            }
          if (ginner || !daVis340(gel)) continue;
          var gr = daRect340(gel);
          if (gr.height < 14 || gr.height > 92 || gr.width < 28) continue;
          var glink = gel.closest ? gel.closest('a[href]') : null;
          if (glink && !daExactId347(glink.getAttribute('href') || '', id) && /*347*/
              /\/chat\/|\/c\/|\/app\/|\/a\/chat\//.test(
                glink.getAttribute('href') || '')) continue;
          var gother = false;
          try {
            if (typeof convIndex333 !== 'undefined')
              for (var gck in convIndex333) {
                var grow = convIndex333[gck];
                if (grow && grow !== scope && grow.contains &&
                    grow.contains(gel) &&
                    !(scope && scope.contains && scope.contains(grow))) {
                  gother = true; break;
                }
              }
          } catch (e) {}
          if (gother) continue;
          var gdx = (gr.left + gr.width / 2) - ax;
          var gdy = (gr.top + gr.height / 2) - ay;
          var gdist = Math.sqrt(gdx * gdx + gdy * gdy);
          var gpos = '';
          try { gpos = daStyle346(gel).position; } catch (e) {}
          var gfixed = /fixed|absolute|sticky/.test(gpos);
          if (!gfixed) {
            var gp = gel.parentElement;
            for (var gu = 0; gu < 4 && gp; gu++) {
              try {
                if (/fixed|absolute|sticky/.test(
                    daStyle346(gp).position)) {
                  gfixed = true; break;
                }
              } catch (e) {}
              gp = gp.parentElement;
            }
          }
          if (!gfixed && gdist > 420) continue;
          seenEl347.add(gel); /*347*/
          hits.push({ el: gel, word: gword,
                      dist: gdist + (gfixed ? 60 : 160),
                      portal: !(scope && scope.contains &&
                                scope.contains(gel)) });
        }
      } catch (e) {}
      hits.sort(function (a, b) { return a.dist - b.dist; });
      return hits;
    }
    function menuSample340(scope) {
      var out = [];
      menuContainers340(scope).forEach(function (c) {
        if (c === scope || out.length >= 8 || !c.querySelectorAll ||
            !daVis340(c)) return;
        var els = c.querySelectorAll(
          '[role="menuitem"],button,li,div,span');
        for (var i = 0; i < els.length && out.length < 8; i++) {
          var t = daNorm340(daText340(els[i]));
          if (t && t.length <= 12 && daVis340(els[i]) &&
              out.indexOf(t) < 0) out.push(t);
        }
      });
      return out.join('|');
    }
    function fail340(stage) {
      if (finished) return;
      finished = true;
      unmark340();
      var msg = '网页版菜单里没找到' +
        (isDelete ? '删除' : ((words || [])[0] || '该操作')) +
        '（build341 stage=' + stage + ' reason=' + stage + ' 试=' +
        (tried.join(',') || '无') + ' 钮=' + btnInfo +
        (lastSample ? ' 菜单=[' + lastSample + ']' : '') + '）';
      try { post('diagnostic', 'build340 会话菜单失败 ' + msg); } catch (e) {}
      if (fail) fail(msg); else post('error', msg);
    }
    function succeed340(hit, route, scope) {
      if (finished) return;
      finished = true;
      var target = hit.el;
      for (var d = 0; d < 4 && target.parentElement; d++) {
        if (target.tagName === 'BUTTON' || target.tagName === 'LI' ||
            (target.getAttribute &&
             /^(menuitem|button)$/.test(
               target.getAttribute('role') || ''))) break;
        var cur = '';
        try { cur = daStyle346(target).cursor; } catch (e) {}
        if (cur === 'pointer') break;
        target = target.parentElement;
      }
      try {
        post('diagnostic', 'build340 会话菜单 路=' + route + ' 钮=' +
          btnInfo + ' 菜单项=「' + hit.word + '」' +
          (hit.portal ? ' portal' : ' 行内'));
      } catch (e) {}
      guardClick340(scope);
      daPress340(target, 'mouse');
      unmark340();
      if (done) done();
      setTimeout(function () {
        try {
          if (typeof scrapeConversations === 'function')
            scrapeConversations(true);
          if (typeof scrapeMessages === 'function') scrapeMessages(true);
        } catch (e) {}
      }, 900);
    }
    /* 钮在 <a> 内时挡冒泡导航(只 preventDefault 不 stopPropagation,
       菜单处理器照常收到点击),防点开会话 */
    function guardClick340(scope) {
      if (!scope || !scope.addEventListener) return;
      var h = function (ev) { try { ev.preventDefault(); } catch (e) {} };
      try {
        scope.addEventListener('click', h, true);
        setTimeout(function () {
          try { scope.removeEventListener('click', h, true); } catch (e) {}
        }, 800);
      } catch (e) {}
    }
    function pollMenu340(before, scope, route, next) {
      var waited = 0;
      (function poll() {
        if (finished) return;
        var hits = menuHits340(before, scope);
        if (hits.length) { succeed340(hits[0], route, scope); return; }
        waited += 70; /*352 菜单轮询加密*/
        if (waited < 1500) { setTimeout(poll, 70); return; } /*352*/
        lastSample = menuSample340(scope);
        next();
      })();
    }
    var deadline341 = Date.now() + 20000;
    function runRoute340(plan, idx) {
      if (finished) return;
      if (Date.now() > deadline341) { fail340('timeout'); return; }
      if (idx >= plan.length) { fail340('menu-no-item'); return; }
      var route = plan[idx];
      daEscape340();
      setTimeout(function () {
        if (finished) return;
        var anchor = findAnchor340();
        if (!anchor) { runRoute340(plan, idx + 1); return; }
        var scope = scopeOf340(anchor);
        markScope340(scope);
        var sr = daRect340(scope);
        var hx = sr.right - Math.min(20, sr.width * 0.08);
        var hy = sr.top + sr.height / 2;
        daHover340(scope, hx, hy);
        daHover340(anchor, hx, hy);
        setTimeout(function () {
          if (finished) return;
          var anchor2 = findAnchor340() || anchor;
          var scope2 = scopeOf340(anchor2);
          markScope340(scope2);
          var sr2 = daRect340(scope2);
          var x2 = sr2.right - Math.min(20, sr2.width * 0.08);
          var y2 = sr2.top + sr2.height / 2;
          var cands = candidates340(scope2, anchor2);
          btnInfo = (cands.length ? cands[0].why : 'none') + '/' +
            cands.length;
          var before = menuHits340(null, scope2).map(function (h) {
            return h.el;
          });
          var m = /^more(\d)(touch|click)?$/.exec(route);
          if (m) {
            var ci = parseInt(m[1], 10);
            if (ci >= cands.length) { runRoute340(plan, idx + 1); return; }
            tried.push(route);
            var btn = cands[ci].el;
            daHover340(btn, x2, y2);
            guardClick340(scope2);
            daPress340(btn, m[2] || 'mouse', x2, y2);
            pollMenu340(before, scope2, route, function () {
              runRoute340(plan, idx + 1);
            });
          } else if (route === 'contextmenu') {
            tried.push(route);
            daHover340(scope2, x2, y2);
            ['pointerdown', 'mousedown', 'contextmenu', 'pointerup',
             'mouseup'].forEach(function (t) {
              daEv340(scope2, t, x2, y2, 2, 'mouse');
              if (anchor2 !== scope2) daEv340(anchor2, t, x2, y2, 2, 'mouse');
            });
            pollMenu340(before, scope2, route, function () {
              runRoute340(plan, idx + 1);
            });
          } else if (route === 'longpress') {
            tried.push(route);
            daHover340(scope2, x2, y2);
            try {
              scope2.dispatchEvent(new TouchEvent('touchstart',
                { bubbles: true, cancelable: true,
                  touches: [new Touch({ identifier: 1, target: scope2,
                    clientX: x2, clientY: y2 })] }));
            } catch (e) {}
            daEv340(scope2, 'pointerdown', x2, y2, 0, 'touch');
            daEv340(scope2, 'mousedown', x2, y2, 0, 'touch');
            setTimeout(function () {
              if (finished) return;
              daEv340(scope2, 'contextmenu', x2, y2, 0, 'touch');
              daEv340(scope2, 'pointerup', x2, y2, 0, 'touch');
              daEv340(scope2, 'mouseup', x2, y2, 0, 'touch');
              try {
                scope2.dispatchEvent(new TouchEvent('touchend',
                  { bubbles: true, cancelable: true, touches: [] }));
              } catch (e) {}
              pollMenu340(before, scope2, route, function () {
                runRoute340(plan, idx + 1);
              });
            }, 720);
          } else runRoute340(plan, idx + 1);
        }, 240);
      }, 170);
    }
    function openDrawer340() {
      var btns = daQueryAll346('button,[role="button"]');
      for (var i = 0; i < btns.length; i++) {
        var lb = ((btns[i].getAttribute &&
          btns[i].getAttribute('aria-label')) || '') + ' ' +
          daText340(btns[i]);
        if (/菜单|历史|对话列表|展开|menu|history|sidebar|☰|≡/i.test(lb) &&
            daRect340(btns[i]).left < (window.innerWidth || 430) * 0.35) {
          daPress340(btns[i], 'mouse');
          return true;
        }
      }
      return false;
    }
    var rowTries = 0;
    (function start340() {
      var anchor = findAnchor340();
      if (!anchor) {
        if (rowTries === 0) openDrawer340();
        if (++rowTries < 8) { setTimeout(start340, 220); return; } /*352*/
        fail340('row-not-found');
        return;
      }
      var scope = scopeOf340(anchor);
      markScope340(scope);
      try { scope.scrollIntoView({ block: 'center' }); } catch (e) {}
      var sr = daRect340(scope);
      daHover340(scope, sr.right - 20, sr.top + sr.height / 2);
      setTimeout(function () {
        if (finished) return;
        var a2 = findAnchor340() || anchor;
        var s2 = scopeOf340(a2);
        markScope340(s2);
        var cands = candidates340(s2, a2);
        btnInfo = (cands.length ? cands[0].why : 'none') + '/' +
          cands.length;
        var plan = cands.length
          ? ['more0', 'more1', 'contextmenu', 'longpress',
             'more0touch', 'more2', 'more0click']
          : ['contextmenu', 'longpress', 'more0', 'more0touch',
             'more1'];
        runRoute340(plan, 0);
      }, 320);
    })();
  }
  /* build192 清除所有对话历史:网页真实逐个删,进度回报,删不掉明示。
     列表虚拟滚动后续加载的也会继续纳入;同名对话以总数减少判成功。 */
  var clearAllRunning = false;
  function deleteAllConversations() {
    if (clearAllRunning) { post('clearAllProgress', { state: 'running', done: 0, total: 0, remaining: -1, failed: 0, provider: daProvider346(), message: '正在清除，请勿重复点' }); return; }
    clearAllRunning = true;
    daClearCancel346 = false; /* build346 新一轮清取消旗 */
    var queue = [], seen347 = new Set(), failed347 = new Set(); /*347 精确id Set去重*/
    var batchDeadline347 = Date.now() + 15 * 60 * 1000; /*347 总批上限15min*/
    var done = 0, failed = 0, total = 0, attempts = 0;
    var exhausted460 = false, rediscovered460 = false;
    function keyOf(c) { return String(c && c.id); } /*347 只按精确id去重,同名不同id不合并*/
    function ingest(list) {
      (list || []).forEach(function (c) {
        if (daIsVirtual347(c.id)) return; /*347 虚拟键不进删除队列*/
        if (daIsMainConv346(c.id, c.title)) return; /* 主聊天不可删 */
        var k = keyOf(c);
        if (!seen347.has(k)) { seen347.add(k); queue.push(c); total++; } /*347*/
      });
    }
    function progress(state, message, remaining) {
      post('clearAllProgress', { state: state, done: done, total: total,
        remaining: remaining, failed: failed, provider: daProvider346(),
        message: message || '' });
    }
    function finish(batchTimeout347) { /*347 总批超时收尾*/
      var list = (daDelList334() || []).filter(function (c) {
        return !daIsVirtual347(c.id) && !daIsMainConv346(c.id, c.title); /*347*/
      });
      try { scrapeMessages(true); } catch (e) {}
      clearAllRunning = false;
      if (daClearCancel346)
        progress('cancelled', '已取消清除，已删 ' + done + ' 个，仍剩 ' +
          list.length + ' 个', list.length);
      else if (batchTimeout347) progress('partial', '清除总时长已达上限，已删 ' + done + ' 个，仍剩 ' + list.length + ' 个，再点一次继续', list.length); /*347*/
      else if (!list.length && !failed && exhausted460)
        progress('done', '全部对话已清除', 0);
      else if (!list.length && !failed)
        progress('partial', '已删 ' + done +
          ' 个，但历史未滚动加载穷尽，未确认全部清除，再点一次继续', -1);
      else progress('partial', '已删 ' + done + ' 个，仍剩 ' + list.length +
        ' 个（' + failed + ' 个网页删除失败，可展开网页版手动处理）', list.length);
    }
    function step() {
      if (daClearCancel346) { finish(); return; }
      /*347 总批上限只在条间判定:正在删的单项走满自己的deadline,
         不被总批吞掉;到上限后不再开新条 */
      if (Date.now() > batchDeadline347) { finish(true); return; }
      if (++attempts > 400) { progress('partial', '已删 ' + done + ' 个，数量过多已暂停，剩下的再点一次继续', queue.length); clearAllRunning = false; return; }
      var curList346 = daDelList334() || [];
      ingest(curList346);
      var cur = null;
      while (queue.length) { var c = queue.shift(); if (!failed347.has(keyOf(c)) && !daIsVirtual347(c.id)) { cur = c; break; } } /*347*/
      if (!cur) {
        if (!exhausted460 && !rediscovered460) {
          rediscovered460 = true;
          progress('running', '正在滚动加载历史确认是否删完…', -1);
          daScrollExhaust460(function (ex460, acc460) {
            exhausted460 = ex460;
            ingest(acc460); ingest(daDelList334());
            if (queue.length) step(); else finish();
          });
          return;
        }
        finish(); return;
      }
      if (!daPendingAdd347(cur.id)) { /*347 已在单删中不重入*/
        progress('running', '跳过正在删除：' + cur.title, queue.length);
        setTimeout(step, 60) /*352 删除推进*/; return;
      }
      var before = curList346.length;
      progress('running', '正在删除 ' + (done + failed + 1) + '/' + Math.max(total, done + failed + 1) + '：' + cur.title, Math.max(before, queue.length + 1));
      /* build346 单条看门狗45s:菜单路全走完仍无回调也串行恢复下一条,
         不让一条卡死整批;settled防看门狗与真回调双计 */
      var settled346 = false;
      var itemDeadline347 = Date.now() + 45000; /*347 单项deadline独立于总批*/
      var watchdog346 = setTimeout(function () {
        if (settled346) return; settled346 = true;
        daPendingDel347(cur.id); /*347*/
        failed++; failed347.add(keyOf(cur)); /*347*/
        progress('running', '删除超时跳过：' + cur.title + '，继续下一个', queue.length);
        setTimeout(step, 60) /*352 删除推进*/;
      }, Math.max(0, itemDeadline347 - Date.now())); /*347*/
      function settle346() {
        if (settled346) return false;
        settled346 = true; clearTimeout(watchdog346);
        daPendingDel347(cur.id); /*347*/
        return true;
      }
      convMenuAction(cur.id, ['删除', 'Delete'], function () {
        daConfirmDelete340(function () {
          var checks340 = 0;
          (function verify340() {
            if (settled346) return;
            var list = daDelList334() || [];
            ingest(list);
            var still = list.some(function (c) {
              return daSameConv340(c, cur.id);
            });
            if (!still && (list.length > 0 || before <= 1)) { done++; }
            else if (++checks340 < 5) {
              setTimeout(verify340, 220) /*352*/; return;
            } else { failed++; failed347.add(keyOf(cur)); /*347*/ }
            if (!settle346()) return;
            progress('running', '已删 ' + done + ' 个' +
              (failed ? '，失败 ' + failed + ' 个' : ''), list.length);
            setTimeout(step, 60) /*352 删除推进*/;
          })();
        }, 3000);
      }, function (why) {
        if (!settle346()) return;
        failed++; failed347.add(keyOf(cur)); /*347*/
        progress('running', '删除失败：' + cur.title + '（' + why + '），继续下一个', queue.length);
        setTimeout(step, 60) /*352 删除推进*/;
      });
    }
    progress('running', '正在滚动加载全部历史对话…', -1);
    daScrollExhaust460(function (ex460, acc460) {
      exhausted460 = ex460;
      ingest(acc460); ingest(daDelList334());
      if (!total) {
        clearAllRunning = false;
        if (exhausted460) progress('done', '暂无对话历史可清除', 0);
        else progress('partial',
          '当前已加载列表为空，但历史未滚动加载穷尽，未确认全部清除，再点一次继续', -1);
        return;
      }
      progress('running', '开始清除 ' + total + ' 个对话…', total);
      step();
    });
  }
  /* Toggle pills (DeepSeek mobile 深度思考/智能搜索) are often plain divs,
     not <button>: find smallest visible element whose text is the label,
     click its clickable ancestor or itself. State readback: aria, active
     class, or blue-tinted pill (active state) vs plain. */
  function findToggle(words) {
    var exact460 = daExactEl460(words || []);
    if (exact460) return exact460;
    /* 裸词/短词只认全等,子串档不许命中历史标题 */
    words = (words || []).filter(function (w) {
      return String(w).length > 3;
    });
    if (!words.length) return null;
    if (!words || !words.length) return null;
    var b = findByText(words);
    var best = b || null;
    if (!best) {
      /* DS开关是div胶囊无button/role:按textContent精确匹配找
         最小元素(不用innerText逐个布局),再爬到胶囊本体——
         只拿内层span时toggleOn看不到胶囊蓝底/激活类,恒判关,
         setToggle会把已开的开关点关 */
      var els = document.querySelectorAll('div, span, button, [role="button"]');
      var bestArea = 1e18;
      for (var i = 0; i < els.length && i < 8000; i++) {
        var el = els[i];
        var t = String(el.textContent || '').replace(/\s+/g, '');
        if (!t || t.length > 16) continue;
        var hit = false;
        for (var j = 0; j < words.length; j++) {
          var w = String(words[j]).replace(/\s+/g, '');
          if (t === w || (t.indexOf(w) === 0 && t.length <= w.length + 4))
            hit = true;
        }
        if (!hit || !visible(el)) continue;
        if (el.closest && el.closest('a[href*="/a/chat/s/"]')) continue;
        var r = el.getBoundingClientRect();
        var area = r.width * r.height;
        if (area > 0 && area < bestArea) { bestArea = area; best = el; }
      }
    }
    if (best) {
      var n = best;
      for (var up = 0; up < 5 && n; up++) {
        var cls = String((n.className && n.className.baseVal !== undefined
          ? n.className.baseVal : n.className) || '');
        if (n.tagName === 'BUTTON' ||
            (n.getAttribute && n.getAttribute('role') === 'button') ||
            /toggle|pill|chip/i.test(cls)) return n;
        n = n.parentElement;
      }
    }
    return best;
  }
  function toggleOn(el) {
    if (!el) return false;
    /* 状态可能挂在胶囊祖先(激活类/蓝底)或内层(aria),上下都看;
       祖先只看小尺寸胶囊层,防整页容器蓝底误判 */
    var nodes = [el], n = el.parentElement;
    for (var up = 0; up < 3 && n; up++) {
      var nr = n.getBoundingClientRect ? n.getBoundingClientRect() : null;
      if (nr && nr.height > 0 && nr.height <= 64 && nr.width <= 240)
        nodes.push(n);
      n = n.parentElement;
    }
    if (el.querySelector) {
      var inner = el.querySelector('[aria-pressed], [aria-checked]');
      if (inner) nodes.push(inner);
    }
    for (var i = 0; i < nodes.length; i++) {
      var e = nodes[i];
      var aria = (e.getAttribute &&
        (e.getAttribute('aria-pressed') || e.getAttribute('aria-checked'))) || '';
      if (aria === 'true') return true;
      if (aria === 'false' && e === el) return false;
      var cls = ' ' + ((e.className && e.className.baseVal !== undefined
        ? e.className.baseVal : e.className) || '') + ' ';
      if (/[\s_-](active|selected|is-on|on)([\s_-]|$)/i.test(cls)) return true;
      try {
        var st = daStyle346(e);
        var bg = (st.backgroundColor || '').match(/rgba?\((\d+),\s*(\d+),\s*(\d+)(?:,\s*([\d.]+))?\)/);
        if (bg && (bg[4] === undefined || parseFloat(bg[4]) > 0.05) &&
            +bg[3] > +bg[1] + 18 && +bg[3] >= +bg[2]) return true;
        if (e === el) {
          var fg = (st.color || '').match(/rgba?\((\d+),\s*(\d+),\s*(\d+)/);
          if (fg && +fg[3] > 120 && +fg[3] > +fg[1] + 40) return true;
        }
      } catch (err) {}
    }
    return false;
  }
  /* 开关状态回读同步:网页里手动切开关后原生也要跟上,不只
     diagnostic时同步;状态没变不重复post */
  var dsToggleCache = {};
  function dsToggleSync(force) {
    ['thinking', 'webSearch', 'work'].forEach(function (name) {
      var words = (CFG.toggles || {})[name] || [];
      if (!words.length) return;
      var el = findToggle(words);
      if (!el) {
        if (force) post('toggleState',
          { name: name, on: false, found: false });
        return;
      }
      var on = toggleOn(el);
      if (force || dsToggleCache[name] !== on) {
        dsToggleCache[name] = on;
        post('toggleState', { name: name, on: on, found: true });
      }
    });
  }
  function clickEl(el) {
    if (!el) return;
    try { pointerClick(el); } catch (e) { try { el.click(); } catch (e2) {} }
  }

  /* build334 删除三层回读:请求钩子+DOM确认+列表消失,结果统一
     deleteResult回原生;已删幂等成功,验证码/401明示不隐藏卡死 */
  function daDelHook334() {
    if (window.__daDelHook334) return; window.__daDelHook334 = 1;
    window.__daDelReq334 = null;
    try {
      var of = window.fetch;
      if (of) window.fetch = function () {
        var u = String((arguments[0] && arguments[0].url) || arguments[0] || '');
        var m = String((arguments[1] && arguments[1].method) || (arguments[0] && arguments[0].method) || 'GET');
        return of.apply(this, arguments).then(function (r) {
          if (/delete|remove|conversation|chat|thread|session/i.test(u) && /DELETE|POST|PUT/i.test(m))
            window.__daDelReq334 = { url: u.slice(0, 160), status: r.status, at: Date.now() };
          return r;
        });
      };
      var oo = XMLHttpRequest.prototype.open, os = XMLHttpRequest.prototype.send;
      XMLHttpRequest.prototype.open = function (m, u) { this.__daM334 = m; this.__daU334 = u; return oo.apply(this, arguments); };
      XMLHttpRequest.prototype.send = function () {
        var x = this;
        x.addEventListener('loadend', function () {
          if (/delete|remove|conversation|chat|thread|session/i.test(String(x.__daU334 || '')) && /DELETE|POST|PUT/i.test(String(x.__daM334 || '')))
            window.__daDelReq334 = { url: String(x.__daU334).slice(0, 160), status: x.status, at: Date.now() };
        });
        return os.apply(this, arguments);
      };
    } catch (e) {}
  }
  function daDelList334() {
    try {
      if (typeof collectConversations333 === 'function') return collectConversations333() || [];
      return scrapeConversations(true) || [];
    } catch (e) { return []; }
  }
  function daDeleteOne334(id) {
    if (daIsVirtual347(id)) { /*347 虚拟键直接already-gone不开菜单*/
      post('deleteResult', { id: id || '', ok: true,
        stage: 'already-gone', reason: 'already-gone',
        provider: daProvider346(),
        evidence: 'build347 local:虚拟键无真实cid，未开菜单',
        reqStatus: 0 });
      return;
    }
    if (!daPendingAdd347(id)) return; /*347 pendingDelete防重入同id只跑一次*/
    /* build341 串行幂等:同页删除逐条排队不并行串菜单,同id重复
       入队只跑一次(原生队列之外再兜一层,展示页/后台页同) */
    if (window.__daDelBusy341) {
      var q341 = window.__daDelQueue341 ||
        (window.__daDelQueue341 = []);
      if (window.__daDelBusy341 !== id && q341.indexOf(id) < 0)
        q341.push(id);
      return;
    }
    window.__daDelBusy341 = id || 'x';
    daDelHook334();
    window.__daDelReq334 = null;
    var started = Date.now(), finished334 = false, confirmClicked334 = false;
    function finish(ok, stage, evidence) {
      if (finished334) return; finished334 = true; /* 终态只报一次 */
      /* build341 reason分类:success/already-gone/unsupported/
         blocked/auth/not-found/menu-no-item/row-not-found/timeout/
         unknown,原生横幅与重试按此区分 */
      var reason341 = ok ? (stage === 'already-gone'
          ? 'already-gone' : 'success')
        : (/unsupported|blocked|auth|not-found|timeout|unknown/
            .test(stage || '') ? stage
          : (String(evidence || '').indexOf('stage=row-not-found') >= 0
              ? 'row-not-found'
            : (String(evidence || '').indexOf('stage=menu-no-item') >= 0
                ? 'menu-no-item' : (stage || 'unknown'))));
      try { clearTimeout(watchdog346); } catch (e346) {}
      post('deleteResult', { id: id || '', ok: !!ok, stage: stage || '',
        reason: reason341, provider: daProvider346(),
        evidence: String(evidence || '').slice(0, 240),
        reqStatus: window.__daDelReq334 ? window.__daDelReq334.status : 0 });
      daPendingDel347(id); /*347 终态释放pending*/
      window.__daDelBusy341 = null;
      var nxt341 = (window.__daDelQueue341 || []).shift();
      if (nxt341) { daPendingDel347(nxt341); /*347 出队重入队登记*/
        setTimeout(function () { daDeleteOne334(nxt341); }, 80) /*352*/; }
    }
    /* build346 单删看门狗50s:菜单/确认/回读任一环卡死也终结并
       串行恢复队列下一条,不永久占busy */
    var itemDeadline347 = Date.now() + 50000; /*347 单删deadline独立*/
    var watchdog346 = setTimeout(function () {
      finish(false, 'timeout', '删除超时未回读，请展开网页版确认');
    }, Math.max(0, itemDeadline347 - Date.now())); /*347*/
    /* build335 主聊天/无真实cid合成主行不支持删除:入口即报
       unsupported(原生不进失败横幅/重试),不走菜单不点删除。
       普通 idx_/conv_ 真实对话(无href)不在此列,删除照常。 */
    var id335 = String(id || '');
    var path335 = id335.replace(/^[a-z]+:\/\/[^/]+/i, '')
      .replace(/[?#].*$/, '').replace(/\/+$/, '');
    if (!id335 || id335 === 'muse-main' || id335 === '/' ||
        id335 === 'main' || /^[^/]+-main$/.test(id335) ||
        ['', '/home', '/index', '/new', '/chat', '/c', '/app',
         '/main', 'home', 'index', 'new', 'chat', 'app']
          .indexOf(path335) >= 0) {
      finish(false, 'unsupported', '主聊天不支持删除'); return;
    }
    var bodyTxt = '';
    try { bodyTxt = (document.body && document.body.innerText || '').slice(0, 4000); } catch (e) {}
    if (/验证码|人机验证|captcha|verify you are human/i.test(bodyTxt)) {
      finish(false, 'blocked', '后台页出现验证码，请展开网页版处理后再删'); return;
    }
    var before = daDelList334();
    var presentBefore = before.some(function (c) { return daSameConv340(c, id); });
    /* build341 回读id/href/标题:标题唯一时标题消失也算证据,
       同名多条只认id/href防误判删掉别条 */
    var title341 = '', titleCnt341 = 0;
    before.forEach(function (c) {
      if (daSameConv340(c, id) && c.title) title341 = c.title;
    });
    if (title341) before.forEach(function (c) {
      if (c.title === title341) titleCnt341++;
    });
    function still341(list) {
      if (list.some(function (c) {
        return daSameConv340(c, id) ||
          (c.href && daExactId347(c.href, id)); /*347*/
      })) return true;
      if (title341 && titleCnt341 === 1 &&
          list.some(function (c) { return c.title === title341; }))
        return true;
      return false;
    }
    var gone340 = 0;
    /* 不在后台列表就直接报已删=虚拟列表未加载时假成功,先真走菜单 */
    function poll(n) {
      var list = daDelList334();
      var still = still341(list);
      var req = window.__daDelReq334;
      var txt = '';
      try { txt = (document.body && document.body.innerText || '').slice(0, 4000); } catch (e) {}
      if (/验证码|人机验证|captcha|verify you are human/i.test(txt)) {
        finish(false, 'blocked', '后台页出现验证码，请展开网页版处理后再删'); return;
      }
      if (req && (req.status === 401 || req.status === 403)) {
        finish(false, 'auth', '删除请求被拒 status=' + req.status + '，请展开网页版重新登录'); return;
      }
      var reqOk = req && req.status >= 200 && req.status < 300;
      /* 三层回读:请求2xx / 确认框已点(DOM) / 列表消失,至少两层或
         删前在列表且删后不在;删掉最后一条列表为空也认 */
      gone340 = still ? 0 : gone340 + 1;
      /* build340 回读行消失才成功:连续两轮列表无此行,且删前在
         列表/请求2xx/确认已点之一,列表已加载或有请求/确认证据;
         列表未加载(空表无证据)不假成功 */
      if (!still && gone340 >= 2 &&
          (presentBefore || reqOk || confirmClicked334) &&
          (list.length || reqOk || confirmClicked334)) {
        var layers = (reqOk ? 'request+' : '') +
          (confirmClicked334 ? 'dom+' : '') + 'list';
        finish(true, layers, '列表已消失' +
          (req ? ' req=' + req.status : ' 请求未抓到')); return;
      }
      if (n < 18) { setTimeout(function () { poll(n + 1); }, 500); return; }
      finish(false, 'unknown', still ? '删除后列表仍有此对话，待确认'
        : '删除后列表未加载，待确认');
    }
    function afterMenu() {
      /* build340 确认弹窗限定+轮询,只点删除类弹窗内精确白名单钮;
         无弹窗(直删)超时后照常回读行消失,不假报确认已点 */
      daConfirmDelete340(function (clicked) {
        if (clicked) confirmClicked334 = true;
        setTimeout(function () { poll(0); }, 500);
      }, 3200);
    }
    function fail(why) {
      var list = daDelList334();
      var still = still341(list);
      if (presentBefore && list.length && !still)
        finish(true, 'already-gone', '列表已无此对话');
      else if (!presentBefore && !still)
        finish(false, 'not-found', '后台列表未找到此对话（可能未加载完），请在左侧重试');
      else finish(false, 'menu', why || '网页版没找到删除入口');
    }
    if (typeof convMenuAction === 'function')
      convMenuAction(id, ['删除', 'Delete'], afterMenu, fail);
    else if (typeof convMenu === 'function') {
      if (id === 'muse-main') { finish(false, 'unsupported', '主聊天不支持删除'); return; }
      convMenu(id, ['删除', 'Delete'], afterMenu);
      /* 菜单找不到时convMenu post error,原生按没找到终结本任务 */
    } else finish(false, 'unsupported', '此 AI 无删除入口');
  }


  /* ===== build460 七AI自测修复 helper(逐家参数 DA460) ===== */
  var DA460 = { pid: 'deepseek', name: 'DeepSeek', home: 'https://chat.deepseek.com/',
    workLabel: '专家模式', video: 0, audio: 0,
    convSel: 'a[href*="/a/chat/s/"]',
    isHome: function (p, q) { return !/\/a\/chat\/s\//.test(p); } };
  var daDiagAt460 = {}, daMergeCache460 = { cid: '', list: [] },
      daMergeAsstOffset460 = 0;
  function daDiag460(stage, e) {
    try {
      var now = Date.now();
      if (now - (daDiagAt460[stage] || 0) < 5000) return;
      daDiagAt460[stage] = now;
      post('diagnostic', 'build460 ' + DA460.pid + ' ' + stage + ' ' +
        String((e && e.message) || e || '').slice(0, 180));
    } catch (e460) {}
  }
  function daNorm460(s) {
    return String(s == null ? '' : s)
      .replace(/[\u200b\u200c\u200d\ufeff]/g, '')
      .replace(/\s+/g, ' ').trim();
  }
  function daMeaningful460(s) { return daNorm460(s).length > 0; }
  function daVisible460(el) {
    if (!el || !el.getBoundingClientRect) return false;
    try {
      var r = el.getBoundingClientRect(), st = getComputedStyle(el);
      return r.width > 0 && r.height > 0 && st.display !== 'none' &&
        st.visibility !== 'hidden' && parseFloat(st.opacity || '1') > 0;
    } catch (e) { daDiag460('visible', e); return false; }
  }
  function daBadScope460(el) {
    return !!(el && el.closest && el.closest(
      'aside, nav, [class*="sidebar"], [class*="side-bar"], ' +
      '[class*="history"], [class*="conversation-item"], ' +
      '[class*="conv-item"], [contenteditable="true"], textarea'));
  }
  /* 裸词/短词只认整词全等:历史标题含「工作/专家/Agent」不命中 */
  function daExactEl460(words, root) {
    if (!words || !words.length) return null;
    var els = (root || document).querySelectorAll(
      'button, [role="button"], [role="menuitem"], [role="option"], div, span');
    var best = null, bestArea = 1e18;
    for (var i = 0; i < els.length && i < 8000; i++) {
      var el = els[i];
      if (!daVisible460(el) || daBadScope460(el)) continue;
      if (el.tagName === 'A') continue;
      var fields = [daNorm460(el.innerText || el.textContent || ''),
        daNorm460(el.getAttribute && el.getAttribute('aria-label')),
        daNorm460(el.getAttribute && el.getAttribute('title'))];
      var hit = false;
      for (var j = 0; j < words.length && !hit; j++)
        for (var k = 0; k < fields.length; k++)
          if (fields[k] && fields[k] === daNorm460(words[j])) hit = true;
      if (!hit) continue;
      var r = el.getBoundingClientRect(), area = r.width * r.height;
      if (area > 0 && area < bestArea) { bestArea = area; best = el; }
    }
    if (best && best.closest) {
      var btn = best.closest('button, [role="button"], [role="menuitem"]');
      if (btn && daNorm460(btn.innerText || btn.textContent || '') ===
          daNorm460(best.innerText || best.textContent || '')) return btn;
    }
    return best;
  }
  function daClick460(el) {
    if (!el) return false;
    try { el.click(); return true; }
    catch (e) { daDiag460('click', e); return false; }
  }
  function daMsgCount460() {
    try {
      if (typeof lastEntries !== 'undefined' && lastEntries)
        return lastEntries.length;
    } catch (e) {}
    try {
      if (typeof lastPostedCount431 !== 'undefined')
        return lastPostedCount431;
    } catch (e2) {}
    return -1;
  }
  /* 新对话回读验证:路径归首页形态且消息归零才报 verified;
     点了没生效明示后导航首页,不假报已开新对话 */
  function daNewConv460(findBtn, homeUrl) {
    var beforePath = location.pathname + location.search;
    try { scrapeMessages(true); } catch (e) { daDiag460('new-scrape', e); }
    setTimeout(function () {
      var btn = null;
      try { btn = findBtn ? findBtn() : null; }
      catch (e2) { daDiag460('new-find', e2); }
      var navigated = false;
      if (btn && daClick460(btn)) {
        post('diagnostic', 'build460 newConversation click ' + beforePath);
      } else {
        navigated = true;
        post('error', '网页版没找到新对话入口，正在导航首页开新对话');
        post('diagnostic', 'build460 newConversation navigate-home ' +
          beforePath);
        location.href = homeUrl || DA460.home;
      }
      var tries = 0;
      (function poll460() {
        setTimeout(function () {
          try { scrapeMessages(true); }
          catch (e3) { daDiag460('new-verify-scrape', e3); }
          setTimeout(function () {
            var cnt = daMsgCount460();
            var home = DA460.isHome(location.pathname, location.search);
            if (home && cnt === 0) {
              post('diagnostic', 'newConversation-verified460 ' +
                DA460.pid + ' path=' + location.pathname);
              try { scrapeConversations(true); } catch (e4) {}
              return;
            }
            if (++tries < 4) { poll460(); return; }
            if (!navigated) {
              navigated = true; tries = 0;
              post('error', '新对话没验证通过（路径/消息未归零），正在导航首页');
              location.href = homeUrl || DA460.home;
              poll460(); return;
            }
            post('error', '新对话失败：已导航首页但消息未归零，请展开网页版确认');
            try { scrapeConversations(true); } catch (e5) {}
          }, 300);
        }, 650);
      })();
    }, 250);
  }
  /* 清除全部滚动穷尽:滚历史容器到底+无新 id 两轮才算穷尽;
     无可滚容器须两轮收集稳定;超时/步数满报未穷尽(partial) */
  function daScrollEl460() {
    var cands = document.querySelectorAll(
      'aside, nav, [class*="sidebar"], [class*="side-bar"], ' +
      '[class*="history"], [class*="conversation-list"], ' +
      '[class*="chat-list"], [class*="scroll"]');
    var best = null, bestScore = 0;
    for (var i = 0; i < cands.length; i++) {
      var el = cands[i];
      if (!daVisible460(el)) continue;
      var over = el.scrollHeight - el.clientHeight;
      if (over < 40) continue;
      var rows = 0;
      try { rows = el.querySelectorAll(DA460.convSel).length; }
      catch (e) { daDiag460('scroll-sel', e); }
      var score = over + rows * 1000;
      if (rows > 0 && score > bestScore) { bestScore = score; best = el; }
    }
    return best;
  }
  function daScrollExhaust460(done) {
    var acc = {}, list = [];
    function collect() {
      try {
        (daDelList334() || []).forEach(function (c) {
          if (c && c.id && !acc[c.id]) { acc[c.id] = 1; list.push(c); }
        });
      } catch (e) { daDiag460('delete-collect', e); }
    }
    collect();
    var sc = daScrollEl460();
    if (!sc) {
      setTimeout(function () {
        var n = list.length; collect();
        done(list.length === n, list);
      }, 700);
      return;
    }
    var steps = 0, stable = 0, lastCount = list.length;
    (function tick() {
      try {
        sc.scrollTop = sc.scrollHeight;
        sc.dispatchEvent(new Event('scroll', { bubbles: true }));
      } catch (e) { daDiag460('delete-scroll', e); }
      setTimeout(function () {
        collect();
        var atBottom = sc.scrollTop + sc.clientHeight >=
          sc.scrollHeight - 4;
        if (list.length === lastCount && atBottom) stable++;
        else stable = 0;
        lastCount = list.length;
        if (stable >= 2) { done(true, list); return; }
        if (++steps > 40) { done(false, list); return; }
        tick();
      }, 450);
    })();
  }
  /* 附件逐家能力预检(桥侧第二道门):图/txt/文档/压缩/视频/
     音频/个数/单件/总大小;明确不支持发送前明示 */
  function daFileKind460(name, mime) {
    var ext = String(name || '').split('.').pop().toLowerCase();
    mime = String(mime || '').toLowerCase();
    if (/^(png|jpe?g|gif|webp|heic|heif|bmp|svg|tiff?|avif)$/.test(ext) ||
        mime.indexOf('image/') === 0) return 'image';
    if (/^(txt|md|csv|json|log|xml|ya?ml|html?|tsv)$/.test(ext) ||
        mime.indexOf('text/') === 0) return 'txt';
    if (/^(pdf|docx?|xlsx?|pptx?|rtf|odt|ods|odp|epub)$/.test(ext))
      return 'doc';
    if (/^(zip|rar|7z|tar|gz|tgz)$/.test(ext)) return 'archive';
    if (/^(mp4|mov|m4v|webm|mkv|avi)$/.test(ext) ||
        mime.indexOf('video/') === 0) return 'video';
    if (/^(mp3|m4a|wav|aac|ogg|opus|flac)$/.test(ext) ||
        mime.indexOf('audio/') === 0) return 'audio';
    if (/^(exe|msi|dmg|apk|ipa)$/.test(ext)) return 'exec';
    return 'other';
  }
  function daCapErr460(files) {
    files = files || [];
    if (files.length > 10)
      return DA460.name + '一次最多发10个附件，你选了' +
        files.length + '个，没发送';
    var total = 0;
    for (var i = 0; i < files.length; i++) {
      var f = files[i] || {};
      var name = f.name || '附件';
      var size = f.size || (f.b64 ? f.b64.length * 0.75 : 0);
      total += size;
      if (size > 20 * 1024 * 1024)
        return '「' + name + '」超过' + DA460.name +
          '单件20MB上限，没发送';
      var kind = daFileKind460(name, f.mime || f.type);
      if (kind === 'video' && !DA460.video)
        return DA460.name + '不支持发视频附件「' + name + '」，没发送';
      if (kind === 'audio' && !DA460.audio)
        return DA460.name + '不支持发音频附件「' + name + '」，没发送';
      if (kind === 'exec')
        return DA460.name + '不支持发安装包/可执行文件「' + name +
          '」，没发送';
    }
    if (total > 24 * 1024 * 1024)
      return '附件超过' + DA460.name + '总上限24MB，没发送';
    return '';
  }
  function daAcceptOk460(input, f) {
    var acc = String((input && input.getAttribute &&
      input.getAttribute('accept')) || '').toLowerCase().trim();
    if (!acc) return true;
    var type = String((f && (f.mime || f.type)) || '').toLowerCase();
    var ext = '.' + String((f && f.name) || '').split('.').pop()
      .toLowerCase();
    return acc.split(',').some(function (tok) {
      tok = tok.trim();
      return tok === '*/*' || (type && tok === type) ||
        (type && tok.slice(-2) === '/*' &&
         tok.slice(0, -1) === type.split('/')[0] + '/') ||
        (tok.charAt(0) === '.' && tok === ext);
    });
  }
  /* openAttachment 打分选入口:composer 近/accept 全兼容/
     multiple 优先,头像/设置/历史/侧栏重罚,不点首个 input */
  function daScoreInput460(input, files) {
    if (!input || input.disabled) return -1e9;
    var score = 0;
    var sig = String(input.className || '') + ' ' +
      ((input.getAttribute && (input.getAttribute('aria-label') || '')) || '') +
      ' ' + ((input.getAttribute &&
        (input.getAttribute('data-testid') || '')) || '');
    if (/avatar|profile|头像|settings|设置/i.test(sig)) score -= 1000;
    if (input.closest && input.closest(
        'aside, nav, [class*="history"], [class*="sidebar"]'))
      score -= 500;
    var comp = document.querySelector(
      'textarea, [contenteditable="true"]');
    if (comp && input.closest && comp.closest) {
      var form = comp.closest('form');
      if (form && form.contains(input)) score += 500;
      else {
        try {
          var a = comp.getBoundingClientRect(),
              b = input.getBoundingClientRect();
          var dist = Math.abs(a.top - b.top) + Math.abs(a.left - b.left);
          score += Math.max(0, 300 - dist / 4);
        } catch (e) {}
      }
    }
    if (input.multiple) score += 50;
    else if ((files || []).length > 1) score -= 400;
    (files || []).forEach(function (f) {
      score += daAcceptOk460(input, f) ? 300 : -400;
    });
    return score;
  }
  function daBestInput460(files) {
    var inputs = document.querySelectorAll('input[type="file"]');
    var best = null, bestScore = -1e9;
    for (var i = 0; i < inputs.length; i++) {
      var s = daScoreInput460(inputs[i], files);
      if (s > bestScore) { bestScore = s; best = inputs[i]; }
    }
    return bestScore > -500 ? best : null;
  }
  function daOpenAttach460() {
    var input = daBestInput460([]);
    if (input) { daClick460(input); return; }
    var attachSel = (typeof CFG !== 'undefined' && CFG.attachSelectors) || [];
    var attachWords = (typeof CFG !== 'undefined' && CFG.attachWords) ||
      ['上传文件', '添加文件', '附件', '上传', 'Attach', 'Upload'];
    var ab = null;
    try {
      ab = (typeof qVisible === 'function' && attachSel.length)
        ? qVisible(attachSel) : null;
    } catch (e) { daDiag460('attach-sel', e); }
    if (!ab) ab = daExactEl460(attachWords);
    if (!ab) { post('error', '网页版没找到附件按钮'); return; }
    daClick460(ab);
    setTimeout(function () {
      var f2 = daBestInput460([]);
      if (f2) { daClick460(f2); return; }
      var item = daExactEl460(['上传文件', '添加文件', '上传图片',
        'Upload files', 'Add files', 'Upload', '文件', '图片']);
      if (item) daClick460(item);
      setTimeout(function () {
        var f3 = daBestInput460([]);
        if (f3) daClick460(f3);
        else post('error', '网页版附件入口没打开文件选择（页面可能改版）');
      }, 500);
    }, 500);
  }
  /* 虚拟列表锚点合并:当前窗是缓存子集时补回窗外条目,
     锚点=角色+正文前缀+附件名,顺序匹配防同文误并 */
  function daAnchor460(m) {
    return (m.role || '') + '|' +
      daNorm460(m.content || '').slice(0, 120) + '|' +
      (m.attachments || []).map(function (a) {
        return (a.kind || '') + ':' + (a.name || '');
      }).join(',');
  }
  function daMergeVirtual460(list, cid) {
    if (!list || !list.length) {
      daMergeCache460 = { cid: cid, list: [] };
      daMergeAsstOffset460 = 0;
      return list;
    }
    if (daMergeCache460.cid !== cid) {
      daMergeCache460 = { cid: cid, list: list.slice() };
      daMergeAsstOffset460 = 0;
      return list;
    }
    var cache = daMergeCache460.list;
    if (list.length >= cache.length) {
      daMergeCache460.list = list.slice(0, 300);
      daMergeAsstOffset460 = 0;
      return list;
    }
    var pos = {}, i, j;
    for (i = 0; i < cache.length; i++) {
      var a = daAnchor460(cache[i]);
      (pos[a] = pos[a] || []).push(i);
    }
    var first = -1, last = -1, matched = 0, cursor = -1;
    for (j = 0; j < list.length; j++) {
      var cands = pos[daAnchor460(list[j])] || [];
      var hit = -1;
      for (i = 0; i < cands.length; i++)
        if (cands[i] > cursor) { hit = cands[i]; break; }
      if (hit >= 0) {
        if (first < 0) first = hit;
        last = hit; cursor = hit; matched++;
      }
    }
    if (matched < Math.min(3, list.length) || first < 0) {
      daMergeCache460.list = list.slice(0, 300);
      daMergeAsstOffset460 = 0;
      return list;
    }
    var pre = cache.slice(0, first), post = cache.slice(last + 1);
    var merged = pre.concat(list).concat(post).slice(0, 300);
    daMergeAsstOffset460 = pre.filter(function (m) {
      return m.role !== 'user';
    }).length;
    daMergeCache460.list = merged.slice();
    if (pre.length || post.length)
      daDiag460('virtual-merge', 'pre=' + pre.length +
        ' post=' + post.length + ' cur=' + list.length);
    return merged;
  }
  /* 生成增长推断:末条助手持续变长=生成中(停止钮漏认兜底),
     稳定2.5s结束;新用户轮/切会话重置 */
  function daGrowth460(messages, st) {
    var cid = location.pathname, userN = 0, i;
    for (i = 0; i < messages.length; i++)
      if (messages[i].role === 'user') userN++;
    var last = messages[messages.length - 1];
    var len = last && last.role !== 'user'
      ? (last.content || '').length + (last.thinking || '').length : 0;
    var now = Date.now();
    if (st.cid !== cid || st.userN !== userN) {
      st.cid = cid; st.userN = userN; st.len = len;
      st.until = 0; return false;
    }
    if (len > st.len && last && last.role !== 'user')
      st.until = now + 2500;
    st.len = len;
    return now < (st.until || 0);
  }
  /* 原生选项卡解析:助手块内选项钮/芯片/卡片补进正文,
     操作行与猜你想问建议不算选项 */
  function daAppendOptions460(content, root) {
    if (!root || !root.querySelectorAll) return content;
    try {
      var els = root.querySelectorAll(
        'button, [role="button"], [class*="option"], ' +
        '[class*="choice"], [class*="chip"], [data-testid*="option"]');
      var lines = [], seen = {};
      for (var i = 0; i < els.length && lines.length < 12; i++) {
        var el = els[i];
        if (!daVisible460(el)) continue;
        if (el.closest && el.closest(
            '[class*="suggest"], [class*="recommend"]')) continue;
        var t = daNorm460(el.innerText || el.textContent || '');
        if (!t || t.length > 300 || seen[t]) continue;
        if (/猜你想问|^(复制|分享|朗读|重新生成|赞|踩|点赞|点踩|更多|展开|收起|发送|停止|Copy|Share|Like|Dislike|Regenerate|More actions|Try again)$/i
              .test(t)) continue;
        var cls = String(el.className || '') + ' ' +
          ((el.getAttribute && (el.getAttribute('data-testid') || '')) || '');
        var isOpt = /^(?:选项\s*)?[A-Ha-h]\s*[.、)）:：]\s*\S/.test(t) ||
          (/option|choice/i.test(cls) && t.length <= 120);
        if (!isOpt) continue;
        seen[t] = 1;
        if (daNorm460(content).indexOf(t) < 0) lines.push(t);
      }
      if (lines.length)
        return (content ? content + '\n\n' : '') + lines.join('\n');
    } catch (e) { daDiag460('options', e); }
    return content;
  }
  /* 附件载荷统一:kind/name/url/cover/link/size/mime/blob/
     oversized 字段齐全,原生不再猜缺省 */
  function daMime460(name) {
    var ext = String(name || '').split('.').pop().toLowerCase();
    var map = { png: 'image/png', jpg: 'image/jpeg', jpeg: 'image/jpeg',
      gif: 'image/gif', webp: 'image/webp', svg: 'image/svg+xml',
      mp4: 'video/mp4', mov: 'video/quicktime', webm: 'video/webm',
      mp3: 'audio/mpeg', m4a: 'audio/mp4', wav: 'audio/wav',
      pdf: 'application/pdf', zip: 'application/zip',
      txt: 'text/plain', md: 'text/markdown', csv: 'text/csv',
      json: 'application/json', doc: 'application/msword',
      docx: 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      xls: 'application/vnd.ms-excel',
      xlsx: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      ppt: 'application/vnd.ms-powerpoint',
      pptx: 'application/vnd.openxmlformats-officedocument.presentationml.presentation' };
    return map[ext] || '';
  }
  function daNormAtts460(list) {
    (list || []).forEach(function (m) {
      (m.attachments || []).forEach(function (a) {
        a.kind = a.kind || 'file';
        a.name = a.name || (a.kind === 'image' ? '图片' :
          a.kind === 'video' ? '视频' : '附件');
        a.url = a.url || '';
        a.cover = a.cover || '';
        a.link = a.link || '';
        a.size = a.size || '';
        a.mime = a.mime || daMime460(a.name);
        a.blob = !!a.blob;
        a.oversized = !!a.oversized;
      });
    });
    return list;
  }

  var api = {
    cmd: function (name, args) {
      args = args || {};
      var known460 = { refreshConversations:1, clickSide:1, playMsg:1,
        fetchSources:1, scrapeMessages:1, diagnostic:1,
        switchConversation:1, newConversation:1, send:1, sendWithFiles:1,
        stop:1, regenerate:1, deleteAllConversations:1, cancelDeleteAll:1,
        cancelDeleteAllConversations:1, deleteConversation:1,
        renameConversation:1, search:1, setToggle:1, like:1,
        dislikeFeedback:1, editResend:1, openAttachment:1 };
      if (!known460[name]) {
        post('cmdAck', { name: name, state: 'unknown', ok: false,
          detail: '未知命令' });
        return false;
      }
      if (name !== 'refreshConversations' && name !== 'scrapeMessages' &&
          name !== 'diagnostic')
        post('cmdAck', { name: name, state: 'accepted', ok: true });
      try {
        if (name === 'refreshConversations') {
          if (!checkLogin()) { scrapeConversations(true); scrapeSideItems(true); checkCloud(); }
        }
        else if (name === 'clickSide') {
          var sel2 = sideIndex[args.key];
          if (sel2) {
            clickEl(sel2);
            setTimeout(function () {
              scrapeMessages(true); scrapeConversations(true); scrapeSideItems(true);
            }, 900);
          } else post('error', '左侧功能已变化，请重新打开抽屉再点');
        }
        else if (name === 'playMsg') {
          /* DS用户视频形态:气泡里常是文件卡/缩略图,点开才挂
             <video>播放层;旧版只在blockAncestor里找现成video,
             找不到按消息下标取全页第N个video(下标空间不同,
             会播错别人的视频)。改:认条目blk+祖先链找video,
             没有则点本条视频文件卡等播放层挂载再提取真流 */
          var entry = lastEntries[args.index];
          var vid = null;
          var scopes443 = [];
          if (entry) {
            if (entry.blk) scopes443.push(entry.blk);
            var anc443 = entry.el;
            for (var up443 = 0; up443 < 5 && anc443; up443++) {
              if (scopes443.indexOf(anc443) < 0) scopes443.push(anc443);
              anc443 = anc443.parentElement;
            }
          }
          for (var sc443 = 0; sc443 < scopes443.length && !vid; sc443++) {
            var v443 = scopes443[sc443].querySelectorAll
              ? scopes443[sc443].querySelectorAll('video') : [];
            for (var vi443 = 0; vi443 < v443.length; vi443++)
              if (!dsUserBetween433(entry.el, v443[vi443])) {
                vid = v443[vi443]; break;
              }
          }
          var playVid443 = function (vEl443) {
            if (vEl443.scrollIntoView) vEl443.scrollIntoView({ block: 'center' });
            if (vEl443.play) { var pr = vEl443.play(); if (pr && pr.catch) pr.catch(function () {}); }
            (function poll211(n){ var src=vEl443?(vEl443.currentSrc||vEl443.src||''):''; if(src&&/^https?:/i.test(src)){post('videoStream',{url:src,poster:(vEl443.poster||''),link:''});return;} if(n<8){setTimeout(function(){poll211(n+1);},400);}else post('videoStream',{url:'',link:args.link||''});})(0); /* build211 提取真流弹窗播,不展开网页版 */
          };
          if (vid) playVid443(vid);
          else {
            var hasVidAtt443 = entry && (entry.msg.attachments || []).some(
              function (a) {
                return a.kind === 'video' ||
                  /\.(mp4|mov|webm|m4v)$/i.test(a.name || '');
              });
            var card443 = null;
            if (hasVidAtt443) {
              for (var cs443 = 0; cs443 < scopes443.length && !card443; cs443++) {
                var cards443 = scopes443[cs443].querySelectorAll
                  ? scopes443[cs443].querySelectorAll(
                      '[class*="file-card"], [class*="attachment"], [class*="video"]')
                  : [];
                for (var ci443 = 0; ci443 < cards443.length; ci443++) {
                  if (dsUserBetween433(entry.el, cards443[ci443])) continue;
                  if (visible(cards443[ci443])) { card443 = cards443[ci443]; break; }
                }
              }
            }
            if (card443) {
              clickEl(card443);
              (function pollCard443(n) {
                var vs443 = document.querySelectorAll('video');
                var found443 = null;
                for (var i443 = 0; i443 < vs443.length; i443++)
                  if (visible(vs443[i443])) { found443 = vs443[i443]; break; }
                if (found443) { playVid443(found443); return; }
                if (n < 10) { setTimeout(function () { pollCard443(n + 1); }, 350); return; }
                post('videoStream', { url: '', link: args.link || '' });
              })(0);
            } else post('videoStream',{url:'',link:args.link||''}); /* build435 回终局,原生兜底不无限等 */
          }
        }
        else if (name === 'fetchSources') { fetchSources(args.index || 0); }
        else if (name === 'scrapeMessages') {
          /* build337 原生拉刮先滚底渲染尾部再刮+300ms补刮,刮全不靠手点∨ */
          if (!checkLogin()) {
            /* build443 已定稿锁存窗内且DOM自上次刮取无变化:
               看门狗idle重刮跳过(不滚底不force全刮,滚底本身
               还会扰动虚拟列表制造结构抖动);DOM有变化或锁存
               到期照常拉刮 */
            if (dsDoneLatched443() &&
                dsPerf433.cid === location.pathname &&
                dsPerf433.scrapedVer === dsPerf433.mutVer) {
              var skipDiag443 = 'build443 定稿后看门狗重刮跳过(无DOM变化)';
              if (skipDiag443 !== lastDiag) {
                lastDiag = skipDiag443; post('diagnostic', skipDiag443);
              }
            } else { dsScrollBottom337(true); scrapeMessages(true); }
          }
        }
        else if (name === 'diagnostic') diagnostic();
        else if (name === 'switchConversation') {
          /* build200 点历史空白不加载:点击未真切换时按href直达兜底,
             刮取多轮重试等网页把历史消息渲染出来 */
          var beforePath = location.pathname + location.search;
          var clickedConv = clickConv(args.id);
          if (!clickedConv && args.id && /^(\/|https?:)/.test(args.id)) {
            location.href = args.id; clickedConv = true;
          }
          if (!clickedConv) post('error', '没找到该会话（列表可能已变化）build201');
          setTimeout(function () {
            if (clickedConv && args.id && /^\//.test(args.id) &&
                (location.pathname + location.search) === beforePath &&
                !daPathHasSeg347(location.pathname, args.id)) location.href = args.id; /*347 路径段相等*/
          }, 900);
          [500, 1400, 3000].forEach(function (ms) { /* build225 切对话首刮提前500ms,后两轮兜底 */
            /* build337 切对话滚到最新底部再刮,历史尾部渲染全 */
            setTimeout(function () { dsScrollBottom337(true); scrapeMessages(true); if (ms > 2000) scrapeConversations(true); }, ms);
          });
        }
        else if (name === 'newConversation') {
          daMergeCache460 = { cid: '', list: [] };
          daNewConv460(function () {
            return qVisible(CFG.newSelectors || []) ||
              daExactEl460(CFG.newWords);
          }, (CFG.newURL || CFG.home));
        }
        else if (name === 'send') { doSend(args.text || '', !!args.retry, '', false, args.turnId || ''); }
        else if (name === 'sendWithFiles') { sendWithFiles300(args); }
        else if (name === 'stop') {
          window.__daSendEpoch443 = (window.__daSendEpoch443 || 0) + 1; /* 取消在途发送尝试/附件等待 */
          dsStopCache337 = { at: 0, val: null }; /* 不用缓存:生成刚结束时同位钮已变回发送,点缓存会误发草稿 */
          var sb2 = stopButton();
          /* DS停止钮是ds-icon-button div,走pointer序列同发送钮,
             不只靠合成click;点后清生成预期,否则expect/grow
             残留让gen再假1约2.7s、done锁存迟迟不置 */
          if (sb2) { clickEl(sb2); dsExpectGen336 = false; dsGrowGen337 = false; }
          else post('error', '网页版没找到停止按钮（可能已生成完）');
          dsStopCache337 = { at: 0, val: null };
          setTimeout(function () { dsScrollBottom337(true); scrapeMessages(true); }, 600); /* build337 停后滚底刮全 */
        }
        else if (name === 'regenerate') {
          /* build187真触发验证:真机赞图标会点亮(点击通路没问题),
             重新生成显示生效中但实际没重发——旧版点完就报成功假报。
             改点前快照(生成态/正文哈希),点后轮询验证网页真开始
             生成或正文变化;没验证到换原生click再点一次再验;
             仍没触发明报没生效+证据,不假报。 */
          var entR = (args.index >= 0) ? assistantEntry(args.index) : null;
          var elR = entR ? entR.el : null;
          if (!elR) { post('error', '重新生成没生效：没定位到这条回复（下拉刷新后再点）'); return; }
          var snapText = txt(elR), snapGen = isGenerating();
          var snapStop443 = !!stopButton(); /* 残留停止钮不算重生证据 */
          var verifyRegen = function (btn, ev, round) {
            var checks = 0;
            var check = function () {
              checks++;
              var ent2 = assistantEntry(args.index);
              var nowText = ent2 && ent2.el ? txt(ent2.el) : '';
              if ((!snapGen && !snapStop443 && stopButton()) ||
                  (nowText && nowText !== snapText)) {
                post('diag', 'regen verified round' + round + ' ' + ev);
                scrapeMessages(true);
                return;
              }
              if (checks < 4) { setTimeout(check, checks === 1 ? 600 : 900); return; }
              if (round === 1 && btn) {
                /* 合成点击没触发:换原生click直点本体再验一轮 */
                try { btn.click(); } catch (e) {}
                verifyRegen(btn, ev + ' 原生click重试', 2);
                return;
              }
              post('error', '重新生成没生效：已点重新生成钮但网页没开始生成（正文未变、无生成态）。定位证据：' + ev);
              scrapeMessages(true);
            };
            setTimeout(check, 500);
          };
          dsAction(elR, 'regen', function (rb, ev) {
            /* build443 重新生成钮已点=真正新一轮,清定稿锁存,
               否则verify的isGenerating被锁存压住误判没生效 */
            if (rb) { dsNewRound443(); verifyRegen(rb, ev, 1); }
            else {
              post('error', '重新生成没生效：网页操作行没找到重新生成钮。定位证据：' + ev);
              setTimeout(function () { scrapeMessages(true); }, 800);
            }
          });
        }
        else if (name === 'deleteAllConversations') { deleteAllConversations(); }
        else if (name === 'cancelDeleteAll' ||
                 name === 'cancelDeleteAllConversations') {
          daCancelDeleteAll346();
        }
        else if (name === 'deleteConversation') { daDeleteOne334(args.id); }
        else if (name === 'renameConversation') {
          convMenuAction(args.id, ['重命名', 'Rename'], function () {
            setTimeout(function () {
              var input = document.querySelector('input[type="text"], input:not([type])');
              if (input) {
                setComposerValue(input, args.title || '');
                input.dispatchEvent(new KeyboardEvent('keydown', { key: 'Enter', keyCode: 13, bubbles: true }));
                var ok = findByText(['确定', '保存', 'Confirm', 'Save']);
                if (ok) ok.click();
              } else post('error', '重命名输入框没找到（页面可能改版）');
            }, 500);
          });
        }
        else if (name === 'search') {
          /* 只点精确「搜索/Search」入口:子串档会误点智能搜索
             开关(把联网搜索切掉)或标题含搜索的会话 */
          var sb3 = null, sbEls = document.querySelectorAll(
            'button, [role="button"], a, [aria-label]');
          for (var si = 0; si < sbEls.length && !sb3; si++) {
            var se = sbEls[si];
            if (!visible(se)) continue;
            if (se.closest && se.closest('a[href*="/a/chat/s/"]')) continue;
            var sfields = [txt(se),
              (se.getAttribute('aria-label') || '').trim(),
              (se.getAttribute('title') || '').trim()];
            for (var sf = 0; sf < sfields.length; sf++)
              if (CFG.searchWords.indexOf(sfields[sf]) >= 0 ||
                  (/^搜索/.test(sfields[sf]) && sfields[sf].length <= 8) ||
                  /^Search\b/i.test(sfields[sf])) { sb3 = se; break; }
          }
          if (sb3 && sb3.tagName !== 'INPUT') sb3.click();
          setTimeout(function () {
            var input = q(['input[type="search"]', 'input[placeholder*="搜索"]', 'input[placeholder*="Search"]', 'input[placeholder*="search"]']);
            if (input) {
              setComposerValue(input, args.keyword || '');
              setTimeout(function () { scrapeConversations(true); }, 900);
            } else if (!args.keyword) scrapeConversations(true);
            else post('error', '网页版搜索框没找到（页面可能改版）');
          }, 350);
        }
        else if (name === 'setToggle') {
          var words = (!args.on && CFG.toggleOffWords && CFG.toggleOffWords[args.name]) || CFG.toggles[args.name] || [];
          var applyToggle = function (btn, retried) {
            var beforeOn = toggleOn(btn);
            if (beforeOn !== !!args.on) clickEl(btn);
            setTimeout(function () {
              var b2 = findToggle(words) || btn;
              var nowOn = toggleOn(b2);
              /* 点了但状态纹丝不动=点击没落到胶囊处理器,换本体
                 原生click重试一次;状态已变不重试防双切 */
              if (nowOn !== !!args.on && nowOn === beforeOn && !retried) {
                try { b2.click(); } catch (e) { clickEl(b2); }
                setTimeout(function () {
                  var b3 = findToggle(words) || b2;
                  var on3 = toggleOn(b3);
                  dsToggleCache[args.name] = on3;
                  post('toggleState', { name: args.name, on: on3,
                    found: on3 === !!args.on });
                }, 400);
                return;
              }
              dsToggleCache[args.name] = nowOn;
              post('toggleState', { name: args.name, on: nowOn,
                found: nowOn === !!args.on });
            }, 400);
          };
          var btn = findToggle(words);
          if (!btn) {
            var menu = findToggle(CFG.toggleMenuWords || []); /* build229 不拿上传钮当菜单 */
            if (menu) {
              menu.click();
              setTimeout(function () {
                var b3 = findToggle(words);
                if (!b3) { post('toggleState', { name: args.name, on: !!args.on, found: false }) /*build352 found=false报期望值,原生!on回滚旧态,报!args.on会假生效*/; return; }
                applyToggle(b3);
              }, 500);
              return;
            }
            post('toggleState', { name: args.name, on: !!args.on, found: false }) /*build352 found=false报期望值,原生!on回滚旧态,报!args.on会假生效*/; return;
          }
          applyToggle(btn);
        }
        else if (name === 'like') {
          var ent = assistantEntry(args.index);
          var el = ent ? ent.el : null;
          if (!el) { post('error', (args.dislike ? '踩' : '赞') + '没生效：没定位到这条回复（下拉刷新后再点）'); return; }
          dsAction(el, args.dislike ? 'dislike' : 'like', function (btn2, ev) {
            if (btn2) post('diag', 'like clicked dislike=' + !!args.dislike + ' ' + ev);
            else post('error', (args.dislike ? '踩' : '赞') + '没生效：网页操作行没找到该钮。定位证据：' + ev);
            setTimeout(function () { scrapeMessages(true); }, 700);
          });
        }
        else if (name === 'dislikeFeedback') {
          /* build180 点踩走操作行定位单点,之后驱动网页反馈窗 */
          var ent2 = assistantEntry(args.index);
          var el2 = ent2 ? ent2.el : null;
          if (!el2) { post('error', '踩没生效：没定位到这条回复（下拉刷新后再点）'); return; }
          dsAction(el2, 'dislike', function (db, ev) {
            if (!db) { post('error', '踩没生效：网页操作行没找到踩钮。定位证据：' + ev); return; }
            post('diag', 'dislike clicked ' + ev);
          var tries = 0;
          var drive = function () {
            tries++;
            var dlg = null;
            var cands = document.querySelectorAll('[role="dialog"], [class*="modal"], [class*="dialog"], [class*="feedback"], [class*="popover"]');
            for (var i = 0; i < cands.length; i++) {
              if (!visible(cands[i])) continue;
              var t = txt(cands[i]);
              if (/反馈|feedback|不满意|有害|虚假信息|没有帮助/i.test(t)) { dlg = cands[i]; break; }
            }
            if (!dlg) {
              if (tries < 8) { setTimeout(drive, 350); return; }
              setTimeout(function () { scrapeMessages(true); }, 400);
              return;
            }
            if (args.category) {
              var chip = findByText([args.category], dlg);
              if (!chip) { /* 类目可能是普通 div 胶囊 */
                var divs = dlg.querySelectorAll('div, span');
                for (var j = 0; j < divs.length; j++) {
                  if (visible(divs[j]) && txt(divs[j]).replace(/\s+/g, '') === String(args.category).replace(/\s+/g, '')) { chip = divs[j]; break; }
                }
              }
              if (chip) clickEl(chip);
            }
            var finish = function () {
              var sub = findByText(['提交', 'Submit', '确定', '发送', 'Done'], dlg);
              if (sub) clickEl(sub);
              else { var esc = findByText(['取消', 'Cancel', '关闭'], dlg); if (esc) clickEl(esc); }
              setTimeout(function () { scrapeMessages(true); }, 700);
            };
            if (args.text) {
              var ta = dlg.querySelector('textarea, input[type="text"], [contenteditable="true"]');
              if (ta) { setComposerValue(ta, args.text); setTimeout(finish, 300); return; }
            }
            setTimeout(finish, 250);
          };
            setTimeout(drive, 450);
          });
        }
        else if (name === 'editResend') {
          var users = qAll(CFG.userSelectors);
          var uel = users.els[args.index];
          var editBtn = uel ? findByText(['编辑', 'Edit'], uel.parentElement || uel) : null;
          if (editBtn) {
            editBtn.click();
            setTimeout(function () {
              var ta = q(['textarea', '[contenteditable="true"]']);
              if (ta) {
                setComposerValue(ta, args.text || '');
                setTimeout(function () {
                  var ok = findByText(['发送', '确定', '保存', 'Send', 'Save']);
                  if (ok) { dsNewRound443(); ok.click(); } /* build443 编辑重发=新一轮清锁存 */
                  daLater346('final900', function () { scrapeMessages(true); }, 900);
                }, 250);
              }
            }, 500);
          } else post('error', '网页版没找到编辑按钮（该消息可能不支持编辑）');
        }
        else if (name === 'openAttachment') { daOpenAttach460(); }
      } catch (e) {
        post('error', '网页桥执行出错：' + (e && e.message ? e.message : e));
        post('cmdAck', { name: name, state: 'failed', ok: false,
          detail: String((e && e.message) || e).slice(0, 180) });
      }
      return true;
    }
  };
  window.__daBridge = api;

  setTimeout(function () {
    startObserver();
    /* build337 首载滚底再首刮,恢复的旧滚动位不截断最新回复 */
    if (!checkLogin()) { dsScrollBottom337(true); scrapeConversations(true); scrapeMessages(true); scrapeSideItems(true); checkCloud(); }
    diagnostic();
  }, 1400);
})();
