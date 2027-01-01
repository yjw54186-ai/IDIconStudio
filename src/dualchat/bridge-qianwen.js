/* Qianwen web bridge: native shell <-> qianwen.com page.
   Data comes only from the web page DOM; commands drive the page itself. */
(function () {
  if (window.__daBridge) return;
  var CFG = {
    /* build435 千问(通义千问)第7家:现行网页版 www.qianwen.com
       (tongyi.aliyun.com 已非聊天入口)。DOM 未真机核对,选择器
       按国产聊天页通用形态宽配 + textBlocks 文本兜底,真机日志
       diag 行会报组/块/消息数供下一轮收窄。 */
    name: '千问', handler: 'daBridge_qianwen', home: 'https://www.qianwen.com/', newURL: 'https://www.qianwen.com/',
    convSelectors: ['a[href*="/chat/"]', '[class*="history"] a[href]', '[class*="conversation"] a[href]', 'aside a[href]', 'nav a[href]'],
    convSkip: ['新建对话', '新对话', 'New chat', '千问', '通义千问'],
    /* 选择器收窄通用形态(真机未核):语义属性/角色/主区结构,
       不再用 Kimi 的 chat-content-item/segment-content 类名 */
    groupSelectors: ['article', '[data-role="user"]', '[data-role="assistant"]',
      '[data-testid*="message"]', '[data-testid*="turn"]',
      'main [class*="message-item"]', '[class*="conversation-turn"]'],
    userSelectors: ['[data-role="user"]', '[data-testid*="user-message"]',
      '[class*="user-message"]', '[class*="message-user"]'],
    aiSelectors: ['[data-role="assistant"]', '[data-testid*="assistant"]',
      '[class*="assistant-message"]', '[class*="message-assistant"]',
      'main .markdown-content', 'main [class*="markdown-content"]'],
    blockSelectors: ['[data-role="user"]', '[class*="user-message"]',
      '[data-role="assistant"]', '[class*="assistant-message"]',
      'main .markdown-content', 'main [class*="markdown-content"]',
      '[class*="answer-content"]'],
    userClassRe: /user-message|message-user|(^|[-_\s])user([-_\s]|$)/i,
    aiClassRe: /assistant|markdown|answer/i,
    textBlocks: true,
    textSkipWords: ['内容由AI生成，请仔细甄别', '内容由AI生成,请仔细甄别', '千问', '通义千问'],
    textTopSkip: 96,
    thinkingSelectors: ['[data-testid*="thinking"]', '[class*="thinking"]', '[class*="reasoning"]'],
    contentSelectors: ['.markdown-content', '[class*="markdown-content"]', '[class*="markdown"]'],
    actionWords: ['分享', '朗读', '复制', '重新生成', '赞', '踩', '点赞', '点踩', '编辑'],
    visibleOnly: true,
    composerSelectors: ['textarea[placeholder*="千问"]', 'textarea[placeholder*="问题"]',
      '[contenteditable="true"][data-placeholder*="千问"]', '[class*="chat-input"] [contenteditable="true"]',
      'textarea', '[contenteditable="true"]'],
    refsSelectors: ['[class*="source-list"]', '[class*="reference-list"]', '[class*="search-result"]'],
    sendSelectors: ['[class*="send-button"]', '[class*="sendButton"]', 'button[aria-label*="发送"]',
      '[role="button"][aria-label*="发送"]', 'button[type="submit"]'],
    stopSelectors: ['button[aria-label*="停止"]', '[role="button"][aria-label*="停止"]', '[data-testid*="stop"]'],
    newSelectors: ['button[aria-label*="新对话"]', '[role="button"][aria-label*="新对话"]', '[data-testid*="new-chat"]'],
    attachSelectors: ['button[aria-label*="上传"]', 'button[aria-label*="附件"]', '[data-testid*="upload"]', '[data-testid*="attach"]'],
    regenSelectors: ['button[aria-label*="重新生成"]', '[data-testid*="regenerate"]'],
    likeSelectors: ['button[aria-label*="赞"]', '[data-testid*="like"]:not([data-testid*="dislike"])'],
    dislikeSelectors: ['button[aria-label*="踩"]', '[data-testid*="dislike"]'],
    sendWords: ['发送', 'Send'], stopWords: ['停止生成', '停止', 'Stop'],
    regenWords: ['重新生成', '重新回答', 'Regenerate', 'regenerate'], likeWords: ['赞', '点赞', '好评', 'Like', '有用'],
    dislikeWords: ['踩', '点踩', '差评', 'Dislike', '没用', 'dislike'], newWords: ['新建对话', '新对话', 'New chat'],
    searchWords: ['搜索', 'Search'],
    attachWords: ['上传文件', '添加文件', '附件', 'Upload'],
    loginWords: ['登录', 'Log in', 'Sign in'],
    sideSelectors: ['[class*="sidebar"]', 'aside', 'nav', '[class*="history"]', '[class*="side-bar"]'],
    sideNoiseWords: ['复制', '重新生成', '分享', '赞', '踩', '点赞', '点踩', '停止生成', '编辑', '朗读', '来源', '参考资料', '深度思考', '联网搜索', 'AI搜索'],
    /* 千问网页版有深度思考/AI搜索开关(未真机核对词面);找不到
       开关时桥如实报失败,不误点。 */
    toggles: { thinking: ['深度思考'], webSearch: ['联网搜索', 'AI搜索'], work: ['任务模式'] }, thinkingOffWords: []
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
  /* build179 顺序倒置根因:两站消息容器 DOM 序与视觉序相反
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
        /* qw443 选项行保留:千问回复里的 A/B/C 选项若渲染成
           button 芯片,旧版整钮丢弃,原生收不到选项。只留有
           实义的钮文成行;操作钮(复制/朗读/赞踩/发送/登录等)
           与菜单拼合照丢,追问建议容器已在 stripJunk 摘除。 */
        var bt443 = txt(node).replace(/\s+/g, ' ').trim();
        if (bt443 && bt443.length <= 500 && bt443 !== '猜你想问' &&
            !isActionOnly(bt443) && !isMenuChromeCombo(bt443, true) &&
            (CFG.sendWords || []).indexOf(bt443) < 0 &&
            (CFG.stopWords || []).indexOf(bt443) < 0 &&
            (CFG.loginWords || []).indexOf(bt443) < 0 &&
            (CFG.newWords || []).indexOf(bt443) < 0)
          out.push('\n' + bt443 + '\n');
        return;
      }
      /* hidden mirror/animation copies (hidden mirror copies):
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
        /* build431 代码行重建:segment-code逐行div与外层
           lines容器同被[class*=line]命中,整段+逐行拼=每行
           重复;行内line-number槽textContent又把行号拼进代码。
           只收最内层真行(整token/segment-code-line类),逐行
           克隆摘行号/gutter槽再取文,拼量与原文量级相符才采用。 */
        try { var rawLine431 = (codeEl || node).querySelectorAll(
                '[class*="line"],[class*="Line"]');
          var lineEls431 = [];
          for (var li431 = 0; li431 < rawLine431.length; li431++) {
            var cls431 = String(rawLine431[li431].className || '');
            if (/line[-_]?(number|numbers|no|gutter)|gutter|inline/i.test(cls431))
              continue;
            var toks431 = cls431.split(/\s+/), isLine431 = false;
            for (var tk431 = 0; tk431 < toks431.length; tk431++)
              if (/^(line|Line)$/.test(toks431[tk431]) ||
                  /[-_](line|Line)$/.test(toks431[tk431]) ||
                  /segment[-_]code[-_](line|Line)/.test(toks431[tk431]))
                isLine431 = true;
            if (isLine431) lineEls431.push(rawLine431[li431]);
          }
          lineEls431 = lineEls431.filter(function (el431) {
            return !lineEls431.some(function (o431) {
              return o431 !== el431 && el431.contains &&
                     el431.contains(o431); });
          });
          if (lineEls431.length > 1) {
            var joined431 = lineEls431.map(function (el431) {
              var cl431 = el431.cloneNode(true);
              var nums431 = cl431.querySelectorAll(
                '[class*="line-number"], [class*="line-numbers"], ' +
                '[class*="gutter"], [class*="line-no"]');
              for (var ni431 = nums431.length - 1; ni431 >= 0; ni431--)
                if (nums431[ni431].parentNode)
                  nums431[ni431].parentNode.removeChild(nums431[ni431]);
              return cl431.textContent || '';
            });
            var j431 = joined431.join('\n');
            var bare431 = function (x431) {
              return String(x431 || '').replace(/\s+/g, '').length; };
            var base431 = bare431(codeEl ? codeEl.textContent
                                         : node.textContent);
            if (j431.length > code351.length &&
                (base431 === 0 || bare431(j431) <= base431 * 1.15))
              code351 = j431;
          } } catch (e431) {}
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
        /* qw443 字母选项列表:ol type=A/a 或 CSS lower/upper-alpha
           时标记是 A/B/C 不是 1/2/3,textContent 里没有字母,
           旧版一律编号成数字,原生选项识别不到。按语义属性
           还原字母标记(含 start 偏移)。 */
        var alpha443 = false, start443 = 1;
        if (tag === 'ol') {
          var type443 = (node.getAttribute && node.getAttribute('type')) || '';
          var style443 = (node.getAttribute && node.getAttribute('style')) || '';
          alpha443 = /^[Aa]$/.test(type443) ||
            /list-style(-type)?\s*:\s*(lower|upper)-alpha/i.test(style443);
          if (!alpha443) { try { alpha443 = /(lower|upper)-alpha/i.test(getComputedStyle(node).listStyleType || ''); } catch (e447) {} }
          var st443 = parseInt((node.getAttribute &&
            node.getAttribute('start')) || '', 10);
          if (!isNaN(st443) && st443 >= 1) start443 = st443;
        }
        for (var ci = 0; ci < node.childNodes.length; ci++) {
          var ch = node.childNodes[ci];
          if (ch.nodeType === 1 && ch.tagName.toLowerCase() === 'li') {
            idx++;
            /* qw443 li 自带标记(span 写死 A./1.)时不再叠一层,
               否则原生收到「A. A. 选项」识别不到;字母超 26
               按 AA/AB 进位,不产出 [ \ 等符号标记 */
            var mark443 = '';
            if (tag === 'ol') {
              var n443 = start443 + idx - 1;
              if (alpha443) {
                var s443 = '';
                for (var q443 = n443; q443 > 0;
                     q443 = Math.floor((q443 - 1) / 26))
                  s443 = String.fromCharCode(
                    65 + (q443 - 1) % 26) + s443;
                mark443 = s443 + '. ';
              } else mark443 = n443 + '. ';
              var own443 = txt(ch).replace(/^\s+/, '');
              var dup443 = alpha443
                ? new RegExp('^' + mark443.charAt(0) +
                    '[.、）)]\\s*', 'i')
                : new RegExp('^' + n443 + '[.、）)]\\s*');
              if (dup443.test(own443)) mark443 = '';
            } else mark443 = '- ';
            out.push('\n' + mark443);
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
        if (/搜索|search/i.test(ph289)) continue;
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
    return best289 || first;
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
    /* Doubao build192: text sat in DOM, mic never became send. The editor
       (React/Lexical) only commits when focus+caret are really inside it;
       a background webview fill without pointer focus is ignored. */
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
    el.focus();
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
      try { document.execCommand('selectAll', false, null); } catch (e) {}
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
    /* build225 发「测试」变「测试测试测试」连发:填充升级(paste/chars/
       native)时全选没生效,insertText/paste 在光标处追加,每升一级多
       一份。框内已有单份原文时非 chars 策略直接认账不重填;已是重复
       份先修复回单份;chars 清不掉框就停手不追加。 */
    var cur0 = normT(composerText(el)), want0 = normT(text);
    /* build435 编辑器状态与DOM不一致。编辑器状态与DOM不一致,
       每级填字升级(paste/chars/native/refill)都在状态里追加一份,
       DOM去重检查却次次过。框内已有单份/重复份时任何策略都不再
       填字,只认账/修复DOM,发送靠点钮/Enter,不靠重填逼状态。 */
    if (want0 && cur0.length > want0.length && cur0.length % want0.length === 0 &&
        cur0.split(want0).join('') === '') {
      nativeSet(el, text); fireInput(el, text);
      return 'dedup-repair';
    }
    if (cur0 === want0 && want0) return 'already';
    if (strategy === 'chars') {
      selectAllIn(el);
      var cleared = false;
      try { cleared = document.execCommand('delete', false, null); } catch (e) {}
      if (!cleared || composerText(el) !== '') { nativeSet(el, ''); fireInput(el, ''); }
      if (normT(composerText(el)) !== '') return 'clear-failed'; /* 清不掉不追加防连发 */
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
      var curC = normT(composerText(el));
      if (want0 && curC.length > want0.length && curC.split(want0).join('') === '') {
        nativeSet(el, text); fireInput(el, text); return 'chars-dedup';
      }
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
      var curP = normT(composerText(el));
      if (want0 && curP.length > want0.length && curP.split(want0).join('') === '') {
        nativeSet(el, text); fireInput(el, text); return 'paste-dedup';
      }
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
    if (/[\s_-](disabled|is-disabled|btn-disabled)[\s_-]/i.test(cls)) return false;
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
      var btns = scope.querySelectorAll ? scope.querySelectorAll('button, [role="button"]') : [];
      for (var i = 0; i < btns.length; i++) {
        var b = btns[i];
        if (b.closest && b.closest(
            '[class*="history"], aside, nav')) continue;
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
  /* build431 发送钮严格定位:旧版sendButton选择器miss后
     findByText(['发送'])全局扫a/button,历史会话标题正好叫
     「发送」时精确档命中会话链接,点开旧对话。发送只认:
     输入区附近的send类钮,或button/role=button精确发送/aria
     发送;历史项/侧栏/会话链接一律排除,几何兜底同排除。 */
  function qwInHistory431(el) {
    return !!(el && el.closest && el.closest(
      '[class*="history"], aside, nav, a[href*="/chat/"]'));
  }
  function sendButton() {
    var c = composer();
    var cr = c && c.getBoundingClientRect ? c.getBoundingClientRect() : null;
    var cands = qAllUnion(CFG.sendSelectors || []);
    var fallback431 = null;
    for (var i = 0; i < cands.length; i++) {
      var b = cands[i];
      if (!visible(b) || b.disabled || qwInHistory431(b)) continue;
      if (b.tagName === 'A') continue;
      if (cr) {
        var r = b.getBoundingClientRect();
        /* 发送钮在输入框同排/紧邻下方右段,不在页面上方消息区 */
        if (r.top < cr.top - 80 || r.top > cr.bottom + 90) continue;
        if (r.left < cr.left + cr.width * 0.4) continue;
      }
      if (btnEnabled(b)) return b;
      if (!fallback431) fallback431 = b;
    }
    if (fallback431) return fallback431;
    var els = document.querySelectorAll('button, [role="button"]');
    for (var j = 0; j < els.length; j++) {
      var e = els[j];
      if (!visible(e) || qwInHistory431(e)) continue;
      var lab = ((e.getAttribute && (e.getAttribute('aria-label') || '')) || '').trim();
      if (lab !== '发送' && txt(e).trim() !== '发送') continue;
      if (cr) {
        var r2 = e.getBoundingClientRect();
        if (r2.top < cr.top - 80 || r2.top > cr.bottom + 90) continue;
      }
      return e;
    }
    var g = geometricSendButton(c);
    if (g && qwInHistory431(g)) return null;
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
    /* 不点内层二次click:本体click已冒泡,发送钮点后变停止钮时
       内层二次click会把刚开始的生成取消(同deepseek/doubao口径) */
  }
  function enterKey(c) {
    c.focus();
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
  function qwComposerScope431() {
    var c = composer(), scope = c;
    for (var up = 0; up < 5 && scope && scope.parentElement; up++) {
      var par = scope.parentElement;
      var r = par.getBoundingClientRect ? par.getBoundingClientRect() : null;
      if (!r || r.height > 460) break;
      scope = par;
    }
    return scope;
  }
  /* build431 附件托盘确认:输入区上方预览卡(文件名/图片/
     upload/file类卡)出现且无上传中/进度,才算上传落位。 */
  function qwTray431(files, base431, skipName443) {
    var scope = qwComposerScope431();
    if (!scope) return { seen: false, uploading: false };
    var scopeText = txt(scope);
    var imgN = scope.querySelectorAll ? scope.querySelectorAll('img').length : 0;
    var chip = scope.querySelector &&
      scope.querySelector('[class*="upload-preview"], [class*="file-preview"], ' +
        '[class*="attachment"], [class*="file-card"], [class*="upload-item"], ' +
        '[class*="file-item"]');
    var chipSeen431 = !!chip && !!((chip.querySelector &&
        chip.querySelector('img')) ||
      (txt(chip) && !/^(上传文件|添加文件|附件)$/.test(txt(chip).trim())));
    var seen = chipSeen431 || imgN > (base431 ? base431.imgN : 0);
    /* qw443 发送后验真 skipName:文件名会出现在已上屏的
       用户气泡里(可能落在输入区 scope 内),按文件名判
       托盘未清会恒真、真发被误报失败 */
    if (!seen && !skipName443) {
      for (var i = 0; i < files.length; i++) {
        var nm = files[i].name || '';
        var stem = nm.replace(/\.[^.]+$/, '');
        if ((nm && scopeText.indexOf(nm) >= 0) ||
            (stem.length >= 3 && scopeText.indexOf(stem) >= 0)) {
          seen = true; break;
        }
      }
    }
    var uploading = /上传中|处理中|解析中|正在上传/.test(scopeText) ||
      !!(scope.querySelector &&
         scope.querySelector('progress, [class*="progress"], ' +
           '[class*="spinner"], [class*="loading"]'));
    return { seen: seen, uploading: uploading };
  }
  /* qw443 附件入口打分(注入与 openAttachment 共用):
     输入区内/accept 全文件匹配优先,头像/设置/历史区
     排除。旧版只看 files[0] 的 accept:首图+次 PDF 时
     只收图片的入口也高分,PDF 被网页静默丢弃;非
     multiple 入口塞多文件浏览器只留首个,同样重罚 */
  function qwBestFileInput443(files) {
    var inputs = document.querySelectorAll('input[type="file"]');
    var scope431 = qwComposerScope431();
    var input = null, bestScore431 = -1e9;
    for (var i = 0; i < inputs.length; i++) {
      var inp = inputs[i];
      var acc = (inp.getAttribute('accept') || '').toLowerCase();
      var sig = (acc + ' ' + String(inp.className || '') + ' ' +
        ((inp.getAttribute && (inp.getAttribute('aria-label') || '')) || ''))
        .toLowerCase();
      var score = 0;
      if (/avatar|profile|头像|settings|设置/.test(sig)) score -= 1000;
      if (qwInHistory431(inp)) score -= 500;
      var n = inp, inScope = false;
      for (var d = 0; d < 8 && n; d++) {
        if (scope431 && n === scope431) { inScope = true; break; }
        n = n.parentElement;
      }
      if (inScope) score += 500;
      if (inp.multiple) score += 50;
      else if ((files || []).length > 1) score -= 400;
      (files || []).forEach(function (f443) {
        var type = String(f443.type || '').toLowerCase();
        var ext = '.' + String(f443.name || '').split('.').pop().toLowerCase();
        if (acc && (acc.indexOf(type) >= 0 ||
            acc.indexOf(type.split('/')[0] + '/*') >= 0 ||
            acc.indexOf('*/*') >= 0 || acc.indexOf(ext) >= 0))
          score += 300;
        else if (acc) score -= 200;
      });
      if (score > bestScore431) { bestScore431 = score; input = inp; }
    }
    return { input: input, score: bestScore431 };
  }
  function injectFiles300(files) {
    var best443 = qwBestFileInput443(files);
    var input = best443.input, bestScore431 = best443.score;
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
    /* qw443 同轮附件发送在途排队(见 qwSendBegin443) */
    var key443 = qwSendKey443(args && args.text,
      daAttachSig347(args && args.files), args && args.turnId);
    if (qwSendBegin443(key443)) {
      sendWithFilesInner443(args, key443); return;
    }
    var epochQ443 = window.__daSendEpoch443 || 0;
    var leftQ443 = 40;
    sendLog('send-files-queued443', '同轮发送在途,排队等定案');
    (function waitQ443() {
      if (epochQ443 !== (window.__daSendEpoch443 || 0)) {
        post('sendResult', { turnId: (args && args.turnId) || '',
          ok: false, method: 'stopped443',
          detail: '已停止，附件未发送' });
        return;
      }
      if (qwSendBegin443(key443)) {
        sendWithFilesInner443(args, key443); return;
      }
      if (--leftQ443 <= 0) {
        post('sendResult', { turnId: (args && args.turnId) || '',
          ok: false, method: 'in-flight443',
          detail: '上一条还在发送确认中，未重复发送，请稍后重试' });
        return;
      }
      setTimeout(waitQ443, 700);
    })();
  }
  function sendWithFilesInner443(args, inKey443) {
    var text = args.text || '';
    var turnId443 = (args && args.turnId) || '';
    var epoch443 = window.__daSendEpoch443 || 0;
    var filesStopped443 = false;
    var daFilesStop443 = function () {
      if (filesStopped443) return; filesStopped443 = true;
      qwSendEnd443(inKey443);
      daSendRelease347(sendKey347);
      post('sendResult', { turnId: turnId443, ok: false,
        method: 'stopped443', detail: '已停止，附件未发送' });
    };
    var sig347 = daAttachSig347(args.files); /*347*/
    var sendKey347 = '347|' +
      String(text).replace(/\s+/g, ' ').trim() + '|' + sig347 +
      '|' + turnId443; /*347 幂等键带turnId:同文连发不同轮不互吞,同轮重试才去重*/
    if (!daSendOnce347(sendKey347)) {
      qwSendEnd443(inKey443);
      sendLog('send-files-dup347', 'skip');
      post('sendResult', { turnId: turnId443, ok: true, method: 'already-sent',
        detail: 'build347 同文本/附件短窗内已发送，未二次转发' });
      return;
    }
    var files = decodeFiles300(args.files || []);
    if (files.length !== (args.files || []).length) {
      /* 445 部分解码失败旧版只发剩余并按剩余验真报成功,丢的
         附件静默无声。整轮不发明示 x/y(同豆包口径)。 */
      qwSendEnd443(inKey443);
      daSendRelease347(sendKey347);
      sendLog('files300-decode-partial445',
        files.length + '/' + (args.files || []).length);
      post('sendResult', { turnId: turnId443, ok: false, method: 'files300',
        detail: '附件数据不完整（' + files.length + '/' +
          (args.files || []).length + '），没发送，请重试' });
      post('error', '附件数据不完整，没发送，请重试');
      return;
    }
    if (!files.length) {
      if (text) { doSend(text, false, sig347, true, turnId443, inKey443); return; } /*347 qw443 在途键随转交 doSend 定案释放*/
      qwSendEnd443(inKey443);
      daSendRelease347(sendKey347);
      post('sendResult', { turnId: turnId443, ok: false, method: 'files300',
        detail: '附件数据没传到网页层，没发送' });
      return;
    }
    var scope0 = qwComposerScope431();
    var base431 = { imgN: scope0 && scope0.querySelectorAll
      ? scope0.querySelectorAll('img').length : 0 };
    var baseSnap431 = messageSnapshot();
    var baseUsers431 = baseSnap431.users.length;
    var baseGen431 = baseSnap431.generating;
    var baseUserEntries431 = lastEntries.filter(function (e) {
      return e.msg && e.msg.role === 'user'; }).length;
    var baseStop443 = !!stopButton(); /* 残留停止钮不算生成证据 */
    if (qwLoginModal443()) {
      /* qw443 登录弹窗在场:附件必然发不出,明示失败不注入 */
      qwSendEnd443(inKey443);
      daSendRelease347(sendKey347);
      post('sendResult', { turnId: turnId443, ok: false,
        method: 'login-required443',
        detail: '未登录：网页版弹出登录框，附件没发出去，请先登录千问再重试' });
      checkLogin();
      return;
    }
    sendLog('files300-start', 'n=' + files.length + ' textLen=' + text.length);
    var how = injectFiles300(files);
    if (!how) {
      sendLog('files300-failed', 'no-input-no-composer');
      qwSendEnd443(inKey443);
      daSendRelease347(sendKey347);
      post('sendResult', { turnId: turnId443, ok: false, method: 'files300',
        detail: '网页附件入口没找到，附件没发出去（未弹文件选择）' });
      post('error', '网页附件入口没找到，附件没发出去');
      return;
    }
    sendLog('files300-injected', how);
    var maxAtt443 = 0;
    function verifyFiles431(left, method431) {
      var ev431 = '';
      try {
        scrapeMessages(true);
        var userEntries431 = lastEntries.filter(function (e) {
          return e.msg && e.msg.role === 'user'; });
        var lastUser431 = userEntries431[userEntries431.length - 1];
        var attN443 = (userEntries431.length > baseUserEntries431 &&
          lastUser431)
          ? (lastUser431.msg.attachments || []).length : 0;
        if (attN443 > maxAtt443) maxAtt443 = attN443;
        /* build443 只认刮回证据:新用户轮带附件上屏,或新停止
           钮+托盘已清。旧版生成态优先且用户条数增长即算,
           残留停止/旧轮重计数会假成功;部分上屏明示x/y */
        var trayGone443 = !qwTray431(files, base431, true).seen; /* qw443 文件名在气泡里不算托盘未清 */
        if (attN443 >= files.length)
          ev431 = 'user-turn-attachments';
        else if (!baseGen431 && !baseStop443 && stopButton() &&
                 trayGone443 && attN443 >= 1)
          ev431 = 'generation-started+tray-cleared';
        else if (!baseGen431 && !baseStop443 && stopButton() &&
                 trayGone443 &&
                 userEntries431.length > baseUserEntries431)
          ev431 = 'user-turn+generation+tray-cleared';
      } catch (e431) {}
      if (ev431) {
        qwNewRound443(); /* 附件发送成功=新一轮清锁存 */
        qwSendEnd443(inKey443);
        sendLog('files300-verified', method431 + ' ' + ev431);
        post('sendResult', { turnId: turnId443, ok: true, method: 'files300',
          detail: '附件已发送（' + ev431 + '）' });
        return;
      }
      /* qw443 点停止后验真循环旧版不查 epoch,迟到成功/
         失败回执与停止定案打架;无上屏证据时按停止定案 */
      if (epoch443 !== (window.__daSendEpoch443 || 0)) {
        daFilesStop443(); return;
      }
      if (left <= 0) {
        qwSendEnd443(inKey443);
        daSendRelease347(sendKey347);
        post('sendResult', { turnId: turnId443, ok: false, method: 'files300',
          detail: maxAtt443 > 0
            ? '附件只确认上屏 ' + maxAtt443 + '/' + files.length +
              ' 个，未确认全部发出，请展开网页版确认（未重复发送）'
            : '附件点了发送但网页没出现新一轮/生成态，没确认发出' });
        post('error', '附件没确认发出，请重试');
        return;
      }
      setTimeout(function () { verifyFiles431(left - 1, method431); }, 350);
    }
    /* build431 上传确认后再发:旧版3拍即发+点完报成功,
       上传未完附件不跟随。托盘预览+无上传中+发送钮可用
       稳定2拍才发;15s没确认报失败,不单独发文字丢附件。 */
    var polls = 0, stable431 = 0;
    var go = function () {
      if (epoch443 !== (window.__daSendEpoch443 || 0)) {
        daFilesStop443(); return; /* 点停止后上传确认循环不再点发送 */
      }
      polls++;
      if (qwLoginModal443()) {
        qwSendEnd443(inKey443);
        daSendRelease347(sendKey347);
        post('sendResult', { turnId: turnId443, ok: false,
          method: 'login-required443',
          detail: '未登录：网页版弹出登录框，附件没发出去，请先登录千问再重试' });
        checkLogin();
        return;
      }
      var tray431 = qwTray431(files, base431);
      var b = null;
      try { b = sendButton(); } catch (e) {}
      var btnReady431 = !b || btnEnabled(b);
      if (tray431.seen && !tray431.uploading && btnReady431) stable431++;
      else stable431 = 0;
      if (stable431 < 2) {
        if (polls < 25) { setTimeout(go, 600); return; }
        qwSendEnd443(inKey443);
        daSendRelease347(sendKey347);
        sendLog('files431-upload-unconfirmed',
          'seen=' + tray431.seen + ' uploading=' + tray431.uploading);
        post('sendResult', { turnId: turnId443, ok: false, method: 'files300',
          detail: '附件上传没确认完成（托盘预览没出现或仍在上传），没发送' });
        post('error', '附件上传没确认完成，没发送');
        return;
      }
      sendLog('files431-upload-confirmed', 'polls=' + polls);
      if (text) { doSend(text, false, sig347, true, turnId443, inKey443,
        { files: files, base: base431 }); return; } /*347 qw443 在途键+附件验真转交*/
      if (isGenerating()) {
        qwSendEnd443(inKey443);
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
        var ed = c && typeof editableIn === 'function' ? (editableIn(c) || c) : c;
        if (ed) {
          if (ed.focus) ed.focus();
          ['keydown', 'keypress', 'keyup'].forEach(function (t) {
            try { ed.dispatchEvent(new KeyboardEvent(t,
              { key: 'Enter', code: 'Enter', keyCode: 13, which: 13,
                bubbles: true, cancelable: true })); } catch (e3) {}
          });
        }
        sendLog('files300-sent', 'enter');
        verifyFiles431(20, 'enter');
      }
    };
    setTimeout(go, 600);
  }
  function doSend(text, isRetry, sig347, gated347, turnId443, inKey443, att443) {
    if (!gated347 && !daMeaningful460(text)) {
      post('sendResult', { turnId: turnId443 || '', ok: false,
        method: 'empty460', detail: '消息是空的，没有发送' });
      return;
    }
    /* qw443 同轮在途排队:gated(附件路转交)已持键直入;
       原生重试/卡住恢复同 turnId 再发时排队等首发定案,
       定案后页面已有该条报 already-sent,否则真发一次。
       排队超时明示失败(不假报成功),原生可再重试。 */
    if (gated347) {
      doSendInner443(text, isRetry, sig347, gated347, turnId443,
        inKey443 || '', att443);
      return;
    }
    var key443 = qwSendKey443(text, sig347, turnId443);
    if (qwSendBegin443(key443)) {
      doSendInner443(text, isRetry, sig347, gated347, turnId443,
        key443, att443);
      return;
    }
    var epochQ443 = window.__daSendEpoch443 || 0;
    var leftQ443 = 40;
    sendLog('send-queued443', '同轮发送在途,排队等定案');
    (function waitQ443() {
      if (epochQ443 !== (window.__daSendEpoch443 || 0)) {
        post('sendResult', { turnId: turnId443 || '', ok: false,
          method: 'stopped443', detail: '已停止，发送未完成' });
        return;
      }
      if (qwSendBegin443(key443)) {
        var normQ443 = function (t) {
          return (t || '').replace(/\s+/g, ' ').trim(); };
        var onPage443 = userMessageTexts().some(function (u) {
          return normQ443(u) === normQ443(text); });
        if (onPage443 && normQ443(text)) {
          qwSendEnd443(key443);
          sendLog('send-queued443', '首发已上屏,未重复发送');
          post('sendResult', { turnId: turnId443 || '', ok: true,
            method: 'already-sent',
            detail: '网页上已有该条，未重复发送' });
          scrapeMessages(true);
          return;
        }
        doSendInner443(text, true, sig347, gated347, turnId443,
          key443, att443);
        return;
      }
      if (--leftQ443 <= 0) {
        post('sendResult', { turnId: turnId443 || '', ok: false,
          method: 'in-flight443',
          detail: '上一条还在发送确认中，未重复发送，请稍后重试' });
        return;
      }
      setTimeout(waitQ443, 700);
    })();
  }
  function doSendInner443(text, isRetry, sig347, gated347, turnId443, inKey443, att443) {
    turnId443 = turnId443 || '';
    var epoch443 = window.__daSendEpoch443 || 0; /*347*/ try{document.dispatchEvent(new KeyboardEvent('keydown',{key:'Escape',bubbles:true}));}catch(e){} /*349 发送优先关左菜单*/
    var c = composer();
    if (!c) {
      qwSendEnd443(inKey443);
      sendLog('no-composer', 'input not found');
      post('sendResult', { turnId: turnId443, ok: false, method: 'none', detail: '网页版输入框没找到（未登录或页面改版）' });
      post('error', '网页版输入框没找到（未登录或页面改版）');
      checkLogin(); return;
    }
    if (!gated347 && !daSendOnce347('347|' +
        String(text || '').replace(/\s+/g, ' ').trim() + '|' +
        (sig347 || '') + '|' + turnId443)) { /*347 发送验证不二次转发;键带turnId同文连发不互吞*/
      qwSendEnd443(inKey443);
      sendLog('send-dup347', 'skip');
      post('sendResult', { turnId: turnId443, ok: true, method: 'already-sent',
        detail: 'build347 同文本/附件短窗内已发送，未二次转发' });
      return;
    }
    var norm = function (t) { return (t || '').replace(/\s+/g, ' ').trim(); };
    var before = messageSnapshot();
    var beforeUsers = before.users;
    if (isRetry && norm(composerText(c)) !== norm(text)) {
      /* anti-duplicate: retry only if the page does not already show it */
      for (var i = beforeUsers.length - 1; i < beforeUsers.length; i++) {
        if (i < 0) break;
        var bu = norm(beforeUsers[i]), bw = norm(text);
        if ((bu === bw || (bw && bu.length > bw.length && bu.split(bw).join('') === '')) &&
            ((before.assistants || []).length < beforeUsers.length ||
             isGenerating())) {
          qwSendEnd443(inKey443);
          sendLog('retry-already-sent', 'user message already on page, skip resend');
          post('sendResult', { turnId: turnId443, ok: true, method: 'already-sent', detail: '网页上已有该条，未重复发送' });
          scrapeMessages(true); return;
        }
      }
    }
    if (qwLoginModal443()) {
      /* qw443 登录弹窗在场明示失败(游客可聊不拦,见
         qwLoginModal443);释放幂等键,登录后同轮可重试 */
      qwSendEnd443(inKey443);
      daSendRelease347('347|' +
        String(text || '').replace(/\s+/g, ' ').trim() + '|' +
        (sig347 || '') + '|' + turnId443);
      sendLog('login-required443', '登录弹窗在场,未发送');
      post('sendResult', { turnId: turnId443, ok: false,
        method: 'login-required443',
        detail: '未登录：网页版弹出登录框，消息没发出去，请先登录千问再重试' });
      post('error', '未登录：请先登录千问再重试');
      checkLogin();
      return;
    }
    sendLog('start', 'retry=' + !!isRetry + ' len=' + text.length + ' composer=' + composerSel());
    var preCorner = geometricSendButton(c, true);
    preCornerFp = btnFingerprint(preCorner);
    sendLog('corner-before', describeBtn(preCorner) + ' fp=' + preCornerFp.slice(0, 60));
    var sendKey431 = '347|' + norm(text) + '|' + (sig347 || '') + '|' + turnId443;
    var fillStrategy = 'already';
    if (norm(composerText(c)) !== norm(text)) fillStrategy = setComposerValue(c, text);
    var fillMatched431 = norm(composerText(c)) === norm(text);
    sendLog('filled', 'strategy=' + fillStrategy + ' composerLen=' + composerText(c).length +
            ' match=' + (norm(composerText(c)) === norm(text)));
    var baseline = beforeUsers.length;
    var baseStop443 = !!stopButton(); /* 残留停止钮不算本轮生成证据 */
    var baseLatched443 = qwDoneLatched443();
    var baseAssistants = before.assistants.length;
    var baseLastAssistant = baseAssistants ? norm(before.assistants[baseAssistants - 1]) : '';
    /* Multi-signal verify (any one wins): composer cleared is NOT reliable
       on contenteditable composers that remount or keep placeholder text
       (Muse sent fine yet was marked failed, 1.1.10). Also accept the user
       bubble appearing (selector or structural), generation starting
       (stop button, only if not already generating), or a new/growing
       assistant reply. */
    /* qw443 文字+附件:旧版转交 doSend 后只验文字/生成,
       附件没跟随(托盘还留着)也报成功,附件静默丢失。
       附件跟随证据=托盘已清(不按文件名判,防气泡误判)
       或末条用户轮已带足附件数;都不满足时不算成功,
       多级尝试继续点发送把托盘附件发出去 */
    function attOk443() {
      if (!att443 || !att443.files || !att443.files.length)
        return true;
      try {
        if (!qwTray431(att443.files, att443.base, true).seen)
          return true;
        var ues443 = lastEntries.filter(function (e443) {
          return e443.msg && e443.msg.role === 'user'; });
        var lastU443 = ues443[ues443.length - 1];
        return !!(lastU443 &&
          (lastU443.msg.attachments || []).length >=
            att443.files.length);
      } catch (e443a) { return true; }
    }
    function verified() {
      /* build431 发送验真收紧:composer-cleared/composer-changed
         单独不再算成功。须填字真落框,且新用户轮原文计数
         增长,或(生成开始/助手增长且框已清空)双证据。
         qw443 两处校准:①原文用户条计数增长是强证据,填字
         DOM 未对齐(编辑器状态已收字)时旧版一律不认,真发
         被误报失败后原生重试易重复——强证据不再要求
         fillMatched,弱证据(生成/助手)仍要求。②登录弹窗
         弹出时框清空+助手区变化都可能是弹窗副作用,弱
         证据在弹窗在场时不算成功。 */
      var snap0 = messageSnapshot();
      var exactB0 = beforeUsers.filter(function (u) {
        return norm(u) === norm(text); }).length;
      var exactN0 = snap0.users.filter(function (u) {
        return norm(u) === norm(text); }).length;
      if (norm(text) && exactN0 > exactB0)
        return attOk443() ? 'user-message-appeared' : '';
      if (!fillMatched431) return '';
      if (qwLoginModal443()) return '';
      var cc = composer();
      var ctext = cc ? composerText(cc).trim() : '';
      var placeholder = cc && cc.getAttribute
        ? (cc.getAttribute('placeholder') || cc.getAttribute('data-placeholder') || '') : '';
      var cleared431 = !!cc && norm(ctext) !== norm(text) &&
        (ctext === '' || (placeholder && norm(ctext) === norm(placeholder)));
      var snap = snap0; /* qw443 复用同一快照,不重复全扫 */
      var exactBefore431 = beforeUsers.filter(function (u) {
        return norm(u) === norm(text); }).length;
      var exactNow431 = snap.users.filter(function (u) {
        return norm(u) === norm(text); }).length;
      if (exactNow431 > exactBefore431)
        return attOk443() ? 'user-message-appeared' : '';
      if (snap.users.length > baseline &&
          norm(snap.users[snap.users.length - 1]).indexOf(norm(text)) >= 0)
        return attOk443() ? 'user-message-appeared' : '';
      if (!cleared431) return '';
      /* build443 锁存窗内紧发下一条:框已清空后清锁存恢复真实
         判定;生成证据只认新停止钮,上一轮助手增长不假成功 */
      if (qwDoneLatched443()) {
        qwNewRound443(); snap = messageSnapshot();
      }
      if (!before.generating && !baseStop443 && stopButton())
        return attOk443() ? 'generation-started' : '';
      if (baseLatched443) return '';
      if (!before.generating && snap.assistants.length > baseAssistants)
        return attOk443() ? 'assistant-reply-appeared' : '';
      if (!before.generating && snap.assistants.length && baseAssistants &&
          norm(snap.assistants[snap.assistants.length - 1]).length > baseLastAssistant.length &&
          norm(snap.assistants[snap.assistants.length - 1]).indexOf(baseLastAssistant) === 0)
        return attOk443() ? 'assistant-reply-growing' : ''; /* qw443 须是同一条回复前缀增长,整条换文(建议区/旧回复重渲染)不算 */
      return '';
    }
    var attempts = [
      { name: 'pointer-click', run: function () {
          if (isGenerating()) return false; /* build431 生成中同位是停止钮 */
          var b = sendButton(); sendLog('attempt-pointer', describeBtn(b));
          if (!b) return false; pointerClick(b); return true; } },
      { name: 'native-click', run: function () {
          if (isGenerating()) return false;
          var b = sendButton(); sendLog('attempt-click', describeBtn(b));
          if (!b) return false; b.click(); return true; } },
      { name: 'enter-key', run: function () {
          if (isGenerating()) return false; /* qw443 生成中不补 Enter,防排队/误触 */
          var cc = composer(); sendLog('attempt-enter', cc ? cc.tagName : 'none');
          if (!cc) return false; enterKey(cc); return true; } },
      { name: 'form-submit', run: function () {
          if (isGenerating()) return false; /* qw443 同上 */
          var cc = composer();
          var form = cc && cc.closest ? cc.closest('form') : null;
          sendLog('attempt-form', form ? 'form found' : 'no form');
          if (!form) return false;
          if (form.requestSubmit) form.requestSubmit(); else form.submit();
          return true; } },
      { name: 'pointer-click-2', run: function () {
          if (isGenerating()) return false;
          var b = sendButton(); sendLog('attempt-pointer2', describeBtn(b));
          if (!b) return false; pointerClick(b); return true; } },
      { name: 'refill-chars-click', run: function () {
          /* 字在框里发不出:逐字重填逼编辑器状态提交,再点发送;
             框里已无此文说明可能已发,不重填防重复 */
          if (isGenerating()) return false;
          var cc = composer();
          if (!cc || norm(composerText(cc)) !== norm(text)) return false;
          /* build435 不逐字重填(状态追加根源),只再点发送 */
          if (norm(composerText(cc)) === norm(text)) fillMatched431 = true;
          var b = sendButton(); sendLog('attempt-refill', describeBtn(b));
          /* 单次点击:pointer序列已含click,再b.click()会点到
             变身后的停止钮取消生成 */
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
          return false; } }
    ];
    var finished443 = false;
    function finish(ok, method, detail) {
      if (finished443) return; finished443 = true; /* 回执只发一次,停止/迟到验证不双报 */
      if (ok) qwNewRound443(); /* build443 发送成功=新一轮清锁存 */
      qwSendEnd443(inKey443); /* qw443 定案释放同轮在途登记 */
      if (!ok) daSendRelease347(sendKey431);
      sendLog(ok ? 'verified' : 'failed', 'method=' + method + ' ' + detail);
      post('sendResult', { turnId: turnId443, ok: ok, method: method, detail: detail });
      setTimeout(function () { scrapeMessages(true); }, 500);
    }
    /* Attempts exhausted is not yet failure: slow sites clear the composer
       / paint the bubble seconds later. Poll the multi-signal verify and
       keep scraping to native for ~8s before declaring failure -- a reply
       already on the page must never be marked 发送失败. */
    function loginFail443() {
      sendLog('login-required443', '发送中弹出登录框,明示失败');
      finish(false, 'login-required443',
        '未登录：网页版弹出登录框，消息没发出去，请先登录千问再重试');
      checkLogin();
    }
    function pollVerify(left) {
      var v = verified();
      if (!v && qwLoginModal443()) { loginFail443(); return; }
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
      if (epoch443 !== (window.__daSendEpoch443 || 0)) {
        finish(false, 'stopped443', '已停止，发送未完成'); return;
      }
      if (idx >= attempts.length) { pollVerify(18); return; }
      var v = verified();
      if (v && idx > 0) { finish(true, attempts[idx - 1].name, v); return; }
      if (!v && idx > 0 && qwLoginModal443()) { loginFail443(); return; } /* qw443 弹窗后不再多级点击 */
      /* build431 多级重试生成中会点停止取消生成:每级前查
         生成态,生成中只等不点,等满约32s走轮询定案。 */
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
      if (qwLoginModal443()) { loginFail443(); return; } /* qw443 等钮期弹窗即明示失败,不在弹窗后升级填字 */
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
          /* build435 框内已是原文不升级填字(防状态追加成多遍),
             只等钮/走attempts点钮Enter */
          var strat = (cc && norm(composerText(cc)) === norm(text))
            ? 'skip-idempotent435'
            : (cc ? setComposerValue(cc, text, fillStages[stage]) : 'none');
          if (cc && norm(composerText(cc)) === norm(text)) fillMatched431 = true;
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
  /* build443 定稿锁存(DeepSeek同病推广,按千问信号适配):
     gen原为瞬时!!stopButton()(类名未真机核对,语义扫描),
     定稿后残留enabled停止钮会把已done轮次拉回gen=1弹恢复
     提示。修:scrape定稿帧(gen真->假且末条助手)锁存12s,
     窗内isGenerating恒假;逃逸只认真新一轮(用户条数增加/
     桥发送成功/重新生成或编辑重发已点)或末条实质增长
     >定稿最大长64字。真生成中未定稿不受影响。 */
  var qwDone443 = { at: 0, cid: '', userN: 0, maxLen: 0 };
  var qwPrevGen443 = false, qwPrevCid443 = '', qwMaxLen443 = 0;
  var qwGrowth460 = { cid: '', userN: -1, len: 0, until: 0 };
  function qwDoneLatched443() {
    if (!qwDone443.at) return false;
    if (qwDone443.cid !== location.pathname ||
        Date.now() - qwDone443.at > 12000) {
      qwDone443.at = 0; return false;
    }
    return true;
  }
  function qwNewRound443() {
    qwDone443.at = 0; qwMaxLen443 = 0;
  }
  function qwGen443(messages) {
    var cid443 = location.pathname;
    if (qwPrevCid443 && qwPrevCid443 !== cid443) {
      qwNewRound443(); qwPrevGen443 = false;
    }
    qwPrevCid443 = cid443;
    var userN443 = 0, i443;
    for (i443 = 0; i443 < messages.length; i443++)
      if (messages[i443].role === 'user') userN443++;
    var last443 = messages[messages.length - 1];
    var lastLen443 = last443 && last443.role !== 'user'
      ? (last443.content || '').length +
        (last443.thinking || '').length : 0;
    if (qwDoneLatched443() &&
        (userN443 > qwDone443.userN ||
         lastLen443 > qwDone443.maxLen + 64))
      qwNewRound443();
    var gen443 = isGenerating() || daGrowth460(messages, qwGrowth460);
    if (gen443 && lastLen443 > qwMaxLen443)
      qwMaxLen443 = lastLen443;
    if (qwPrevGen443 && !gen443 && last443 &&
        last443.role !== 'user') {
      qwDone443 = { at: Date.now(), cid: cid443, userN: userN443,
        maxLen: Math.max(qwMaxLen443, lastLen443) };
      qwMaxLen443 = 0;
    }
    qwPrevGen443 = gen443;
    return gen443;
  }
  function stopButton() {
    /* build431 停止钮同排除历史:标题「停止生成」的会话不算生成中
       qw443 生成判定防卡住:disabled/aria-disabled 的停止钮
       残留(生成完未卸载)旧版仍算生成中,原生久挂生成态且
       心跳续命看门狗。真生成中的停止钮必可点,只认 enabled。
       千问停止钮类名未真机核对,不编造新类名;语义扫描补
       role=button 与 title,词面只认精确停止词。 */
    var cands = qAllUnion(CFG.stopSelectors || []);
    for (var i = 0; i < cands.length; i++) {
      var b = cands[i];
      if (visible(b) && btnEnabled(b) && !qwInHistory431(b) &&
          b.tagName !== 'A') return b;
    }
    var els = document.querySelectorAll('button, [role="button"]');
    for (var j = 0; j < els.length; j++) {
      var e = els[j];
      if (!visible(e) || !btnEnabled(e) || qwInHistory431(e)) continue;
      var lab = ((e.getAttribute && (e.getAttribute('aria-label') || '')) || '').trim();
      var ttl = ((e.getAttribute && (e.getAttribute('title') || '')) || '').trim();
      if (lab === '停止生成' || lab === '停止' || lab === '停止回答' ||
          ttl === '停止生成' || ttl === '停止' || ttl === '停止回答' ||
          /^stop( generating| response)?$/i.test(lab) ||
          /^stop( generating| response)?$/i.test(ttl) ||
          txt(e).trim() === '停止生成') return e;
    }
    return null;
  }
  function isGenerating() {
    if (qwDoneLatched443()) return false; /* build443 定稿锁存 */
    return !!stopButton();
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
      if (!title || CFG.convSkip.indexOf(title) >= 0) continue;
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

  function thinkingOf(aiEl) {
    if (CFG.name === '千问') {
      /* 思考头与思考正文常是同类名(thinking-*)的兄弟节点,
         q() 首命中只拿排在前面的思考头,剥掉「思考已完成」后恒空,
         正文段永远刮不到。改并集取最外层逐段拼:整容器命中时与
         旧版一致,头/正文分体或多段思考时全收;纯思考头段与重复
         副本段丢弃,不把标题/双份塞进思考区。 */
      var partsK = [], seenK = {};
      domSort(outermost(qAllUnion(CFG.thinkingSelectors, aiEl)))
        .forEach(function (elK) {
          var pK = toMarkdown(elK).trim();
          if (!pK || seenK[pK]) return;
          if (/^(深度思考|思考过程|思考已完成|已思考[^\n]*|Thinking[^\n]*)$/i.test(pK)) return;
          seenK[pK] = 1; partsK.push(pK);
        });
      return partsK.join('\n\n')
        .replace(/^(深度思考|思考过程|思考已完成|已思考[^\n]*|Thinking[^\n]*)\n?/i, '').trim();
    }
    var el = q(CFG.thinkingSelectors, aiEl);
    if (!el) return '';
    var t = toMarkdown(el);
    return t.replace(/^(深度思考|思考过程|思考已完成|已思考[^\n]*|Thinking[^\n]*)\n?/i, '').trim();
  }
  /* Search status ("搜索到 4 个网页") is citation info, not body text. */
  function searchInfoOf(aiEl) {
    try {
      var els = aiEl.querySelectorAll('div, span, p, a, button');
      for (var i = 0; i < els.length; i++) {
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
     is chrome, not a message . */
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
        var tt = txt(ths[ti]);
        if (tt.length > 60 || !/^(已思考|深度思考|思考过程|思考已完成|Thinking|Thought)/.test(tt)) continue;
        /* build225:旧版爬到含 markdown 的祖先就整块删——思考头直挂
           segment 时祖先=整条助手(含正文),正文被连带删空。只删
           思考容器本体(class 带 think/reason)或只包思考头的窄包装,
           绝不删含正文的祖先。 */
        var anc = ths[ti];
        for (var up = 0; up < 3 && anc.parentElement && anc.parentElement !== clone; up++) {
          var par = anc.parentElement;
          var parCls = String(par.className || '');
          if (/think|reason|thought/i.test(parCls)) { anc = par; break; }
          if (txt(par).length > tt.length + 24) break;
          anc = par;
        }
        if (anc !== clone && anc.parentElement) drop(anc);
      }
    } catch (e) {}
    /* qw443 追问建议容器整块摘除(类名语义或以「猜你想问」
       开头),防选项钮保留后把建议芯片混进正文;正文里只是
       提到猜你想问的长文不摘(只认开头且整块较短)。 */
    try {
      var sugs443 = clone.querySelectorAll('div, section, ul');
      for (var si443 = sugs443.length - 1; si443 >= 0; si443--) {
        var se443 = sugs443[si443];
        var sc443 = String(se443.className || '');
        var stx443 = txt(se443);
        if (/(?:^|\n)\s*(?:[A-H][.、)）:：]|[(（][A-H][)）])\s*\S/.test(stx443))
          continue; /* 含真选项行的容器不整块删 */
        if (/suggest|recommend|follow[-_]?up|guess[-_]?question|related[-_]?question/i
              .test(sc443) ||
            (stx443.length <= 600 &&
             stx443.replace(/^\s+/, '').indexOf('猜你想问') === 0))
          drop(se443);
      }
    } catch (e443s) {}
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
    var whole = toMarkdown(clone);
    var blocks = outermost(qAllUnion(CFG.contentSelectors, clone));
    blocks = blocks.filter(function (b) { return b !== clone; });
    if (blocks.length) {
      var parts = domSort(blocks).map(function (b) { return toMarkdown(b); })
        .filter(function (t) { return t; });
      if (parts.length) {
        var joined = parts.join('\n\n');
        if (joined.length >= whole.length * 0.6) {
          /* qw443 选项芯片常在 markdown 块外(同组兄弟钮),
             块拼接达标就返回会把 A/B/C 选项整段丢掉;
             whole 里有 joined 没有的选项行时整段直出 */
          var opt443 = whole.split('\n').filter(function (ln443) {
            return /^[A-Da-d][.、）)]\s*\S/.test(ln443.trim());
          });
          var lost443 = opt443.some(function (ln443) {
            return joined.indexOf(ln443.trim()) < 0;
          });
          if (!lost443) return joined;
        }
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
      var bestRoot443=null;
      for (var i=0;i<roots.length;i++){
        if (!visible(roots[i])) continue;
        var cards = sourceCardsIn(roots[i]);
        var rich = cards.filter(function(c){return c.snippet||c.date;}).length;
        if (cards.length>best.length && rich>0) {
          best=cards; bestRoot443=roots[i];
        }
      }
      return { cards: best, root: bestRoot443 };
    }
    var pre = panelCards();
    if (pre.cards.length) {
      post('sourcesDetail',{index:idx,sources:pre.cards}); return;
    }
    var chip=null, els=blk.querySelectorAll('div,span,button,a');
    for (var i=0;i<els.length;i++){
      var tx=txt(els[i]);
      if (tx.length<=40 && /(\d+\s*个网页|搜索到\s*\d+|参考来源|引用来源)/.test(tx)) { chip=els[i]; break; }
    }
    if (!chip) { post('sourcesDetail',{index:idx,sources:sourcesOf(blk)}); return; }
    clickEl(chip);
    var tries=0;
    (function poll(){
      var panel443=panelCards();
      var cards=panel443.cards;
      if (cards.length || ++tries>10){
        post('sourcesDetail',{index:idx,sources:cards.length?cards:sourcesOf(blk)});
        /* qw443 关面板只在来源面板根内找关闭钮:旧版全局
           首个「关闭/×」可能是登录弹窗或别的浮层,刮完
           来源顺手把登录框关掉 */
        var closeRoot443 = panel443.root;
        var btns = closeRoot443 && closeRoot443.querySelectorAll
          ? closeRoot443.querySelectorAll('button,[role="button"]')
          : [];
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
      /* qw443 组选择器没命中时旧版一路爬到整表,严格标记
         的上一轮同角色媒体会被本条纯文字轮次串走。祖先
         内出现另一条同角色正文块即停,不跨轮找媒体 */
      var sameRole443 = qAllUnion(
        (CFG.userSelectors || []).concat(CFG.aiSelectors || []), n)
        .filter(function (g443) {
          return g443 !== el &&
            !(el && el.contains && el.contains(g443)) &&
            !(g443.contains && el && g443.contains(el)) &&
            roleOf(g443) === role;
        });
      if (sameRole443.length) break;
      var cand = attachmentsOf(n, role, true);
      if (cand.length) return cand;
      n = n.parentElement;
    }
    return atts;
  }
  /* qw443 附件地址归一:data-src/data-url 常是相对路径,
     原生拿相对串下载/预览必失败;javascript: 不是附件
     地址一律丢弃,不进原生下载队列 */
  function qwAbsUrl443(u) {
    u = String(u || '').trim();
    if (!u || /^javascript:/i.test(u)) return '';
    if (/^(https?:|data:|blob:)/i.test(u)) return u;
    try { return new URL(u, location.href).href; }
    catch (e443u) { return ''; }
  }
  function attachmentsOf(el, role, strict340) {
    var out = [], seenA = {}, seenUrl443 = {};
    function push(a) {
      /* 同一地址被 img 与外层 a 各刮一份时只留一份 */
      if (a.url && seenUrl443[a.url]) return;
      var k = a.kind + '|' + (a.url || a.name || '');
      if (seenA[k]) return; seenA[k] = 1;
      if (a.url) seenUrl443[a.url] = 1;
      out.push(a);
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
      vsrc = qwAbsUrl443(vsrc);
      var blob = /^(blob|data):/i.test(vsrc);
      var cover443 = qwAbsUrl443(
        vd.poster || vd.getAttribute('poster') || '');
      if (/^data:/i.test(cover443) && cover443.length > 200000)
        cover443 = ''; /* 巨型 data 封面不进刮取载荷 */
      push({ kind: 'video', name: (vd.getAttribute && vd.getAttribute('title')) || '视频',
             url: blob ? '' : vsrc, cover: cover443,
             blob: blob || !vsrc });
    }
    /* qw443 音频元素旧版整类漏刮:生成/上传的语音只剩
       正文,原生无附件可播可下。语义标签直认,不猜类名 */
    var auds443 = el.querySelectorAll('audio');
    for (var av443 = 0; av443 < auds443.length && out.length < 10;
         av443++) {
      var ad443 = auds443[av443];
      if (inMenuOverlay(ad443) ||
          !mediaOwns340(ad443, el, role, strict340)) continue;
      var asrc443 = ad443.currentSrc || ad443.src ||
        ad443.getAttribute('data-src') || '';
      if (!asrc443 && ad443.querySelector) {
        var asEl443 = ad443.querySelector('source');
        if (asEl443)
          asrc443 = asEl443.src || asEl443.getAttribute('src') || '';
      }
      asrc443 = qwAbsUrl443(asrc443);
      var ablob443 = /^(blob|data):/i.test(asrc443);
      push({ kind: 'audio',
             name: (ad443.getAttribute &&
               ad443.getAttribute('title')) || '音频',
             url: ablob443 ? '' : asrc443, cover: '',
             blob: ablob443 || !asrc443 });
    }
    var imgs = el.querySelectorAll('img[src], img[data-src]');
    for (var i = 0; i < imgs.length && out.length < 10; i++) {
      var im = imgs[i];
      if (inMenuOverlay(im) || !mediaOwns340(im, el, role, strict340)) continue;
      var src = qwAbsUrl443(
        im.currentSrc || im.src || im.getAttribute('data-src') || '');
      if (!src || src.length > 8192) continue;
      var cls = (im.className && im.className.baseVal !== undefined) ? im.className.baseVal : (im.className || '');
      if (/avatar|emoji|favicon/i.test(cls) ||
          /\/avatar|favicon/i.test(src)) continue;
      /* qw443 思考区/来源列表里的小图(站点图标)不是
         本条附件,不跟正文图一起进原生附件组 */
      try {
        if (im.closest &&
            im.closest((CFG.thinkingSelectors || []).join(',') +
              ', [class*="source-list"], [class*="sources-list"], ' +
              '[class*="reference-list"], [class*="search-result"]'))
          continue;
      } catch (e443i) {}
      var rect = im.getBoundingClientRect ? im.getBoundingClientRect() : { width: 0, height: 0 };
      if (rect.width && rect.width < 32 && rect.height < 32) continue;
      if (rect.width && rect.width <= 40 && rect.height <= 40 &&
          im.closest && im.closest('a[href]') &&
          /icon|logo/i.test(cls + ' ' +
            (im.getAttribute('alt') || ''))) continue;
      if (/^(data|blob):/i.test(src)) {
        if (/^data:/i.test(src) && src.length < 1500000) {
          push({ kind: 'image', name: im.getAttribute('alt') || '图片', url: src, cover: '' });
        } else {
          var cached = imgDataCache[src];
          if (cached && cached !== 'pending' && cached.indexOf('fail')!==0 && cached.indexOf('oversized:')!==0)
            push({ kind: 'image', name: im.getAttribute('alt') || '图片', url: cached, cover: '' });
          else { convertImg(im, src);
                 push({ kind: 'image', name: im.getAttribute('alt') || '图片', url: '', cover: '', blob: true, oversized: !!(cached && cached.indexOf('oversized:') === 0), link: /^https?:/i.test(src) ? src : '' }); }
        }
        continue;
      }
      push({ kind: 'image', name: im.getAttribute('alt') || '图片', url: src, cover: '' });
    }
    var files = el.querySelectorAll('a[download], a[href], [class*="file-card"], [data-testid*="file"], [class*="attachment"], [class*="document"], [data-url], [data-href], [data-download-url], button[aria-label*="下载"], button[aria-label*="download" i], [role="button"]');
    for (var j = 0; j < files.length && out.length < 10; j++) {
      var fe = files[j];
      if (inMenuOverlay(fe) || !mediaOwns340(fe, el, role, strict340)) continue;
      var href = qwAbsUrl443(fe.href ||
        fe.getAttribute('data-download-url') ||
        fe.getAttribute('data-url') ||
        fe.getAttribute('data-href') || '');
      if (!href && fe.querySelector) {
        var innerA460 = fe.querySelector(
          'a[href], [data-download-url], [data-url], [data-href]');
        if (innerA460) href = qwAbsUrl443(innerA460.href ||
          innerA460.getAttribute('data-download-url') ||
          innerA460.getAttribute('data-url') ||
          innerA460.getAttribute('data-href') || '');
      }
      var dl = fe.getAttribute && fe.getAttribute('download');
      var cardText460 = txt(fe);
      var nameM460 = cardText460.match(
        /[^\s\/\\]{1,80}\.(pdf|docx?|xlsx?|pptx?|zip|rar|7z|tar|gz|txt|md|csv|json|mp3|wav|m4a|aac|ogg|flac|mp4|mov|webm|png|jpe?g|gif|webp|epub)\b/i);
      var sizeM460 = cardText460.match(
        /(\d+(?:\.\d+)?\s*(?:B|KB|MB|GB))\b/i);
      var isCard460 = /file-card|attachment|document/i
        .test(String(fe.className || '') + ' ' +
          ((fe.getAttribute && fe.getAttribute('data-testid')) || ''));
      var hrefIsFile460 = /\.(pdf|docx?|xlsx?|pptx?|zip|rar|7z|tar|gz|txt|md|csv|json|mp3|wav|m4a|ogg|flac|mp4|mov|webm|png|jpe?g|gif|webp|epub)(\?|#|$)/i
          .test(href) || /\/download(\/|\?|$)|download=1/i.test(href);
      var isFile = (dl !== null && dl !== undefined && !!nameM460) ||
        hrefIsFile460 || (isCard460 && !!nameM460) ||
        (!!nameM460 && !!sizeM460) ||
        (!!nameM460 && /下载|download/i.test(
          (fe.getAttribute && fe.getAttribute('aria-label')) || ''));
      if (!isFile) continue;
      var t = (nameM460 && nameM460[0]) || dl || '';
      if (!t || /^(下载|附件|文件|查看|预览|Download)$/i.test(t.trim())) {
        try {
          var base443 = decodeURIComponent(
            href.split(/[?#]/)[0].split('/').pop() || '');
          if (base443) t = base443;
        } catch (e443n) { daDiag460('qw-file-name', e443n); }
      }
      if (!t) t = '附件';
      var kind443 = /\.(mp3|wav|m4a|ogg|flac)(\?|#|$)/i.test(t + href)
        ? 'audio'
        : /\.(mp4|mov|webm)(\?|#|$)/i.test(t + href) ? 'video'
        : /\.(png|jpe?g|gif|webp)(\?|#|$)/i.test(t + href) ? 'image'
        : 'file';
      /* 无 href 的生成文件卡不丢:blob 占位明示,原生点开走
         网页下载/WKDownload,不静默消失 */
      push({ kind: kind443, name: t.slice(0, 80), url: href,
             cover: '', size: sizeM460 ? sizeM460[1].replace(/\s+/g, '') : '',
             mime: daMime460(t),
             blob: !href || /^(blob|data):/i.test(href) });
    }
    return out;
  }
  function likeState(aiEl) {
    var like = findBtn(CFG.likeSelectors, CFG.likeWords, aiEl), dislike = findBtn(CFG.dislikeSelectors, CFG.dislikeWords, aiEl);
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
      var uc = collapseRepeat(toMarkdown(el));
      var uatt = ownAttachments340(el, blk, 'user');
      if (!uc && !uatt.length) return null; /* attachment-only turns stay */
      return { el: el, blk: blk, msg: { role: 'user', content: uc, thinking: '', sources: [],
                              attachments: uatt } };
    }
    var ac = contentOf(el);
    /* avatar name row scraped into body leading exact-name line
       is chrome; name-only content drops in scrapeMessages filter */
    if (CFG.name && ac.indexOf(CFG.name + '\n') === 0)
      ac = ac.slice(CFG.name.length + 1).trim();
    ac = ac.replace(/^(思考已完成|已思考[^\n]*|深度思考|思考过程)\n+/, '').trim();
    /* qw443 选项芯片在正文块外、组容器内时 contentOf(el)
       收不到:只在组容器(已有 groupSelectors 命中,不猜新
       类名)内补收正文块外的非操作钮行,追问建议容器与
       操作/开关/下载类钮一律不补,已有行不重复 */
    try {
      if (blk && blk !== el && matchesAny(blk, CFG.groupSelectors) &&
          blk.querySelectorAll) {
        var chipLines443 = [];
        var chipEls443 = blk.querySelectorAll(
          'button, [role="button"]');
        for (var ci443 = 0; ci443 < chipEls443.length; ci443++) {
          var ce443 = chipEls443[ci443];
          if (el.contains && el.contains(ce443)) continue;
          if (qwIsSuggestion431(ce443)) continue;
          var ct443 = txt(ce443).replace(/\s+/g, ' ').trim();
          if (!ct443 || ct443.length > 500) continue;
          if (ct443 === '猜你想问' || isActionOnly(ct443) ||
              isMenuChromeCombo(ct443, true)) continue;
          if (/^(下载|预览|查看大图|播放|暂停|深度思考|联网搜索|AI搜索|搜索)$/
                .test(ct443)) continue;
          if (/^(已思考|思考|搜索到\s*\d+\s*个网页|\d+\s*个网页|参考来源|引用来源)/
                .test(ct443)) continue;
          if (/^\[?\d{1,3}\]?$/.test(ct443)) continue;
          if ((CFG.sendWords || []).indexOf(ct443) >= 0 ||
              (CFG.stopWords || []).indexOf(ct443) >= 0 ||
              (CFG.loginWords || []).indexOf(ct443) >= 0 ||
              (CFG.newWords || []).indexOf(ct443) >= 0) continue;
          if (ac.indexOf(ct443) >= 0 ||
              chipLines443.indexOf(ct443) >= 0) continue;
          chipLines443.push(ct443);
        }
        if (chipLines443.length)
          ac = (ac ? ac + '\n\n' : '') + chipLines443.join('\n');
      }
    } catch (e443c) {}
    var atts340 = ownAttachments340(el, blk, 'assistant');
    if (!ac && !thinkingOf(blk) && !atts340.length) return null;
    var st = likeState(blk);
    ac = daAppendOptions460(ac, blk || el);
    return { el: el, blk: blk, msg: { role: 'assistant', content: ac, thinking: thinkingOf(blk),
                            sources: sourcesOf(blk), searchInfo: searchInfoOf(blk),
                            attachments: (function(){ var at=atts340;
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
        '分享', '朗读', '复制', '重新生成'],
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
        for (var j = 0; j < btns.length; j++) {
          /* qw443 A/B/C 选项钮是正文不是 chrome,不计入钮文
             占比,防整条选项回复被结构兜底丢弃 */
          if (/^[A-Da-d][.、）)]/.test(txt(btns[j]).trim())) continue;
          btnTextLen += txt(btns[j]).length;
        }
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
        '下载应用', '登录', '新对话', '消息', '发送消息'],
        CFG.textSkipWords || []);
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
        if (r.bottom < (CFG.textTopSkip || 64)) continue; /* fixed header zone (标题行) */
        if (r.top > vh - 96) continue;               /* composer/bottom nav */
        var fs = 16;
        try { fs = parseFloat(daStyle346(el).fontSize) || 16; } catch (e) {}
        /* qw443 列表项(选项行)字号常小于正文,放宽到 11;
           角色不按横向位置猜:短选项行居中/偏右会被误判
           用户条,列表项默认助手,仅用户容器内才算用户。 */
        var inLi443 = !!(el.closest && el.closest('li'));
        if (fs < (inLi443 ? 11 : 12.5)) continue;    /* captions/meta */
        var cx = (r.left + r.right) / 2;
        var role = cx > vw * 0.58 ? 'user' : 'assistant';
        if (inLi443) {
          role = 'assistant';
          try {
            if (el.closest((CFG.userSelectors || []).join(',')))
              role = 'user';
          } catch (e443l) {}
        }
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
  /* build431 猜你想问追问建议不是用户消息:建议容器类名
     (suggest/recommend/follow-up)或含「猜你想问」标题的
     祖先内的条目整条排除;真用户轮
     不受影响。 */
  function qwIsSuggestion431(el) {
    if (!el) return false;
    if (el.closest && el.closest(
        '[data-role="user"], [class*="user-message"]'))
      return false;
    var n = el;
    for (var d = 0; d < 7 && n && n !== document.body; d++) {
      var cls = String((n.className && n.className.baseVal !== undefined
        ? n.className.baseVal : n.className) || '');
      if (/suggest|recommend|follow[-_]?up|guess[-_]?question|related[-_]?question/i
            .test(cls)) return true;
      if (d > 0 && n.querySelectorAll) {
        var t = txt(n);
        if (t.length < 600 && t.indexOf('猜你想问') >= 0) return true;
      }
      n = n.parentElement;
    }
    return false;
  }
  function messageSnapshot() {
    var users = [], assistants = [];
    /* qw443 发送验真快照收紧:嵌套命中(user-message
       内含 user-content)旧版同条计两次,计数增长可被渲染
       时机伪造;隐藏副本(display:none/opacity0)迟到渲染
       同样伪造增长。剪嵌套+只计可见,与刮取 visibleOnly
       同口径。 */
    var uf = pruneNested(qAllUnion(CFG.userSelectors || []));
    uf.forEach(function (el) {
      if (visible(el) && !inMenuOverlay(el) && !qwIsSuggestion431(el))
        users.push(txt(el)); });
    var af = pruneNested(qAllUnion(CFG.aiSelectors || []));
    af.forEach(function (el) {
      if (visible(el) && !inMenuOverlay(el) && !qwIsSuggestion431(el))
        assistants.push(txt(el)); });
    if (!users.length || !assistants.length) {
      var needUsers = !users.length, needAssistants = !assistants.length;
      textBlockEntries().forEach(function (x) {
        /* qw443 兜底路同样排除追问建议,防建议文冒充用户条
           伪造发送成功(选择器路已有此过滤,兜底路漏了) */
        if (qwIsSuggestion431(x.el)) return;
        if (x.role === 'user' && needUsers) users.push(x.text);
        if (x.role === 'assistant' && needAssistants) assistants.push(x.text);
      });
      if (users.length && assistants.length)
        return { users: users, assistants: assistants, generating: isGenerating() };
      structuralBubbles().forEach(function (x) {
        if (qwIsSuggestion431(x.el)) return; /* qw443 同上 */
        if (x.role === 'user' && needUsers) users.push(txt(x.el));
        if (x.role === 'assistant' && needAssistants) assistants.push(txt(x.el));
      });
    }
    return { users: users, assistants: assistants, generating: isGenerating() };
  }

  function scrapeMessages(force) {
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
      if (aiEl && roleOf(aiEl) === 'user') { if (!userEl) userEl = aiEl; aiEl = null; }
      if (userEl && roleOf(userEl) === 'assistant' && !aiEl) { aiEl = userEl; userEl = null; }
      if (userEl && aiEl && userEl === aiEl) aiEl = null;
      if (userEl && aiEl && userEl.contains && userEl.contains(aiEl)) aiEl = null;
      if (userEl && aiEl && aiEl.contains && aiEl.contains(userEl)) userEl = null;
      if (userEl) { var ue = entryOf(userEl, 'user'); if (ue) groupEntries.push(ue); }
      if (aiEl) { var ae = entryOf(aiEl, 'assistant'); if (ae) groupEntries.push(ae); }
    });
    /* path 2: standalone blocks, union of block+user+ai selectors, DOM order */
    var blockEls = visualSort(pruneNested(qAllUnion(
      (CFG.blockSelectors || []).concat(CFG.userSelectors || [], CFG.aiSelectors || []))));
    var blockEntries = [];
    blockEls.forEach(function (el) {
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
    var preFilter435 = entries.slice(); /* build435 过滤前留底救援 */
    /* hidden desktop copies (Doubao keeps one) would double every turn */
    if (CFG.visibleOnly)
      entries = entries.filter(function (e) { return visible(e.el); });
    /* action-row chrome scraped as a message (分享 bubble): a turn
       whose whole content is one action word is not a message */
    entries = entries.filter(function (e) {
      var c = (e.msg.content || '').trim();
      if (e.el && inMenuOverlay(e.el)) return false;
      if (e.msg.role === 'user' && e.el && qwIsSuggestion431(e.el))
        return false; /* build431 追问建议不进用户条 */
      if (c === '猜你想问') return false;
      if (e.msg.role !== 'user' &&
          (isActionOnly(c) || isMenuChromeCombo(c, true))) return false;
      if (e.msg.role === 'user' && isMenuChromeCombo(c, false))
        return false;
      if (CFG.name && c === CFG.name) return false; /* avatar name row */
      return true;
    });
    /* build435 新会话跳/chat/...后组2(U1/A1)块2,
       消息却0——visibleOnly/浮层/建议过滤把真轮次全灭,回复
       刮不回、pending永不确认。过滤后缺角色而过滤前有带正文
       真条时救援该角色(仍排除纯操作词/站名),组有U/A消息不为0。 */
    (function () {
      var have435 = roles(entries);
      var rescued435 = 0;
      preFilter435.forEach(function (e) {
        var c435 = (e.msg.content || '').trim();
        if (!c435 || c435 === CFG.name || isActionOnly(c435)) return;
        if (e.msg.role === 'user' && have435.u > 0) return;
        if (e.msg.role !== 'user' && have435.a > 0) return;
        if (entries.indexOf(e) >= 0) return;
        entries.push(e); rescued435++;
        if (e.msg.role === 'user') have435.u++; else have435.a++;
      });
      if (rescued435) diagParts.push('build435过滤救援' + rescued435);
    })();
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
    var gen = qwGen443(messages); /* build443 定稿锁存/逃逸 */
    messages = daMergeVirtual460(messages, location.pathname);
    messages.forEach(function (m460, i460) {
      m460.messageId = (m460.role === 'user' ? 'u_' : 'a_') + i460;
    });
    daNormAtts460(messages);
    var payload = { list: messages, conversationId: location.pathname, generating: gen,
                    cloud: checkCloud() };
    var h = hash(payload.conversationId + '|' + (gen ? 1 : 0) + '|' +
      messages.map(function (m460) {
        return m460.role + ':' + hash(m460.content || '') + ':' +
          hash(m460.thinking || '') + ':' +
          (m460.attachments || []).map(function (a460) {
            var u460 = a460.url || '';
            return a460.kind + '/' + (a460.name || '') + '/' +
              u460.length + '/' + hash(u460.slice(0, 64) +
              u460.slice(-64)) + '/' + (a460.blob ? 1 : 0) + '/' +
              (a460.oversized ? 1 : 0);
          }).join(',') + ':' + (m460.liked ? 1 : 0) +
          (m460.disliked ? 1 : 0);
      }).join(';'));
    if (force || h !== lastMsgHash) { lastMsgHash = h; post('messages', payload); }
    var diag = CFG.name + ' 刮取 ' + diagParts.join(' · ') +
      ' · 消息' + messages.length + ' · 输入框' + (composer() ? '有' : '无') +
      ' · 登录拦截' + (loginBlocked() ? '有' : '无') + ' · ' + location.pathname;
    if (diag !== lastDiag) { lastDiag = diag; post('diagnostic', diag); }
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
  /* build431 游客判定:游客页也有输入框,旧版有 composer 即判已登录;
     密码证据永远等不到。游客形态=可见精确「登录」钮
     (顶栏/侧栏底/弹窗,排除历史标题)且无头像/账号入口;
     手机号+获取验证码弹窗在场直接判未登录。 */
  /* 千问游客判定收紧(未真机核对,保守口径):旧版——
     登录钮只认顶栏/底栏/弹窗且排除 aside/nav(侧栏登录钮恰在
     aside 里被排除),任意 avatar 图(助手头像)又当已登录证据,
     两头漏判后 composer 在场即假报已登录。现:登录钮认整词
     词表含侧栏位置(只排除历史会话行/消息区),已登录只认
     账号语义入口(个人中心/账号/退出登录/user-avatar),泛
     avatar 不算;无明确证据 state=-1 未知,永不假报已登录。 */
  /* qw443 登录弹窗在场判定(与游客判定分开):千问游客可聊,
     侧栏「登录」钮在场不拦发送(防误杀游客发送/未知态);
     但登录弹窗真弹出(阿里 SSO iframe 可见,或弹窗内手机号/
     密码/扫码登录表单)说明页面已要求登录,此时发送必然
     发不出——旧版照常多级尝试+轮询约 20 秒才笼统报失败,
     原生乐观气泡久挂「仍在发送中」。弹窗在场即明示失败
     回滚,用户登录后可重试。选择器只用 build438 实证的
     passport iframe 与通用表单语义,不编造千问类名。 */
  /* qw443 登录 iframe 只认 passport/login 主机或路径段
     (build438 实证 passport.qianwen.com);旧版 aliyun/
     taobao/alibaba 子串任意命中,页面里无关的阿里系
     iframe(验证码/嵌入内容)也会被当登录弹窗拦发送 */
  function qwLoginFrame443(src) {
    try {
      var u443 = new URL(src, location.href);
      return /(^|\.)passport\./i.test(u443.hostname) ||
        /(^|\.)login\./i.test(u443.hostname) ||
        /\/(passport|login)(\/|$)/i.test(u443.pathname);
    } catch (e443f) { return false; }
  }
  function qwLoginModal443() {
    try {
      var frames = document.querySelectorAll('iframe');
      for (var i = 0; i < frames.length; i++) {
        var src = '';
        try { src = frames[i].src || frames[i].getAttribute('src') || ''; }
        catch (e) {}
        if (!qwLoginFrame443(src)) continue;
        var r = frames[i].getBoundingClientRect();
        if (r.width >= 40 && r.height >= 40 && visible(frames[i]))
          return true;
      }
      var inputs = document.querySelectorAll(
        'input[type="tel"], input[type="password"], ' +
        'input[placeholder*="手机号"]');
      for (var j = 0; j < inputs.length; j++) {
        if (!visible(inputs[j])) continue;
        var box = inputs[j].closest &&
          inputs[j].closest('[role="dialog"], [aria-modal="true"], ' +
            '[class*="modal"], [class*="login"], [class*="popup"]');
        if (!box) continue;
        var bt = txt(box);
        if (/验证码|短信登录|扫码登录|手机号登录|登录千问|密码登录/
              .test(bt)) return true;
      }
      var dialogs = document.querySelectorAll(
        '[role="dialog"], [aria-modal="true"]');
      for (var k = 0; k < dialogs.length; k++) {
        if (!visible(dialogs[k])) continue;
        var dt = txt(dialogs[k]);
        if (dt.length <= 1200 &&
            /扫码登录|手机号登录|短信登录|验证码登录/.test(dt))
          return true;
      }
    } catch (e443m) {}
    return false;
  }
  /* qw443 同轮发送在途登记:daSendOnce347 只有 3 秒短窗,
     一次发送确认最长约 20 秒(等钮+多级尝试+轮询),原生
     卡住恢复/重试若在 3 秒后同 turnId 再发,旧版与在途
     发送并发跑:首发已清空输入框时二发会重填再发一遍。
     同键在途时二发排队等首发定案,再按页面实况决定
     already-sent 或真发,永不并发、永不假报成功。登记
     45 秒自动过期防异常泄漏锁死。 */
  function qwSendBegin443(key) {
    if (!key) return true;
    var m = window.__daSendInFlight443 ||
      (window.__daSendInFlight443 = {});
    var at = m[key];
    if (at && Date.now() - at < 45000) return false;
    m[key] = Date.now();
    return true;
  }
  function qwSendEnd443(key) {
    try {
      if (key && window.__daSendInFlight443)
        delete window.__daSendInFlight443[key];
    } catch (e) {}
  }
  function qwSendKey443(text, sig, turnId) {
    return turnId ? 't:' + turnId
      : 'x:' + String(text || '').replace(/\s+/g, ' ').trim() +
        '|' + (sig || '');
  }
  function qwAcct443() {
    /* build443 千问账号探针收紧(全靠账号入口判已登录,风险
       最高):泛aria含账号/账户可能是游客也可见的设置入口,
       user-avatar可能是游客占位头像,都不单独算强证据。
       只认:退出登录/个人中心整词入口,或user-avatar内含真
       头像图(img可见且有src)且不在消息/历史区、自身文本
       不含登录字样。无明确证据checkLogin报unknown不报
       已登录,配合宿主上次已知确认中,不反复提示。 */
    try {
      var els = document.querySelectorAll(
        '[aria-label*="个人中心"], [aria-label*="退出登录"]');
      for (var i = 0; i < els.length; i++) {
        if (!visible(els[i])) continue;
        if (els[i].closest &&
            els[i].closest('a[href*="/chat/"], ' +
              '[class*="message-item"], [data-role], ' +
              '.markdown')) continue;
        var r = els[i].getBoundingClientRect();
        if (r.width <= 160 && r.height <= 96) return true;
      }
      var avs = document.querySelectorAll('[class*="user-avatar"]');
      for (var a = 0; a < avs.length; a++) {
        var av = avs[a];
        if (!visible(av)) continue;
        if (av.closest &&
            av.closest('a[href*="/chat/"], ' +
              '[class*="message-item"], [data-role], ' +
              '.markdown')) continue;
        if (/登录|注册/.test(txt(av))) continue;
        var img = av.querySelector ? av.querySelector('img') : null;
        var src = img ? (img.currentSrc || img.src || '') : '';
        if (img && visible(img) && src &&
            !/^(data:image\/svg|about:blank)/i.test(src)) {
          var ar = av.getBoundingClientRect();
          if (ar.width <= 96 && ar.height <= 96) return true;
        }
      }
      var btns = document.querySelectorAll('button, [role="button"], a');
      for (var j = 0; j < btns.length; j++) {
        var t = (btns[j].textContent || '').replace(/\s+/g, '');
        if ((t === '退出登录' || t === '个人中心') && visible(btns[j]) &&
            !(btns[j].closest &&
              btns[j].closest('a[href*="/chat/"], ' +
                '[data-role], .markdown')))
          return true;
      }
    } catch (e) {}
    return false;
  }
  function qwGuestLogin431() {
    try {
      /* qw443 账号强证据优先:已登录用户打开绑手机/改密
         弹窗同样有手机号+验证码,旧版先查手机号直接判
         游客,把已登录打回未登录;真登录弹窗由
         qwLoginModal443 单独拦发送,不靠游客判定 */
      if (qwAcct443()) return false;
      var tels = document.querySelectorAll(
        'input[type="tel"], input[placeholder*="手机号"]');
      for (var j = 0; j < tels.length; j++) {
        if (!visible(tels[j])) continue;
        var box = tels[j].closest &&
          tels[j].closest('[role="dialog"], [class*="modal"], [class*="login"]');
        var scopeText = box ? txt(box) : txt(tels[j].parentElement);
        if (/验证码|短信登录|获取验证码|扫码登录/.test(scopeText || ''))
          return true;
      }
      var WORDS = { '登录': 1, '登录/注册': 1, '立即登录': 1,
        '手机号登录': 1, '扫码登录': 1, '登录千问': 1,
        '免费登录': 1, '注册/登录': 1 };
      var els = document.querySelectorAll(
        'button, [role="button"], a, div, span');
      for (var i = 0; i < els.length; i++) {
        var el = els[i];
        var t = (el.textContent || '').replace(/\s+/g, '');
        if (!WORDS[t] || el.children.length > 2) continue;
        if (!visible(el)) continue;
        /* 只排除历史会话行与消息正文区;侧栏/顶栏/底栏的登录
           钮正是游客证据,不再整片排除 aside/nav */
        if (el.closest && el.closest(
            'a[href*="/chat/"], ' +
            '[class*="message-item"], [data-role], ' +
            '.markdown')) continue;
        var r = el.getBoundingClientRect();
        if (r.width >= 24 && r.width <= 240 &&
            r.height >= 16 && r.height <= 72) return true;
      }
      return false;
    } catch (e) { return false; }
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
    var onLoginPage = /login|sign-in|signin|auth/.test(location.pathname);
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
    var guest431 = qwGuestLogin431();
    var acct443 = qwAcct443();
    /* 千问保守判定:游客形态=未登录;账号入口在场无密码=已
       登录;密码框/登录页无输入框=未登录;其余(只有输入框/
       气泡,游客同样有)一律未知 -1,不假报已登录。未知不拦
       刮取(游客可聊),原生探针同口径复核。 */
    var state286 = guest431 ? 0
      : acct443 ? 1 /* 账号入口在场时改密弹窗的密码框不打回未登录 */
      : ((pwd || (onLoginPage && !hasComposer)) ? 0 : -1);
    /* 降噪:diag/needLogin/loggedIn只在登录态翻转时post,
       不再loggedIn每3秒/needLogin每8秒重发刷原生日志 */
    var flipped286 = window.__daLoginState286 !== state286;
    if (flipped286) {
      window.__daLoginState286 = state286;
      post('diagnostic', 'build286 登录态判定 ' + CFG.name + ' state=' + state286 +
        ' composer=' + (hasComposer ? 1 : 0) + ' ev289=' + (chatEv289 ? 1 : 0) + ' pwd=' + (pwd ? 1 : 0) +
        ' loginBtn=' + (loginBtn ? 1 : 0) + ' guest431=' + (guest431 ? 1 : 0) +
        ' acct443=' + (acct443 ? 1 : 0) + ' path=' + location.pathname);
    }
    if (state286 === 0) {
      daEnsureLoginPoll347(); /*347 未登录恢复轮询*/
      if (flipped286) post('needLogin', {});
      /* qw443 千问游客可聊:有可见输入框且无登录弹窗时
         不拦刮取。旧版一律 return true,schedule 在生成
         判定为假时整轮跳过 scrapeMessages,游客回复
         (尤其停止钮没认出时)永远刮不回原生 */
      if (guest431 && hasComposer && !pwd && !qwLoginModal443())
        return false;
      return true;
    }
    if (state286 === 1) { daStopLoginPoll347(); if (flipped286) post('loggedIn', {}); } /*347 登录后清理轮询*/
    if (state286 === -1) daEnsureLoginPoll347(); /* unknown继续轮询等账号强证据 */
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
    /* build311 接收延迟不一致根因(2026-12-29真机录屏:有时迟迟不来
       有时整段蹦):豆包build232已修50ms节流,其余五家仍是旧
       debounce——每来mutation就clearTimeout重置250ms,流式输出
       mutation不断,刮取被饿到900ms才放行一轮,增量攒成一截一截
       到原生;生成停顿>250ms时又立刻刮到,所以快慢全看相位。
       六桥统一豆包口径:50ms尾随节流,已排队不重置,到点刮最新
       DOM;生成中只刮消息,不刮会话/侧栏/登录/cloud全扫。 */
    if (timer) return; /*347 schedule合并节流:50ms尾随不重置防饿死*/
    if (window.__daSched347 && Date.now() - window.__daSched347 < 50) return; /*347 重注入双闭包合并*/
    window.__daSched347 = Date.now(); /*347*/
    scheduleSince = Date.now();
    timer = setTimeout(function () {
      timer = null; scheduleSince = 0; window.__daSched347 = null; /*347*/
      var gen0 = isGenerating();
      if (!gen0) { checkCloud(); if (checkLogin()) return; }
      scrapeMessages(false);
      if (!gen0 && Date.now() - (schedule._sideAt346 || 0) > 800) {
        schedule._sideAt346 = Date.now(); /* build346 会话/侧栏全扫800ms节流同豆包 */
        try { scrapeConversations(false); } catch (e351) { post('diagnostic','build351 历史刮取异常 '+(e351&&e351.message)); }
            try { scrapeSideItems(false); } catch (e351) {} /* build351 左卡不因单路异常空白 */
      }
      var gen = isGenerating();
      if (wasGenerating && !gen) {
        /* generation ended: final full scrape (forced, twice) so long
           replies/code blocks are not left at a truncated streaming frame */
        daLater346('final250', function () { scrapeMessages(true); }, 250); /* build311 终局补刮900/2400->250/900同豆包,回复收尾不等 */
        daLater346('final900', function () { scrapeMessages(true); }, 900);
      }
      wasGenerating = gen;
    }, 50);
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
  /* build438 千问登录弹窗白屏救援:登录表单在阿里 SSO 跨域 iframe
     (passport.qianwen.com)里,真机只剩白框+关闭钮。iframe 可能
     高度塌陷/被藏/桌面尺寸溢出。周期巡检:命中登录类 iframe 就
     强制撑满弹窗可见可点,塌陷过的重载一次,状态变化记 diag
     (host+尺寸)供日志核对。已登录无此 iframe 时零动作。 */
  function daQianwenLoginFix438() {
    try {
      var frames = document.querySelectorAll('iframe');
      var sig = '';
      for (var i = 0; i < frames.length; i++) {
        var f = frames[i];
        var src = '';
        try { src = f.src || f.getAttribute('src') || ''; } catch (e) {}
        if (!qwLoginFrame443(src)) continue;
        var r0 = f.getBoundingClientRect();
        /* qw443 隐藏预加载的登录 iframe(display:none/零
           尺寸且无可见弹窗祖先)不是白屏弹窗,旧版强制
           撑成可见后 qwLoginModal443 恒真,游客/已登录
           发送全被拦死。只救:本身有尺寸,或挂在可见
           dialog/modal 祖先里塌陷的 */
        var fStyle443 = null;
        try { fStyle443 = daStyle346(f); } catch (e443s) {}
        var hidden443 = r0.width < 8 && r0.height < 8 &&
          fStyle443 && (fStyle443.display === 'none' ||
            fStyle443.visibility === 'hidden');
        if (hidden443) {
          var anc443 = f.parentElement, modalVis443 = false;
          for (var ah443 = 0; ah443 < 5 && anc443; ah443++) {
            var aRole443 = (anc443.getAttribute &&
              anc443.getAttribute('role')) || '';
            var aCls443 = String(anc443.className || '');
            var aRect443 = anc443.getBoundingClientRect
              ? anc443.getBoundingClientRect() : null;
            if ((aRole443 === 'dialog' ||
                 (anc443.getAttribute &&
                  anc443.getAttribute('aria-modal') === 'true') ||
                 /modal|dialog|login|popup/i.test(aCls443)) &&
                aRect443 && aRect443.width >= 80 &&
                aRect443.height >= 80 && visible(anc443)) {
              modalVis443 = true; break;
            }
            anc443 = anc443.parentElement;
          }
          if (!modalVis443) continue;
        }
        var collapsed = r0.width < 80 || r0.height < 80;
        var st = f.style;
        st.setProperty('display', 'block', 'important');
        st.setProperty('visibility', 'visible', 'important');
        st.setProperty('opacity', '1', 'important');
        st.setProperty('pointer-events', 'auto', 'important');
        st.setProperty('width', '100%', 'important');
        st.setProperty('max-width', '100%', 'important');
        st.setProperty('height', 'min(560px, calc(100dvh - 160px))', 'important');
        st.setProperty('min-height', '420px', 'important');
        st.setProperty('border', '0', 'important');
        st.setProperty('background', '#fff', 'important');
        /* 祖先弹窗:限宽限高可滚,不让桌面尺寸把表单推出屏外。
           qw443 只限弹窗语义祖先:旧版无条件向上 4 层,
           iframe 直挂 body 时把 body/main 限宽 440px,
           整页被挤窄;普通容器不动,靠 iframe 自身尺寸 */
        var p = f.parentElement, hops = 0;
        while (p && hops < 4 && p !== document.body &&
               p !== document.documentElement) {
          var pRole443 = (p.getAttribute &&
            p.getAttribute('role')) || '';
          var pCls443 = String(p.className || '');
          if (pRole443 === 'dialog' ||
              (p.getAttribute &&
               p.getAttribute('aria-modal') === 'true') ||
              /modal|dialog|login|popup|overlay/i.test(pCls443)) {
            try {
              p.style.setProperty('max-width', 'min(94vw, 440px)', 'important');
              p.style.setProperty('max-height', '94dvh', 'important');
              p.style.setProperty('overflow', 'auto', 'important');
              p.style.setProperty('visibility', 'visible', 'important');
              p.style.setProperty('opacity', '1', 'important');
            } catch (e2) {}
          }
          p = p.parentElement; hops++;
        }
        if (collapsed && !f.dataset.daQwReload438) {
          f.dataset.daQwReload438 = '1';
          try { f.src = src; } catch (e3) {}
        }
        var host = src.replace(/^https?:\/\//, '').split('/')[0];
        var r1 = f.getBoundingClientRect();
        sig += host + ' ' + Math.round(r0.width) + 'x' + Math.round(r0.height) +
          '->' + Math.round(r1.width) + 'x' + Math.round(r1.height) + ';';
      }
      if (sig && sig !== window.__daQwLoginSig438) {
        window.__daQwLoginSig438 = sig;
        post('diagnostic', 'build438 千问登录iframe ' + sig);
      }
    } catch (e4) {}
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
         '[class*="history"] a[href]']);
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
    /* 千问开关只认整词精确(深度思考/联网搜索/任务模式),
       历史标题含词不命中;先 composer/菜单浮层再全局精确 */
    var exact460 = daExactEl460(words || []);
    if (exact460) return exact460;
    words = (words || []).filter(function (w) {
      return String(w).length > 3;
    });
    if (!words.length) return null;
    var b = findByText(words);
    if (b && !(b.closest && b.closest('a, aside, nav'))) return b;
    return null;
  }
  function toggleOn(el) {
    if (!el) return false;
    var aria = (el.getAttribute && (el.getAttribute('aria-pressed') ||
      el.getAttribute('aria-checked'))) || '';
    if (aria === 'true') return true;
    if (aria === 'false') return false;
    var cls = ' ' + ((el.className && el.className.baseVal !== undefined
      ? el.className.baseVal : el.className) || '') + ' ';
    if (/[\s_-](active|selected|is-on|on)[\s_-]/i.test(cls)) return true;
    try {
      var st = daStyle346(el);
      var bg = (st.backgroundColor || '')
        .match(/rgba?\((\d+),\s*(\d+),\s*(\d+)/);
      if (bg && +bg[3] > +bg[1] + 18 && +bg[3] >= +bg[2]) return true;
      var fg = (st.color || '').match(/rgba?\((\d+),\s*(\d+),\s*(\d+)/);
      if (fg && +fg[3] > 120 && +fg[3] > +fg[1] + 40) return true;
    } catch (e) { daDiag460('qw-toggleOn', e); }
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
  var DA460 = { pid: 'qianwen', name: '千问', home: 'https://www.qianwen.com/',
    workLabel: '任务模式', video: 1, audio: 1,
    convSel: 'a[href*="/chat"], [class*="history"] a[href], [class*="conversation"] a[href]',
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
          /* blob/MSE video: play inside the page, native shows web layer
             qw443 宿主带分享链时先按链找卡(下标错位不点错
             视频);旧版条目找不到就拿消息下标当视频序号
             全局取第 N 个 video,播的常是别的轮次的视频 */
          var vid = null;
          if (args.link) {
            var anchors443 = document.querySelectorAll('a[href]');
            for (var ai443 = 0; ai443 < anchors443.length && !vid;
                 ai443++) {
              var ah443 = anchors443[ai443].href ||
                anchors443[ai443].getAttribute('href') || '';
              if (ah443 !== args.link) continue;
              var anc443 = anchors443[ai443];
              for (var up443 = 0; up443 < 6 && anc443 && !vid;
                   up443++) {
                if (anc443.querySelector)
                  vid = anc443.querySelector('video');
                anc443 = anc443.parentElement;
              }
            }
          }
          if (!vid) {
            var entry = lastEntries[args.index];
            vid = entry
              ? blockAncestor(entry.el).querySelector('video')
              : null;
          }
          if (vid) {
            if (vid.scrollIntoView) vid.scrollIntoView({ block: 'center' });
            if (vid.play) { var pr = vid.play(); if (pr && pr.catch) pr.catch(function () {}); }
            (function poll211(n){ var src=vid?(vid.currentSrc||vid.src||''):''; if(src&&/^https?:/i.test(src)){post('videoStream',{url:src,poster:(vid.poster||''),link:''});return;} if(n<8){setTimeout(function(){poll211(n+1);},400);}else post('videoStream',{url:'',link:''});})(0); /* build211 提取真流弹窗播,不展开网页版 */
          } else post('videoStream',{url:'',link:args.link||''}); /* build435 回终局,原生兜底不无限等 */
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
          /* 按当前气泡条目定位:先hover该条露操作钮,再在条内找重生成;
             条内没有才退全局最后一个(网页通常只末条有) */
          var entR = (args.index >= 0) ? assistantEntry(args.index) : null;
          var elR = entR ? blockAncestor(entR.el) : null;
          var doRegen = function () {
            var rb = elR ? findBtn(CFG.regenSelectors, CFG.regenWords, elR) : null;
            /* 操作行定位不退全局 */
            if (rb) { qwNewRound443(); clickEl(rb); post('diag', 'regen clicked'); }
            else post('error', '网页版没找到重新生成按钮（该条可能不支持）');
            setTimeout(function () { scrapeMessages(true); }, 800);
          };
          if (elR) {
            try { elR.dispatchEvent(new MouseEvent('mouseover', { bubbles: true })); } catch (e) {}
            setTimeout(doRegen, 350);
          } else doRegen();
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
          var sb3 = findByText(CFG.searchWords);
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
          var words = CFG.toggles[args.name] || []; /* 千问开关整词,无快速/进阶分段 */
          var applyToggle = function (btn, invert) {
            var want = invert ? !args.on : !!args.on;
            if (toggleOn(btn) !== want) clickEl(btn);
            setTimeout(function () {
              var b2 = findToggle(words);
              var onNow = b2 ? toggleOn(b2)
                             : (invert ? !toggleOn(btn) : toggleOn(btn));
              post('toggleState', { name: args.name, on: onNow, found: onNow === !!args.on });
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
          var el = ent ? blockAncestor(ent.el) : null;
          var doLike = function () {
            var btn2 = el ? findBtn(args.dislike ? CFG.dislikeSelectors : CFG.likeSelectors,
                                    args.dislike ? CFG.dislikeWords : CFG.likeWords, el) : null;
            if (btn2) { clickEl(btn2); post('diag', 'like clicked dislike=' + !!args.dislike); }
            else post('error', '网页版没找到赞/踩按钮（该条可能不支持）');
            setTimeout(function () { scrapeMessages(true); }, 700);
          };
          if (el) {
            try { el.dispatchEvent(new MouseEvent('mouseover', { bubbles: true })); } catch (e) {}
            setTimeout(doLike, 350); /* hover露操作钮后再找 */
          } else doLike();
        }
        else if (name === 'dislikeFeedback') {
          /* build178 原生玻璃反馈窗提交后驱动网页反馈窗:点踩->等弹窗->
             选类目->填字->提交;无弹窗的站只完成点踩,弹窗不透原生 */
          var ent2 = assistantEntry(args.index);
          var el2 = ent2 ? blockAncestor(ent2.el) : null;
          var db = el2 ? findBtn(CFG.dislikeSelectors, CFG.dislikeWords, el2) : null;
          if (!db) { post('error', '网页版没找到踩按钮'); return; }
          clickEl(db);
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
                  if (ok) { qwNewRound443(); ok.click(); } /* 编辑重发清锁存 */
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
    /* build438 登录弹窗巡检:800ms 一次,无登录 iframe 时空转极轻 */
    if (!window.__daQwLoginTimer438)
      window.__daQwLoginTimer438 = setInterval(daQianwenLoginFix438, 800);
    daQianwenLoginFix438();
    startObserver();
    if (!checkLogin()) { scrapeConversations(true); scrapeMessages(true); scrapeSideItems(true); checkCloud(); }
    diagnostic();
  }, 1400);
})();
