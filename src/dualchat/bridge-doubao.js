/* 豆包 web bridge: native shell <-> doubao.com page.
   Data comes only from the web page DOM; commands drive the page itself. */
(function () {
  if (window.__daBridge) return;
  var CFG = {
    name: '豆包', handler: 'daBridge_doubao', home: 'https://www.doubao.com/chat/',
    /* Selectors borrowed from the DoubaoShell source audit (SEL table):
       data-testid first, class candidates + structural fallback behind.
       Not yet verified against the real logged-in DOM. */
    convSelectors: ['[data-testid*="conversation-item"]', '[class*="conversation-item"]',
      '[class*="conv-item"]', 'a[href*="/chat/"]'],
    convSkip: ['新对话', '新建对话', '豆包', '搜索'],
    groupSelectors: ['[data-testid*="message-block"]', '[class*="message-block"]',
      '[class*="message-item"]', '[class*="chat-item"]'],
    userSelectors: ['[class*="send-message"]', '[data-role="user"]', '[class*="user-message"]'],
    aiSelectors: ['[data-testid="message_text_content"]', '[class*="receive-message"]',
      '[data-role="assistant"]'],
    blockSelectors: ['[data-testid="message_text_content"]', '[data-testid*="message_text"]',
      '[class*="message-content"]', '[class*="receive-message"]', '[class*="send-message"]'],
    /* build352 裸user/self子串会命中user-avatar/self-start(Tailwind)
       把助手条误判用户;只认复合标记或整token */
    userClassRe: /send-message|user-message|message-user|self-message|human-message|from-me|(^|\s)user(\s|$)/i,
    aiClassRe: /receive-message|assistant-message|message-assistant|ai-message|bot-message|from-ai|from-assistant|(^|\s)assistant(\s|$)/i,
    thinkingSelectors: ['[class*="thinking"]', '[class*="think-content"]', '[data-testid*="think"]'],
    refsSelectors: ['[class*="reference"]', '[class*="search-source"]',
      '[class*="citation"]', '[data-testid*="ref"]'],
    contentSelectors: ['[data-testid="message_text_content"]', '[class*="markdown"]',
      '[class*="message-content"]'],
    composerSelectors: ['textarea[data-testid="chat_input_input"]',
      'div[data-testid="chat_input_input"]',
      'div[contenteditable="true"][data-testid*="input"]',
      'div[contenteditable="true"][role="textbox"]', 'textarea[placeholder]', 'textarea'],
    newSelectors: ['button[aria-label*="新对话"]', '[role="button"][aria-label*="新对话"]'],
    attachSelectors: ['button[aria-label*="附件"]', 'button[aria-label*="上传"]', '[role="button"][aria-label*="附件"]'],
    attachWords: ['上传文件', '添加文件', '附件', 'Upload'],
    actionWords: ['分享', '朗读', '复制', '重新生成', '赞', '踩'],
    sendSelectors: ['[data-testid="chat_input_send_button"]',
      'button[data-testid="chat_input_send_button"]',
      'button[data-testid="send-button"]', 'button[aria-label*="发送"]',
      '[data-testid*="send-button"] [role="button"]', '[class*="send-btn"]',
      '[class*="sendBtn"]', 'button[type="submit"]'],
    stopSelectors: ['button[data-testid*="stop"]', 'button[aria-label*="停止"]',
      '[class*="stop"][role="button"]',
      /* build333 豆包停止钮实测常不命中上面三条(日志流式期 gen 恒0),
         放宽到任意元素 testid/aria/class 含 stop/停止生成 */
      '[data-testid*="stop"]', '[aria-label*="停止生成"]',
      '[class*="stop-btn"]', '[class*="stopBtn"]', '[class*="stop-button"]'],
    sideSelectors: ['[class*="sidebar"]', '[class*="side-bar"]', '[data-testid*="sidebar"]', 'nav'],
    sideNoiseWords: ['复制', '重新生成', '展开', '收起', '分享', '点赞', '点踩', '参考',
      '参考资料', '深度思考', '停止生成', '继续', '重新回答', '编辑', '朗读', '停止朗读',
      '来源', '复制代码'],
    cloudSelectors: ['[class*="cloud-pc"]', '[class*="cloudpc"]', '[data-testid*="cloud"]',
      'canvas[class*="screen"]', 'iframe[src*="cloud"]'],
    visibleOnly: true,
    sendWords: ['发送'], stopWords: ['停止生成', '停止'],
    regenSelectors: ['[data-testid*="regenerate"]', '[data-testid*="refresh"]',
      'button[aria-label*="重新"]', 'button[aria-label*="刷新"]',
      '[aria-label*="Regenerate"]', '[aria-label*="Refresh"]'],
    likeSelectors: ['[data-testid*="like"]', 'button[aria-label*="点赞"]', '[aria-label*="点赞"]', '[class*="like-btn"]'],
    dislikeSelectors: ['[data-testid*="dislike"]', 'button[aria-label*="点踩"]', '[aria-label*="点踩"]', '[class*="dislike-btn"]'],
    actionOrder: ['copy', 'speak', 'like', 'dislike', 'share', 'regen', 'more'], /* build194真机操作行:复制/朗读/赞/踩/分享/重新生成/更多 */
    regenWords: ['重新生成', '重新回答', '刷新回答', '换一个回答', 'regenerate', 'refresh'], likeWords: ['点赞', '赞', 'like'],
    dislikeWords: ['点踩', '踩', 'dislike'], newWords: ['新对话', '新建对话'],
    searchWords: ['搜索'], attachWords: ['上传', '附件', '添加文件'],
    loginWords: ['登录'],
    toggles: { thinking: ['深度思考', '思考模式'], webSearch: ['联网搜索', '智能搜索', '开启联网'], work: ['工作模式'] }, toggleOffWords: { work: ['对话'] },
    /* 豆包真实形态:输入栏只有 对话/项目/技能,开关藏在对话菜单里 */
    toggleMenuWords: ['对话', '技能', '更多功能', '工具']
  };
  var lastMsgHash = '', lastConvHash = '', lastDiag = '', wasGenerating = false, lastLoginPost = 0, lastBlockedPost = 0, lastLoggedInPost = 0, observer = null, timer = null, scheduleSince = 0;
  /* Generic (CFG-driven, all providers): sidebar mirror (sideItems),
     cloud-PC takeover detection (cloud), in-page video play (playMsg).
     Only providers whose CFG declares sideSelectors/cloudSelectors use
     them (Doubao first); others are untouched. */
  var lastSideHash = '', lastCloud = null, sideIndex = {}, lastEntries = [];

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

  /* build194 豆包赞踩重新生成:真机网页版没找到赞/踩按钮。旧版只在
     blockAncestor内按testid/aria/文字找,豆包操作钮是无标签svg图标钮
     (真机截图操作行:复制/朗读/赞/踩/分享/重新生成/更多7图标),
     选择器全miss。移植DeepSeek build187指纹对位并按豆包顺序适配:
     ①命名钮 ②svg几何指纹分类(下载绝不点) ③几何行顺序位兜底
     (赞第3/踩第4/重新生成第6,含下载指纹行整行拒绝)。搜索域=
     条目正文下方全域(操作行可能在group容器内正文下方,也可能在
     容器外),正文内部钮(代码头栏)排除,hover露钮三轮重试,
     单次点击防toggle抵消,失败带定位证据弹窗。 */
  function btnLabel(b) {
    return ((b.getAttribute && (b.getAttribute('aria-label') || b.getAttribute('title') ||
      b.getAttribute('data-testid'))) || txt(b) || '').trim();
  }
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
        var sibs = [n.previousElementSibling, n.nextElementSibling];
        for (var si = 0; si < 2; si++) {
          if (sibs[si] && sibs[si].tagName === 'PRE') return true;
        }
      }
      n = n.parentElement;
    }
    return false;
  }
  function iconBtnsIn(root, excludeEl) {
    var out = [], outR = [];
    if (!root || !root.querySelectorAll) return out;
    var comp = null;
    try { comp = composer(); } catch (e) {}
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
          if (r.width * r.height > orr.width * orr.height) { out[j] = b; outR[j] = r; }
          return;
        }
        if (o.contains && o.contains(b)) return;
        if (b.contains && b.contains(o)) { out.splice(j, 1); outR.splice(j, 1); j--; }
      }
      out.push(b); outR.push(r);
    }
    var els = root.querySelectorAll('button, [role="button"], [class*="icon-button"], [class*="iconButton"], [class*="icon-btn"], [class*="action-btn"], [data-testid*="like"], [data-testid*="dislike"], [data-testid*="regenerate"]');
    for (var i = 0; i < els.length; i++) {
      var b = els[i];
      if (!b.querySelector || !b.querySelector('svg, img')) continue;
      accept(b);
    }
    var svgs = root.querySelectorAll('svg');
    for (var s2 = 0; s2 < svgs.length; s2++) {
      var svg = svgs[s2], sr = svg.getBoundingClientRect();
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
          if (clickable) best = n;
        }
        if (n === root) break;
        n = n.parentElement;
      }
      accept(best || svg);
    }
    return out;
  }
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
  var ICON_TEMPLATES = {
    download: [['...##...','...##...','.#.##.#.','..####..',
               '...##...','#......#','#......#','########']],
    share:    [['...##...','..####..','.#.##.#.','...##...',
               '#..##..#','#......#','#......#','########'],
               ['.....##.','....#..#','...#....','..#####.',
               '.#.....#','.#......','..#.....','...####.']],
    regen:    [['..####.#','.#....##','#......#','#.......',
               '.......#','#......#','##....#.','#.####..']],
    like:     [['...##...','..#..#..','..#...#.','##....#.',
               '#.#....#','#.#...#.','#.#..#..','.#####..']],
    dislike:  [['.#####..','#.#..#..','#.#...#.','#.#....#',
               '##....#.','..#...#.','..#..#..','...##...']],
    copy:     [['.#####..','.#...#..','.#...###','.#...#.#',
               '.#####.#','...#...#','...#...#','...#####']],
    speak:    [['......#.','....#..#','..#....#','.###...#',
               '.###...#','..#....#','....#..#','......#.']],
    more:     [['........','........','........','.##.##.#',
               '.##.##.#','........','........','........']]
  };
  function iconKindGrid(g) {
    var occ = 0, i;
    for (i = 0; i < 64; i++) occ += g[i] ? 1 : 0;
    var scores = {}, best = '?', bestScore = 0;
    for (var k in ICON_TEMPLATES) {
      var kBest = 0;
      ICON_TEMPLATES[k].forEach(function (t) {
        var hit = 0, tCells = 0;
        for (var r = 0; r < 8; r++) for (var cc = 0; cc < 8; cc++) {
          if (t[r].charAt(cc) === '#') { tCells++; if (g[r * 8 + cc]) hit++; }
        }
        var recall = tCells ? hit / tCells : 0;
        var precision = occ ? hit / occ : 0;
        var f1 = (recall + precision) ? 2 * recall * precision / (recall + precision) : 0;
        if (f1 > kBest) kBest = f1;
      });
      scores[k] = Math.round(kBest * 100) / 100;
      if (kBest > bestScore) { bestScore = kBest; best = k; }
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
  /* build352 条目el可能是含操作行的整组容器(block路pruneNested
     留receive包装):旧版iconBtnsIn排除el内部全部钮+几何按
     el.bottom过滤,组内操作行全被排除赞踩必失败。改以正文
     节点为界:排除正文内部钮,操作行在正文下方照收 */
  function dbBodyEl352(el) {
    if (!el || !el.querySelector) return el;
    var body352 = q(CFG.contentSelectors, el);
    return (body352 && body352 !== el) ? body352 : el;
  }
  function dbZone(el) {
    var bodyEl352 = dbBodyEl352(el);
    var er = bodyEl352.getBoundingClientRect();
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
      iconBtnsIn(root, bodyEl352).forEach(function (b) {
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
  function dbEvidence(el, zone) {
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
      ': ' + (desc || '无') + ' build194豆包操作行';
  }
  function dbLocate(el, kind) {
    if (!el) return { btn: null, evidence: '无条目 build194豆包操作行' };
    var bodyEl352 = dbBodyEl352(el); /* build352 正文为界 */
    var er = bodyEl352.getBoundingClientRect();
    var order = CFG.actionOrder || ['copy', 'speak', 'like', 'dislike', 'share', 'regen', 'more'];
    var zone = dbZone(el);
    var evidence = dbEvidence(el, zone);
    var words = kind === 'regen' ? CFG.regenWords : kind === 'like' ? CFG.likeWords : CFG.dislikeWords;
    var i, z;
    for (i = 0; i < zone.length; i++) {
      z = zone[i];
      if (z.kind === 'download') continue;
      /* build352 like子串命中dislike命名钮,赞会点到踩 */
      if (kind === 'like' && /dislike|点踩/i.test(z.lab || '')) continue;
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
    var rows = rowGroups(zone.map(function (zz) { return zz.b; }));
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
        (bodyEl352.contains && bodyEl352.contains(row.btns[idx])))
      return { btn: null, evidence: evidence + ' 顺序位' + (idx + 1) + '是下载/代码钮已拦截' };
    return { btn: row.btns[idx], evidence: evidence + ' 顺序位优先' + (idx + 1) + '/' + row.btns.length + ' build194' };
  }
  function hoverEl(el) {
    try {
      if (!document.getElementById('da-db-reveal')) {
        var st = document.createElement('style');
        st.id = 'da-db-reveal';
        st.textContent = '[class*="icon-button"],[class*="iconButton"],[class*="icon-btn"]{opacity:1!important;visibility:visible!important;pointer-events:auto!important}';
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
  function dbAction(el, kind, cb) {
    var tries = 0, lastEv = '';
    var attempt = function () {
      tries++;
      if (el && el.scrollIntoView && tries === 1) {
        try { el.scrollIntoView({ block: 'center' }); } catch (e) {}
      }
      hoverEl(el);
      var hit = dbLocate(el, kind);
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
    var lm = rest.match(/^([A-Za-z][\w+#.-]{0,19})\s+(?=(复制|下载|运行|Copy|Download|Run)(?=$|[\s|·•]))/);
    /* 选项行「A. 复制」不是代码头:单字母+选项标点不作语言名,
       否则选项内容恰是复制/下载/运行时整行被当chrome摘掉 */
    if (lm && /^[A-Fa-f][.、:：)]$/.test(lm[1])) return null;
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
    if (/^<svg[\s>]/i.test(s)) return 'svg';
    if (/^<\?xml/i.test(s)) return 'xml';
    return '';
  }

  /* DOM -> markdown-ish text, preserving structure for native renderer */
  function toMarkdown(root) {
    if (!root) return '';
    var out = [];
    var pendingLang = '', pendingRun = false;
    function walk(node, inLi) {
      if (node.nodeType === 3) { out.push(cleanCiteText(node.nodeValue)); return; }
      if (node.nodeType !== 1) return;
      var tag = node.tagName.toLowerCase();
      if (tag === 'script' || tag === 'style' || tag === 'svg') return;
      if (tag === 'button') {
        /* 选项渲染成可点按钮(A. 苹果)时按钮就是正文,整钮跳过
           会把ABC选项全吞;只保留选项行形态的短按钮文本,
           操作钮(复制/朗读等)照旧跳过 */
        var btnTxt443 = txt(node);
        if (btnTxt443.length <= 120 &&
            /^([A-F][.、:：)]|[（(][A-F][）)])\s*\S/.test(btnTxt443))
          out.push('\n' + btnTxt443 + '\n');
        return;
      }
      /* hidden mirror/animation copies (Kimi user bubble x5, build177):
         aria-hidden / hidden / inline display:none never body text */
      if (node !== root && node.getAttribute) {
        if (node.getAttribute('aria-hidden') === 'true' ||
            node.getAttribute('hidden') !== null) return;
        var sty = node.getAttribute('style') || '';
        if (/display\s*:\s*none|visibility\s*:\s*hidden/i.test(sty)) return;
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
        /* build351 代码完整刮取:innerText只含可见/展开行(折叠代码
           只刮到首行#简),textContent含全量;逐行div重建换行,
           三路取最长,显示/运行拿全代码 */
        var code351 = '';
        [codeEl ? codeEl.innerText : node.innerText,
         codeEl ? codeEl.textContent : node.textContent,
         node.innerText, node.textContent].forEach(function (v351) {
          if (v351 && v351.length > code351.length) code351 = v351; });
        /* build352 行重建防重复/防切碎:[class*="line"]会命中lines
           容器(整段代码+逐行=翻倍)与inline token(逐词换行切碎),
           还会带line-number行号。只收line整token/复合行类、排除
           行号类、只留最内层,且去空白后与textContent量级相符才采用 */
        try { var rawLine352 = (codeEl || node).querySelectorAll(
                '[class*="line"],[class*="Line"]');
          var lineEls351 = [];
          for (var li352 = 0; li352 < rawLine352.length; li352++) {
            var cls352 = String(rawLine352[li352].className || '');
            if (/line[-_]?(number|no|gutter)|gutter/i.test(cls352)) continue;
            var toks352 = cls352.split(/\s+/), isLine352 = false;
            for (var tk352 = 0; tk352 < toks352.length; tk352++)
              if (/^(line|Line)$/.test(toks352[tk352]) ||
                  /[-_](line|Line)$/.test(toks352[tk352]) ||
                  /^(code|md)[-_](line|Line)([-_]|$)/.test(toks352[tk352]))
                isLine352 = true;
            if (isLine352) lineEls351.push(rawLine352[li352]);
          }
          lineEls351 = lineEls351.filter(function (el352) {
            return !lineEls351.some(function (o352) {
              return o352 !== el352 && el352.contains && el352.contains(o352);
            });
          });
          if (lineEls351.length > 1) { var joined351 = [];
            for (var li351 = 0; li351 < lineEls351.length; li351++)
              joined351.push(lineEls351[li351].textContent || '');
            var j351 = joined351.join('\n');
            var strip352 = function (s352) {
              return String(s352 || '').replace(/\s+/g, '').length; };
            var base352 = strip352(codeEl ? codeEl.textContent
                                          : node.textContent);
            var jLen352 = strip352(j351);
            if (j351.length > code351.length &&
                (base352 === 0 || jLen352 <= base352 * 1.15))
              code351 = j351; } } catch (e351) {}
        var code = code351.replace(/\n+$/, '');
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
      if (tag === 'code') { out.push('`' + (node.textContent || '') + '`'); return; }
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
        var idx = 0;
        for (var ci = 0; ci < node.childNodes.length; ci++) {
          var ch = node.childNodes[ci];
          if (ch.nodeType === 1 && ch.tagName.toLowerCase() === 'li') {
            idx++;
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
        if (/搜索|search|自定义描述/.test(ph289)) continue; /* 原生选项卡自定义框不是聊天输入框 */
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
    /* build352 只剩隐藏副本时返回null:旧版返回first(隐藏克隆),
       doSend填字进隐藏框必失败还报已填;null让登录判定/发送
       证据走无输入框分支,不假装有框 */
    return best289 || null;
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

  /* build193 豆包真聚焦(真机证据:输入框DIV chat_input_input rect36,856
     368x24字一致true焦点=BODY):chat_input_input是不可聚焦外壳DIV,
     对它focus()落空,activeElement停BODY,Enter派给BODY编辑器不认。
     真editable是其子元素(textarea/contenteditable/role=textbox),
     必须聚焦本体/子元素+selection光标末尾,验证activeElement在框内
     再Enter。 */
  function isEditableEl(el) {
    if (!el || !el.tagName) return false;
    if (el.tagName === 'TEXTAREA' || el.tagName === 'INPUT') return !el.disabled && !el.readOnly;
    if (el.isContentEditable) return true;
    var ce = el.getAttribute && el.getAttribute('contenteditable');
    return ce === 'true' || ce === '' || ce === 'plaintext-only';
  }
  function editableIn(c) {
    if (!c) return null;
    if (isEditableEl(c)) return c;
    if (!c.querySelectorAll) return null;
    var sels = ['textarea', 'input:not([type="hidden"])',
      '[contenteditable="true"]', '[contenteditable=""]',
      '[contenteditable="plaintext-only"]', '[role="textbox"]'];
    var first = null;
    for (var i = 0; i < sels.length; i++) {
      var els = [];
      try { els = c.querySelectorAll(sels[i]); } catch (e) {}
      for (var j = 0; j < els.length; j++) {
        if (!isEditableEl(els[j]) &&
            !(els[j].getAttribute && els[j].getAttribute('role') === 'textbox')) continue;
        if (!first) first = els[j];
        if (visible(els[j])) return els[j];
      }
    }
    if (first) return first;
    /* 外壳内没有:父容器内找与外壳重叠/紧邻的editable(不跨去搜索框) */
    var par = c.parentElement;
    if (par && par.querySelectorAll && c.getBoundingClientRect) {
      var cr = c.getBoundingClientRect();
      var cand = par.querySelectorAll(sels.join(','));
      for (var k = 0; k < cand.length; k++) {
        if (cand[k] === c || !visible(cand[k])) continue;
        var r = cand[k].getBoundingClientRect();
        if (Math.abs(r.y - cr.y) < 80 && r.x < cr.x + cr.width && r.x + r.width > cr.x)
          return cand[k];
      }
    }
    return null;
  }
  function activeInComposer(c, ed) {
    var ae = document.activeElement;
    if (!ae || ae === document.body) return false;
    return ae === ed || ae === c ||
      (ed && ed.contains && ed.contains(ae)) ||
      (c && c.contains && c.contains(ae));
  }
  function caretEndOn(ed) {
    if (!ed) return;
    if (ed.tagName === 'TEXTAREA' || ed.tagName === 'INPUT') {
      try { var n = (ed.value || '').length; ed.setSelectionRange(n, n); } catch (e) {}
    } else {
      try {
        var sel = window.getSelection(), range = document.createRange();
        range.selectNodeContents(ed); range.collapse(false);
        sel.removeAllRanges(); sel.addRange(range);
      } catch (e) {}
    }
  }
  function ensureComposerFocus(c) {
    var ed = editableIn(c) || c;
    function tryFocus() {
      try { ed.focus({ preventScroll: true }); } catch (e) {
        try { ed.focus(); } catch (e2) {} }
      caretEndOn(ed);
      return activeInComposer(c, ed);
    }
    var ok = tryFocus();
    if (!ok) {
      /* 非原生可聚焦元素补tabindex再聚焦,不改编辑器结构 */
      try {
        if (ed.tabIndex < 0 && !isEditableEl(ed)) ed.setAttribute('tabindex', '-1');
      } catch (e) {}
      ok = tryFocus();
    }
    if (!ok) {
      /* 点editable偏上偏左(文字区)再聚焦,落点不碰右下钮 */
      try {
        var r = ed.getBoundingClientRect();
        pointerClickAt(ed, r.x + Math.max(12, Math.min(36, r.width * 0.18)),
                       r.y + Math.max(8, Math.min(18, r.height * 0.3)));
      } catch (e) {}
      ok = tryFocus();
    }
    if (ok) {
      try { ed.dispatchEvent(new FocusEvent('focusin', { bubbles: true })); } catch (e) {}
    }
    var ae = document.activeElement;
    return { el: ed, ok: ok,
      active: ae ? ae.tagName + ' testid=' + elTestId(ae) +
        ' ce=' + ((ae.getAttribute && ae.getAttribute('contenteditable')) || '') : 'none' };
  }
  function focusComposer(el) {
    /* build193:先解析真editable再点+聚焦,外壳DIV focus落空(BODY) */
    var ed = editableIn(el) || el;
    try {
      var r = ed.getBoundingClientRect();
      var x = r.x + Math.min(40, r.width / 2), y = r.y + Math.min(24, r.height / 2);
      var opts = { bubbles: true, cancelable: true, clientX: x, clientY: y,
                   button: 0, buttons: 1, pointerId: 1, pointerType: 'touch',
                   isPrimary: true, view: window };
      ['pointerdown','mousedown','pointerup','mouseup','click'].forEach(function (t) {
        try { ed.dispatchEvent(window.PointerEvent && t.indexOf('pointer') === 0
          ? new PointerEvent(t, opts) : new MouseEvent(t, opts)); } catch (e) {}
      });
    } catch (e) {}
    return ensureComposerFocus(el);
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
    el = editableIn(el) || el; /* build193:填字进真editable不进外壳 */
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
    var ed = editableIn(c); if (ed && ed !== c) c = ed; /* build193 */
    if (c.tagName === 'TEXTAREA' || c.tagName === 'INPUT') return c.value || '';
    return (c.innerText || c.textContent || '').trim();
  }
  function btnEnabled(b) {
    if (!b) return false;
    if (b.disabled) return false;
    if (b.getAttribute && (b.getAttribute('aria-disabled') === 'true' ||
        b.getAttribute('disabled') !== null)) return false;
    if (b.getAttribute && b.getAttribute('data-disabled') === 'true') return false;
    var cls = String((b.className && b.className.baseVal !== undefined ? b.className.baseVal : b.className) || '');
    /* build190 enabled判定修:真机model钮enabled=false误判——pointerEvents
       none在图标钮包裹层很常见,不等于禁用,旧版据此判死;类名改逐token
       精确判(disabled/xxx-disabled结尾),Tailwind的disabled:变体token
       带冒号不算禁用态。只认disabled属性/aria-disabled/data-disabled/
       禁用类token/display:none。 */
    var toks = cls.split(/\s+/);
    for (var ti = 0; ti < toks.length; ti++) {
      var tk = toks[ti].toLowerCase();
      if (tk.indexOf(':') >= 0) continue;
      if (tk === 'disabled' || tk === 'is-disabled' || /[-_]disabled$/.test(tk)) return false;
    }
    try {
      var st = daStyle346(b);
      if (st.display === 'none' || st.visibility === 'hidden') return false;
    } catch (e) {}
    return true;
  }
  function describeBtn(b) {
    if (!b) return 'none';
    var r = b.getBoundingClientRect ? b.getBoundingClientRect() : { x: 0, y: 0, width: 0, height: 0 };
    var cls = ((b.className && b.className.baseVal !== undefined ? b.className.baseVal : b.className) || '');
    return b.tagName + ' testid=' + ((b.getAttribute && b.getAttribute('data-testid')) || '') +
      ' aria=' + ((b.getAttribute && b.getAttribute('aria-label')) || '') +
      ' cls=' + String(cls).slice(0, 60) + ' text=' + txt(b).slice(0, 20) +
      ' rect=' + Math.round(r.x) + ',' + Math.round(r.y) + ' ' + Math.round(r.width) + 'x' + Math.round(r.height) +
      ' enabled=' + btnEnabled(b) + ' svg=' + !!(b.querySelector && b.querySelector('svg'));
  }
  /* build190 豆包发送钮误认修(真机证据):旧sendButton=qVisible选择器
     miss后findByText(['发送'])全局子串匹配,命中侧栏会话项
     A.group/conversation-item text=请求发送视频 rect=-296,462(屏外),
     多级尝试全点会话项;几何兜底又选到chat_input_action_model钮。
     新口径:发送钮只认(1)data-testid=chat_input_send_button本体
     (2)输入框容器内aria/title/文本精确=发送或testid含send的钮
     (3)输入框容器内右下几何钮。conversation-item/model/mic/附件钮
     一律排除,屏外元素一律排除,不再全局按文案找。 */
  function elTestId(b) { return (b && b.getAttribute && b.getAttribute('data-testid')) || ''; }
  function elCls(b) {
    return String((b && b.className && b.className.baseVal !== undefined
      ? b.className.baseVal : (b && b.className)) || '');
  }
  function onScreen(b) {
    if (!b || !b.getBoundingClientRect) return false;
    var r = b.getBoundingClientRect();
    return r.width > 0 && r.height > 0 && r.x >= -4 && r.y >= -4 &&
           r.x + r.width <= window.innerWidth + 8 &&
           r.y + r.height <= window.innerHeight + 8;
  }
  function isExcludedSendEl(b) {
    if (!b) return true;
    var tid = elTestId(b).toLowerCase(), cls = elCls(b).toLowerCase();
    if (/conversation-item|conv-item|sidebar|side-bar/.test(tid + ' ' + cls)) return true;
    if (/action_model|_model|model_|mic|voice|record|attach|upload|camera|gift/.test(tid)) return true;
    if (b.tagName === 'A') return true; /* 会话项是A,发送钮不是链接 */
    return false;
  }
  function composerContainer(c) {
    /* 输入框容器:向上爬到仍像输入栏的最高祖先(高<=340/宽不超屏),
       发送/几何搜索只在这个容器内,不出容器去侧栏/消息区找 */
    if (!c) return null;
    var scope = c;
    for (var up = 0; up < 8 && scope.parentElement; up++) {
      var par = scope.parentElement;
      var r = par.getBoundingClientRect ? par.getBoundingClientRect() : null;
      if (!r || r.height > 340 || r.width > window.innerWidth + 8) break;
      scope = par;
    }
    return scope;
  }
  function exactSendButton(c) {
    var els = document.querySelectorAll('[data-testid="chat_input_send_button"]');
    var box = composerContainer(c), fallback = null, outside = null;
    for (var i = 0; i < els.length; i++) {
      var b = els[i];
      if (isExcludedSendEl(b) || !visible(b) || !onScreen(b)) continue;
      /* build352 精确testid本体可信:容器爬升高度截断时发送钮
         可能在box外,旧版直接continue永不命中;box内优先,
         box外可用钮次之,禁用态最后(等它启用) */
      var inBox = !box || (box.contains && box.contains(b));
      if (btnEnabled(b)) { if (inBox) return b; if (!outside) outside = b; }
      else if (inBox && !fallback) fallback = b;
      else if (!fallback && !outside) fallback = b;
    }
    return outside || fallback;
  }
  function scopedTextSendButton(c) {
    var box = composerContainer(c);
    if (!box || !box.querySelectorAll) return null;
    var els = box.querySelectorAll('button, [role="button"], [data-testid]');
    for (var i = 0; i < els.length; i++) {
      var b = els[i];
      if (isExcludedSendEl(b) || !visible(b) || !onScreen(b)) continue;
      var tid = elTestId(b).toLowerCase();
      var label = ((b.getAttribute && b.getAttribute('aria-label')) || '').trim();
      var title = ((b.getAttribute && b.getAttribute('title')) || '').trim();
      if (tid.indexOf('send') >= 0 || label === '发送' || title === '发送' ||
          txt(b) === '发送') return b;
    }
    return null;
  }
  /* Geometric fallback: only inside the composer container, bottom-right
     compact svg control; model/mic/attach/conversation items excluded. */
  function geometricSendButton(c, includeMic) {
    if (!c) return null;
    var cr = c.getBoundingClientRect();
    var scope = composerContainer(c);
    if (!scope || !scope.querySelectorAll) return null;
    var best = null, bestScore = -1;
    var btns = scope.querySelectorAll(
      'button, [role="button"], [data-testid*="send"], [data-testid^="chat_input_"], ' +
      '[class*="icon-button"], [class*="icon-btn"], [class*="send-btn"], [class*="sendBtn"], div, span');
    for (var i = 0; i < btns.length; i++) {
      var b = btns[i];
      if (b === c || (b.contains && b.contains(c))) continue;
      if (isExcludedSendEl(b)) continue;
      if (!visible(b) || !onScreen(b) || !b.querySelector || !b.querySelector('svg')) continue;
      if (txt(b).length > 2) continue; /* text pills are toggles, not send */
      var blabel = txt(b) + ' ' + ((b.getAttribute && b.getAttribute('aria-label')) || '') +
                   ' ' + ((b.getAttribute && b.getAttribute('title')) || '') +
                   ' ' + elTestId(b);
      if (!includeMic && /语音|麦克风|录音|附件|添加|照片|相机|电话|礼物|voice|mic|record|attach|camera|call|gift|upload/i.test(blabel)) continue;
      if (/model|thinking|search|深度思考|联网/.test(blabel.toLowerCase())) continue;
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
      if (elTestId(b).toLowerCase().indexOf('send') >= 0) score += 5000;
      if (score > bestScore) { bestScore = score; best = b; }
    }
    return best;
  }
  /* Corner-button identity before fill (Doubao 1.1.12): the bottom-right
     control is a mic while empty and becomes send after real typing.
     An unlabelled mic passes the label exclusion, so geometric picking
     alone would click the mic. Fingerprint the pre-fill corner button;
     after fill, an unchanged neutral-coloured corner button is still
     the mic (fill did not reach page state) -- never click it, escalate
     the fill strategy instead. An exact/scoped match is always trusted,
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
    return [b.tagName, elCls(b), (b.getAttribute && b.getAttribute('aria-label')) || '',
      elTestId(b), txt(b), btnBg(b),
      svgSig.length + ':' + svgSig.slice(0, 80)].join('|');
  }
  function sendButton() {
    var c = composer();
    var b = exactSendButton(c) || scopedTextSendButton(c);
    if (b) return b;
    var g = geometricSendButton(c);
    if (g && preCornerFp && btnFingerprint(g) === preCornerFp && !isBlueBg(g))
      return null; /* unchanged neutral corner: still the mic */
    return g;
  }
  function pointerClick(b) {
    var r = b.getBoundingClientRect();
    pointerClickAt(b, r.x + r.width / 2, r.y + r.height / 2);
  }
  function pointerClickAt(b, x, y) {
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
    /* build189: 不点内层 svg 二次冒泡——发送钮点后变停止钮,
       内层二次 click 可能把刚开始的生成取消(build175/188同坑) */
  }
  function enterKey(c) {
    c = ensureComposerFocus(c).el;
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
  /* build191 豆包无发送按钮(用户真机实锤:红圈是切换功能钮,不是发送)。
     用户方案:点击位置往上挪、往左走,相当于点一下输入框。填字后点
     输入框内偏上偏左处聚焦+光标到末尾,再Enter/beforeinput提交;
     全程不点切换钮/模型钮/麦克风,也不再几何猜右下角钮。 */
  function caretToEnd(c) {
    var ed = editableIn(c) || c;
    try { ed.focus({ preventScroll: true }); } catch (e) { try { ed.focus(); } catch (e2) {} }
    caretEndOn(ed);
    return ed;
  }
  function clickComposerUpperLeft(c) {
    if (!c || !c.getBoundingClientRect) return null;
    var ed = editableIn(c) || c; /* build193:点真editable不点外壳 */
    var r = ed.getBoundingClientRect();
    /* 偏上偏左:离左缘约36px、离顶约18px(小框按比例收),落在文字区,
       远离右下切换/模型/麦克风钮 */
    var x = r.x + Math.max(12, Math.min(36, r.width * 0.18));
    var y = r.y + Math.max(8, Math.min(18, r.height * 0.3));
    var target = ed;
    try {
      var hit = document.elementFromPoint(x, y);
      /* 落点只认输入框本体或其内部非按钮元素;命中按钮/链接/排除钮
         时改点输入框本体同坐标,绝不点切换/模型/麦克风 */
      if (hit && (hit === ed || hit === c || (c.contains && c.contains(hit)) ||
          (ed.contains && ed.contains(hit))) &&
          hit.tagName !== 'BUTTON' && hit.tagName !== 'A' &&
          !isExcludedSendEl(hit) &&
          !(hit.closest && hit.closest('button, [role="button"], a')))
        target = hit;
    } catch (e) {}
    pointerClickAt(target, x, y);
    var foc = ensureComposerFocus(c); /* build193:验证activeElement在框内 */
    return { x: Math.round(x), y: Math.round(y), focusOk: foc.ok,
      active: foc.active, target: target.tagName +
      ' testid=' + elTestId(target) + ' cls=' + elCls(target).slice(0, 40) +
      ' editable=' + foc.el.tagName + ' testid=' + elTestId(foc.el) +
      ' focusOk=' + foc.ok + ' active=' + foc.active };
  }
  function composerEnterSubmit(c) {
    /* 点输入框聚焦后Enter提交:keydown->beforeinput(insertParagraph)
       ->keypress->keyup,目标优先框内真实焦点元素 */
    var pt = clickComposerUpperLeft(c);
    /* build193:Enter前再验焦点,没进框重试聚焦;目标=真editable/框内焦点,
       绝不派给BODY/外壳DIV */
    var foc = ensureComposerFocus(c);
    var target = foc.el;
    try {
      var ae = document.activeElement;
      if (foc.ok && ae && ae !== document.body &&
          (ae === target || (target.contains && target.contains(ae)) ||
           (c.contains && c.contains(ae))))
        target = ae;
    } catch (e) {}
    if (pt) { pt.focusOk = foc.ok; pt.active = foc.active; }
    function keyEv(type) {
      var ev = null;
      try {
        ev = new KeyboardEvent(type, { key: 'Enter', code: 'Enter', keyCode: 13,
          which: 13, shiftKey: false, altKey: false, metaKey: false,
          ctrlKey: false, bubbles: true, cancelable: true });
        try { Object.defineProperty(ev, 'keyCode', { get: function () { return 13; } }); } catch (e) {}
        try { Object.defineProperty(ev, 'which', { get: function () { return 13; } }); } catch (e) {}
      } catch (e) {}
      if (ev) target.dispatchEvent(ev);
      return ev;
    }
    var down = keyEv('keydown');
    if (!down || !down.defaultPrevented) {
      try { target.dispatchEvent(new InputEvent('beforeinput',
        { bubbles: true, cancelable: true, inputType: 'insertParagraph' })); } catch (e) {}
    }
    keyEv('keypress');
    keyEv('keyup');
    return pt;
  }
  function userMessageTexts() { return messageSnapshot().users; }
  /* 豆包乐观气泡判定:Enter 后 send-message 气泡立刻上屏不等于
     服务端已收——气泡/其组容器带发送中/失败标记时只是乐观
     占位。只看最新一条与发送文一致(或原文+短状态后缀)的
     用户气泡:属性签名(class/testid/data-status 的
     sending/pending/failed 等,send-message 本身不命中)+
     气泡内可见短状态标签(发送中/发送失败/点击重试等)。
     不扫正文内容判状态,用户原文含「发送中」不误判;向上爬
     组容器时一遇含助手条/多条用户条的整列容器就停,不串
     别的轮次的状态。返回 'pending'/'failed'/''。 */
  function dbUserSendState443(text) {
    var norm443 = function (t) {
      return String(t || '').replace(/\s+/g, ' ').trim(); };
    var want443 = norm443(text);
    var els443 = visualSort(pruneNested(qAllUnion(CFG.userSelectors || [])));
    var match443 = null, matchVis443 = null;
    for (var i443 = 0; i443 < els443.length; i443++) {
      var el443 = els443[i443];
      if (inMenuOverlay(el443)) continue;
      var body443 = norm443(txt(el443));
      /* 无文字(纯附件轮):取最新一条用户气泡判状态 */
      if (want443 && body443 !== want443 &&
          !(body443.indexOf(want443) === 0 &&
            body443.length <= want443.length + 24)) continue;
      match443 = el443;
      if (visible(el443)) matchVis443 = el443;
    }
    var node443 = matchVis443 || match443;
    var wantEmpty443 = !want443;
    if (node443 && !want443) want443 = norm443(txt(node443));
    if (!node443) return '';
    var state443 = '';
    for (var up443 = 0; up443 < 5 && node443 &&
         node443 !== document.body; up443++) {
      if (up443 > 0 && node443.querySelector &&
          (node443.querySelector('[class*="receive-message"]') ||
           qAllUnion(CFG.userSelectors || [], node443).length > 1))
        break; /* 整列/多轮容器:状态不属于本条 */
      var sig443 = String((node443.className &&
            node443.className.baseVal !== undefined
            ? node443.className.baseVal : node443.className) || '') +
        ' ' + elTestId(node443) + ' ' +
        ((node443.getAttribute &&
          (node443.getAttribute('data-status') ||
           node443.getAttribute('data-state') || '')) || '');
      if (/(send[-_]?(fail|error)|failed|failure)/i.test(sig443))
        return 'failed';
      if (/(sending|pending|in[-_]?flight)/i.test(sig443))
        state443 = 'pending';
      if (node443.querySelectorAll) {
        var subs443 = node443.querySelectorAll(
          'div, span, p, button, [role="button"]');
        for (var s443 = 0; s443 < subs443.length; s443++) {
          var st443 = norm443(txt(subs443[s443]));
          if (!st443 || st443.length > 16 ||
              (st443 === want443 && !wantEmpty443)) continue;
          if (!visible(subs443[s443])) continue; /* 隐藏菜单/模板不算 */
          if (/^(发送失败|发送未成功|发送出错|点击重试|重新发送|发送失败[，,、]?(点击)?重试)$/
                .test(st443)) return 'failed';
          if (/^(仍在发送中|发送中|正在发送|发送中…|发送中\.\.\.)$/
                .test(st443)) state443 = 'pending';
        }
      }
      node443 = node443.parentElement;
    }
    return state443;
  }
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
  function injectFiles300(files) {
    var inputs = document.querySelectorAll('input[type="file"]');
    /* build352 多file input(头像/附件)旧版取首个或首个accept
       命中,可能注进头像上传。打分:accept匹配文件类型/扩展名、
       在输入栏容器内、multiple、非头像语义 */
    var input = null, bestScore352 = -1e9;
    var box352 = null;
    try { box352 = composerContainer(composer()); } catch (e352) {}
    for (var i = 0; i < inputs.length; i++) {
      var acc = (inputs[i].getAttribute('accept') || '').toLowerCase();
      var sig352 = (acc + ' ' + elTestId(inputs[i]) + ' ' +
        elCls(inputs[i]) + ' ' +
        ((inputs[i].getAttribute && inputs[i].getAttribute('aria-label')) || ''))
        .toLowerCase();
      var score352 = 0;
      if (/avatar|profile|头像/.test(sig352)) score352 -= 1000;
      if (box352 && box352.contains && box352.contains(inputs[i]))
        score352 += 500;
      if (inputs[i].multiple) score352 += 50;
      /* 混合附件逐文件验 accept:只验首个会把 PDF 注进图片入口 */
      if (!inputs[i].multiple && files.length > 1) score352 -= 400;
      files.forEach(function (f352) {
        score352 += daAcceptOk460(inputs[i], f352) ? 300 : -400;
      });
      if (score352 > bestScore352) {
        bestScore352 = score352; input = inputs[i];
      }
    }
    if (input && bestScore352 > -500) {
      try {
        var dt = new DataTransfer();
        files.forEach(function (f) { dt.items.add(f); });
        input.files = dt.files;
        input.dispatchEvent(new Event('input', { bubbles: true }));
        input.dispatchEvent(new Event('change', { bubbles: true }));
        return 'file-input accept=' + (input.getAttribute('accept') || '-');
      } catch (e) { sendLog('files300-input-fail', String(e && e.message)); }
    }
    var c = composer();
    if (c) {
      try {
        var ed = (typeof editableIn === 'function' ? editableIn(c) : null) || c;
        if (ed.focus) ed.focus();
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
      dbFlight443(sendKey347, false);
      post('sendResult', { turnId: turnId443, ok: false,
        method: 'stopped443', detail: '已停止，附件发送未确认' });
    };
    var sig347 = daAttachSig347(args.files); /*347*/
    var sendKey347 = '347|' +
      String(text).replace(/\s+/g, ' ').trim() + '|' + sig347 +
      '|' + turnId443; /*347 幂等键带turnId:同文连发不同轮不互吞,同轮重试才去重*/
    if (!daSendOnce347(sendKey347) || dbFlight443(sendKey347)) {
      /*347 同文本+附件签名短窗只发一次,不二次注入/转发;
        首发仍在途时重复命令只吸收不回执(还没验真就报
        already-sent ok 是假成功),终态由首发统一报 */
      sendLog('send-files-dup347',
        dbFlight443(sendKey347) ? 'in-flight absorb' : 'skip');
      if (!dbFlight443(sendKey347))
        post('sendResult', { turnId: turnId443, ok: true,
          method: 'already-sent',
          detail: 'build347 同文本/附件短窗内已发送，未二次转发' });
      return;
    }
    dbFlight443(sendKey347, true);
    var blockedFiles443 = dbSendBlocked443();
    if (blockedFiles443) {
      daSendRelease347(sendKey347);
      dbFlight443(sendKey347, false);
      sendLog('files300-blocked443', blockedFiles443);
      post('sendResult', { turnId: turnId443, ok: false,
        method: 'login443', detail: blockedFiles443 });
      return;
    }
    var files = decodeFiles300(args.files || []);
    if (files.length !== (args.files || []).length) {
      /* 部分附件解码失败旧版照发剩余并按剩余数验真报成功,
         丢的那个无声无息。宁可整轮不发并明示 x/y */
      daSendRelease347(sendKey347);
      dbFlight443(sendKey347, false);
      sendLog('files300-decode-partial443',
        files.length + '/' + (args.files || []).length);
      post('sendResult', { turnId: turnId443, ok: false,
        method: 'files300',
        detail: '附件数据不完整（' + files.length + '/' +
          (args.files || []).length + '），没发送，请重试' });
      post('error', '附件数据不完整，没发送，请重试');
      return;
    }
    if (!files.length) {
      if (text) { doSend(text, false, sig347, true, turnId443); return; } /*347*/
      daSendRelease347(sendKey347); /*347 未发出释放*/
      dbFlight443(sendKey347, false);
      post('sendResult', { turnId: turnId443, ok: false, method: 'files300',
        detail: '附件数据没传到网页层，没发送' });
      return;
    }
    /* build431 纯附件误点麦克风根因:指纹守卫只在doSend填字前
       记录preCornerFp,纯附件路从不记录(恒空/上一轮残值),
       sendButton几何兜底把空框右下麦克风当发送钮点掉,还立刻
       报成功。注入前(空框态)先记角钮指纹,注入后未变的
       中性角钮仍是麦克风,sendButton回null走Enter,不点它。 */
    var c431 = composer();
    preCornerFp = c431 ? btnFingerprint(geometricSendButton(c431, true)) : '';
    var baseSnap431 = messageSnapshot();
    var baseUsers431 = baseSnap431.users.length;
    var baseGen431 = baseSnap431.generating;
    var baseUserEntries431 = lastEntries.filter(function (e) {
      return e.msg && e.msg.role === 'user'; }).length;
    var baseStop443 = !!stopButton(); /* 残留停止钮不算生成证据 */
    var baseTrayImg443 = 0;
    try {
      var baseBox443 = composerContainer(composer());
      baseTrayImg443 = baseBox443 && baseBox443.querySelectorAll
        ? baseBox443.querySelectorAll('img').length : 0;
    } catch (e443) {}
    sendLog('files300-start', 'n=' + files.length + ' textLen=' + text.length +
            ' cornerFp=' + (preCornerFp ? '有' : '无'));
    var how = injectFiles300(files);
    if (!how) {
      sendLog('files300-failed', 'no-input-no-composer');
      daSendRelease347(sendKey347); /*347 未发出释放*/
      dbFlight443(sendKey347, false);
      post('sendResult', { turnId: turnId443, ok: false, method: 'files300',
        detail: '网页附件入口没找到，附件没发出去（未弹文件选择）' });
      post('error', '网页附件入口没找到，附件没发出去');
      return;
    }
    lastSendAt352 = Date.now(); lastSendPath352 = location.pathname;
    sendLog('files300-injected', how);
    /* 445 附件发不出去根因:注入后只等3拍(1.8s)就点发送/Enter,
       从不确认附件真进网页托盘。735KB图上传/托盘渲染慢于1.8s,
       或React忽略合成change时,空框Enter什么都不发,验真必失败。
       托盘证据=输入栏容器预览图数>基线 或 文件名出现在容器。 */
    var traySeen445 = function () {
      try {
        var box445 = composerContainer(composer());
        if (!box445) return false;
        if (box445.querySelectorAll &&
            box445.querySelectorAll('img').length > baseTrayImg443)
          return true;
        var bt445 = txt(box445);
        return files.some(function (f445) {
          var stem445 = String(f445.name || '').replace(/\.[^.]+$/, '');
          return stem445.length >= 3 && bt445.indexOf(stem445) >= 0;
        });
      } catch (e445) { return false; }
    };
    var baseAsst445 = lastEntries.filter(function (e) {
      return e.msg && e.msg.role === 'assistant'; }).length;
    var baseAsstLen445 = 0;
    try {
      var la445 = lastEntries.filter(function (e) {
        return e.msg && e.msg.role === 'assistant'; });
      if (la445.length)
        baseAsstLen445 = String(la445[la445.length - 1].msg.content || '').length;
    } catch (eLen445) {}
    /* build431 纯附件发送必须验真:点钮/Enter后轮询生成态或
       新用户轮(附件轮正文可空,按条数+附件判),验不到报
       失败并释放幂等键,不再点完即报成功。 */
    var maxAtt443 = 0, filesVerified443 = false;
    function verifyFiles431(left, method431, pendingExtra443) {
      if (filesVerified443) return;
      if (epoch443 !== (window.__daSendEpoch443 || 0)) {
        /* 点停止后验证链旧版照跑,迟到 ok/fail 与停止回执打架 */
        filesVerified443 = true;
        daFilesStop443(); return;
      }
      var ev431 = '', stFiles443 = '';
      try {
        scrapeMessages(true);
        var userEntries431 = lastEntries.filter(function (e) {
          return e.msg && e.msg.role === 'user'; });
        var lastUser431 = userEntries431[userEntries431.length - 1];
        var attN443 = (userEntries431.length > baseUserEntries431 &&
          lastUser431)
          ? (lastUser431.msg.attachments || []).length : 0;
        if (attN443 > maxAtt443) maxAtt443 = attN443;
        /* 附件乐观气泡带发送中/失败标记时,新用户轮出现不算
           发出;生成开始可越过发送中(标记滞后),不越过失败 */
        stFiles443 = dbUserSendState443(text);
        /* build443 只认刮回证据:新用户轮带附件上屏,或新停止
           钮+输入栏托盘已清(文件名/预览图消失)。旧版生成
           推断优先且用户条数增长即算,残留停止/旧轮重计数
           会假成功;部分上屏继续等,超时明示x/y */
        var traySeen443 = traySeen445();
        /* 445 豆包刮取用户轮常为0(U0),只认用户条数/附件上屏
           会把真发出的附件判失败。补:托盘已清+助手新条/末条
           增长,或托盘已清+生成态(isGenerating含正文增长)。 */
        var asst445 = lastEntries.filter(function (e) {
          return e.msg && e.msg.role === 'assistant'; });
        var asstGrew445 = asst445.length > baseAsst445 ||
          (asst445.length && asst445.length === baseAsst445 &&
           String(asst445[asst445.length - 1].msg.content || '').length >
             baseAsstLen445 + 4);
        if (!stFiles443 && attN443 >= files.length)
          ev431 = 'user-turn-attachments';
        else if (!baseGen431 && !baseStop443 && stopButton() &&
                 !traySeen443 && stFiles443 !== 'failed' &&
                 attN443 >= 1)
          ev431 = 'generation-started+tray-cleared';
        else if (!baseGen431 && !baseStop443 && stopButton() &&
                 !traySeen443 && stFiles443 !== 'failed' &&
                 userEntries431.length > baseUserEntries431)
          ev431 = 'user-turn+generation+tray-cleared';
        else if (!traySeen443 && stFiles443 !== 'failed' && asstGrew445)
          ev431 = 'assistant-grew+tray-cleared';
        else if (!baseGen431 && !traySeen443 &&
                 stFiles443 !== 'failed' && isGenerating())
          ev431 = 'generating+tray-cleared';
      } catch (e431) {}
      if (ev431) {
        filesVerified443 = true;
        dbFlight443(sendKey347, false);
        dbNewRound443(); /* 附件发送成功=新一轮清锁存 */
        sendLog('files300-verified', method431 + ' ' + ev431);
        post('sendResult', { turnId: turnId443, ok: true, method: 'files300',
          detail: '附件已发送（' + ev431 + '）' });
        return;
      }
      if (left <= 0) {
        if (stFiles443 === 'pending' && (pendingExtra443 || 0) < 34) {
          setTimeout(function () {
            verifyFiles431(0, method431, (pendingExtra443 || 0) + 1);
          }, 350);
          return;
        }
        filesVerified443 = true;
        daSendRelease347(sendKey347);
        dbFlight443(sendKey347, false);
        sendLog('files300-unverified', method431);
        post('sendResult', { turnId: turnId443, ok: false, method: 'files300',
          detail: stFiles443 === 'pending'
            ? '附件气泡仍在发送中，未确认发出（未重复发送）'
            : maxAtt443 > 0
              ? '附件只确认上屏 ' + maxAtt443 + '/' + files.length +
                ' 个，未确认全部发出，请展开网页版确认（未重复发送）'
              : '附件点了发送但网页没出现新一轮/生成态，没确认发出（未点麦克风）' });
        post('error', '附件没确认发出，请重试');
        return;
      }
      setTimeout(function () {
        verifyFiles431(left - 1, method431, pendingExtra443); }, 350);
    }
    /* 等网页上传:先等托盘真出现(最多约18s),没出现先粘贴
       兜底重注一次(file-input被React忽略时),仍无托盘明示
       失败不点发送/Enter;托盘出现后发送钮禁用=上传中再等 */
    var polls = 0, pasteRetried445 = false;
    var go = function () {
      if (epoch443 !== (window.__daSendEpoch443 || 0)) {
        daFilesStop443(); return; /* 点停止后上传确认循环不再点发送 */
      }
      polls++;
      if (!traySeen445()) {
        if (polls === 8 && !pasteRetried445 &&
            how.indexOf('paste') !== 0) {
          pasteRetried445 = true;
          try {
            var c445 = composer();
            var ed445 = c445 && typeof editableIn === 'function'
              ? (editableIn(c445) || c445) : c445;
            if (ed445) {
              if (ed445.focus) ed445.focus();
              var dt445 = new DataTransfer();
              files.forEach(function (f445) { dt445.items.add(f445); });
              ed445.dispatchEvent(new ClipboardEvent('paste',
                { bubbles: true, cancelable: true,
                  clipboardData: dt445 }));
              sendLog('files300-paste-retry445', 'tray-not-seen');
            }
          } catch (ePaste445) {
            sendLog('files300-paste-retry-fail445',
              String(ePaste445 && ePaste445.message));
          }
        }
        if (polls < 30) { setTimeout(go, 600); return; }
        daSendRelease347(sendKey347);
        dbFlight443(sendKey347, false);
        sendLog('files300-no-tray445', how);
        post('sendResult', { turnId: turnId443, ok: false,
          method: 'files300',
          detail: '附件没进豆包网页托盘（注入未被页面接受），没发送，请重试' });
        post('error', '附件没进网页托盘，没发送，请重试');
        return;
      }
      var b = null;
      try { b = sendButton(); } catch (e) {}
      if (b && !btnEnabled(b) && polls < 55) { setTimeout(go, 600); return; }
      if (b && !btnEnabled(b) && exactSendButton(composer())) {
        /* 上传等满 15s 发送钮仍禁用:带文路旧版绕过此判定
           直接 Enter,文字发出附件留在托盘还报成功 */
        daSendRelease347(sendKey347);
        dbFlight443(sendKey347, false);
        post('sendResult', { turnId: turnId443, ok: false,
          method: 'files300',
          detail: '附件上传一直没完成（发送钮禁用），没发送' });
        post('error', '附件上传没完成，没发送');
        return;
      }
      if (text) {
        /* 带文附件验真带上附件数/托盘基线:doSend 只验文字
           气泡时附件没跟上也报成功 */
        doSend(text, false, sig347, true, turnId443,
          { count: files.length, baseTrayImg: baseTrayImg443,
            names: files.map(function (f443) { return f443.name; }) });
        return;
      } /*347*/
      var b2 = null;
      try { b2 = sendButton(); } catch (e2) {}
      if (b2 && btnEnabled(b2)) {
        clickEl(b2);
        sendLog('files300-sent', 'send-button ' + describeBtn(b2));
        verifyFiles431(20, 'send-button');
      } else if (exactSendButton(composer())) {
        /* 真发送钮在但一直禁用=上传没完成,不拿Enter硬发 */
        daSendRelease347(sendKey347);
        dbFlight443(sendKey347, false);
        post('sendResult', { turnId: turnId443, ok: false, method: 'files300',
          detail: '附件上传一直没完成（发送钮禁用），没发送' });
        post('error', '附件上传没完成，没发送');
      } else {
        var c = composer();
        var ed = c && typeof editableIn === 'function' ? (editableIn(c) || c) : c;
        if (ed) {
          try { ed.focus({ preventScroll: true }); } catch (e3) {
            try { ed.focus(); } catch (e4) {} }
          ['keydown', 'keypress', 'keyup'].forEach(function (t) {
            try { ed.dispatchEvent(new KeyboardEvent(t,
              { key: 'Enter', code: 'Enter', keyCode: 13, which: 13,
                bubbles: true, cancelable: true })); } catch (e5) {}
          });
        }
        sendLog('files300-sent', 'enter（角钮未变判麦克风，未点）');
        verifyFiles431(20, 'enter');
      }
    };
    setTimeout(go, 600);
  }
  /* 豆包原生选项卡:官方页弹卡(问题+1/2/3选项+副标题+自定义描述
     输入+×),旧版不识别:聊天界面无选项、发送误填自定义框报无回复。
     以自定义描述 textarea 为锚爬容器,解析问题/编号选项/副标题。 */
  function dbNativeCard447() {
    var tas = document.querySelectorAll('textarea, input[type="text"]');
    for (var i = 0; i < tas.length; i++) {
      var ph = (tas[i].getAttribute && tas[i].getAttribute('placeholder')) || '';
      if (ph.indexOf('自定义描述') < 0 || !visible(tas[i])) continue;
      var box = tas[i];
      for (var up = 0; up < 7 && box.parentElement; up++) {
        box = box.parentElement;
        var lines = txt(box).split('\n').map(function (l) { return l.trim(); })
          .filter(Boolean);
        var opts = [], q = [], cur = null;
        lines.forEach(function (l) {
          var m = l.match(/^([1-8])\s*[.、)）]?\s+(\S.*)$/) ||
                  l.match(/^([1-8])[.、)）]\s*(\S.*)$/);
          if (m && +m[1] === opts.length + 1) {
            cur = { n: +m[1], title: m[2].trim(), sub: '' }; opts.push(cur);
          } else if (cur && !cur.sub &&
              !/自定义描述|确定|取消|发送|提交/.test(l) && l.length <= 80) {
            cur.sub = l;
          } else if (!opts.length && l !== '×' && l.length <= 200) q.push(l);
        });
        if (opts.length >= 2)
          return { box: box, input: tas[i], question: q.join(' '), opts: opts };
      }
    }
    return null;
  }
  function dbCardText447(card) {
    return (card.question || '请选择') + '\n请选择：\n' + card.opts.map(
      function (o) { return o.n + '. ' + o.title + (o.sub ? ' — ' + o.sub : ''); }
    ).join('\n');
  }
  function dbCardSend447(text, turnId443, sendKey431) {
    var card = dbNativeCard447();
    if (!card) return false;
    var norm447 = function (t) { return String(t || '').replace(/\s+/g, ' ').trim(); };
    var want = norm447(text);
    var hit = null;
    card.opts.forEach(function (o) {
      if (hit) return;
      var full = o.n + '. ' + o.title;
      if (want === full || want === o.title || want === String(o.n) ||
          want.indexOf(o.title) >= 0) hit = o;
    });
    var done447 = function (ok, detail) {
      dbFlight443(sendKey431, false);
      if (!ok) daSendRelease347(sendKey431);
      sendLog('native-card447', detail);
      post('sendResult', { turnId: turnId443, ok: ok,
        method: 'native-card447', detail: detail });
      setTimeout(function () { scrapeMessages(true); }, 600);
    };
    var verify447 = function (what) {
      var t0 = Date.now();
      var tick = function () {
        if (!dbNativeCard447() || isGenerating()) {
          done447(true, '已选「' + what + '」，网页选项卡已提交'); return; }
        if (Date.now() - t0 > 12000) {
          done447(false, '点了选项但网页卡片未消失，请展开网页版确认（未重复发送）'); return; }
        setTimeout(tick, 500);
      };
      setTimeout(tick, 500);
    };
    if (hit) {
      /* 回点网页对应选项:找含标题的最小可点元素 */
      var els = card.box.querySelectorAll('button, [role="button"], div, li, a');
      var best = null;
      for (var i = 0; i < els.length; i++) {
        var t = txt(els[i]);
        if (t.indexOf(hit.title) >= 0 && t.length <= hit.title.length + 90 &&
            visible(els[i]))
          if (!best || t.length < txt(best).length) best = els[i];
      }
      if (best) { best.click(); verify447(hit.title); return true; }
    }
    /* 自定义描述:填卡内输入+点确定/发送,无钮 Enter */
    var inp = card.input;
    try { inp.focus(); } catch (e) {}
    var setter = Object.getOwnPropertyDescriptor(
      Object.getPrototypeOf(inp), 'value');
    if (setter && setter.set) setter.set.call(inp, text); else inp.value = text;
    fireInput(inp, text);
    setTimeout(function () {
      var btns = card.box.querySelectorAll('button, [role="button"]');
      var confirm = null;
      for (var j = 0; j < btns.length; j++)
        if (/^(确定|发送|提交|完成|确认)$/.test(txt(btns[j]).trim()))
          confirm = btns[j];
      if (confirm) confirm.click();
      else {
        try { inp.dispatchEvent(new KeyboardEvent('keydown',
          { key: 'Enter', code: 'Enter', bubbles: true })); } catch (e) {}
      }
      verify447(text);
    }, 350);
    return true;
  }
  function doSend(text, isRetry, sig347, gated347, turnId443, attInfo443) {
    turnId443 = turnId443 || '';
    if (!gated347 && !daMeaningful460(text)) {
      post('sendResult', { turnId: turnId443 || '', ok: false,
        method: 'empty460', detail: '消息是空的，没有发送' });
      return;
    }
    text = String(text || '');
    var norm = function (t) { return (t || '').replace(/\s+/g, ' ').trim(); };
    var sendKey431 = '347|' + norm(text) + '|' + (sig347 || '') +
      '|' + turnId443;
    if (!norm(text)) {
      /* 空文发送旧版 Enter 空框后靠空用户条计数假验真;
         纯附件走 sendWithFiles,不经此路 */
      sendLog('send-empty443', 'skip');
      post('sendResult', { turnId: turnId443, ok: false,
        method: 'empty443', detail: '发送内容为空，没发送' });
      return;
    }
    if (!gated347 &&
        (!daSendOnce347(sendKey431) || dbFlight443(sendKey431))) {
      /*347 发送验证不二次转发;键带turnId同文连发不互吞。
        首发仍在途(轮询可达 20s,远超 3s 幂等窗)时重复
        命令只吸收不回执,不并行填字双发、不假报已发送 */
      sendLog('send-dup347',
        dbFlight443(sendKey431) ? 'in-flight absorb' : 'skip');
      if (!dbFlight443(sendKey431))
        post('sendResult', { turnId: turnId443, ok: true,
          method: 'already-sent',
          detail: 'build347 同文本/附件短窗内已发送，未二次转发' });
      return;
    }
    dbFlight443(sendKey431, true);
    var epoch443 = window.__daSendEpoch443 || 0; /*347*/ lastSendAt352 = Date.now(); lastSendPath352 = location.pathname; /*352*/ try{document.dispatchEvent(new KeyboardEvent('keydown',{key:'Escape',bubbles:true}));}catch(e){} /*349 发送优先关左菜单*/
    var blockedSend443 = gated347 ? '' : dbSendBlocked443();
    if (blockedSend443) {
      daSendRelease347(sendKey431);
      dbFlight443(sendKey431, false);
      sendLog('send-blocked443', blockedSend443);
      post('sendResult', { turnId: turnId443, ok: false,
        method: 'login443', detail: blockedSend443 });
      return;
    }
    if (dbNativeCard447() &&
        dbCardSend447(text, turnId443, sendKey431)) return;
    var c = composer();
    if (!c) {
      daSendRelease347(sendKey431);
      dbFlight443(sendKey431, false);
      sendLog('no-composer', 'input not found');
      post('sendResult', { turnId: turnId443, ok: false, method: 'none', detail: '网页版输入框没找到（未登录或页面改版）' });
      post('error', '网页版输入框没找到（未登录或页面改版）');
      checkLogin(); return;
    }
    var before = messageSnapshot();
    var beforeUsers = before.users;
    if (isRetry && norm(composerText(c)) !== norm(text)) {
      /* anti-duplicate: retry only if the page does not already show it.
         豆包乐观气泡例外:仍在发送中=还没发出,不报已发送也不
         重复发(原条可能随后落地);发送失败=确未发出,放行重发;
         无状态标记才算真已发送。 */
      /* already-sent 只认基线后新增:末条用户同文且未获回复,
         历史同文已答完不挡本轮重试 */
      for (var i = beforeUsers.length - 1; i < beforeUsers.length; i++) {
        if (i >= 0 && norm(beforeUsers[i]) === norm(text) &&
            ((before.assistants || []).length < beforeUsers.length ||
             isGenerating())) {
          var stRetry443 = dbUserSendState443(text);
          if (stRetry443 === 'pending') {
            /* 失败终态释放幂等键+在途:旧版键留 3s,立即再
               重试被 dup 路报 already-sent ok 假成功 */
            daSendRelease347(sendKey431);
            dbFlight443(sendKey431, false);
            sendLog('retry-pending443', 'bubble still sending, no resend');
            post('sendResult', { turnId: turnId443, ok: false, method: 'pending443', detail: '网页上该条仍在发送中，未确认发出，未重复发送' });
            scrapeMessages(true); return;
          }
          if (stRetry443 === 'failed') break; /* 失败气泡:继续走重发 */
          dbFlight443(sendKey431, false);
          sendLog('retry-already-sent', 'user message already on page, skip resend');
          post('sendResult', { turnId: turnId443, ok: true, method: 'already-sent', detail: '网页上已有该条，未重复发送' });
          scrapeMessages(true); return;
        }
      }
    }
    sendLog('start', 'retry=' + !!isRetry + ' len=' + text.length + ' composer=' + composerSel());
    /* build191:无发送按钮,不再指纹右下角钮(那是切换/模型/麦克风) */
    var fillStrategy = 'already';
    if (norm(composerText(c)) !== norm(text)) fillStrategy = setComposerValue(c, text);
    /* build431 填字真落框标记:没落框时框变化/清空都不是证据 */
    var fillMatched431 = norm(composerText(c)) === norm(text);
    sendLog('filled', 'strategy=' + fillStrategy + ' composerLen=' + composerText(c).length +
            ' match=' + (norm(composerText(c)) === norm(text)));
    var baseline = beforeUsers.length;
    var baseUserEntries443 = lastEntries.filter(function (e) {
      return e.msg && e.msg.role === 'user'; }).length;
    var lastAttN443 = 0;
    var baseStop443 = !!stopButton(); /* 残留停止钮不算本轮生成证据 */
    var baseLatched443 = dbDoneLatched443();
    var baseAssistants = before.assistants.length;
    var baseLastAssistant = baseAssistants ? norm(before.assistants[baseAssistants - 1]) : '';
    /* Multi-signal verify (any one wins): composer cleared is NOT reliable
       on contenteditable composers that remount or keep placeholder text
       (Muse sent fine yet was marked failed, 1.1.10). Also accept the user
       bubble appearing (selector or structural), generation starting
       (stop button, only if not already generating), or a new/growing
       assistant reply. */
    var lastSendState443 = '';
    function verified() {
      var v443 = verifiedInner443();
      if (!v443 || !attInfo443 || !attInfo443.count) return v443;
      /* 带文附件:文字气泡/生成证据不单独算数,新用户轮附件
         上屏数须够;或新停止钮+托盘已清+至少 1 附件(豆包
         多图分组卡刮取计数可能少于实际,同纯附件口径) */
      try {
        scrapeMessages(true);
        var ues443 = lastEntries.filter(function (e) {
          return e.msg && e.msg.role === 'user'; });
        var lastU443 = ues443[ues443.length - 1];
        lastAttN443 = (ues443.length > baseUserEntries443 && lastU443)
          ? (lastU443.msg.attachments || []).length : 0;
        if (lastAttN443 >= attInfo443.count)
          return v443 + '+attachments';
        var traySeen443 = false;
        var box443 = composerContainer(composer());
        if (box443) {
          var boxText443 = txt(box443);
          traySeen443 = (box443.querySelectorAll &&
            box443.querySelectorAll('img').length >
              (attInfo443.baseTrayImg || 0)) ||
            (attInfo443.names || []).some(function (nm443) {
              var stem443 = String(nm443 || '')
                .replace(/\.[^.]+$/, '');
              return stem443.length >= 3 &&
                boxText443.indexOf(stem443) >= 0;
            });
        }
        if (lastAttN443 >= 1 && !traySeen443 &&
            !before.generating && !baseStop443 && stopButton())
          return v443 + '+attachments-tray-cleared';
      } catch (eAtt443) {}
      return '';
    }
    function verifiedInner443() {
      /* build431 发送验真收紧:旧版composer-cleared/composer-changed
         单独就算成功——填字被编辑器吞掉/框重挂/草稿被清都假成功。
         现须填字真落框过,且出现新用户轮(原文计数增长),或
         (生成开始/助手新条增长 且 框已清空)双证据。框变化本身
         永不算发出。
         豆包再收紧:新用户气泡带发送中/失败标记只是乐观占位,
         气泡出现/框清空/生成推断都不算发出;只有助手新条/增长
         (服务端真回了)可越过状态标记。无标记气泡照旧算数。 */
      if (!fillMatched431) return '';
      lastSendState443 = dbUserSendState443(text);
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
      if (!lastSendState443 && exactNow431 > exactBefore431)
        return 'user-message-appeared';
      if (!lastSendState443 && snap.users.length > baseline &&
          norm(snap.users[snap.users.length - 1]).indexOf(norm(text)) >= 0)
        return 'user-message-appeared';
      /* build460 助手新条计数增长=服务端真回了本轮:基线在填字
         前取,上一轮回复已计入基线,新气泡只可能来自本轮。
         不受定稿锁存/框清空/乐观气泡状态标记挡(真机:上一轮
         done 后6秒发选项,用户气泡没刮到、助手1->2已回复,
         旧锁存分支恒return''且baseLatched443捕获不变,轮询
         到超时误报发送失败)。发送前正在生成时不认,防上一轮
         迟到气泡冒充本轮。 */
      if (!before.generating && snap.assistants.length > baseAssistants) {
        if (baseLatched443) dbNewRound443();
        return 'assistant-reply-appeared';
      }
      if (!cleared431) return '';
      /* build443 锁存窗内:上一轮助手迟到增长(同条变长)不算
         本轮证据;框已清空后清锁存,生成证据只认新停止钮 */
      if (baseLatched443) {
        if (lastSendState443) return '';
        if (dbDoneLatched443()) dbNewRound443();
        if (!baseStop443 && stopButton()) return 'generation-started';
        return '';
      }
      if (!before.generating && snap.assistants.length && baseAssistants &&
          norm(snap.assistants[snap.assistants.length - 1]) !== baseLastAssistant &&
          norm(snap.assistants[snap.assistants.length - 1]).length > baseLastAssistant.length)
        return 'assistant-reply-growing';
      /* 发送中/失败气泡在场:生成推断(停止钮/正文增长)可能来自
         上一轮,不单独作数,等状态标记消失或助手真回复 */
      if (lastSendState443) return '';
      if (!before.generating && !baseStop443 && snap.generating)
        return 'generation-started';
      return '';
    }
    /* build191:无发送按钮,只走点输入框+Enter。不点切换/模型/麦克风,
       不几何猜钮。框里已无此文说明可能已发,后续尝试直接跳过防重复。 */
    var attempts = [
      { name: 'composer-click-enter', run: function () {
          var cc = composer();
          if (!cc || norm(composerText(cc)) !== norm(text)) return false;
          var pt = composerEnterSubmit(cc);
          sendLog('attempt-composer-click-enter',
            'point=' + (pt ? pt.x + ',' + pt.y + ' target=' + pt.target : 'none') +
            ' active=' + (document.activeElement ? document.activeElement.tagName : 'none'));
          return true; } },
      { name: 'composer-click-enter-2', run: function () {
          var cc = composer();
          if (!cc || norm(composerText(cc)) !== norm(text)) return false;
          var pt = composerEnterSubmit(cc);
          sendLog('attempt-composer-click-enter2',
            'point=' + (pt ? pt.x + ',' + pt.y + ' target=' + pt.target : 'none'));
          return true; } },
      { name: 'exact-send-button', run: function () {
          /* 豆包自己的 chat_input_send_button 本体在场且可用
             时点它(Enter 两轮没认的兜底);只认精确 testid,
             不几何猜右下角切换/模型/麦克风钮。框内已无此文
             或气泡发送中时上层守卫已拦,不重复发 */
          var cc = composer();
          if (!cc || norm(composerText(cc)) !== norm(text)) return false;
          var b443 = exactSendButton(cc);
          if (!b443 || !btnEnabled(b443)) return false;
          sendLog('attempt-exact-send-button', describeBtn(b443));
          pointerClick(b443);
          return true; } },
      { name: 'refill-chars-composer-enter', run: function () {
          /* 字在框里Enter没认:逐字重填逼编辑器状态提交,再点框+Enter */
          var cc = composer();
          if (!cc || norm(composerText(cc)) !== norm(text)) return false;
          fillStrategy = setComposerValue(cc, text, 'chars');
          cc = composer() || cc;
          if (norm(composerText(cc)) === norm(text)) fillMatched431 = true;
          var pt = composerEnterSubmit(cc);
          sendLog('attempt-refill-composer-enter', 'strategy=' + fillStrategy +
            ' point=' + (pt ? pt.x + ',' + pt.y : 'none'));
          return true; } },
      { name: 'form-submit', run: function () {
          var cc = composer();
          if (!cc || norm(composerText(cc)) !== norm(text)) return false;
          var form = cc.closest ? cc.closest('form') : null;
          sendLog('attempt-form', form ? 'form found' : 'no form');
          if (!form) return false;
          if (form.requestSubmit) form.requestSubmit(); else form.submit();
          return true; } }
    ];
    function sendEvidence() {
      try {
        var cc = composer();
        var r = cc && cc.getBoundingClientRect ? cc.getBoundingClientRect() : null;
        var ae = document.activeElement;
        return '定位证据:输入框=' + (cc ? cc.tagName + ' testid=' +
          ((cc.getAttribute && cc.getAttribute('data-testid')) || '') +
          ' placeholder=' + ((cc.getAttribute && cc.getAttribute('placeholder')) || '') +
          ' rect=' + (r ? Math.round(r.x) + ',' + Math.round(r.y) + ' ' +
            Math.round(r.width) + 'x' + Math.round(r.height) : '?') +
          ' 框内字数=' + composerText(cc).length + ' 与发送文一致=' +
          (norm(composerText(cc)) === norm(text)) : '没找到') +
          ' 焦点=' + (ae ? ae.tagName + ' testid=' + elTestId(ae) : 'none') +
          ' editable=' + (function(){var ed=editableIn(cc);return ed?ed.tagName+' testid='+elTestId(ed)+' ce='+((ed.getAttribute&&ed.getAttribute('contenteditable'))||''):'none';})() +
          ' 焦点在框内=' + activeInComposer(cc, editableIn(cc)) +
          ' 填字策略=' + fillStrategy + ' build193真聚焦Enter';
      } catch (e) { return '定位证据:取证异常 ' + (e && e.message); }
    }
    var finished443 = false;
    function finish(ok, method, detail) {
      if (finished443) return; finished443 = true; /* 回执只发一次,停止/迟到验证不双报 */
      dbFlight443(sendKey431, false);
      if (ok) dbNewRound443(); /* build443 发送成功=新一轮清锁存 */
      if (!ok) { daSendRelease347(sendKey431);
        detail = detail + '。' + sendEvidence(); }
      sendLog(ok ? 'verified' : 'failed', 'method=' + method + ' ' + detail);
      post('sendResult', { turnId: turnId443, ok: ok, method: method, detail: detail });
      scrapeMessages(true); /* build232 发送确认即刮,不再等500ms */
    }
    /* Attempts exhausted is not yet failure: slow sites clear the composer
       / paint the bubble seconds later. Poll the multi-signal verify and
       keep scraping to native for ~8s before declaring failure -- a reply
       already on the page must never be marked 发送失败. */
    function pollVerify(left, pendingExtra443) {
      var v = verified();
      sendLog('poll-verify', 'left=' + left + ' result=' + (v || 'not-yet') +
              (lastSendState443 ? ' state=' + lastSendState443 : ''));
      if (v) { finish(true, 'poll', v); return; }
      if (epoch443 !== (window.__daSendEpoch443 || 0)) {
        finish(false, 'stopped443', '已停止，发送未完成'); return;
      }
      scrapeMessages(true);
      if (left <= 0) {
        /* 乐观气泡仍在发送中:只等不重发,额外等约12秒给慢网络
           落地/出回复;仍卡住如实报失败(释放幂等键供重试判定),
           不再误报 ok 后无回复增量。等待有界,不无限轮询。 */
        if (lastSendState443 === 'pending' && (pendingExtra443 || 0) < 40) {
          setTimeout(function () {
            pollVerify(0, (pendingExtra443 || 0) + 1); }, 300);
          return;
        }
        finish(false, lastSendState443 ? 'pending443' : 'all',
          lastSendState443 === 'pending'
            ? '网页气泡仍在发送中，未确认发出（未重复发送）'
            : lastSendState443 === 'failed'
              ? '网页气泡显示发送失败，未发出'
              : (attInfo443 && attInfo443.count
                  ? '附件只确认上屏 ' + lastAttN443 + '/' +
                    attInfo443.count +
                    ' 个，未确认全部发出，请展开网页版确认（未重复发送）'
                  : '点输入框+Enter均未生效（无发送按钮，轮询无回复）'));
        return;
      }
      setTimeout(function () { pollVerify(left - 1, pendingExtra443); }, 300); /* build232 轮询700->300 */
    }
    function runAttempt(idx) {
      if (epoch443 !== (window.__daSendEpoch443 || 0)) {
        finish(false, 'stopped443', '已停止，发送未完成'); return;
      }
      if (idx >= attempts.length) { pollVerify(40); return; } /* build232 26x300≈旧11x700总时长 */
      /* 气泡已上屏且发送中(本轮乐观占位或上一条同文未落地):
         再 Enter/逐字重填只会重复发。转轮询等落地/回复,
         卡住由 pollVerify 有界报失败。失败标记不拦,照常重试。 */
      if (dbUserSendState443(text) === 'pending') {
        var vp443 = verified();
        if (vp443) { finish(true, 'poll', vp443); return; }
        sendLog('pending443', 'bubble sending, skip attempt ' + idx);
        pollVerify(40); return;
      }
      var v = verified();
      if (v && idx > 0) { finish(true, attempts[idx - 1].name, v); return; }
      var did = false;
      try { did = attempts[idx].run(); } catch (e) { sendLog('attempt-error', attempts[idx].name + ' ' + (e && e.message)); }
      /* build232 提速:250ms先验一次,已发出立即finish+刮取显回复;
         没验到仍等满800ms才下一attempt,防Enter未落定就二次Enter重复发 */
      setTimeout(function () {
        var v1 = verified();
        if (v1) { finish(true, attempts[idx].name, v1); return; }
        setTimeout(function () {
          var v2 = verified();
          sendLog('verify', 'after=' + attempts[idx].name + ' did=' + did + ' result=' + (v2 || 'not-yet') +
                  ' composerLen=' + composerText(composer()).length);
          if (v2) finish(true, attempts[idx].name, v2);
          else runAttempt(idx + 1);
        }, 550);
      }, 250);
    }
    /* build191:无发送按钮可等。填字落框后短等编辑器状态提交,直接
       点输入框偏上偏左+Enter;字没落框才升级填字策略,不等钮不猜钮。 */
    (function startSend(stage) {
      var cc = composer();
      if (cc && norm(composerText(cc)) === norm(text)) {
        sendLog('composer-ready', 'stage=' + stage + ' strategy=' + fillStrategy);
        setTimeout(function () { runAttempt(0); }, 60); /* build232 填字落框250->60,没认attempt2兜底 */
        return;
      }
      var fillStages = ['paste', 'chars', 'native'];
      if (cc && stage < fillStages.length) {
        fillStrategy = setComposerValue(cc, text, fillStages[stage]);
        if (norm(composerText(cc)) === norm(text)) fillMatched431 = true;
        sendLog('fill-escalate', 'strategy=' + fillStrategy + ' composerLen=' +
                composerText(composer()).length);
        setTimeout(function () { startSend(stage + 1); }, 200);
        return;
      }
      sendLog('composer-not-ready', 'stage=' + stage);
      runAttempt(0);
    })(0);
  }
  /* build352 停止钮精确判定:旧版findByText子串档「停止」命中
     停止朗读/停止播放,生成完也恒generating,原生停在省略号;
     stopSelectors的[class*="stop-btn"]同理。只认标签精确
     停止生成/停止、aria以停止生成开头、testid含stop且不含
     speak/read/tts/audio/play的可见钮 */
  function stopButton() {
    var els = document.querySelectorAll(
      'button, [role="button"], [data-testid*="stop"], [aria-label*="停止"]');
    for (var i = 0; i < els.length; i++) {
      var b = els[i];
      if (!visible(b) || b.disabled) continue;
      var tid = elTestId(b).toLowerCase();
      var lab = ((b.getAttribute && (b.getAttribute('aria-label') ||
        b.getAttribute('title'))) || '').trim();
      var t = txt(b).replace(/\s+/g, '');
      if (/朗读|语音|播放|录音|speak|read|tts|audio|play|record/i.test(lab + ' ' + tid))
        continue;
      if (lab === '停止生成' || lab === '停止' ||
          lab.indexOf('停止生成') === 0 ||
          t === '停止生成' || t === '停止') return b;
      var r352 = b.getBoundingClientRect ? b.getBoundingClientRect()
                                         : { width: 0, height: 0 };
      var small352 = r352.width > 0 && r352.width <= 120 &&
                     r352.height > 0 && r352.height <= 120;
      if (!small352 && b.tagName !== 'BUTTON' &&
          !(b.getAttribute && b.getAttribute('role') === 'button'))
        continue; /* 大容器testid含stop不是钮 */
      if (/stop/.test(tid) && !/speak|read|tts|audio|play|record/.test(tid))
        return b;
      var cls352 = elCls(b).toLowerCase();
      if (/(^|[-_\s])stop[-_]?(btn|button|generation|generating)([-_\s]|$)/.test(cls352))
        return b;
    }
    return null;
  }
  /* build333 接收卡住根因(全日志对账):豆包流式期桥报 gen 恒0
     (13:02/13:06 两段发送全程 gen=0,内容停后 13:06:46 才 gen=1),
     停止钮判定失效→schedule 把流式期当空闲,每 50ms 除刮消息外
     还全扫会话(93 元素)/侧栏(35)/登录(findByText 全页)/cloud,
     刮取与网页渲染被拖成一截一截,长回复中途停住不更新;
     且刮取只靠 MutationObserver,变异链一断/刮取抛错就永不恢复。
     修:①生成态=停止钮 OR 助手正文近 2.5s 内增长(同会话同条数
     ±1 的增量增长,历史加载整表跳变不误判);②isGenerating 250ms
     缓存,旧版每 tick 调 3 次、每次 findByText 全页扫描;
     ③生成中 800ms 看门狗轮询刮取,不只靠变异;④schedule 异常
     兜底不死链。 */
  var genCacheAt333 = 0, genCacheVal333 = false;
  var lastAsstSum333 = -1, lastMsgCount333 = -1, lastConvPath333 = '';
  var lastGrowthAt333 = 0, genPollTimer333 = null;
  var lastSendAt352 = 0; /* build352 发送后待回复看门狗起点 */
  var lastSendPath352 = '';
  /* 待回复:刚发送(300s内)且末条是用户,或末条助手正文/思考/
     附件全空。observer变异链断/属性变化漏报时靠轮询刮取,
     不无限轮询历史末条用户。窗口120->300s:慢生成/发送卡住
     超过2分钟时旧版看门狗先停,回复落地也无人补刮。切到别的
     已有会话后不串轮询(新对话发送后URL由/chat/变/chat/id,
     发送时在根路径的放行)。 */
  function pendingReply352() {
    if (!lastSendAt352 || Date.now() - lastSendAt352 > 300000) return false;
    if (lastSendPath352 && location.pathname !== lastSendPath352 &&
        !/^\/(chat\/?)?$/.test(lastSendPath352)) return false;
    if (!lastEntries.length) return true;
    var last352 = lastEntries[lastEntries.length - 1].msg;
    if (!last352) return true;
    if (last352.role === 'user') return true;
    return !(last352.content || '').trim() &&
           !(last352.thinking || '').trim() &&
           !(last352.attachments || []).length;
  }
  /* build443 定稿锁存(同病确认:豆包gen=停止钮OR正文增长
     推断,同为瞬时判定无锁存,定稿后残留停止钮/迟到增长
     帧会把已done轮次拉回gen=1)。按豆包信号适配:scrape
     定稿帧(gen真->假且末条助手,增长窗已熄)锁存12s,窗内
     isGenerating恒假且不吃250ms缓存;逃逸只认真新一轮
     (用户条数增加/桥发送成功/重新生成或编辑重发已点)或
     末条实质增长>定稿最大长64字。noteGrowth增长计时在
     锁存窗内照常更新基线,到期后旧增长窗已过不复活。 */
  var dbDone443 = { at: 0, cid: '', userN: 0, maxLen: 0, opts443: false };
  var dbPrevGen443 = false, dbPrevCid443 = '', dbMaxLen443 = 0;
  function dbDoneLatched443() {
    if (!dbDone443.at) return false;
    if (dbDone443.cid !== location.pathname ||
        Date.now() - dbDone443.at > 12000) {
      dbDone443.at = 0; return false;
    }
    return true;
  }
  function dbNewRound443() {
    dbDone443.at = 0; dbMaxLen443 = 0; genCacheAt333 = 0;
  }
  function dbDoneEscape443(messages) {
    var cid443 = location.pathname;
    if (dbPrevCid443 && dbPrevCid443 !== cid443) {
      dbNewRound443(); dbPrevGen443 = false;
    }
    dbPrevCid443 = cid443;
    var userN443 = 0, i443;
    for (i443 = 0; i443 < messages.length; i443++)
      if (messages[i443].role === 'user') userN443++;
    var last443 = messages[messages.length - 1];
    var lastLen443 = last443 && last443.role !== 'user'
      ? (last443.content || '').length +
        (last443.thinking || '').length : 0;
    /* 锁存时选项未齐(A 在 B/C 缺)、锁存窗内 B/C 迟到补齐:
       增量常 <64 字,旧逃逸阈值够不到,生成态被压假到锁存
       过期;选项补齐本身就是真新内容,单独逃逸 */
    var optNow443 = last443 && last443.role !== 'user'
      ? optionLines443(last443.content || '') : [];
    var optDone443 = optNow443.some(function (ln443) {
        return /^[（(]?B/.test(ln443); }) &&
      optNow443.some(function (ln443) {
        return /^[（(]?C/.test(ln443); });
    if (dbDoneLatched443() &&
        (userN443 > dbDone443.userN ||
         lastLen443 > dbDone443.maxLen + 64 ||
         (dbDone443.opts443 && optDone443)))
      dbNewRound443();
    return { userN: userN443, last: last443, lastLen: lastLen443,
             cid: cid443 };
  }
  function dbDoneFrame443(ctx443, gen443) {
    if (gen443 && ctx443.lastLen > dbMaxLen443)
      dbMaxLen443 = ctx443.lastLen;
    if (dbPrevGen443 && !gen443 && ctx443.last &&
        ctx443.last.role !== 'user') {
      var latchOpts443 = optionLines443(
        (ctx443.last && ctx443.last.content) || '');
      dbDone443 = { at: Date.now(), cid: ctx443.cid,
        userN: ctx443.userN,
        maxLen: Math.max(dbMaxLen443, ctx443.lastLen),
        opts443: latchOpts443.some(function (ln443) {
            return /^[（(]?A/.test(ln443); }) &&
          !(latchOpts443.some(function (ln443) {
              return /^[（(]?B/.test(ln443); }) &&
            latchOpts443.some(function (ln443) {
              return /^[（(]?C/.test(ln443); })) };
      dbMaxLen443 = 0;
    }
    dbPrevGen443 = gen443;
  }
  function isGenerating() {
    if (dbDoneLatched443()) { genCacheAt333 = 0; return false; }
    var now = Date.now();
    if (now - genCacheAt333 < 250) return genCacheVal333;
    genCacheAt333 = now;
    /* 豆包停止钮流式期常不命中,生成态靠正文增长推断:选项类
       回复在问题/A选项后停顿>2.5s时旧版误报生成完成,B/C
       还没出就收尾。末条助手已有A选项行但B/C未齐时增长
       窗口放宽到10s;选项齐了/普通回复仍2.5s,不拖收尾。 */
    var growthWin443 = 2500;
    try {
      var lastE443 = lastEntries[lastEntries.length - 1];
      if (lastE443 && lastE443.msg && lastE443.msg.role === 'assistant') {
        var lines443 = optionLines443(lastE443.msg.content || '');
        var optLetter443 = function (ln443) {
          var m443 = ln443.match(/^[（(]?([A-F])/);
          return m443 ? m443[1] : ''; };
        var hasA443 = lines443.some(function (ln443) {
          return optLetter443(ln443) === 'A'; });
        var hasBC443 = lines443.some(function (ln443) {
          return optLetter443(ln443) === 'B'; }) &&
          lines443.some(function (ln443) {
            return optLetter443(ln443) === 'C'; });
        if (hasA443 && !hasBC443) growthWin443 = 10000;
      }
    } catch (e443) {}
    genCacheVal333 = !!stopButton() ||
      (lastGrowthAt333 > 0 && now - lastGrowthAt333 < growthWin443);
    return genCacheVal333;
  }
  function noteGrowth333(messages) {
    var sum = 0;
    for (var i = 0; i < messages.length; i++)
      if (messages[i].role === 'assistant') {
        sum += (messages[i].content || '').length +
               (messages[i].thinking || '').length;
        /* build352 生图/视频附件-only回复正文不增长,旧版生成态
           推断不到;附件数+url长+来源数计入增长 */
        var at352 = messages[i].attachments || [];
        sum += at352.length * 1000;
        for (var j352 = 0; j352 < at352.length; j352++)
          sum += Math.min(500, (at352[j352].url || '').length) +
                 Math.min(200, (at352[j352].cover || '').length);
        sum += (messages[i].sources || []).length * 10;
      }
    var path = location.pathname;
    if (path !== lastConvPath333) { /* 切对话整表跳变不算流式增长 */
      lastConvPath333 = path;
      lastAsstSum333 = sum; lastMsgCount333 = messages.length;
      lastGrowthAt333 = 0; /* build352 旧会话增长不串新会话生成态 */
      genCacheAt333 = 0;
      return;
    }
    if (lastAsstSum333 >= 0 && sum > lastAsstSum333 &&
        Math.abs(messages.length - lastMsgCount333) <= 1) {
      lastGrowthAt333 = Date.now();
      genCacheAt333 = 0; /* 立刻重判生成态,不等缓存过期 */
    }
    lastAsstSum333 = sum; lastMsgCount333 = messages.length;
  }
  function armGenPoll333() {
    if (genPollTimer333) return;
    genPollTimer333 = setTimeout(function () {
      genPollTimer333 = null;
      try { scrapeMessages(false); } catch (e333) {
        post('diagnostic', 'build333 看门狗刮取异常 ' +
             (e333 && e333.message));
      }
      if (isGenerating() || pendingReply352()) { armGenPoll333(); return; }
      if (wasGenerating) {
        wasGenerating = false;
        daLater346('final250', function () { scrapeMessages(true); }, 250);
        daLater346('final900', function () { scrapeMessages(true); }, 900);
      }
    }, 800);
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
  function convHrefNorm(href) { /* build351 补定义:旧版只调用未定义,
       schedule每轮抛Can't find variable: convHrefNorm,历史刮取全灭 */
    var h = String(href || '').trim();
    if (!h) return '';
    try { h = decodeURIComponent(h); } catch (e351) {}
    h = h.split('#')[0].split('?')[0].replace(/\/+$/, '');
    return h;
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
    /* build352 qAll首命中:第一个选择器只命中子集/隐藏副本时
       其余会话行全丢。改前三类行选择器并集(a[href]太宽,只在
       行选择器全miss时兜底,防消息内链接混进历史) */
    var rowSels352 = (CFG.convSelectors || []).filter(function (s352) {
      return s352.indexOf('a[href') !== 0; });
    var foundEls352 = qAllUnion(rowSels352);
    if (!foundEls352.length) foundEls352 = qAll(CFG.convSelectors).els;
    var found = { els: foundEls352 };
    var seen = {}, seenTitle = {}, list = [];
    /* 祖先链判定嵌套(O(n·深度),93 元素不做 93² 次 contains) */
    var elSet333 = [];
    for (var ei = 0; ei < found.els.length; ei++) elSet333.push(found.els[ei]);
    /* build352 列表容器类名含conversation-item(如...-list)会
       包住全部行,嵌套过滤反把真行全丢只剩容器一条;含>=2候选
       的候选是容器先剔除 */
    var contCnt352 = new Map();
    elSet333.forEach(function (e352) {
      for (var a352 = e352.parentElement; a352; a352 = a352.parentElement)
        if (elSet333.indexOf(a352) >= 0)
          contCnt352.set(a352, (contCnt352.get(a352) || 0) + 1);
    });
    elSet333 = elSet333.filter(function (e352) {
      return (contCnt352.get(e352) || 0) < 2; });
    found = { els: elSet333 };
    for (var i = 0; i < found.els.length; i++) {
      var el = found.els[i];
      var nested = false;
      for (var anc = el.parentElement; anc; anc = anc.parentElement) {
        if (elSet333.indexOf(anc) >= 0) { nested = true; break; }
      }
      if (nested) continue; /* 只留最外层行,子级同名类不重复成行 */
      var a = el.tagName === 'A' ? el : el.querySelector('a[href]');
      var href = convHrefNorm(a ? (a.getAttribute('href') || '')
                                : (el.getAttribute('data-id') || ''));
      var title = txt(el).split('\n')[0].trim().slice(0, 90);
      if (!title || CFG.convSkip.indexOf(title) >= 0) continue;
      var titleKey = title.replace(/\s+/g, '');
      if (href) {
        if (seen[href]) continue;
        seen[href] = 1;
      } else {
        if (seenTitle[titleKey]) continue;
      }
      seenTitle[titleKey] = 1;
      var id = href || ('idx_' + i + '_' + title);
      var cls = (el.className || '') + ' ' + (a ? a.className || '' : '');
      list.push({ id: id, title: title, group: daGroup422(el), active: /active|selected|current/.test(cls) || daPathHasSeg347(location.pathname, id) && id.length > 8 /*347 路径段相等*/ });
    }
    var h = hash(JSON.stringify(list));
    if (force || h !== lastConvHash) { lastConvHash = h; post('conversations', list); }
    return list;
  }

  function thinkingOf(aiEl) {
    /* build352 多段思考只取第一块会截断;最外层并集逐块拼。
       豆包思考类名可能罩住整轮容器(含 receive-message 与
       多个 message_text_content 正文节点):整块当思考会把
       正文复制进思考槽。先剔整轮包装,内层真思考节点保留 */
    var els = outermost(qAllUnion(CFG.thinkingSelectors, aiEl)
      .filter(function (el) {
        if (!el.querySelectorAll) return true;
        if (el.querySelectorAll(
              '[data-testid="message_text_content"]').length > 1)
          return false;
        if (el.querySelector &&
            el.querySelector('[class*="receive-message"]') &&
            !/receive-message/.test(String(el.className || '')))
          return false;
        return true;
      }));
    if (!els.length) return '';
    return visualSort(els).map(function (el) {
      return toMarkdown(el)
        .replace(/^(深度思考|思考过程|思考已完成|已思考[^\n]*|Thinking[^\n]*)\n?/i, '')
        .trim();
    }).filter(function (t) { return t; }).join('\n\n');
  }
  /* Search status ("搜索到 4 个网页") is citation info, not body text. */
  function searchInfoOf(aiEl) {
    try {
      var els = aiEl.querySelectorAll('div, span, p, a, button');
      for (var i = 0; i < els.length; i++) {
        /* build352 长代码块每div/span都innerText整子树=平方级
           布局抖动,刮取被拖死;textContent长度先筛小元素 */
        if ((els[i].textContent || '').length > 60) continue;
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
  /* 选项行识别(问题+ABC选项类回复):行首 A-D + ./、/:/) 标记。
     刮取各过滤层(chrome/菜单/按钮/块覆盖)遇含选项行的内容
     一律保留,不把选项当操作行/菜单/代码头吞掉。 */
  function optionLines443(s) {
    /* 豆包选项不止 A-D:五/六选项到 E/F,也有（A）形态;
       只认 A-D 时 E/F 按钮选项被当操作钮吞、组外选项补不回 */
    return String(s || '').split('\n').map(function (ln443) {
      return ln443.trim(); }).filter(function (ln443) {
        return /^([A-F][.、:：)]|[（(][A-F][）)])\s*\S/.test(ln443); });
  }
  function hasOptionLines443(s) { return optionLines443(s).length >= 2; }
  function stripJunk(clone) {
    function drop(el) {
      var p = el.parentNode || el.parentElement;
      if (p && p.removeChild) p.removeChild(el);
    }
    /* build352 含正文节点/代码块的容器永不整块摘:思考/引用/
       菜单类名误罩住正文容器时,旧版把整条回复(尤其长代码)
       摘没,原生只剩思考省略号。宁可思考漏进正文,不丢正文 */
    function hasBody352(el) {
      return !!(el && el.querySelector &&
        el.querySelector('pre, [data-testid="message_text_content"]'));
    }
    function dropSafe352(el) { if (!hasBody352(el)) drop(el); }
    qAllUnion(CFG.thinkingSelectors, clone).forEach(dropSafe352);
    /* build172 思考原文漏正文:思考内容常与正文同为 markdown 类,
       选择器只命中思考头。按思考头文本找容器整块摘除(不摘根)。
       build352 修祖先误删:旧版向上爬到含markdown的祖先就整块
       drop,思考头与正文同父时正文一起没。只爬思考标记祖先,
       碰到含markdown/pre/正文节点的祖先只摘思考头本身 */
    try {
      var ths = clone.querySelectorAll('div, span, p, button');
      for (var ti = 0; ti < ths.length; ti++) {
        if ((ths[ti].textContent || '').length > 80) continue;
        var tt = txt(ths[ti]);
        if (tt.length > 60 || !/^(已思考|深度思考|思考过程|思考已完成|Thinking|Thought)/.test(tt)) continue;
        var anc = ths[ti];
        for (var up = 0; up < 3 && anc.parentElement && anc.parentElement !== clone; up++) {
          var par352 = anc.parentElement;
          var parSig352 = String(par352.className || '') + ' ' +
            ((par352.getAttribute && par352.getAttribute('data-testid')) || '');
          if (!/think/i.test(parSig352)) break;
          if (hasBody352(par352)) break;
          anc = par352;
        }
        if (anc !== clone && anc.parentElement && !hasBody352(anc)) drop(anc);
      }
    } catch (e) {}
    /* reference/citation containers are a separate slot (sourcesOf),
       never body text (Doubao refs) */
    qAllUnion(CFG.refsSelectors || [], clone).forEach(dropSafe352);
    /* source-list / search-result containers duplicate the sources area;
       citation chips inside the body stay (class ...-cite, not -list) */
    try {
      var all = clone.querySelectorAll('div, section, aside, ul, ol');
      for (var i = all.length - 1; i >= 0; i--) {
        var el = all[i];
        var cls = String(el.className || '');
        if (/(source-list|sources-list|reference-list|references-list|citation-list|search-results|search-result-list)/i.test(cls))
          { dropSafe352(el); continue; }
        /* build352 长代码每容器innerText整子树平方级拖死刮取;
           chrome判定只看短文本,长容器只查菜单浮层语义且
           含pre/正文节点不摘(code-menu类名误罩代码块) */
        if ((el.textContent || '').length > 200) {
          if (!hasBody352(el) && inMenuOverlay(el, true) &&
              !hasOptionLines443(txt(el))) drop(el);
          continue;
        }
        var t = txt(el);
        if (t.length <= 40 && /^(搜索到\s*\d+\s*个网页|\d+\s*个网页|参考来源|引用来源|Sources?|References?)$/.test(t))
          dropSafe352(el);
        /* action icon row labels (朗读/复制/重新生成/分享/赞/踩) are
           chrome inside the assistant turn, not body text.
           含ABC选项行的容器不是操作行/菜单(选项容器类名带
           menu/选项文案恰是菜单词时旧版整块摘),保留。 */
        if (!hasBody352(el) && !hasOptionLines443(t) &&
            (inMenuOverlay(el, true) ||
            isActionOnly(t) || isMenuChromeCombo(t, true))) drop(el);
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
    var whole = toMarkdown(clone);
    var blocks = outermost(qAllUnion(CFG.contentSelectors, clone));
    blocks = blocks.filter(function (b) { return b !== clone; });
    if (blocks.length) {
      var parts = domSort(blocks).map(function (b) { return toMarkdown(b); })
        .filter(function (t) { return t; });
      if (parts.length) {
        var joined = parts.join('\n\n');
        /* build352 0.6覆盖率会把块外代码/段落整段吞掉(长说明+
           块外pre时joined占大头照样丢代码);覆盖率提到0.85,
           且whole里任一代码围栏正文不在joined里就回whole */
        var fence352 = whole.match(/```[^\n]*\n[\s\S]*?\n```/g) || [];
        var fenceLost352 = fence352.some(function (f352) {
          var body352 = f352.replace(/^```[^\n]*\n/, '')
                            .replace(/\n```$/, '');
          return body352.length > 20 &&
                 joined.indexOf(body352.slice(0, 120)) < 0;
        });
        /* 选项在正文块外(问题在块内、ABC短选项在块外)时
           joined 覆盖率照样过0.85,选项整段被吞;whole 有
           joined 缺失的选项行就回 whole,问题+选项完整上屏 */
        var optLost443 = optionLines443(whole).some(function (ln443) {
          return joined.indexOf(ln443) < 0; });
        if (!fenceLost352 && !optLost443 &&
            joined.length >= whole.length * 0.85)
          return joined;
      }
    }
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
      /* 组容器含问+答时用户气泡里的链接不是助手来源 */
      if (links[i].closest && links[i].closest(
            '[class*="send-message"], [class*="user-message"]'))
        continue;
      /* 爬到卡片容器:含多行文本的祖先(站点/日期/标题/摘要同卡) */
      var card = links[i], best = links[i];
      for (var d=0; d<6 && card.parentElement; d++){
        card = card.parentElement;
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
      /* refs 选择器 [data-testid*="ref"] 会命中 refresh 重新
         生成钮,按钮不是来源卡 */
      if (el.tagName === 'BUTTON' ||
          (el.getAttribute && el.getAttribute('role') === 'button') ||
          /refresh|regenerate/i.test(elTestId(el))) return;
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
    var chip=null, els=blk.querySelectorAll('div,span,button,a');
    for (var i=0;i<els.length;i++){
      var tx=txt(els[i]);
      if (tx.length<=40 && /(\d+\s*个网页|搜索到\s*\d+|参考来源|引用来源)/.test(tx)) { chip=els[i]; break; }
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
    function done(d) { daImgPut346(src, d || ('fail:'+Date.now()));
      if (d) schedule();
      else daLater346('imgRetry352', function () { schedule(); }, 8500);
      /* build352 转换失败8s后重试刮取,不靠下一次变异碰运气 */ }
    try {
      var w = img.naturalWidth || img.clientWidth || 0, h = img.naturalHeight || img.clientHeight || 0;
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
  /* build220 视频封面全刮+后台截图:
     poster/data字段/srcset大图/背景多层/接口字段(attr里cover类URL)先刮;
     仍无->队列把卡滚入后台WKWebView视口,原生takeSnapshot截卡区域
     回填cover(data URL),滚后恢复原滚动位,不展开网页版。 */
  var frameCache220 = {}, shotDone220 = {}, shotQueue220 = [], shotBusy220 = false;
  var frameMeta346 = {};
  function framePut346(k, v) { /* build346 封面缓存上限24条LRU */
    if (!k) return;
    frameCache220[k] = v; frameMeta346[k] = Date.now();
    var ks = Object.keys(frameCache220);
    if (ks.length <= 24) return;
    ks.sort(function (a, b) { return (frameMeta346[a] || 0) - (frameMeta346[b] || 0); });
    for (var i = 0; i < ks.length - 24; i++) {
      delete frameCache220[ks[i]]; delete frameMeta346[ks[i]];
    }
  }
  function shotPrune346() { /* build346 截图完成表上限60条过期淘汰 */
    var ks = Object.keys(shotDone220);
    if (ks.length <= 60) return;
    ks.sort(function (a, b) { return (shotDone220[a] || 0) - (shotDone220[b] || 0); });
    for (var i = 0; i < ks.length - 60; i++) delete shotDone220[ks[i]];
  }
  function firstFrame220(vd, vsrc) {
    var k = vsrc || '';
    if (k && frameCache220[k]) return frameCache220[k] === 'fail' ? '' : frameCache220[k];
    try {
      if (vd.readyState >= 2 && vd.videoWidth > 0 && vd.videoHeight > 0) {
        var w = Math.min(320, vd.videoWidth), h = Math.max(1, Math.round(w * vd.videoHeight / vd.videoWidth));
        var cv = document.createElement('canvas'); cv.width = w; cv.height = h;
        cv.getContext('2d').drawImage(vd, 0, 0, w, h);
        var d = cv.toDataURL('image/jpeg', 0.72); /* 跨域污染在此抛,走截图兜底 */
        if (d && d.length > 200 && d.length < 400000) { framePut346(k, d); return d; }
      } else if (vd.dataset && !vd.dataset.daFrame220) {
        vd.dataset.daFrame220 = '1';
        vd.addEventListener('loadeddata', function () { schedule(); }, { once: true });
        try { if (vd.preload === 'none') vd.preload = 'metadata'; } catch (e) {}
      }
    } catch (e) { framePut346(k, 'fail'); }
    return '';
  }
  function shotKey220(link, name) {
    var raw = String(link || name || 'video'), h = 0;
    for (var i = 0; i < raw.length; i++) h = ((h * 33) ^ raw.charCodeAt(i)) >>> 0;
    return 'shot220|' + h.toString(36) + '|' + raw.slice(0, 180);
  }
  function addShot220(att, node, link) {
    if (!node || !node.getBoundingClientRect) return;
    var r = node.getBoundingClientRect();
    if (r.width < 40 || r.height < 28) return;
    att.shotKey = shotKey220(link, att.name);
    att.shotX = Math.round(r.left); att.shotY = Math.round(r.top);
    att.shotW = Math.round(r.width); att.shotH = Math.round(r.height);
    att.shotVW = window.innerWidth || 430; att.shotVH = window.innerHeight || 932;
    queueShot220(att.shotKey, node);
  }
  function queueShot220(key, node) {
    if (!key || shotDone220[key]) return;
    for (var i = 0; i < shotQueue220.length; i++) if (shotQueue220[i].key === key) return;
    if (shotQueue220.length > 6) return;
    shotQueue220.push({ key: key, node: node });
    setTimeout(runShot220, 60);
  }
  function runShot220() {
    if (shotBusy220 || !shotQueue220.length) return;
    var job = shotQueue220.shift();
    if (!job.node || !document.contains(job.node)) { setTimeout(runShot220, 60); return; }
    shotBusy220 = true; shotDone220[job.key] = Date.now(); shotPrune346();
    /* 保存滚动位:window+可滚祖先,截图后恢复,后台页不跳位 */
    var saved = [], n = job.node;
    try { saved.push({ el: null, x: window.scrollX || 0, y: window.scrollY || 0 }); } catch (e) {}
    for (var d = 0; d < 8 && n; d++) {
      if (n.scrollHeight > n.clientHeight + 4) saved.push({ el: n, x: n.scrollLeft, y: n.scrollTop });
      n = n.parentElement;
    }
    try { job.node.scrollIntoView({ block: 'center', inline: 'nearest' }); } catch (e) {}
    setTimeout(function () {
      try {
        var r = job.node.getBoundingClientRect();
        if (r.width >= 40 && r.height >= 28)
          post('coverShot', { key: job.key, x: r.left, y: r.top, w: r.width, h: r.height,
                              vw: window.innerWidth || 430, vh: window.innerHeight || 932 });
      } catch (e) {}
      setTimeout(function () {
        for (var i = 0; i < saved.length; i++) {
          try {
            if (saved[i].el) { saved[i].el.scrollLeft = saved[i].x; saved[i].el.scrollTop = saved[i].y; }
            else window.scrollTo(saved[i].x, saved[i].y);
          } catch (e) {}
        }
        shotBusy220 = false;
        schedule(); /* 原生截完回填后重刮带cover */
        setTimeout(runShot220, 120);
      }, 850);
    }, 480); /* 等滚入+卡内图/视频首帧paint */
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
  /* build352 容器爬升边界:祖先里只要有别的消息节点(不在本条
     blk内),它就是整列/多轮容器,在它里面找媒体/思考/来源
     必把旧轮次的图串到本条(旧树图串下一条)。group选择器
     认不出轮次容器时旧版只查group,查不到就一路爬到整列 */
  var otherMsgCache352 = (typeof WeakMap !== 'undefined')
    ? new WeakMap() : null;
  function containsOtherMsg352(n, el, blk, role352) {
    if (!n || !n.querySelectorAll) return false;
    /* 150ms缓存:长历史每条都对整列做11选择器全扫是平方级;
       同容器同角色结论在单轮刮取内一致 */
    var cacheKey352 = role352 || '';
    if (otherMsgCache352) {
      var hit352 = otherMsgCache352.get(n);
      if (hit352 && Date.now() - hit352.at < 150 &&
          cacheKey352 in hit352.map)
        return hit352.map[cacheKey352];
    }
    var result352 = containsOtherMsgInner352(n, el, blk, role352);
    if (otherMsgCache352) {
      var ent352 = otherMsgCache352.get(n);
      if (!ent352 || Date.now() - ent352.at >= 150)
        ent352 = { at: Date.now(), map: {} };
      ent352.map[cacheKey352] = result352;
      otherMsgCache352.set(n, ent352);
    }
    return result352;
  }
  function containsOtherMsgInner352(n, el, blk, role352) {
    var sels352 = (CFG.groupSelectors || []).concat(
      CFG.userSelectors || [], CFG.aiSelectors || [],
      CFG.blockSelectors || []);
    var nodes352 = qAllUnion(sels352, n);
    for (var i352 = 0; i352 < nodes352.length; i352++) {
      var g352 = nodes352[i352];
      if (g352 === el || g352 === blk) continue;
      if (blk && blk.contains && blk.contains(g352)) continue;
      if (el && el.contains && el.contains(g352)) continue;
      if (g352.contains && el && g352.contains(el)) continue;
      /* 同轮思考节点不是别的消息,不挡爬升(思考槽靠blk带) */
      if (matchesAny(g352, CFG.thinkingSelectors)) continue;
      var gt352 = (g352.textContent || '').trim();
      if (/^(已思考|深度思考|思考过程|思考已完成)/.test(gt352) &&
          gt352.length < 4000) continue;
      /* 同轮对方角色节点(问+答同组)不挡;同角色旧轮次才挡 */
      if (role352) {
        var gr352 = '';
        try { gr352 = roleOf(g352); } catch (e352) {}
        if (gr352 && gr352 !== role352) continue;
      }
      if (gt352) return true;
    }
    return false;
  }
  function ownAttachments340(el, blk, role) {
    var atts = attachmentsOf(blk, role);
    if (atts.length) return atts;
    /* 正文块没带到媒体:向上找同发送方标记的兄弟媒体(用户图常与
       文字分开两个容器),只认严格标记,不跨同角色的另一轮 */
    var n = blk ? blk.parentElement : null;
    for (var d = 0; d < 5 && n && n !== document.body; d++) {
      if (containsOtherMsg352(n, el, blk, role)) break; /* build352 */
      var cand = attachmentsOf(n, role, true);
      if (cand.length) return cand;
      n = n.parentElement;
    }
    return atts;
  }
  /* build443 豆包生成图不显示:懒加载 img 的 src/currentSrc 是空
     SVG 占位(data:image/svg+xml;base64,<svg width=180 height=240>
     </svg>,无任何绘制元素),旧版把任何 data: 当真图收走,气泡里
     只剩空白框,真图地址在 data-src/srcset 等懒加载字段里被
     currentSrc 优先口径挡住。修:占位识别(空SVG/极小data图),
     src 是占位时依次向懒加载字段、srcset 最大图、picture source、
     任意属性里的图片URL、父链接、背景图找真图;仍找不到不发
     空白卡,发 blob 转换中并有限次延时重刮+滚入视口触发懒加载,
     真图换上后变异观察(src/data-src)也会触发重刮更新。 */
  function isPlaceholderImg443(u) {
    u = String(u || '');
    if (!u) return true;
    if (/^data:image\/svg\+xml/i.test(u)) {
      var ci = u.indexOf(','), body = ci >= 0 ? u.slice(ci + 1) : '', t = '';
      try {
        t = /;base64/i.test(u.slice(0, ci)) ? atob(body)
                                            : decodeURIComponent(body);
      } catch (e) { t = body; }
      return !/<(path|rect|circle|ellipse|line|polyline|polygon|image|text|use)\b/i
        .test(t);
    }
    if (/^data:image\//i.test(u)) return u.length < 220; /* 1x1透明图 */
    return /(?:^|\/)(?:placeholder|blank|spacer|transparent|1x1|pixel)[^\/]*\.(?:gif|png|svg)(?:[?#]|$)/i.test(u);
  }
  function srcsetBest443(ss) {
    ss = String(ss || '').trim();
    if (!ss || /^data:/i.test(ss)) return '';
    var best = '', bestW = -1;
    ss.split(',').forEach(function (part) {
      var bits = part.trim().split(/\s+/);
      if (!bits[0]) return;
      var w = 0, m = (bits[1] || '').match(/^([\d.]+)(w|x)$/);
      if (m) w = parseFloat(m[1]) * (m[2] === 'x' ? 1000 : 1);
      if (w >= bestW) { bestW = w; best = bits[0]; }
    });
    return best;
  }
  function absImg443(u) {
    u = String(u || '').trim();
    if (!u) return '';
    try { return new URL(u, location.href).href; } catch (e) { return u; }
  }
  function looksImgUrl443(u) {
    return /^https?:/i.test(u) &&
      !/avatar|logo|favicon/i.test(u) &&
      (/byteimg|tos-cn|tosv|imagex|douyinpic/i.test(u) ||
       /\.(?:jpe?g|png|webp|gif|avif|bmp)(?:[?#]|$)/i.test(u) ||
       /[?&](?:x-tos-process|imageMogr|format=(?:jpg|png|webp))/i.test(u));
  }
  function realImgSrc443(im) {
    var cur = im.currentSrc || im.src || '';
    if (cur && !isPlaceholderImg443(cur)) return cur;
    var cands = [];
    ['data-src', 'data-original', 'data-lazy-src', 'data-lazy',
     'data-srcset', 'srcset'].forEach(function (an) {
      var v = im.getAttribute ? im.getAttribute(an) : '';
      if (v) cands.push(/srcset/.test(an) ? srcsetBest443(v) : v);
    });
    try {
      var pic = im.closest ? im.closest('picture') : null;
      if (pic) {
        var srcs = pic.querySelectorAll('source[srcset]');
        for (var i = 0; i < srcs.length; i++)
          cands.push(srcsetBest443(srcs[i].getAttribute('srcset')));
      }
    } catch (e) {}
    for (var c = 0; c < cands.length; c++) {
      var u = absImg443(cands[c]);
      if (u && !isPlaceholderImg443(u)) return u;
    }
    /* 属性全扫:接口字段常把真图URL塞在 data-* 里 */
    try {
      var at = im.attributes || [];
      for (var a = 0; a < at.length; a++) {
        var mm = String(at[a].value || '')
          .match(/https?:\/\/[^\s"'<>]+/g) || [];
        for (var j = 0; j < mm.length; j++)
          if (looksImgUrl443(mm[j]) && !isPlaceholderImg443(mm[j]))
            return mm[j];
      }
    } catch (e) {}
    try {
      var link = im.closest ? im.closest('a[href]') : null;
      var href = link ? absImg443(link.getAttribute('href')) : '';
      if (looksImgUrl443(href)) return href;
    } catch (e) {}
    var n = im;
    for (var d = 0; d < 3 && n; d++) {
      try {
        var bg = (n.style && n.style.backgroundImage) ||
                 daStyle346(n).backgroundImage || '';
        var bm = bg.match(/url\(["']?([^"')]+)["']?\)/);
        var bu = bm ? absImg443(bm[1]) : '';
        if (bu && !isPlaceholderImg443(bu) && looksImgUrl443(bu))
          return bu;
      } catch (e) {}
      n = n.parentElement;
    }
    return '';
  }
  function nudgePlaceholderImg443(im, rect) {
    /* 有限次重刮:60s窗内最多10次,占位一直不换也不无限刷;
       真图换上靠变异观察(src/data-src属性变化)触发 */
    var now443 = Date.now();
    /* 计数按实际排出的重刮算,不按刮取调用算:流式期每 50ms
       一刮、组/块双路各调一次,旧版 10 次额度 1 秒内烧完,
       占位图迟到换真图时已无重刮在排。800ms 内只排一次 */
    if (now443 - (window.__daPhSched443 || 0) >= 800) {
      if (now443 - (window.__daPhAt443 || 0) > 60000)
        window.__daPhRetry443 = 0;
      window.__daPhAt443 = now443;
      window.__daPhSched443 = now443;
      var cnt = (window.__daPhRetry443 || 0) + 1;
      window.__daPhRetry443 = cnt;
      if (cnt <= 10)
        daLater346('doubaoImgPh443', function () { schedule(); },
                   900 + cnt * 500);
    }
    /* 滚入视口触发页面懒加载(每节点一次,滚后恢复原位再重刮) */
    try {
      if (!im.dataset || im.dataset.daPh443 ||
          !rect || rect.height < 64) return;
      im.dataset.daPh443 = '1';
      var saved = [], n = im;
      saved.push({ el: null, x: window.scrollX || 0,
                   y: window.scrollY || 0 });
      for (var d = 0; d < 8 && n; d++) {
        if (n.scrollHeight > n.clientHeight + 4)
          saved.push({ el: n, x: n.scrollLeft, y: n.scrollTop });
        n = n.parentElement;
      }
      im.scrollIntoView({ block: 'center', inline: 'nearest' });
      setTimeout(function () {
        for (var i = 0; i < saved.length; i++) {
          try {
            if (saved[i].el) {
              saved[i].el.scrollLeft = saved[i].x;
              saved[i].el.scrollTop = saved[i].y;
            } else window.scrollTo(saved[i].x, saved[i].y);
          } catch (e) {}
        }
        schedule();
      }, 750);
    } catch (e) {}
  }
  /* 豆包视频真流深挖:video currentSrc/src/source/data 属性/任意属性里的
     mp4/m3u8 直链,卡片分享链与封面分开;blob 只标 blob 不冒充地址 */
  function streamUrl443(u) {
    u = absImg443(String(u || '').trim());
    if (!/^https?:/i.test(u) || u.length > 8192) return '';
    if (/\.(mp4|mov|m4v|m3u8|webm)(\?|#|$)/i.test(u)) return u;
    if (/(douyinvod|bytev|tosv|snssdk|iesdouyin\.com\/aweme)/i.test(u) &&
        /video|play|stream/i.test(u) &&
        !/douyinpic|imagex|\.(jpe?g|png|webp)(\?|#|$)/i.test(u)) return u;
    return '';
  }
  function shareUrl443(u) {
    u = absImg443(String(u || '').trim());
    return /^https?:/i.test(u) && u.length <= 4096 &&
      /(^|\.)(douyin|iesdouyin)\.com/i.test(u) &&
      !/douyinpic|imagex/i.test(u) && !streamUrl443(u) ? u : '';
  }
  function attrUrls443(node, maxNodes) {
    var out = [], nodes = [node];
    try {
      var ds = node.querySelectorAll ? node.querySelectorAll('*') : [];
      for (var i = 0; i < ds.length && nodes.length < (maxNodes || 60); i++)
        nodes.push(ds[i]);
    } catch (e) {}
    nodes.forEach(function (n) {
      if (!n || !n.attributes) return;
      for (var a = 0; a < n.attributes.length; a++) {
        var v = String(n.attributes[a].value || '');
        var ms = v.match(/https?:\/\/[^\s"'<>\\]+/g) || [];
        if (/^(https?:|\/\/|\/)/i.test(v.trim())) ms.push(v.trim());
        ms.forEach(function (m) { if (out.indexOf(m) < 0) out.push(m); });
      }
      if (n.href && out.indexOf(n.href) < 0) out.push(n.href);
    });
    return out;
  }
  function videoElUrl443(vd) {
    var cands = [vd.currentSrc, vd.src,
      vd.getAttribute && vd.getAttribute('data-src'),
      vd.getAttribute && vd.getAttribute('data-video-src'),
      vd.getAttribute && vd.getAttribute('data-video-url'),
      vd.getAttribute && vd.getAttribute('data-play-url'),
      vd.getAttribute && vd.getAttribute('data-url')];
    try {
      var ss = vd.querySelectorAll ? vd.querySelectorAll('source') : [];
      for (var i = 0; i < ss.length; i++) {
        cands.push(ss[i].src, ss[i].getAttribute('src'),
                   ss[i].getAttribute('data-src'));
      }
    } catch (e) {}
    for (var c = 0; c < cands.length; c++) {
      var u = streamUrl443(cands[c]);
      if (u) return u;
    }
    var urls = attrUrls443(vd, 12);
    for (var j = 0; j < urls.length; j++) {
      var su = streamUrl443(urls[j]);
      if (su) return su;
    }
    for (var b = 0; b < cands.length; b++)
      if (/^(blob|data):/i.test(String(cands[b] || ''))) return cands[b];
    return '';
  }
  function cardLink443(node) {
    var urls = attrUrls443(node, 60), share = '';
    for (var i = 0; i < urls.length; i++) {
      var su = streamUrl443(urls[i]);
      if (su) return su;
      if (!share) share = shareUrl443(urls[i]);
    }
    var anc = node;
    for (var d = 0; d < 4 && anc; d++) {
      if (anc.href && shareUrl443(anc.href)) return anc.href;
      anc = anc.parentElement;
    }
    return share;
  }
  function nudgeVideo443() {
    var now = Date.now();
    if (now - (window.__daVidSched443 || 0) < 1200) return;
    if (now - (window.__daVidAt443 || 0) > 60000)
      window.__daVidRetry443 = 0;
    window.__daVidAt443 = now; window.__daVidSched443 = now;
    var cnt = (window.__daVidRetry443 || 0) + 1;
    window.__daVidRetry443 = cnt;
    if (cnt <= 6)
      daLater346('doubaoVid443', function () { schedule(); },
                 1000 + cnt * 700);
  }
  function attachmentsOf(el, role, strict340) {
    var out = [], seenA = {};
    /* build431 抖音稳定身份去重:同一条视频以封面图/真<video>/
       抖音卡三形态出现,旧push只按kind|url|name,卡url空靠标题、
       封面靠图url、真视频靠流url,身份对不上3条变4条;重叠兜底
       还会并进假对象{kind:'video'}把卡链接丢掉。改稳定键:
       抖音video id(路径/modal_id/aweme_id)>归一链接路径>
       流路径>封面路径,同键/同封面/节点重叠合并只留最富版
       (有流>有链接>有封面>有标题),字段互补不丢链接。 */
    var attNode431 = (typeof WeakMap !== 'undefined') ? new WeakMap() : null;
    function normPath431(u) {
      return String(u || '').split(/[?#]/)[0].toLowerCase()
        .replace(/\/+$/, ''); }
    function videoId431(s) {
      s = String(s || '');
      var m = s.match(/(?:douyin|iesdouyin)[^\s]*?\/(?:share\/)?video\/(\d{6,})/i) ||
              s.match(/[?&](?:modal_id|aweme_id|video_id|item_id)=(\d{6,})/i) ||
              s.match(/\/video\/(\d{6,})(?:[/?#]|$)/i);
      return m ? m[1] : '';
    }
    function videoKey431(a) {
      var id = videoId431(a.link) || videoId431(a.url);
      if (id) return 'dy:' + id;
      var link = normPath431(a.link);
      if (/douyin|iesdouyin/.test(link)) return 'link:' + link;
      if (a.url) return 'url:' + normPath431(a.url);
      if (a.cover) return 'cover:' + normPath431(a.cover);
      return '';
    }
    function rich431(a) {
      return (a.url ? 8 : 0) + (videoId431(a.link) ? 4 : 0) +
             (a.link ? 2 : 0) + (a.cover ? 2 : 0) +
             (a.name && !/^(视频|抖音视频)$/.test(a.name) ? 1 : 0);
    }
    function mergeAtt431(dst, src) {
      if (!dst.url && src.url) dst.url = src.url;
      if (!dst.link && src.link) dst.link = src.link;
      if (!dst.cover && src.cover) dst.cover = src.cover;
      if ((!dst.name || /^(视频|抖音视频)$/.test(dst.name)) && src.name)
        dst.name = src.name;
      dst.blob = !dst.url;
      return dst;
    }
    function nodeOverlap431(n1, n2) {
      if (!n1 || !n2 || !n1.getBoundingClientRect || !n2.getBoundingClientRect)
        return false;
      if (n1.contains && n1.contains(n2)) return true;
      if (n2.contains && n2.contains(n1)) return true;
      try {
        var r1 = n1.getBoundingClientRect(), r2 = n2.getBoundingClientRect();
        var ix = Math.max(0, Math.min(r1.right, r2.right) -
                             Math.max(r1.left, r2.left));
        var iy = Math.max(0, Math.min(r1.bottom, r2.bottom) -
                             Math.max(r1.top, r2.top));
        var minA = Math.min(r1.width * r1.height, r2.width * r2.height);
        return minA > 0 && ix * iy > minA * 0.6;
      } catch (e) { return false; }
    }
    function findVideo431(a, node) {
      var key = videoKey431(a), cover = normPath431(a.cover);
      for (var i = 0; i < out.length; i++) {
        var o = out[i];
        if (o.kind !== 'video') continue;
        if (key && videoKey431(o) === key) return o;
        if (cover && normPath431(o.cover) === cover) return o;
        if (node && attNode431 &&
            nodeOverlap431(node, attNode431.get(o))) return o;
      }
      return null;
    }
    function push(a, node) {
      if (a.kind === 'video') {
        var dup = findVideo431(a, node);
        if (dup) {
          var keep = rich431(a) > rich431(dup) ? a : dup;
          var dropA = keep === a ? dup : a;
          mergeAtt431(keep, dropA);
          if (keep === a) out[out.indexOf(dup)] = a;
          if (attNode431 && node) attNode431.set(keep, node);
          /* 封面图已先收为image的,视频卡成立后撤掉图卡 */
          for (var ii = out.length - 1; ii >= 0; ii--) {
            if (out[ii].kind !== 'image') continue;
            var inode = attNode431 ? attNode431.get(out[ii]) : null;
            if ((keep.cover &&
                 normPath431(out[ii].url) === normPath431(keep.cover)) ||
                (node && inode && node.contains && node.contains(inode)))
              out.splice(ii, 1);
          }
          return keep;
        }
        out.push(a);
        if (attNode431 && node) attNode431.set(a, node);
        return a;
      }
      if (a.kind === 'image') {
        /* 封面图不单独成卡:与已收视频同封面路径/在视频节点内 */
        for (var vi = 0; vi < out.length; vi++) {
          if (out[vi].kind !== 'video') continue;
          var vnode = attNode431 ? attNode431.get(out[vi]) : null;
          if ((out[vi].cover &&
               normPath431(a.url) === normPath431(out[vi].cover)) ||
              (node && vnode && vnode.contains && vnode.contains(node)))
            return out[vi];
        }
      }
      var k = a.kind + '|' + (a.url || a.name || '');
      if (seenA[k]) return a; seenA[k] = 1; out.push(a);
      if (attNode431 && node) attNode431.set(a, node);
      return a;
    }
    var vids = el.querySelectorAll('video');
    for (var v = 0; v < vids.length && out.length < 10; v++) {
      var vd = vids[v];
      if (inMenuOverlay(vd) || !mediaOwns340(vd, el, role, strict340)) continue;
      var vsrc = videoElUrl443(vd);
      var blob = !streamUrl443(vsrc);
      var vlink = cardLink443(vd.parentElement || vd);
      if (!vlink && streamUrl443(vsrc)) vlink = vsrc;
      /* build220 必须加封面:poster各字段->首帧canvas->后台截图卡区域 */
      var vcover = vd.poster || vd.getAttribute('poster') || vd.getAttribute('data-poster') ||
                   vd.getAttribute('data-cover') || vd.getAttribute('data-thumb') || '';
      if (vcover && !/^(blob|data):/i.test(vcover))
        vcover = absImg443(vcover);
      if (!vcover) vcover = firstFrame220(vd, vsrc);
      var vname = (vd.getAttribute && (vd.getAttribute('title') ||
                    vd.getAttribute('aria-label'))) || '';
      if (!vname || vname === '视频') {
        var cardTxt = txt(vd.parentElement || vd).split('\n')[0] || '';
        if (cardTxt && cardTxt.length > 2) vname = cardTxt.slice(0, 60);
      }
      var vatt = { kind: 'video', name: vname || '视频',
             url: blob ? '' : vsrc, cover: vcover, blob: blob, link: vlink };
      if (blob) nudgeVideo443();
      if (!vcover) addShot220(vatt, vd, vsrc || vatt.name);
      push(vatt, vd);
    }
    /* build232 图片重复空卡:生成图在网页里叠了占位/模糊/隐藏副本img,
       旧版全收=空灰卡+真图+空灰卡三张。改候选制:不可见/透明副本丢,
       同位置(重叠)只留分高者(http真图>data>空url,已加载>未加载),
       同路径不同query(缩略/原图)只留一张,有真图时空url占位全丢。 */
    var imgCands = [];
    var imgs = el.querySelectorAll(
      'img[src], img[data-src], img[srcset], img[data-original]');
    for (var i = 0; i < imgs.length; i++) {
      var im = imgs[i];
      if (inMenuOverlay(im) || !mediaOwns340(im, el, role, strict340)) continue;
      /* build443 src是空SVG占位时找懒加载真图;找不到src留空
         走下方blob转换中,不再把占位当真图发空白卡 */
      var src = realImgSrc443(im);
      /* build352 旧8192一刀切把data:生成图与长签名URL全丢,
         下方data分支1.5MB上限成死代码;按协议分档封顶 */
      if (src && (/^data:/i.test(src) ? src.length > 1500000
          : (!/^blob:/i.test(src) && src.length > 32768))) continue;
      var cls = (im.className && im.className.baseVal !== undefined) ? im.className.baseVal : (im.className || '');
      if (/avatar|emoji/i.test(cls) || /\/avatar/i.test(src)) continue;
      if (im.getAttribute && im.getAttribute('aria-hidden') === 'true') continue;
      var rect = im.getBoundingClientRect ? im.getBoundingClientRect() : { width: 0, height: 0, left: 0, top: 0 };
      if (rect.width && rect.width < 32 && rect.height < 32) continue;
      var vis232 = visible(im);
      try { if (parseFloat(daStyle346(im).opacity) < 0.05) vis232 = false; } catch (e) {}
      var alt232 = im.getAttribute('alt') || '';
      var att232 = null, score232 = (vis232 ? 4 : 0) + ((im.naturalWidth || 0) > 0 ? 2 : 0) + (alt232 ? 1 : 0);
      if (!src) {
        /* build443 只剩占位:不发空白图,转换中占位+触发懒加载重刮;
           分数压低,同位置真图副本必胜 */
        att232 = { kind: 'image', name: alt232 || '图片', url: '',
                   cover: '', blob: true };
        score232 = Math.min(score232, 1);
        nudgePlaceholderImg443(im, rect);
      } else if (/^(data|blob):/i.test(src)) {
        if (/^data:/i.test(src) && src.length < 1500000) {
          att232 = { kind: 'image', name: alt232 || '图片', url: src, cover: '' }; score232 += 2;
        } else {
          var cached = imgDataCache[src];
          if (cached && cached !== 'pending' && cached.indexOf('fail')!==0 && cached.indexOf('oversized:')!==0) {
            att232 = { kind: 'image', name: alt232 || '图片', url: cached, cover: '' }; score232 += 2;
          } else { convertImg(im, src);
                 att232 = { kind: 'image', name: alt232 || '图片', url: '', cover: '', blob: true }; }
        }
      } else {
        att232 = { kind: 'image', name: alt232 || '图片', url: src, cover: '' }; score232 += 3;
      }
      if (rect.width > 0 && rect.height > 0) {
        att232.w = Math.round(rect.width);
        att232.h = Math.round(rect.height);
      }
      imgCands.push({ att: att232, rect: rect, score: score232, vis: vis232,
        node: im, path: (att232.url || '').split(/[?#]/)[0] });
    }
    if (imgCands.some(function (c) { return c.vis; }))
      imgCands = imgCands.filter(function (c) { return c.vis; });
    var imgKept = [];
    imgCands.forEach(function (c) {
      for (var k = 0; k < imgKept.length; k++) {
        var o = imgKept[k];
        var samePath = c.path && o.path && c.path === o.path;
        var ix = Math.max(0, Math.min(c.rect.right || 0, o.rect.right || 0) - Math.max(c.rect.left || 0, o.rect.left || 0));
        var iy = Math.max(0, Math.min(c.rect.bottom || 0, o.rect.bottom || 0) - Math.max(c.rect.top || 0, o.rect.top || 0));
        var inter = ix * iy;
        var minArea = Math.min((c.rect.width || 0) * (c.rect.height || 0),
                               (o.rect.width || 0) * (o.rect.height || 0));
        var sameSlot = minArea > 0 && inter > minArea * 0.6;
        if (samePath || sameSlot) {
          if (c.score > o.score) imgKept[k] = c;
          return;
        }
      }
      imgKept.push(c);
    });
    if (imgKept.some(function (c) { return c.att.url; }))
      imgKept = imgKept.filter(function (c) { return c.att.url; });
    imgKept.forEach(function (c) { if (out.length < 10) push(c.att, c.node); });
    /* build210 小步加回抖音视频卡(build209 回退后视频不显示):
       只收明确卡选择器(抖音链接/video-card/data-video),不扫背景大卡、
       不升级普通大图。封面只取卡内 img/背景图且须 http(s)、非视频流
       扩展名、长度封顶;原生缩略图走 build209 流式限流(image/*+
       1.5MB 取消),封面误填流也下载不进内存。无真流 blob=true
       点按走 playMsg 网页层点卡。 */
    function bgUrl210(node) {
      try {
        var bg = (node.style && node.style.backgroundImage) || '';
        if (!bg || bg === 'none') bg = daStyle346(node).backgroundImage || '';
        var m = bg.match(/url\(["']?([^"')]+)["']?\)/);
        return m ? m[1] : '';
      } catch (e) { return ''; }
    }
    function safeCover210(u) {
      if (!u || u.length > 4096) return '';
      if (!/^https?:/i.test(u)) return '';
      if (/\.(mp4|mov|m3u8|webm)(\?|#|$)/i.test(u)) return '';
      /* build219 真封面哪有:卡内唯一img常是抖音logo/favicon,白logo
         AspectFill放大溢出=丑。logo/icon/avatar/favicon一律不当封面,
         没有真封面就回空,原生深色占位+播放钮,不冒充封面。 */
      if (/logo|favicon|\/icon|icon[-_]|avatar|douyin.*\.(png|svg)(\?|#|$)/i.test(u)) return '';
      return u;
    }
    function imgCover219(im) {
      if (!im) return '';
      var cls = (im.className && im.className.baseVal !== undefined) ? im.className.baseVal : (im.className || '');
      if (/logo|icon|avatar|favicon/i.test(cls)) return '';
      var r = im.getBoundingClientRect ? im.getBoundingClientRect() : {width:0,height:0};
      var nw = im.naturalWidth || 0, nh = im.naturalHeight || 0;
      /* 真封面是卡里大图;小方图(logo/头像)拒。尺寸未知时靠URL过滤兜底 */
      if ((r.width && r.width < 72) || (nw && nw < 120)) return '';
      if (r.width && r.height && Math.abs(r.width - r.height) < 4 && r.width < 96) return '';
      var ss = (im.getAttribute('srcset') || im.getAttribute('data-srcset') || '').split(',')[0].trim().split(' ')[0];
      return safeCover210(im.currentSrc || im.src || im.getAttribute('data-src') ||
            im.getAttribute('data-original') || ss || '');
    }
    function coverOf210(node) {
      /* 卡内挑面积最大的合格img(真封面),不拿第一个(常是logo) */
      var ims = node.querySelectorAll ? node.querySelectorAll('img') : [];
      var best = '', bestA = 0;
      for (var ii = 0; ii < ims.length && ii < 20; ii++) {
        var u = imgCover219(ims[ii]); if (!u) continue;
        var r = ims[ii].getBoundingClientRect ? ims[ii].getBoundingClientRect() : {width:0,height:0};
        var a = (r.width || ims[ii].naturalWidth || 1) * (r.height || ims[ii].naturalHeight || 1);
        if (a > bestA) { bestA = a; best = u; }
      }
      if (best) return best;
      var da = safeCover210(node.getAttribute('data-cover') || node.getAttribute('data-poster') ||
             node.getAttribute('data-thumb') || node.getAttribute('poster') || '');
      if (da) return da;
      var vp = node.querySelector ? node.querySelector('video[poster]') : null;
      if (vp) { var pu = safeCover210(vp.getAttribute('poster') || ''); if (pu) return pu; }
      var b = safeCover210(bgUrl210(node)); if (b) return b;
      var all = node.querySelectorAll ? node.querySelectorAll('*') : [];
      for (var q = 0; q < all.length && q < 40; q++) {
        var elq = all[q], rq = elq.getBoundingClientRect ? elq.getBoundingClientRect() : {width:0,height:0};
        if (rq.width && rq.width < 72) continue; /* 小元素背景多为logo */
        b = safeCover210(bgUrl210(elq)); if (b) return b;
      }
      /* build220 接口字段全刮:descendant任意attr名含cover/poster/thumb/
         preview/image且值是http图片URL;picture/source srcset取最大;
         svg image href;祖先3层大背景(logo过滤仍在safeCover210) */
      var deep = node.querySelectorAll ? node.querySelectorAll('*') : [];
      for (var q2 = 0; q2 < deep.length && q2 < 80; q2++) {
        var el2 = deep[q2], at2 = el2.attributes;
        if (at2) for (var ai2 = 0; ai2 < at2.length; ai2++) {
          var an = at2[ai2].name || '', av = at2[ai2].value || '';
          if (/cover|poster|thumb|preview/i.test(an)) { b = safeCover210(av); if (b) return b; }
          var mm = av.match(/https?:\/\/[^\s"'<>]+\.(?:jpe?g|png|webp)(?:\?[^\s"'<>]*)?/i);
          if (mm && /cover|poster|thumb|preview|image|pic/i.test(an + ' ' + av.slice(0, 80))) {
            b = safeCover210(mm[0]); if (b) return b;
          }
        }
        if (/^(SOURCE|IMG)$/.test(el2.tagName || '')) {
          var sset = el2.getAttribute('srcset') || el2.getAttribute('data-srcset') || '';
          var parts = sset.split(','), bestU = '', bestW = 0;
          for (var pi = 0; pi < parts.length; pi++) {
            var seg = parts[pi].trim().split(/\s+/), ww = parseInt(seg[1]) || 0;
            if (seg[0] && ww >= bestW) { bestW = ww; bestU = seg[0]; }
          }
          b = safeCover210(bestU); if (b && bestW >= 120) return b;
        }
        if ((el2.tagName || '') === 'image') {
          b = safeCover210(el2.getAttribute('href') || el2.getAttribute('xlink:href') || '');
          if (b) return b;
        }
      }
      var anc = node.parentElement;
      for (var ad = 0; ad < 3 && anc; ad++) {
        var ra = anc.getBoundingClientRect ? anc.getBoundingClientRect() : {width:0};
        if (ra.width >= 120) { b = safeCover210(bgUrl210(anc)); if (b) return b; }
        anc = anc.parentElement;
      }
      return ''; /* 仍无:调用方addShot220后台截图卡区域作封面 */
    }
    var cards = el.querySelectorAll('a[href*="douyin"],a[href*="iesdouyin"],[class*="video-card"],[class*="video_card"],[data-testid*="video"],[data-video-url],[data-video-src],[data-play-url]');
    for (var c = 0; c < cards.length && out.length < 10; c++) {
      var ce = cards[c];
      if (!mediaOwns340(ce, el, role, strict340)) continue;
      if (ce.querySelector && ce.querySelector('video')) continue; /* 真 video 已收 */
      var curl = cardLink443(ce);
      var stream = !!streamUrl443(curl);
      var catt = { kind: 'video', name: (txt(ce).split('\n')[0] || '抖音视频').slice(0, 60),
             url: stream ? curl : '', cover: coverOf210(ce), blob: !stream, link: curl };
      /* build431 同键/同封面/重叠的卡并进最富版,不再出第二张;
         嵌套卡(a在video-card内)同链接键也只留一张 */
      if (!stream) nudgeVideo443();
      var kept431 = push(catt, ce);
      if (kept431 === catt && !catt.cover)
        addShot220(catt, ce, curl || catt.name);
    }
    /* 封面 img 已收为 image 时去重,不出图卡+视频卡两份;
       build431 归一路径比对(query不同也算同封面),且视频
       之间同封面/同流只留有url版,合并封面链接 */
    for (var u2 = out.length - 1; u2 >= 0; u2--) {
      if (out[u2].kind !== 'image') continue;
      for (var v2 = 0; v2 < out.length; v2++)
        if (out[v2].kind === 'video' && out[v2].cover &&
            normPath431(out[v2].cover) === normPath431(out[u2].url)) {
          out.splice(u2, 1); break;
        }
    }
    for (var w431 = out.length - 1; w431 >= 0; w431--) {
      if (out[w431].kind !== 'video') continue;
      for (var x431 = 0; x431 < w431; x431++) {
        if (out[x431].kind !== 'video') continue;
        var sameCover431 = out[w431].cover && out[x431].cover &&
          normPath431(out[w431].cover) === normPath431(out[x431].cover);
        var sameUrl431 = out[w431].url && out[x431].url &&
          normPath431(out[w431].url) === normPath431(out[x431].url);
        var sameKey431 = videoKey431(out[w431]) &&
          videoKey431(out[w431]) === videoKey431(out[x431]);
        if (!sameCover431 && !sameUrl431 && !sameKey431) continue;
        var keep431 = rich431(out[w431]) > rich431(out[x431])
          ? out[w431] : out[x431];
        var drop431 = keep431 === out[x431] ? out[w431] : out[x431];
        mergeAtt431(keep431, drop431);
        out.splice(out.indexOf(drop431), 1);
        break;
      }
    }
    var files = el.querySelectorAll('a[download], a[href], [class*="file-card"], [data-testid*="file"], [class*="attachment"], [data-url], [data-href]');
    for (var j = 0; j < files.length && out.length < 10; j++) {
      var fe = files[j];
      if (inMenuOverlay(fe) || !mediaOwns340(fe, el, role, strict340)) continue;
      var href = fe.href || fe.getAttribute('data-url') || fe.getAttribute('data-href') || '';
      /* build431 抖音卡链接(mp4直链/分享链)已被视频路收,
         文件路再收一份=file重复卡;卡内元素同理 */
      if (/douyin|iesdouyin/i.test(href)) continue;
      if (fe.closest && fe.closest('[class*="video-card"],[class*="video_card"],[data-testid*="video"]'))
        continue;
      var dl = fe.getAttribute && fe.getAttribute('download');
      var isFile = dl !== null && dl !== undefined ||
        /\.(pdf|docx?|xlsx?|pptx?|zip|rar|7z|txt|md|csv|mp3|wav|m4a|mp4|mov|png|jpe?g|gif|webp)(\?|#|$)/i.test(href) ||
        /file-card|attachment/i.test(fe.className || '');
      if (!isFile) continue;
      var t = dl || txt(fe).split('\n')[0];
      /* data-url/data-href 相对路径宿主下载打不开;blob:/data:
         直链宿主也下不了,标 blob 让宿主走网页层预览不假下载 */
      if (href && !/^(blob|data):/i.test(href)) href = absImg443(href);
      if (t) push({ kind: 'file', name: t.slice(0, 60), url: href,
                    cover: '', blob: /^(blob|data):/i.test(href) }, fe);
    }
    return out;
  }
  function likeState(aiEl) {
    /* build352 [data-testid*="like"]子串命中dislike钮,赞状态
       读到踩钮上;赞候选逐个排除dislike/点踩标记 */
    var like = null;
    var likeCands352 = qAllUnion(CFG.likeSelectors, aiEl);
    for (var li352 = 0; li352 < likeCands352.length; li352++) {
      var lc352 = likeCands352[li352];
      var lsig352 = (elTestId(lc352) + ' ' + elCls(lc352) + ' ' +
        ((lc352.getAttribute && lc352.getAttribute('aria-label')) || ''))
        .toLowerCase();
      if (/dislike|点踩/.test(lsig352)) continue;
      if (visible(lc352)) { like = lc352; break; }
      if (!like) like = lc352;
    }
    if (!like) like = findByText(['点赞'], aiEl);
    var dislike = findBtn(CFG.dislikeSelectors, CFG.dislikeWords, aiEl);
    function on(b) {
      if (!b) return false;
      var c = (b.className || '') + ' ' + (b.getAttribute('aria-pressed') || '');
      return /active|selected|true/.test(c);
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
    for (var i = 0; i < 6 && n; i++) {
      if (matchesAny(n, CFG.groupSelectors)) {
        /* build352 message-block-list类容器也命中group选择器,
           含多轮消息时不是本条blk,退回el防整表串 */
        if (n !== el && containsOtherMsg352(n, el, el, roleOf(el))) return el;
        return n;
      }
      n = n.parentElement;
    }
    n = el.parentElement;
    for (var j = 0; j < 4 && n; j++) {
      /* build352 爬到含别的消息的整列容器就停:旧版把整列当
         blk,思考/来源/附件/赞状态全串旧轮次 */
      if (containsOtherMsg352(n, el, el, roleOf(el))) break;
      if (n !== document.body && n.querySelector &&
          n.querySelector('video, img, a[href*="douyin"], a[href*="iesdouyin"], [class*="video-card"], [data-testid*="video"], [data-video-url]')) return n; /* build210 卡是正文兄弟 */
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
      var uatt = ownAttachments340(el, blk, 'user');
      var uc = collapseRepeat(toMarkdown(el));
      /* 豆包乐观气泡内状态标签(发送中/发送失败/点击重试)与
         附件卡文件名行不是用户原文:留着会污染原生气泡,
         还让发送验真精确比对落空。整条只剩该行且无附件时
         保留(用户真发「发送失败」不丢) */
      var ucLines443 = uc.split('\n').filter(function (ln443) {
        var t443 = ln443.trim();
        if (/^(发送中|正在发送|仍在发送中|发送失败|发送未成功|点击重试|重新发送)$/
              .test(t443)) return false;
        if (uatt.some(function (a443) {
              return a443.name && t443 === a443.name; }))
          return false;
        return true;
      });
      if (ucLines443.join('').trim() || uatt.length)
        uc = ucLines443.join('\n').trim();
      if (!uc && !uatt.length) return null; /* attachment-only turns stay */
      return { el: el, blk: blk, msg: { role: 'user', content: uc, thinking: '', sources: [],
                              attachments: uatt } };
    }
    var ac = contentOf(el);
    /* avatar name row scraped into body (Kimi): leading exact-name line
       is chrome; name-only content drops in scrapeMessages filter */
    if (CFG.name && ac.indexOf(CFG.name + '\n') === 0)
      ac = ac.slice(CFG.name.length + 1).trim();
    var think232 = thinkingOf(blk), att232 = ownAttachments340(el, blk, 'assistant'); /* build232 提速:旧版thinking/attachments每刮重复算2-3遍 */
    if (!ac && !think232 && !att232.length) return null;
    var st = likeState(blk);
    return { el: el, blk: blk, msg: { role: 'assistant', content: ac, thinking: think232,
                            sources: sourcesOf(blk), searchInfo: searchInfoOf(blk),
                            attachments: (function(){ var at=att232;
                              /* build352 代码围栏里的图片语法是示例
                                 不是附件,先剔围栏再提取markdown图 */
                              var acNoCode352 = ac.replace(
                                /```[^\n]*\n[\s\S]*?\n```/g, '');
                              var mm, re=/!\[[^\]]*\]\((https?:[^)\s]+)\)/g;
                              while ((mm=re.exec(acNoCode352)) && at.length<10)
                                if (!at.some(function(x){return (x.url||'').split(/[?#]/)[0]===mm[1].split(/[?#]/)[0];})) /* build232 markdown图与img同路径不同query不重复加卡 */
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
        /* 选项全是可点按钮时按钮文本=正文,不按chrome气泡丢 */
        if (btnTextLen && t.length <= btnTextLen + 4 &&
            !hasOptionLines443(t)) continue;
        if (!tintedBg(el)) continue;
        if (inMenuOverlay(el) && !hasOptionLines443(t)) continue;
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
    /* build352 aiSelectors含共用message_text_content,用户条
       也被算进assistants:发送验证基线/增长判定全错位,还喂出
       复读用户原话的假助手。按roleOf过滤+pruneNested去嵌套
       副本+视觉序(末条=最新) */
    var uf = visualSort(pruneNested(qAllUnion(CFG.userSelectors || [])));
    uf.forEach(function (el) {
      if (!inMenuOverlay(el) && roleOf(el) !== 'assistant')
        users.push(txt(el)); });
    var af = visualSort(pruneNested(qAllUnion(CFG.aiSelectors || [])));
    af.forEach(function (el) {
      if (!inMenuOverlay(el) && roleOf(el) !== 'user')
        assistants.push(txt(el)); });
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

  /* build431 高代码块把新一轮顶出虚拟列表可视窗:刮取只刮到
     同一窗,新回复迟迟不进原生。生成/待回复/force刮取前先把
     消息滚动容器滚到底(只滚容器scrollTop不点任何钮),尾部
     虚拟挂载后350ms补刮一轮。空闲翻历史不抢滚动。 */
  var dbScrollBox431 = null, dbScrollAt431 = 0;
  function dbScrollBottom431() {
    var now = Date.now();
    if (now - dbScrollAt431 < 250) return;
    dbScrollAt431 = now;
    var box = (dbScrollBox431 && document.contains(dbScrollBox431))
      ? dbScrollBox431 : null;
    if (!box) {
      var seeds = [];
      try {
        if (lastEntries.length) seeds.push(lastEntries[lastEntries.length - 1].el);
        var c0 = composer(); if (c0) seeds.push(c0);
      } catch (e) {}
      var bestGap = 40;
      seeds.forEach(function (seed) {
        var n = seed;
        for (var d = 0; d < 14 && n; d++) {
          try {
            if (n.scrollHeight && n.clientHeight) {
              var gap = n.scrollHeight - n.clientHeight;
              var oy = '';
              try { oy = daStyle346(n).overflowY || ''; } catch (e2) {}
              if (gap > bestGap && (oy === 'auto' || oy === 'scroll' ||
                  n === document.scrollingElement)) {
                box = n; bestGap = gap;
              }
            }
          } catch (e3) {}
          n = n.parentElement;
        }
      });
      dbScrollBox431 = box;
    }
    var dist = -1;
    try {
      if (box) {
        dist = box.scrollHeight - box.clientHeight - box.scrollTop;
        if (dist > 24) {
          box.scrollTop = box.scrollHeight;
          try { box.dispatchEvent(new Event('scroll', { bubbles: true })); }
          catch (e4) {}
        }
      } else {
        var de = document.documentElement;
        dist = de.scrollHeight - window.innerHeight - (window.scrollY || 0);
        if (dist > 24) window.scrollTo(0, de.scrollHeight);
      }
    } catch (e5) { return; }
    if (dist > 240)
      daLater346('dbBottom431', function () { scrapeMessages(true); }, 350);
  }
  /* build431 组内多正文节点:一轮回复常拆成正文节点+代码节点
     两个message_text_content兄弟,旧版组路只取q()首个,第二
     节点里的代码整段丢。收组内全部最外层同角色正文节点。 */
  function dbGroupBodies431(g, role, primary, otherEl) {
    if (!primary || primary === g) return primary ? [primary] : [];
    var sels = role === 'user' ? CFG.userSelectors : CFG.aiSelectors;
    var cands = outermost(qAllUnion(sels, g)).filter(function (el) {
      if (el === g) return false;
      if (otherEl && otherEl.contains && otherEl.contains(el)) return false;
      if (inMenuOverlay(el)) return false;
      var r = roleOf(el);
      if (role === 'assistant' && r === 'user') return false;
      if (role === 'user' && r === 'assistant') return false;
      return !!((el.textContent || '').trim() ||
                (el.querySelector && el.querySelector('pre, video, img')));
    });
    /* primary是包住全部正文的wrapper时它本身已含代码节点,
       只取它;否则取最内层正文节点,外层wrapper与内层同收
       会把第一段重复拼一遍 */
    if (cands.some(function (el) {
          return el !== primary && primary.contains && primary.contains(el);
        })) return [primary];
    cands = innermost(cands);
    if (cands.indexOf(primary) < 0) cands.unshift(primary);
    return visualSort(cands);
  }
  function scrapeMessages(force) {
    if (force || isGenerating() || pendingReply352()) dbScrollBottom431();
    var entries = [], diagParts = [];
    var groupBodyCount431 = 0;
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
      if (aiEl && roleOf(aiEl) === 'user') { if (!userEl) userEl = aiEl; aiEl = null; }
      if (userEl && roleOf(userEl) === 'assistant' && !aiEl) { aiEl = userEl; userEl = null; }
      if (userEl && aiEl && userEl === aiEl) aiEl = null;
      if (userEl && aiEl && userEl.contains && userEl.contains(aiEl)) aiEl = null;
      if (userEl && aiEl && aiEl.contains && aiEl.contains(userEl)) userEl = null;
      if (userEl) {
        var uBodies431 = dbGroupBodies431(g, 'user', userEl, aiEl);
        groupBodyCount431 += uBodies431.length;
        var ue = entryOf(userEl, 'user');
        if (!ue) {
          for (var ub = 0; ub < uBodies431.length && !ue; ub++)
            ue = entryOf(uBodies431[ub], 'user');
        }
        if (ue) {
          uBodies431.forEach(function (b431) {
            if (b431 === ue.el) return;
            if (b431.contains && ue.el && b431.contains(ue.el)) return;
            if (ue.el && ue.el.contains && ue.el.contains(b431)) return;
            var part431 = collapseRepeat(toMarkdown(b431));
            if (part431 && ue.msg.content.indexOf(part431.slice(0, 120)) < 0)
              ue.msg.content = ue.msg.content
                ? ue.msg.content + '\n\n' + part431 : part431;
          });
          groupEntries.push(ue);
        }
      }
      if (aiEl) {
        var aBodies431 = dbGroupBodies431(g, 'assistant', aiEl, userEl);
        groupBodyCount431 += aBodies431.length;
        var ae = entryOf(aiEl, 'assistant');
        if (!ae) {
          for (var ab = 0; ab < aBodies431.length && !ae; ab++)
            ae = entryOf(aBodies431[ab], 'assistant');
        }
        if (ae) {
          /* 第二正文节点(常是代码块)拼进同一条,不丢不拆气泡 */
          aBodies431.forEach(function (b431) {
            if (b431 === ae.el) return;
            if (b431.contains && ae.el && b431.contains(ae.el)) return;
            if (ae.el && ae.el.contains && ae.el.contains(b431)) return;
            var part431 = contentOf(b431);
            if (part431 && ae.msg.content.indexOf(part431.slice(0, 120)) < 0)
              ae.msg.content = ae.msg.content
                ? ae.msg.content + '\n\n' + part431 : part431;
          });
          /* 豆包选项常是组容器内正文节点外的可点行:组路只拼
             message_text_content 正文节点时问题在、ABC 选项
             整段丢。组内选项行不在正文/思考里的补到正文末尾;
             用户气泡里的选项行(用户贴的题目)不补 */
          try {
            var missOpts443 = optionLines443(txt(g)).filter(
              function (ln443) {
                return ae.msg.content.indexOf(ln443) < 0 &&
                  (ae.msg.thinking || '').indexOf(ln443) < 0 &&
                  !(userEl && txt(userEl).indexOf(ln443) >= 0);
              });
            if (missOpts443.length >= 2 ||
                (missOpts443.length === 1 &&
                 optionLines443(ae.msg.content).length >= 1))
              ae.msg.content = (ae.msg.content
                ? ae.msg.content + '\n' : '') +
                missOpts443.join('\n');
          } catch (eOpts443) {}
          groupEntries.push(ae);
        }
      }
    });
    /* path 2: standalone blocks, union of block+user+ai selectors, DOM order */
    var blockEls = visualSort(pruneNested(qAllUnion(
      (CFG.blockSelectors || []).concat(CFG.userSelectors || [], CFG.aiSelectors || []))));
    var blockEntries = [];
    /* build431 双路全量计算拖慢流式:组路已齐双角色且块路没有
       明显更多正文节点/文本量时,跳过块路entryOf全量
       (contentOf/thinking/附件/来源/赞状态每条重算一遍)。
       组路缺角色/为空,或块路节点数/文本量明显占优才算块路。 */
    var grPre431 = { u: 0, a: 0 };
    groupEntries.forEach(function (e) {
      if (e.msg.role === 'user') grPre431.u++; else grPre431.a++; });
    var blockText431 = 0, groupText431 = 0;
    blockEls.forEach(function (el) {
      blockText431 += (el.textContent || '').length; });
    groupEls.forEach(function (el) {
      groupText431 += (el.textContent || '').length; });
    var needBlock431 = !groupEntries.length ||
      grPre431.u === 0 || grPre431.a === 0 ||
      blockEls.length > groupBodyCount431 + 3 ||
      (blockText431 > groupText431 * 1.45 &&
       blockText431 - groupText431 > 200);
    if (needBlock431) {
      blockEls.forEach(function (el) {
        var role = roleOf(el) || 'assistant';
        var e = entryOf(el, role);
        if (e) blockEntries.push(e);
      });
    } else diagParts.push('块路跳过431');
    function roles(list) {
      var u = 0, a = 0;
      list.forEach(function (e) { if (e.msg.role === 'user') u++; else a++; });
      return { u: u, a: a };
    }
    var gr = roles(groupEntries), br = roles(blockEntries);
    /* build352 路径选择:旧版只比用户数/总条数,块路多刮一条
       重复用户却漏助手时整条回复被丢;组路只取首个正文节点
       截断时条数相同也选截断路。按双角色齐>min(用户,助手)>
       内容量(>1.25倍才压条数)>条数打分,平局留组路(合并气泡) */
    function pathScore352(list, r) {
      var len = 0;
      list.forEach(function (e) {
        len += (e.msg.content || '').length +
               (e.msg.thinking || '').length +
               (e.msg.attachments || []).length * 200; });
      return { both: (r.u > 0 && r.a > 0) ? 1 : 0,
               min: Math.min(r.u, r.a), len: len, n: list.length };
    }
    var gs352 = pathScore352(groupEntries, gr);
    var bs352 = pathScore352(blockEntries, br);
    var pickBlock352 = false;
    if (bs352.both !== gs352.both) pickBlock352 = bs352.both > gs352.both;
    else if (bs352.min !== gs352.min) pickBlock352 = bs352.min > gs352.min;
    else if (bs352.len > gs352.len * 1.25) pickBlock352 = true;
    else if (gs352.len > bs352.len * 1.25) pickBlock352 = false;
    else if (bs352.n !== gs352.n && bs352.len >= gs352.len * 0.9)
      pickBlock352 = bs352.n > gs352.n;
    entries = pickBlock352 ? blockEntries : groupEntries;
    diagParts.push('组' + groupEls.length + '(U' + gr.u + '/A' + gr.a + ')');
    diagParts.push('块' + blockEls.length + '(U' + br.u + '/A' + br.a + ')');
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
    if (er.u === 0 || er.a === 0) {
      structural = structuralBubbles();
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
    /* hidden desktop copies (Doubao keeps one) would double every turn.
       build352 正文节点零高/隐藏但组容器可见且有内容时保留:
       旧版整条丢且结构兜底已过,回复凭空消失;隐藏副本的
       blk同样隐藏,不会因此复活 */
    if (CFG.visibleOnly)
      entries = entries.filter(function (e) {
        if (visible(e.el)) return true;
        return !!(e.blk && e.blk !== e.el && visible(e.blk) &&
          ((e.msg.content || '').trim() ||
           (e.msg.thinking || '').trim() ||
           (e.msg.attachments || []).length));
      });
    /* action-row chrome scraped as a message (Kimi 分享 bubble): a turn
       whose whole content is one action word is not a message.
       build352 带附件/思考的条不因正文是chrome词整条丢
       (生图回复正文只刮到「分享」+图时旧版图一起没) */
    entries = entries.filter(function (e) {
      var c = (e.msg.content || '').trim();
      /* 含ABC选项行的回复不因祖先 menu/listbox 语义整条丢 */
      if (e.el && inMenuOverlay(e.el) && !hasOptionLines443(c))
        return false;
      var hasPayload352 = (e.msg.attachments || []).length ||
                          (e.msg.thinking || '').trim();
      if (!hasPayload352 && e.msg.role !== 'user' &&
          (isActionOnly(c) || isMenuChromeCombo(c, true))) return false;
      if (!hasPayload352 && e.msg.role === 'user' &&
          isMenuChromeCombo(c, false))
        return false;
      if (!hasPayload352 && CFG.name && c === CFG.name) return false;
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
        /* build232 图片重复气泡:空正文条附件数<=上一条且kind全含于
           上一条=同一回复的隐藏/占位副本(占位url不稳定,精确key对不上),
           丢空条,不再整组卡重复显示一遍。
           build352 同kind新附件(第二张生成图url不同)不是副本:
           只丢身份不明(无url/link)或与上一条同名/同路径的空条 */
        var pa = prev.msg.attachments || [], ea = e.msg.attachments || [];
        if (pa.length && ea.length <= pa.length &&
            ea.every(function (x) {
              return pa.some(function (y) {
                if (y.kind !== x.kind) return false;
                var xk = x.link || x.url || '', yk = y.link || y.url || '';
                if (!xk || !yk) return true; /* 占位副本身份不明 */
                if (xk.split(/[?#]/)[0] === yk.split(/[?#]/)[0]) return true;
                return !!x.name && x.name === y.name && x.name !== '图片' &&
                       x.name !== '视频';
              });
            }))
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
      /* build352 单个>=12位公共CDN路径token(桶名/日期)会把
         新生成图误判旧图丢掉;要么共享长hash token(>=18),
         要么至少共享两个token */
      var shared352 = a.filter(function (t) { return b.indexOf(t) >= 0; });
      return shared352.length >= 2 ||
             shared352.some(function (t) { return t.length >= 18; });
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
      if (prev && prev.msg.role === 'assistant' && e.msg.role === 'assistant' &&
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
    lastEntries = entries;
    var messages = entries.map(function (e, i) {
      e.msg.messageId = (e.msg.role === 'user' ? 'u_' : 'a_') + i;
      return e.msg;
    });
    var dbCtx443 = dbDoneEscape443(messages); /* build443 锁存逃逸先于增长推断 */
    noteGrowth333(messages); /* build333 正文增长推断生成态 */
    var gen = isGenerating();
    dbDoneFrame443(dbCtx443, gen); /* build443 定稿帧置锁存 */
    if (gen) wasGenerating = true; /* build352 刮取路也记生成态,
       看门狗收尾才有终局补刮(schedule没跑时旧版漏) */
    if (gen || pendingReply352()) armGenPoll333();
    /* build333 生成中看门狗轮询,不只靠变异;352 待回复同 */
    var card447 = null;
    try { card447 = dbNativeCard447(); } catch (e447) {}
    if (card447) {
      var cardTxt447 = dbCardText447(card447);
      var lastM447 = messages[messages.length - 1];
      if (!lastM447 || (lastM447.content || '').indexOf(cardTxt447) < 0)
        messages.push({ role: 'assistant', content: cardTxt447,
          messageId: 'a_card447' });
      gen = false; /* 卡片待选=回复已到,不是生成中/无回复 */
    }
    messages = daMergeVirtual460(messages, location.pathname);
    messages.forEach(function (m460, i460) {
      m460.messageId = (m460.role === 'user' ? 'u_' : 'a_') + i460;
    });
    daNormAtts460(messages);
    var payload = { list: messages, conversationId: location.pathname, generating: gen,
                    cloud: checkCloud() };
    /* build232 提速:旧版JSON.stringify整表(含封面dataURL)再逐字hash,
       长对话每刮一遍大字符串。改廉价签名:角色+正文/思考长度+尾段hash+
       附件url/cover长度,流式增长必变;终局force刮取不靠签名。 */
    /* build352 签名补全:旧版只比长度+头尾,附件url同长换图/
       来源/点赞/searchInfo变化、切会话同表全被哈希门吞掉;
       正文改采样哈希(<=4096采样点)中段同长替换也变 */
    function sampleHash352(s) {
      s = String(s || '');
      if (s.length <= 4096) return hash(s);
      var step352 = Math.floor(s.length / 4096), out352 = '';
      for (var si352 = 0; si352 < s.length; si352 += step352)
        out352 += s.charAt(si352);
      return hash(out352) + ':' + s.length;
    }
    var h = (gen ? 'g' : '-') + location.pathname + ':' + messages.length;
    for (var hi = 0; hi < messages.length; hi++) { var hm = messages[hi];
      h += '|' + hm.role[0] + sampleHash352(hm.content) + ':' +
           sampleHash352(hm.thinking) + ':' +
           (hm.searchInfo || '') + (hm.liked ? 'L' : '') +
           (hm.disliked ? 'D' : '') +
           ':' + (hm.sources || []).length + ':' +
           hash((hm.sources || []).map(function (s352) {
             return (s352.url || '') + (s352.title || ''); }).join(','));
      var ha = hm.attachments || [];
      for (var hj = 0; hj < ha.length; hj++)
        h += ',' + (ha[hj].kind || '') + ':' +
             hash(String(ha[hj].url || '').slice(0, 512)) + '/' +
             (ha[hj].url || '').length + '/' +
             hash(String(ha[hj].link || '').slice(0, 256)) + '/' +
             hash(String(ha[hj].cover || '').slice(0, 128)) + '/' +
             (ha[hj].cover || '').length + '/' +
             (ha[hj].name || '') + (ha[hj].blob ? 'b' : '');
    }
    if (force || h !== lastMsgHash) { lastMsgHash = h; post('messages', payload); }
    /* build232 提速:诊断串每刮都composer()全扫+loginBlocked()读body
       innerText(整页文本),流式期纯浪费。2秒内复用上次诊断尾巴。 */
    var nowDiag = Date.now();
    if (!scrapeMessages._diagTail || nowDiag - (scrapeMessages._diagAt || 0) > 2000) {
      scrapeMessages._diagAt = nowDiag;
      scrapeMessages._diagTail = ' · 输入框' + (composer() ? '有' : '无') +
        ' · 登录拦截' + (loginBlocked() ? '有' : '无') + ' · ' + location.pathname;
    }
    var diag = CFG.name + ' 刮取 ' + diagParts.join(' · ') +
      ' · 消息' + messages.length + scrapeMessages._diagTail;
    if (diag !== lastDiag) { lastDiag = diag; post('diagnostic', diag); }
    return { count: messages.length, diag: diag };
  }

  /* build431 豆包未登录判定:游客页也有输入框,旧版有composer
     即判已登录。豆包游客形态=顶栏可见「登录」钮且无头像/
     账号入口;已登录顶栏是头像。登录弹窗(手机号+验证码)
     在场同样未登录。会话标题叫「登录」不算(排除会话项)。 */
  function dbGuestLogin431() {
    try {
      var els = document.querySelectorAll(
        'button, [role="button"], a, div, span');
      var loginBtn = null, phoneModal = false;
      for (var i = 0; i < els.length; i++) {
        var el = els[i];
        /* 先按textContent长度预筛,不对全页div/span量rect/style */
        var t = (el.textContent || '').replace(/\s+/g, '');
        if (t !== '登录' && t !== '登录/注册' && t !== '立即登录') continue;
        if (!visible(el)) continue;
        if (el.closest && el.closest(
            'a[href*="/chat/"], [class*="conversation-item"], [class*="conv-item"]'))
          continue;
        if ((t === '登录' || t === '登录/注册' || t === '立即登录') &&
            el.children.length <= 2) {
          var r = el.getBoundingClientRect();
          var inDialog = el.closest &&
            el.closest('[role="dialog"], [class*="modal"], [class*="login"]');
          if (r.top < 160 || inDialog) { loginBtn = el; break; }
        }
      }
      var tels = document.querySelectorAll(
        'input[type="tel"], input[placeholder*="手机号"]');
      for (var j = 0; j < tels.length; j++) {
        if (!visible(tels[j])) continue;
        var box = tels[j].closest &&
          tels[j].closest('[role="dialog"], [class*="modal"], [class*="login"]');
        var scopeText = box ? txt(box) : '';
        if (/验证码|短信|登录/.test(scopeText)) phoneModal = true;
      }
      if (phoneModal) return true;
      if (!loginBtn) return false;
      if (dbAccountEvidence443()) return false; /* 账号入口在场 */
      return true;
    } catch (e) { return false; }
  }
  /* build431 验证码浮层:旧版loginBlocked要求无输入框,验证码
     盖在聊天页上(composer还在)永不报。只认浮层形态
     (dialog/modal/captcha类/验证iframe)且不在消息正文里,
     正文聊到「验证码」不误报。 */
  function dbCaptchaOverlay431() {
    try {
      var els = document.querySelectorAll(
        'iframe[src*="captcha"], iframe[src*="verify"], [class*="captcha"], ' +
        '[class*="verify"], [role="dialog"], [class*="modal"]');
      for (var i = 0; i < els.length; i++) {
        var el = els[i];
        if (!visible(el)) continue;
        var r = el.getBoundingClientRect();
        if (r.width < 80 || r.height < 40) continue;
        if (el.closest && el.closest(
            '[data-testid*="message-block"], [class*="message-block"], [class*="message-item"]'))
          continue;
        var sig = String(el.className || '') + ' ' +
          (el.getAttribute && (el.getAttribute('src') || ''));
        var t = txt(el);
        if (/captcha/i.test(sig) ||
            /验证码|人机验证|滑动验证|请完成验证|安全验证/.test(t))
          return true;
      }
    } catch (e) {}
    return false;
  }
  function loginBlocked() {
    if (dbCaptchaOverlay431()) {
      window.__daBlockHint422 = '网页版出现验证码，请展开网页版手动完成';
      return true;
    }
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
  /* build443 豆包已登录强证据:只认账号语义入口(user-avatar/
     个人中心/退出登录/账号aria),不认泛avatar图(助手头像
     会把游客掩盖成已登录);消息/会话区内不算 */
  function dbAccountEvidence443() {
    try {
      var els = document.querySelectorAll(
        '[class*="user-avatar"], [class*="profile-avatar"], ' +
        '[class*="account-avatar"], [data-testid*="user-avatar"], ' +
        '[data-testid*="profile"], [data-testid*="account"], ' +
        '[aria-label*="个人中心"], [aria-label*="退出登录"], ' +
        '[aria-label*="账号"], [aria-label*="账户"], ' +
        '[aria-label*="头像"]'); /* build460 账号入口形态补齐 */
      for (var i = 0; i < els.length; i++) {
        if (!visible(els[i])) continue;
        if (els[i].closest &&
            els[i].closest('a[href*="/chat/"], ' +
              '[class*="conversation-item"], [class*="message"]'))
          continue;
        var r = els[i].getBoundingClientRect();
        if (r.width <= 120 && r.height <= 120) return els[i];
      }
      var btns = document.querySelectorAll('button, [role="button"], a');
      for (var j = 0; j < btns.length; j++) {
        var t = (btns[j].textContent || '').replace(/\s+/g, '');
        if ((t === '退出登录' || t === '个人中心') && visible(btns[j]))
          return btns[j];
      }
    } catch (e) {}
    return null;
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
    var loginBtn = null; /* build352 懒查:有输入框时不全页扫登录钮 */
    var onLoginPage = /login|sign-in|signin|auth/.test(location.pathname);
    /* build289 登录证据:输入框一时认不到时,可见发送/停止钮或
       已渲染消息气泡同样是已进对话实证,不许残留登录字样把
       已登录打回needLogin并连刮取一起拦掉(schedule见0即return) */
    var chatEv289 = hasComposer;
    if (!chatEv289 && !pwd) {
      try { chatEv289 = !!(qVisible(CFG.sendSelectors) ||
                           stopButton()); } catch (e289b) {}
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
    if (!hasComposer && !chatEv289 && !pwd && !onLoginPage)
      loginBtn = findByText(CFG.loginWords);
    var guest431 = dbGuestLogin431();
    var acct443 = dbAccountEvidence443();
    /* build460 登录完成粘性:真机已登录后账号入口认不到
       (acct=0),guest由1变0却恒unknown,宿主一直显「上次
       已知未登录,确认中」。游客形态(顶栏登录钮/手机号
       弹窗)出现过、随后消失且可见输入框在场无密码框=
       登录已完成(关弹窗未登录时顶栏登录钮仍在,guest
       不会变0),粘性判已登录;游客形态再现即清粘性。
       从未见游客形态不靠此路,仍只认账号入口强证据。 */
    if (guest431) {
      window.__daGuestSeen460 = 1;
      window.__daLoginSticky460 = 0;
    } else if (window.__daGuestSeen460 && hasComposer &&
               !pwd && !onLoginPage) {
      window.__daLoginSticky460 = 1;
    }
    if (pwd || onLoginPage) window.__daLoginSticky460 = 0;
    /* build443 游客误判收紧:豆包游客也有输入框,弱证据「有
       输入框+没找到登录钮」不得判已登录(登录钮可能藏侧栏
       未渲染)。已登录只认账号入口强证据;游客形态/密码/
       登录页=未登录;其余unknown(-1)配合宿主上次已知,
       不反复提示、不拦刮取(needLogin仍只在翻转时post) */
    var state286 = guest431 ? 0
      : ((acct443 || window.__daLoginSticky460) &&
         !pwd && !onLoginPage) ? 1
      : ((pwd || (onLoginPage && !hasComposer) ||
          (!hasComposer && !chatEv289 && loginBtn)) ? 0 : -1);
    /* 降噪:diag/needLogin/loggedIn只在登录态翻转时post,
       不再loggedIn每3秒/needLogin每8秒重发刷原生日志 */
    var flipped286 = window.__daLoginState286 !== state286;
    if (flipped286) {
      window.__daLoginState286 = state286;
      post('diagnostic', 'build286 登录态判定 ' + CFG.name + ' state=' + state286 +
        ' composer=' + (hasComposer ? 1 : 0) + ' ev289=' + (chatEv289 ? 1 : 0) + ' pwd=' + (pwd ? 1 : 0) +
        ' loginBtn=' + (loginBtn ? 1 : 0) + ' guest431=' + (guest431 ? 1 : 0) +
        ' acct=' + (acct443 ? 1 : 0) +
        ' sticky460=' + (window.__daLoginSticky460 ? 1 : 0) +
        ' path=' + location.pathname);
    }
    if (state286 === 0) {
      daEnsureLoginPoll347(); /*347 未登录恢复轮询*/
      if (flipped286) post('needLogin', {});
      return true;
    }
    if (state286 === 1) { daStopLoginPoll347();
      if (flipped286) { post('loggedIn', {});
        /* build352 登录翻转后主动补刮:登录完成时页面可能无
           变异,旧版只报loggedIn不刮,历史/回复等下一次变异 */
        setTimeout(function () {
          try { scrapeMessages(true); scrapeConversations(true); }
          catch (e352) {}
        }, 300);
      } } /*347 登录后清理轮询*/
    if (state286 === -1) daEnsureLoginPoll347(); /* unknown继续轮询等强证据 */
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
    ['thinking', 'webSearch', 'work'].forEach(function (name) {
      var words = (CFG.toggles || {})[name] || [];
      if (!words.length) return;
      var el = findToggle(words);
      if (el) post('toggleState', { name: name, on: toggleOn(el), found: true });
      else post('toggleState', { name: name, on: false, found: false });
    });
  }

  function schedule() {
    /* build232 豆包回复慢根因:旧版debounce每来mutation就clearTimeout
       重置250ms,流式输出mutation不断,刮取被饿到900ms才放行一轮,
       回复一截一截慢显。改80ms尾随节流:已排队不重置,到点刮最新
       DOM,流式期约80ms一轮跟上网页。生成中只刮消息,不刮会话/侧栏/
       登录/cloud全扫(那些每轮全DOM扫描拖慢刮取本身)。 */
    if (timer) return; /*347 schedule合并节流:50ms尾随不重置防饿死*/
    if (window.__daSched347 && Date.now() - window.__daSched347 < 50) return; /*347 重注入双闭包合并*/
    window.__daSched347 = Date.now(); /*347*/
    scheduleSince = Date.now();
    timer = setTimeout(function () {
      timer = null; scheduleSince = 0; window.__daSched347 = null; /*347*/
      try {
        var gen0 = isGenerating();
        if (!gen0) { checkCloud(); if (checkLogin()) return; }
        scrapeMessages(false);
        if (!gen0) {
          /* build333 空闲期会话/侧栏全扫节流 800ms:旧版每变异 tick
             都扫 93 会话元素+35 侧栏,空闲变异(头像/视频)也拖刮取;
             点侧栏/切对话走 force 刮取,不受节流影响 */
          var now333 = Date.now();
          if (now333 - (schedule._sideAt333 || 0) > 800) {
            schedule._sideAt333 = now333;
            try { scrapeConversations(false); } catch (e351) { post('diagnostic','build351 历史刮取异常 '+(e351&&e351.message)); }
            try { scrapeSideItems(false); } catch (e351) {} /* build351 左卡不因单路异常空白 */
          }
        }
        var gen = isGenerating();
        if (gen) armGenPoll333();
        if (wasGenerating && !gen) {
          /* generation ended: final full scrape (forced, twice) so long
             replies/code blocks are not left at a truncated streaming frame */
          daLater346('final250', function () { scrapeMessages(true); }, 250); /* build232 终局补刮900/2400->250/900,回复收尾不等 */
          daLater346('final900', function () { scrapeMessages(true); }, 900);
        }
        wasGenerating = gen;
      } catch (e333) {
        /* build333 刮取抛错不死链:报诊断,生成中靠看门狗继续轮询 */
        post('diagnostic', 'build333 schedule 刮取异常 ' +
             (e333 && e333.message));
        if (wasGenerating || isGenerating()) armGenPoll333();
      }
    }, 50); /* build245 逐字慢显:流式刮取80->50ms */
  }
  function startObserver() {
    if (!document.body) return;
    if ((observer || window.__daObserver347) && window.__daObsBody346 === document.body) { daEnsureLoginPoll347(); return; } /*347 Observer单例守卫*/
    if (observer) { try { observer.disconnect(); } catch (e346) {} observer = null; }
    if (window.__daObserver347) { try { window.__daObserver347.disconnect(); } catch (e347) {} window.__daObserver347 = null; } /*347*/
    window.__daObsBody346 = document.body;
    observer = new MutationObserver(schedule);
    window.__daObserver347 = observer; /*347*/
    /* build352 属性变异补齐:生图img先插占位后换src、视频换
       poster、隐藏副本翻hidden都只有属性变化,旧版不观察
       attributes,附件-only回复要等无关变异才刮到。只盯
       src/href/poster/data-src/hidden/aria-hidden,不盯class/
       style防动画类名洪水(schedule 50ms合并兜底) */
    observer.observe(document.body, { childList: true, subtree: true,
      characterData: true, attributes: true,
      attributeFilter: ['src', 'href', 'poster', 'data-src',
                        'hidden', 'aria-hidden'] });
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
    /* build286 登录态5秒复查:登录完成/输入框迟到时页面可能无变异,
       只靠MutationObserver永远等不到下一次判定 */
    daEnsureLoginPoll347(); /*347 登录轮询单例,登录后清理*/
    /* build352 低频看门狗:SPA换body后observer挂在旧body上
       永不再触发;待回复时变异链断也靠它补刮。4s一查,
       无事不刮,不与流式刮取抢 */
    if (!window.__daWatch352) {
      window.__daWatch352 = setInterval(function () {
        try {
          if (document.body &&
              window.__daObsBody346 !== document.body) {
            startObserver();
            scrapeMessages(true); scrapeConversations(true);
          } else if (pendingReply352() || isGenerating()) {
            scrapeMessages(false);
          }
        } catch (e352) {}
      }, 4000);
    }
  }

  function clickConv(id) {
    var links = document.querySelectorAll('a[href]');
    for (var i = 0; i < links.length; i++) {
      /* build333 id 已归一化,href 原文(绝对/query)归一化后比对 */
      if (convHrefNorm(links[i].getAttribute('href') || '') === id) { links[i].click(); return true; }
    }
    /* build352 与scrapeConversations同口径并集行选择器 */
    var rowEls352 = qAllUnion((CFG.convSelectors || []).filter(
      function (s352) { return s352.indexOf('a[href') !== 0; }));
    if (!rowEls352.length) rowEls352 = qAll(CFG.convSelectors).els;
    var found = { els: rowEls352 };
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
  /* 豆包发送在途登记:daSendOnce 只有 3s 窗,发送轮询可达
     8-20s(pending 气泡),同 turnId 重复命令(宿主重试/队列
     重派)3s 后会当新发送并行填字+Enter 双发;3s 内重复
     又直接报 already-sent ok,首发还没验真就是假成功。
     在途期间重复命令只吸收不回执,终态由首发统一报;
     终态释放登记,失败同时释放幂等键供真重试。 */
  function dbFlight443(key, on) {
    var m = window.__daSendFlight443 ||
      (window.__daSendFlight443 = new Map());
    /* 90s TTL:发送链异常抛错没走到终态释放时登记不永久
       泄漏,同 turn 重试不会被无限吸收无回执(正常发送
       全链 <60s) */
    if (m.has(key) && Date.now() - m.get(key) > 90000)
      m.delete(key);
    if (on === undefined) return m.has(key);
    if (on) m.set(key, Date.now()); else m.delete(key);
    return m.has(key);
  }
  /* 豆包游客/验证码发送前拦截:游客页也有输入框,填字+Enter
     只会弹登录窗再报笼统失败;发送前先判,明示未登录/验证码 */
  function dbSendBlocked443() {
    try {
      if (dbCaptchaOverlay431()) {
        checkLoginBlocked();
        return '网页版出现验证码，请展开网页版手动完成后再发送';
      }
      if (dbGuestLogin431()) {
        checkLogin();
        return '豆包网页版未登录（游客态），请先登录再发送';
      }
    } catch (e) {}
    return '';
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
          if (rank < bestRank) { bestRank = rank; best = el; bestWord = word; }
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
    /* build352 全局findByText会命中同名会话标题/侧栏项
       (深度思考/对话),点错切会话。先输入栏容器、再菜单浮层,
       全局兜底排除侧栏/导航/会话行 */
    function bad352(el) {
      return !!(el && el.closest && el.closest(
        'aside, nav, [class*="sidebar"], [class*="side-bar"], ' +
        '[class*="conversation-item"], [class*="conv-item"]'));
    }
    var roots352 = [];
    try {
      var box352 = composerContainer(composer());
      if (box352) roots352.push(box352);
    } catch (e352) {}
    try {
      var menus352 = document.querySelectorAll(
        '[role="menu"], [role="dialog"], [class*="popover"], ' +
        '[class*="dropdown"], [class*="menu-panel"]');
      for (var mi352 = 0; mi352 < menus352.length; mi352++)
        if (visible(menus352[mi352])) roots352.push(menus352[mi352]);
    } catch (e352b) {}
    for (var ri352 = 0; ri352 < roots352.length; ri352++) {
      var rb352 = findByText(words, roots352[ri352]);
      if (rb352 && !bad352(rb352)) return rb352;
    }
    var b = findByText(words);
    if (b && !bad352(b)) return b;
    var els = document.querySelectorAll('div, span, button, [role="button"]');
    var best = null, bestArea = 1e18;
    for (var i = 0; i < els.length && i < 6000; i++) {
      var el = els[i];
      if (!visible(el) || bad352(el)) continue;
      if ((el.textContent || '').length > 40) continue;
      var t = txt(el);
      var hit = false;
      for (var j = 0; j < words.length; j++)
        if (t === words[j] || t.indexOf(words[j]) === 0 && t.length <= words[j].length + 4) hit = true;
      if (!hit) continue;
      var r = el.getBoundingClientRect();
      var area = r.width * r.height;
      if (area > 0 && area < bestArea) { bestArea = area; best = el; }
    }
    if (best && best.closest) {
      var click = best.closest('button, [role="button"]');
      if (click) return click;
    }
    return best;
  }
  function toggleOn(el) {
    if (!el) return false;
    /* build352 状态常在祖先switch钮/data-state上,只看标签
       本体+蓝字猜测会误报已开/已关 */
    var host352 = (el.closest && el.closest(
      'button, [role="switch"], [role="menuitemcheckbox"], ' +
      '[aria-pressed], [aria-checked]')) || el;
    var aria = (host352.getAttribute && (host352.getAttribute('aria-pressed') ||
      host352.getAttribute('aria-checked'))) || '';
    if (aria === 'true') return true;
    if (aria === 'false') return false;
    var ds352 = (host352.getAttribute && host352.getAttribute('data-state')) || '';
    if (/^(on|checked|active|true)$/i.test(ds352)) return true;
    if (/^(off|unchecked|inactive|false)$/i.test(ds352)) return false;
    el = host352;
    var cls = ' ' + ((el.className && el.className.baseVal !== undefined ? el.className.baseVal : el.className) || '') + ' ';
    if (/[\s_-](active|selected|is-on|on)[\s_-]/i.test(cls)) return true;
    try {
      var st = daStyle346(el);
      var bg = (st.backgroundColor || '').match(/rgba?\((\d+),\s*(\d+),\s*(\d+)/);
      if (bg && +bg[3] > +bg[1] + 18 && +bg[3] >= +bg[2]) return true; /* blue tint = on */
      var fg = (st.color || '').match(/rgba?\((\d+),\s*(\d+),\s*(\d+)/);
      if (fg && +fg[3] > 120 && +fg[3] > +fg[1] + 40) return true; /* blue label = on */
    } catch (e) {}
    return false;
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
  var DA460 = { pid: 'doubao', name: '豆包', home: 'https://www.doubao.com/chat/',
    workLabel: '工作模式', video: 1, audio: 1,
    convSel: 'a[href*="/chat/"], [class*="conversation-item"], [class*="chat-item"]',
    isHome: function (p, q) { return p==='/'||p==='/chat'||p==='/chat/'; } };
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
          var playDone460 = false;
          var playFinish460 = function (url, link, reason) {
            if (playDone460) return; playDone460 = true;
            post('videoStream', { url: url || '', link: link || '',
              poster: args.cover || '', reason: reason || '' });
          };
          try {
          /* 点开补抓:按条目/分享链/封面/标题定位豆包页内视频或卡,
             点开后轮询真流;blob 转 data 回传应用内播,不丢弃 */
          var entry = lastEntries[args.index];
          var blk = entry ? blockAncestor(entry.el) : null;
          var wantCover = String(args.cover || '').split(/[?#]/)[0];
          var wantName = String(args.name || '').replace(/\s+/g, '');
          var wantId = (String(args.link || '')
            .match(/\/(?:share\/)?video\/(\d{6,})/) || [])[1] || '';
          function coverHit(node) {
            if (!wantCover || !node || !node.querySelectorAll) return false;
            if (node.poster &&
                String(node.poster).split(/[?#]/)[0] === wantCover)
              return true;
            var ims = node.querySelectorAll('img');
            for (var i = 0; i < ims.length; i++) {
              var iu = ims[i].currentSrc || ims[i].src || '';
              if (iu && iu.split(/[?#]/)[0] === wantCover) return true;
            }
            return false;
          }
          function nameHit(node) {
            /* 通用名三卡全同,绝不作身份(448 日志 data-link 全空、
               name 全「抖音视频」,旧版靠它恒命中第一卡) */
            if (!wantName || wantName.length < 4 || !node ||
                /^(视频|抖音视频)$/.test(wantName)) return false;
            return txt(node).replace(/\s+/g, '').indexOf(
              wantName.slice(0, 24)) >= 0;
          }
          function coverNear448(node) {
            if (coverHit(node)) return true;
            var par = node && node.parentElement;
            if (!par || !coverHit(par)) return false;
            /* 只认单卡父层:爬到含三卡的容器会人人命中封面 */
            var sib = par.querySelectorAll(
              'video,[class*="video-card"],[class*="video_card"]');
            return sib.length <= 1;
          }
          function score448(node, isVid) {
            var sc = 0;
            if (coverNear448(node)) sc += 100;
            var cl = '';
            try { cl = cardLink443(node) || ''; } catch (e) {}
            if (args.link && cl === args.link) sc += 90;
            if (wantId && cl.indexOf(wantId) >= 0) sc += 90;
            if (nameHit(node) || nameHit(node.parentElement)) sc += 10;
            if (isVid && streamUrl443(videoElUrl443(node))) sc += 1;
            return sc;
          }
          var vid = null, card = null, bestScore448 = 0;
          function pick448(root) {
            if (!root || !root.querySelectorAll) return;
            var vs = root.querySelectorAll('video');
            for (var i = 0; i < vs.length; i++) {
              var sc1 = score448(vs[i], true);
              if (sc1 > bestScore448) {
                bestScore448 = sc1; vid = vs[i]; card = null;
              }
            }
            var cs = root.querySelectorAll(
              'a[href*="douyin"],a[href*="iesdouyin"],[class*="video-card"],[class*="video_card"],[data-testid*="video"],[data-video-url],[data-video-src],[data-play-url]');
            for (var j = 0; j < cs.length; j++) {
              if (cs[j].querySelector && cs[j].querySelector('video') &&
                  coverNear448(cs[j])) continue; /* 内含真 video 已按 video 计 */
              var sc2 = score448(cs[j], false);
              if (sc2 > bestScore448) {
                bestScore448 = sc2; card = cs[j]; vid = null;
              }
            }
          }
          pick448(blk);
          if (!bestScore448) pick448(document);
          if (!bestScore448 && !wantCover && !args.link && !wantId &&
              blk) {
            /* 无任何身份且块内只有一个候选才兜底;多卡不猜第一张 */
            var onlyV = blk.querySelectorAll('video');
            var onlyC = blk.querySelectorAll(
              '[class*="video-card"],[class*="video_card"],[data-testid*="video"]');
            if (onlyV.length === 1 && !onlyC.length) vid = onlyV[0];
            else if (onlyC.length === 1 && !onlyV.length) card = onlyC[0];
          }
          var target = vid || card;
          post('diag', 'build448 doubao playMsg score=' + bestScore448 +
            ' vid=' + (vid ? 1 : 0) + ' card=' + (card ? 1 : 0) +
            ' coverLen=' + wantCover.length);
          var resBase448 = {};
          try {
            var rs0 = performance.getEntriesByType('resource');
            for (var r0 = 0; r0 < rs0.length; r0++)
              resBase448[rs0[r0].name] = 1;
          } catch (e) {}
          if (target && target.scrollIntoView)
            target.scrollIntoView({ block: 'center' });
          if (vid && vid.play) {
            var pr = vid.play(); if (pr && pr.catch) pr.catch(function () {});
          } else if (card) clickEl(card);
          var done443 = false;
          function finish443(url, link, reason) {
            if (done443) return; done443 = true;
            post('videoStream', { url: url || '',
              poster: (vid && vid.poster) || args.cover || '',
              link: link || args.link || '', reason: reason || '' });
          }
          function blobToData443(blobUrl) {
            try {
              fetch(blobUrl).then(function (r) { return r.blob(); })
                .then(function (b) {
                  if (!b || b.size > 12582912) {
                    finish443('', args.link || '',
                      '视频是页面内流且体积过大，没法转出播放');
                    return;
                  }
                  var fr = new FileReader();
                  fr.onload = function () {
                    var d = String(fr.result || '');
                    if (/^data:(video|application\/octet-stream)/i.test(d))
                      finish443(d.replace(/^data:application\/octet-stream/i,
                                          'data:video/mp4'),
                                args.link || '', '');
                    else finish443('', args.link || '',
                                   '视频转换失败');
                  };
                  fr.onerror = function () {
                    finish443('', args.link || '', '视频转换失败');
                  };
                  fr.readAsDataURL(b);
                }).catch(function () {
                  finish443('', args.link || '',
                            '视频是页面内流，转换被页面拒绝');
                });
            } catch (e) {
              finish443('', args.link || '', '视频转换失败');
            }
          }
          (function poll443(n) {
            if (done443) return;
            var vids = [];
            if (vid) vids.push(vid);
            var all = document.querySelectorAll('video');
            for (var i = 0; i < all.length; i++)
              if (all[i] !== vid &&
                  (coverNear448(all[i]) ||
                   nameHit(all[i].parentElement)))
                vids.push(all[i]);
            for (var j = 0; j < vids.length; j++) {
              var su = streamUrl443(videoElUrl443(vids[j]));
              if (su) { finish443(su, args.link || '', ''); return; }
            }
            if (card) {
              var cl2 = cardLink443(card);
              if (streamUrl443(cl2)) { finish443(cl2, cl2, ''); return; }
            }
            try {
              var rs = performance.getEntriesByType('resource');
              for (var k = rs.length - 1; k >= 0; k--) {
                var ru = streamUrl443(rs[k].name || '');
                /* 只认点开后新出现的流:旧资源含第一卡已加载流,
                   全量扫恒回第一个 dur(448 日志) */
                if (ru && target && !resBase448[rs[k].name] &&
                    /douyin|iesdouyin|byte|snssdk|toutiao|tosv/i
                      .test(ru)) {
                  finish443(ru, args.link || '', ''); return;
                }
              }
            } catch (e) {}
            if (n < 20) {
              if (n === 8 && card && !vid) clickEl(card);
              setTimeout(function () { poll443(n + 1); }, 500);
              return;
            }
            /* 轮询无真流:blob 视频转 data;否则明确原因回终局 */
            for (var m = 0; m < vids.length; m++) {
              var bu = videoElUrl443(vids[m]);
              if (/^blob:/i.test(bu)) { blobToData443(bu); return; }
              if (/^data:video/i.test(bu)) {
                finish443(bu, args.link || '', ''); return;
              }
            }
            finish443('', (card && cardLink443(card)) || args.link || '',
              target ? '豆包页面没给出视频直链'
                     : '豆包页面里没找到这条视频（可能已切走会话）');
          })(0);
          } catch (e460) {
            daDiag460('doubao-playMsg', e460);
            playFinish460('', args.link || '',
              '豆包视频补抓出错，已回空流：' +
              String((e460 && e460.message) || e460).slice(0, 120));
          }
        }
        else if (name === 'fetchSources') { fetchSources(args.index || 0); }
        else if (name === 'scrapeMessages') { if (!checkLogin()) scrapeMessages(true); }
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
            setTimeout(function () { scrapeMessages(true); if (ms > 2000) scrapeConversations(true); }, ms);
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
          var sb2 = stopButton();
          if (sb2) sb2.click(); else post('error', '网页版没找到停止按钮（可能已生成完）');
          setTimeout(function () { scrapeMessages(true); }, 600);
        }
        else if (name === 'regenerate') {
          /* build194:按条目正文下方操作行指纹/顺序位定位重新生成
             (第6位),失败弹窗带定位证据,不再全局乱找 */
          var entR = (args.index >= 0) ? assistantEntry(args.index) : null;
          var elR = entR ? entR.el : null;
          if (!elR) { post('error', '重新生成没生效：无该条目。定位证据:无条目 build194豆包操作行'); return; }
          dbAction(elR, 'regen', function (rb, ev) {
            if (rb) { dbNewRound443(); post('diag', 'regen clicked ' + ev); }
            else post('error', '重新生成没生效：网页操作行没找到重新生成钮。定位证据:' + ev);
            setTimeout(function () { scrapeMessages(true); }, 800);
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
              /* build352 首个text input可能是搜索框:优先弹窗内
                 可见输入,排除搜索placeholder;确定钮限弹窗内 */
              var input = null;
              var dlg352 = document.querySelector(
                '[role="dialog"], [aria-modal="true"], [class*="modal"], [class*="dialog"]');
              var cand352 = [];
              if (dlg352) cand352 = cand352.concat(Array.prototype.slice.call(
                dlg352.querySelectorAll('input[type="text"], input:not([type])')));
              cand352 = cand352.concat(Array.prototype.slice.call(
                document.querySelectorAll('input[type="text"], input:not([type])')));
              for (var ci352 = 0; ci352 < cand352.length; ci352++) {
                var ph352 = cand352[ci352].getAttribute('placeholder') || '';
                if (!visible(cand352[ci352]) || /搜索|search/i.test(ph352))
                  continue;
                input = cand352[ci352]; break;
              }
              if (input) {
                setComposerValue(input, args.title || '');
                input.dispatchEvent(new KeyboardEvent('keydown', { key: 'Enter', keyCode: 13, bubbles: true }));
                var ok = findByText(['确定', '保存', 'Confirm', 'Save'],
                                    dlg352 || undefined) ||
                         findByText(['确定', '保存', 'Confirm', 'Save']);
                if (ok) ok.click();
                setTimeout(function () { scrapeConversations(true); }, 900);
              } else post('error', '重命名输入框没找到（页面可能改版）');
            }, 500);
          });
        }
        else if (name === 'search') {
          /* build352 搜索入口先侧栏内找,防点到消息区同名钮;
             搜索框取可见副本(q首命中可能是隐藏克隆) */
          var sb3 = null;
          try { var sr352 = sideRoot();
            if (sr352) sb3 = findByText(CFG.searchWords, sr352); } catch (e352) {}
          if (!sb3) sb3 = findByText(CFG.searchWords);
          if (sb3 && sb3.tagName !== 'INPUT') sb3.click();
          setTimeout(function () {
            var input = qVisible(['input[type="search"]', 'input[placeholder*="搜索"]', 'input[placeholder*="Search"]', 'input[placeholder*="search"]']);
            if (input) {
              setComposerValue(input, args.keyword || '');
              setTimeout(function () { scrapeConversations(true); }, 900);
              setTimeout(function () { scrapeConversations(true); }, 2200);
            } else if (!args.keyword) scrapeConversations(true);
            else post('error', '网页版搜索框没找到（页面可能改版）');
          }, 350);
        }
        else if (name === 'setToggle') {
          var words = (!args.on && CFG.toggleOffWords && CFG.toggleOffWords[args.name]) || CFG.toggles[args.name] || [];
          var applyToggle = function (btn, openedMenu352) {
            if (toggleOn(btn) !== !!args.on) clickEl(btn);
            setTimeout(function () {
              var b2 = findToggle(words) || btn;
              post('toggleState', { name: args.name, on: toggleOn(b2), found: toggleOn(b2) === !!args.on });
              /* build352 开过的菜单要关:浮层留着挡输入栏,
                 还会被刮取当菜单chrome/误点 */
              if (openedMenu352) {
                try { document.dispatchEvent(new KeyboardEvent('keydown',
                  { key: 'Escape', code: 'Escape', keyCode: 27,
                    bubbles: true })); } catch (e352) {}
              }
            }, 400);
          };
          var btn = findToggle(words);
          if (!btn) {
            var menu = findToggle(CFG.toggleMenuWords || []); /* 豆包:开关在对话/技能菜单里 */
            if (menu) {
              menu.click();
              setTimeout(function () {
                var b3 = findToggle(words);
                if (!b3) { post('toggleState', { name: args.name, on: !!args.on, found: false }) /*build352 found=false报期望值,原生!on回滚旧态,报!args.on会假生效*/;
                  try { document.dispatchEvent(new KeyboardEvent('keydown',
                    { key: 'Escape', code: 'Escape', keyCode: 27,
                      bubbles: true })); } catch (e352) {}
                  return; }
                applyToggle(b3, true);
              }, 500);
              return;
            }
            post('toggleState', { name: args.name, on: !!args.on, found: false }) /*build352 found=false报期望值,原生!on回滚旧态,报!args.on会假生效*/; return;
          }
          applyToggle(btn);
        }
        else if (name === 'like') {
          /* build194:赞第3/踩第4指纹+顺序位对位,单次点击 */
          var ent = assistantEntry(args.index);
          var el = ent ? ent.el : null;
          if (!el) { post('error', '赞/踩没生效：无该条目。定位证据:无条目 build194豆包操作行'); return; }
          dbAction(el, args.dislike ? 'dislike' : 'like', function (btn2, ev) {
            if (btn2) post('diag', 'like clicked dislike=' + !!args.dislike + ' ' + ev);
            else post('error', (args.dislike ? '踩' : '赞') + '没生效：网页操作行没找到该钮。定位证据:' + ev);
            setTimeout(function () { scrapeMessages(true); }, 700);
          });
        }
        else if (name === 'dislikeFeedback') {
          /* build178 原生玻璃反馈窗提交后驱动网页反馈窗:点踩->等弹窗->
             选类目->填字->提交;无弹窗的站只完成点踩,弹窗不透原生 */
          var ent2 = assistantEntry(args.index);
          var el2 = ent2 ? ent2.el : null;
          if (!el2) { post('error', '踩没生效：无该条目。定位证据:无条目 build194豆包操作行'); return; }
          var driveFeedback = function () {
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
          };
          dbAction(el2, 'dislike', function (db, ev) {
            if (!db) { post('error', '踩没生效：网页操作行没找到踩钮。定位证据:' + ev); return; }
            driveFeedback();
          });
        }
        else if (name === 'editResend') {
          var users = qAll(CFG.userSelectors);
          var uel = users.els[args.index];
          var editBtn = uel ? findByText(['编辑', 'Edit'], uel.parentElement || uel) : null;
          if (editBtn) {
            editBtn.click();
            setTimeout(function () {
              /* build352 首个textarea常是主输入框:填进去等于
                 新发一条还覆盖草稿。排除composer本体,优先
                 弹窗/该用户条附近的可见编辑框 */
              var comp352 = composer();
              var ta = null;
              var tas352 = document.querySelectorAll(
                'textarea, [contenteditable="true"]');
              for (var ti352 = 0; ti352 < tas352.length; ti352++) {
                var candTa352 = tas352[ti352];
                if (!visible(candTa352)) continue;
                if (comp352 && (candTa352 === comp352 ||
                    (comp352.contains && comp352.contains(candTa352)) ||
                    (candTa352.contains && candTa352.contains(comp352))))
                  continue;
                ta = candTa352; break;
              }
              if (ta) {
                setComposerValue(ta, args.text || '');
                setTimeout(function () {
                  var dlgTa352 = ta.closest && ta.closest(
                    '[role="dialog"], [aria-modal="true"], form');
                  var ok = (dlgTa352 && findByText(
                      ['发送', '确定', '保存', 'Send', 'Save'], dlgTa352)) ||
                    findByText(['发送', '确定', '保存', 'Send', 'Save']);
                  if (ok) { dbNewRound443(); ok.click(); } /* 编辑重发清锁存 */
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
    if (!checkLogin()) { scrapeConversations(true); scrapeMessages(true); scrapeSideItems(true); checkCloud(); }
    diagnostic();
  }, 1400);
})();
