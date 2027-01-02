/* Muse web bridge build319: rewritten from scratch, single scrape path.
   Old selector-stack + dual-path arbitration removed.
   Page (muse.ai mobile, from device screenshots): avatar/name header,
   optional connection card, user bubble right (pink), assistant bubble
   left (grey), "..." action row under bubbles, composer "+ 消息 mic"
   at bottom, bottom nav. Class names unknown, so scraping is DOM
   semantic: leaf text units in document order, role by multi-signal
   vote (structure class / bubble tint / geometry / sent-text anchor),
   no single signal may veto a whole batch. Background (real-size,
   moved offscreen) scrapes the same: no visibility/geometry gates. */
(function () {
  if (window.__daBridge) return;
  var HANDLER = 'daBridge_muse';
  /* build320 子框架同注:聊天若在iframe内主框架刮空,子框架桥负责
     刮消息;会话/侧栏/登录只认主框架,子框架空表不许覆盖原生。 */
  var IN_FRAME = false;
  try { IN_FRAME = window !== window.top; } catch (e) { IN_FRAME = true; }
  var scrapeSeq320 = 0;
  var HOME = 'https://muse.ai/';

  var lastHash = '', lastConvHash = '', lastDiagByKind = {};
  var lastDiagAtByKind = {}, diagSuppressedByKind = {};
  var lastLoginState = '', lastLoginCheckAt = 0;
  var sentTexts = [];
  var sentAttNames448 = []; /* build448 本轮发出附件名锚点 */
  var lastTail = '', lastGrowAt = 0, genSince = 0, wasGen = false;
  var lastGroups = [];
  var sideIndex = {};
  var convIndex333 = {}; /* build333 历史行元素索引(muse-row切换点击) */
  var convOverride333 = ''; /* 侧聊无路由浮层时点击行id作cid防串主聊天 */
  var lastSideHash333 = '', lastLeftAt333 = 0;
  var convTitles333 = [], convTitlesAt333 = 0;
  var observer = null, timer = null, pollTimer = null;
  /* build431:刮取确认轮/登录证据过期/失败发送留档(附件+会话) */
  var lastPostedCount431 = -1, lastPostedCid431 = '', lastPostAt431 = 0;
  var repostLeft431 = 0, loginEvidenceAt431 = 0, lastNeedPostAt431 = 0;
  var pendingSend431 = null;
  var loginConfirmSince458 = 0, loginConfirmHref458 = '';
  var loginCodeEditAt458 = 0;
  var lastMerged458 = null, lastMergedCid458 = '';
  var mergedSuspect458 = 0; /* 骤降且锚点对不上:疑似半截刮取轮数 */
  var mergedSuspectKey458 = '', mergedSuspectAt458 = 0;
  var fileSending443 = false; /* 附件注入/chip等待/纯附件验证在途 */
  var sendBusySince443 = 0;

  function post(action, data) {
    /* build431 发送终态留档:成功清档,失败保留附件/会话供重试校验,
       不许重试只剩文本把附件丢了。只认本轮turnId的终态:同文连发/
       重复下发already-sent的ok不许清掉在途那条的留档与附件b64。 */
    if (action === 'sendResult' && pendingSend431 && data &&
        (!pendingSend431.turnId || !data.turnId ||
         pendingSend431.turnId === data.turnId)) {
      if (data.ok && !(data.method === 'already-sent' &&
          (sending || fileSending443))) {
        /* 成功即清留档附件 b64 引用释放内存;失败保留供重试
           (部分确认逻辑不变,重试仍带原附件) */
        (pendingSend431.files || []).forEach(function (f) {
          if (f) { f.b64 = ''; f.data = ''; }
        });
        pendingSend431 = null;
      } else pendingSend431.failedAt = Date.now();
    }
    try {
      window.webkit.messageHandlers[HANDLER].postMessage(
        { action: action, data: data });
    } catch (e) {}
  }
  function diag(s) {
    /* 降噪:只状态翻转post。seq是流水号不进dedup(旧版seq每刮
       +1,exact比对永不命中,每轮刮取都post);按diag类别记上次
       状态,gate/avatar/conversations交替post也不互相顶掉dedup。 */
    var key = String(s).replace(/seq=\d+/g, 'seq=');
    var m = /^(\S+)(?:\s+([^\s=]+))?/.exec(key);
    var kind = m ? (m[1] + ' ' + (m[2] || '')) : key;
    if (lastDiagByKind[kind] === key) return;
    /* 例行计数类diag(刮取门/头像/会话数/合并)值随流式每轮变,
       exact去重恒不命中=刷屏;同类10s只报一条并累计suppressed,
       状态翻转类(发送/登录/异常)不节流照常即报。 */
    var routine = /^(build320门|build319 avatar|build333 conversations|build333 sideItems|build458 桥侧合并防吞|build458 刮取骤降保留旧表)/.test(kind);
    var nowD = Date.now();
    if (routine && lastDiagAtByKind[kind] &&
        nowD - lastDiagAtByKind[kind] < 10000) {
      diagSuppressedByKind[kind] =
        (diagSuppressedByKind[kind] || 0) + 1;
      return;
    }
    lastDiagByKind[kind] = key;
    lastDiagAtByKind[kind] = nowD;
    var sup = diagSuppressedByKind[kind] || 0;
    diagSuppressedByKind[kind] = 0;
    post('diagnostic', sup ? s + ' suppressed=' + sup : s);
  }
  function norm(s) {
    /* 零宽/BOM/软连字符不算内容:只含这类字符的叶子曾造空气泡 */
    return String(s == null ? '' : s)
      .replace(/[\u200b\u200c\u200d\ufeff\u00ad]/g, '')
      .replace(/ /g, ' ').replace(/[ \t]+/g, ' ')
      .replace(/\n{3,}/g, '\n\n').trim();
  }
  function flat(s) { return norm(s).replace(/\s+/g, ''); }
  function hash(s) {
    var h = 0;
    for (var i = 0; i < s.length; i++) h = ((h << 5) - h + s.charCodeAt(i)) | 0;
    return h + ':' + s.length;
  }
  function all(sel, root) {
    try {
      return Array.prototype.slice.call(
        (root || document).querySelectorAll(sel));
    } catch (e) { return []; }
  }
  function rect(el) {
    try {
      var r = el.getBoundingClientRect();
      return { left: r.left || 0, top: r.top || 0,
               width: r.width || 0, height: r.height || 0,
               right: (r.left || 0) + (r.width || 0),
               bottom: (r.top || 0) + (r.height || 0) };
    } catch (e) {
      return { left: 0, top: 0, width: 0, height: 0, right: 0, bottom: 0 };
    }
  }
  function style(el) {
    try { return daStyle346(el) || {}; }
    catch (e) { return {}; }
  }
  function attr(el, n) {
    try { return el.getAttribute ? (el.getAttribute(n) || '') : ''; }
    catch (e) { return ''; }
  }
  function label(el) {
    return norm(attr(el, 'aria-label') || attr(el, 'title') ||
                attr(el, 'placeholder') || attr(el, 'data-placeholder'));
  }
  function directText(el) {
    var t = '';
    var kids = el.childNodes || [];
    for (var i = 0; i < kids.length; i++)
      if (kids[i].nodeType === 3) t += kids[i].nodeValue || '';
    return norm(t);
  }
  /* 行内文本:directText只收文本节点,<strong>/<em>/<code>等
     行内元素不在leafUnits选择器里,其文本整段丢失(加粗词/
     行内代码消失,句子断裂)。按childNodes顺序把文本节点与
     行内元素文本拼回;span/a/div/p等已匹配元素各自成叶子,
     不在此重复收。 */
  var INLINE_TAGS = { STRONG: 1, B: 1, EM: 1, I: 1, CODE: 1,
    MARK: 1, SMALL: 1, SUB: 1, SUP: 1, S: 1, U: 1, DEL: 1,
    INS: 1, ABBR: 1, CITE: 1, Q: 1, TIME: 1, KBD: 1, SAMP: 1,
    VAR: 1, DFN: 1, FONT: 1, A: 1, SPAN: 1 };
  /* span/a也按行内并入父叶子:旧版父直文先出、链接/span叶子
     后出,句中链接文本被挪到句尾(「见 说明 文档」)。反应徽标/
     状态/时间类span不并,仍走各自排除路;含块级后代的不并。 */
  function mergeableInline(k) {
    if (!k || k.nodeType !== 1 || !INLINE_TAGS[k.tagName]) return false;
    /* 多行code是独立代码单元,不并入父叶子防重复+压平缩进 */
    if (k.tagName === 'CODE' &&
        (/\n/.test(k.textContent || '') ||
         /language-|lang-/i.test(String(k.className || ''))))
      return false;
    var hint = String(k.className || '') + ' ' +
               attr(k, 'data-testid') + ' ' + attr(k, 'aria-label');
    if (/reaction|badge|emoji|avatar|status|timer|timestamp/i
          .test(hint)) return false;
    if (attr(k, 'aria-hidden') === 'true') return false;
    if (k.querySelector &&
        k.querySelector('div, p, li, td, th, pre, blockquote, ' +
                        'section, article, button, table, ul, ol'))
      return false;
    return true;
  }
  function inlineText(el) {
    var t = '';
    var kids = el.childNodes || [];
    for (var i = 0; i < kids.length; i++) {
      var k = kids[i];
      if (k.nodeType === 3) t += k.nodeValue || '';
      else if (k.nodeType === 1 && k.tagName === 'BR') t += '\n';
      else if (mergeableInline(k)) t += k.textContent || '';
    }
    return norm(t);
  }
  function fullText(el) { return norm(el ? (el.textContent || '') : ''); }
  /* build431 Muse代码块(五桥contentOf含pre整段直出的等价路):
     pre/code整块取全量,逐行div重建换行,三路取最长;头栏
     (语言+复制/运行)剥掉并留lang/run;围栏长于代码内最长
     反引号串,代码含```不被网页层截断/占位吞掉后文。 */
  function fence431(code, lang, run) {
    var longest = 0, m, re = /`+/g;
    while ((m = re.exec(String(code || ''))))
      longest = Math.max(longest, m[0].length);
    var fence = '';
    for (var i = 0; i < Math.max(3, longest + 1); i++) fence += '`';
    var safeLang = String(lang || 'code').toLowerCase()
      .replace(/[^\w+#.-]/g, '') || 'code';
    return fence + safeLang + (run ? ' run' : '') + '\n' +
      String(code || '').replace(/\n+$/, '') + '\n' + fence;
  }
  function codeTextOf431(el) {
    var codeEl = el.tagName === 'CODE' ? el
      : (el.querySelector ? el.querySelector('code') : null);
    var cands = [];
    [codeEl ? codeEl.textContent : '', codeEl ? codeEl.innerText : '',
     el.textContent || '', el.innerText || ''].forEach(function (v) {
      if (v) cands.push(String(v));
    });
    try {
      var lineEls = (codeEl || el).querySelectorAll(
        '[class*="line"], [class*="Line"]');
      if (lineEls.length > 1) {
        var joined = [];
        for (var i = 0; i < lineEls.length; i++)
          joined.push(lineEls[i].textContent || '');
        cands.push(joined.join('\n'));
      }
    } catch (e) {}
    cands.sort(function (a, b) { return b.length - a.length; });
    var code = (cands[0] || '').replace(/\r\n?/g, '\n')
      .replace(/\n+$/, '');
    /* 头栏粘进pre首行:「python 复制 运行」整行剥掉 */
    var lines = code.split('\n');
    if (lines.length > 1 &&
        /^[A-Za-z][\w+#.-]{0,19}(\s+(复制|下载|运行|Copy|Download|Run|复制代码|content_copy|play_arrow|file_download))+\s*$/
          .test(lines[0].trim()))
      code = lines.slice(1).join('\n');
    return code;
  }
  function codeMetaOf431(el, code) {
    var lang = '', run = false;
    var chain = ancestors(el, 4);
    for (var i = 0; i < chain.length && !lang; i++) {
      var hint = String(chain[i].className || '');
      var m = /language-([\w+#-]+)/i.exec(hint) ||
              /lang-([\w+#-]+)/i.exec(hint);
      if (m) lang = m[1];
      if (!lang) lang = attr(chain[i], 'data-language') ||
                        attr(chain[i], 'data-lang') || '';
    }
    /* 头栏在pre的父容器/前兄弟里:语言词+复制/运行 */
    var scope = el.parentElement;
    if (scope) {
      var headText = '';
      Array.prototype.slice.call(scope.children || []).forEach(
        function (ch) {
          if (ch !== el && !(ch.contains && ch.contains(el)) &&
              flat(ch.textContent || '').length <= 48)
            headText += ' ' + norm(ch.textContent || '');
        });
      if (/(^|\s)(运行|Run)(\s|$)/.test(headText)) run = true;
      if (!lang) {
        var lm = /(?:^|\s)(python|javascript|typescript|java|c\+\+|c#|go|rust|swift|kotlin|php|ruby|html|css|json|xml|sql|bash|shell|sh|yaml|yml|toml|markdown|md|objective-c|dart|lua|perl|scala|vue|jsx|tsx)(?=\s|$)/i
          .exec(headText);
        if (lm) lang = lm[1];
      }
    }
    if (!lang) {
      var t = String(code || '').replace(/^\s+/, '');
      if (/^<!doctype\s+html/i.test(t) || /^<html[\s>]/i.test(t))
        lang = 'html';
      else if (/^<svg[\s>]/i.test(t)) lang = 'svg';
      else if (/^<\?xml/i.test(t)) lang = 'xml';
    }
    return { lang: lang ? lang.toLowerCase() : '', run: run };
  }
  /* 长代码折叠占位:pre只剩占位/首行且旁有展开钮时点一次展开,
     展开后mutation重刮拿全量;已展开不点(防点成折叠)。 */
  function maybeExpandCode431(el, code) {
    try {
      if (el.__daExpanded431) return;
      var t = String(code || '').trim();
      var placeholder = t.length < 200 &&
        (/^(代码块|代码|code|show code|查看代码|展开代码)[.…]*$/i.test(t) ||
         /[…]$/.test(t) || t.split('\n').length <= 2);
      if (!placeholder) return;
      var scope = el.parentElement;
      for (var up = 0; up < 3 && scope; up++) {
        var btns = all('button, [role="button"], a', scope);
        for (var i = 0; i < btns.length; i++) {
          var lb = flat(label(btns[i]) || directText(btns[i]) ||
                        fullText(btns[i]));
          if (/^(展开|展开全部|查看全部|显示全部|showmore|expand|viewall)$/i
                .test(lb)) {
            el.__daExpanded431 = 1;
            clickEl(btns[i]);
            return;
          }
        }
        scope = scope.parentElement;
      }
    } catch (e) {}
  }
  function ancestors(el, max) {
    var out = [], n = el;
    while (n && out.length < (max || 8)) { out.push(n); n = n.parentElement; }
    return out;
  }
  function clickEl(el) {
    if (!el) return false;
    try {
      ['pointerdown', 'mousedown', 'pointerup', 'mouseup', 'click']
        .forEach(function (t) {
          try {
            el.dispatchEvent(new MouseEvent(t,
              { bubbles: true, cancelable: true, view: window }));
          } catch (e) {}
        });
      return true;
    } catch (e) {
      try { el.click(); return true; } catch (e2) { return false; }
    }
  }
  /* build332 findByText 精确优先:trim 全等 > startsWith 边界 > 子串
     (同六桥口径;旧版只有全等,带后缀文案的按钮找不到)。每档内按
     words 顺序、再按 DOM 顺序;flat 已去空白,全等即 trim 全等。 */
  function findByText(words, root) {
    if (!words || !words.length) return null;
    var els = all('button, [role="button"], a, div, span', root);
    var cand = [];
    for (var i = 0; i < els.length; i++) {
      var tg = (els[i].tagName || '').toUpperCase();
      cand.push({ el: els[i],
                  /* div/span 只认全等:其 fullText 是整块容器文本,
                     前缀/子串档会命中最外层容器误点 */
                  btn: tg === 'BUTTON' || tg === 'A' ||
                       els[i].getAttribute('role') === 'button',
                  t: flat(directText(els[i]) || fullText(els[i])) });
    }
    function boundary(f, w) {
      if (f.indexOf(w) !== 0 || f.length <= w.length) return false;
      var c = f.charAt(w.length);
      return !/[0-9A-Za-z_\u4e00-\u9fff]/.test(c);
    }
    /* 同档内真按钮/链接优先于div/span叶子:消息正文里恰好有
       「新对话/搜索/登录」整行时,旧版按DOM序先点中正文叶子,
       真入口在抽屉里反而点不到 */
    for (var tier = 0; tier < 3; tier++)
      for (var j = 0; j < words.length; j++) {
        var w = flat(words[j] == null ? '' : String(words[j]));
        if (!w) continue;
        for (var pass = 0; pass < 2; pass++)
          for (var k = 0; k < cand.length; k++) {
            if (tier > 0 && !cand[k].btn) continue;
            if (pass === 0 && !cand[k].btn) continue;
            var f = cand[k].t;
            if (!f) continue;
            if (tier === 0 ? f === w
                : tier === 1 ? boundary(f, w)
                : f.indexOf(w) >= 0) return cand[k].el;
          }
      }
    return null;
  }
  function buttons() { return all('button, [role="button"]'); }

  function composer() {
    var cands = all('textarea, [contenteditable="true"], [role="textbox"]');
    var best = null, bestScore = -1;
    cands.forEach(function (el) {
      if (el.tagName === 'INPUT') return;
      if (el.disabled || el.readOnly ||
          attr(el, 'aria-disabled') === 'true') return;
      var lb = label(el);
      var r = rect(el);
      var score = 0;
      if (/消息|message/i.test(lb)) score += 10;
      /* 搜索框不是composer:主输入框缺席时宁可报no-composer,
         不许把发送文填进搜索框 */
      if (/搜索|search/i.test(lb)) score -= 20;
      if (el.isContentEditable) score += 3;
      if (r.width > 120) score += 2;
      if (r.top > (window.innerHeight || 800) * 0.4) score += 2;
      if (score > bestScore) { bestScore = score; best = el; }
    });
    return best;
  }
  function composerText(c) {
    if (!c) return '';
    return norm(c.value != null && c.tagName === 'TEXTAREA'
      ? c.value : (c.textContent || ''));
  }
  function fillComposer(c, text, preserveChips443) {
    var beforeFill = flat(composerText(c));
    var targetFill = flat(text);
    /* Muse带附件时chip可能就挂在contenteditable里:框空时先
       折叠选区到末尾insertText,不selectAll整框替换把chip抹掉
       (抹掉后只发文本还报ok)。保chip路填不成才回落旧路,
       回落后由doSend复查chip是否还在。 */
    var chipResidual443 = beforeFill;
    if (preserveChips443 && preserveChips443.length)
      preserveChips443.forEach(function (nm443) {
        chipResidual443 = chipResidual443.split(flat(nm443)).join('');
      });
    if (preserveChips443 && c.isContentEditable && !chipResidual443) {
      try { c.focus(); } catch (e) {}
      try {
        var sel443 = window.getSelection && window.getSelection();
        if (sel443 && document.createRange) {
          var rg443 = document.createRange();
          rg443.selectNodeContents(c);
          rg443.collapse(false);
          sel443.removeAllRanges();
          sel443.addRange(rg443);
        } else if (sel443 && sel443.collapse) {
          sel443.collapse(c, (c.childNodes || []).length);
        }
        if (document.execCommand('insertText', false, text) &&
            flat(composerText(c)).indexOf(targetFill) >= 0)
          return true;
      } catch (e) {}
    }
    /* 填字确认口径:框里原有草稿时必须全等才算填好——旧版只查
       contains,selectAll失效时insertText把发送文拼在旧草稿后
       也判ok,实际发出的是草稿+发送文。原框为空时允许contains
       (附件chip等非正文文本可能同框)。 */
    function fillOk() {
      var now = flat(composerText(c));
      return now === targetFill ||
        (!beforeFill && now.indexOf(targetFill) >= 0);
    }
    try { c.focus(); } catch (e) {}
    var ok = false;
    /* 焦点没落进输入框时selectAll选的是整页,insertText会改
       页面选区;此时跳过exec路走setter兜底 */
    var focused = false;
    try {
      focused = document.activeElement === c ||
        (c.contains && c.contains(document.activeElement));
    } catch (e) {}
    if (focused) {
      try {
        document.execCommand('selectAll', false, null);
        ok = document.execCommand('insertText', false, text);
      } catch (e) { ok = false; }
    }
    if (!ok || !fillOk()) {
      try {
        if (c.tagName === 'TEXTAREA' || c.tagName === 'INPUT') {
          var proto = c.tagName === 'TEXTAREA'
            ? window.HTMLTextAreaElement.prototype
            : window.HTMLInputElement.prototype;
          var setter = Object.getOwnPropertyDescriptor(proto, 'value');
          if (setter && setter.set) setter.set.call(c, text);
          else c.value = text;
        } else {
          c.textContent = text;
        }
      } catch (e) {}
      try {
        c.dispatchEvent(new InputEvent('input',
          { bubbles: true, inputType: 'insertText', data: text }));
      } catch (e) {
        try { c.dispatchEvent(new Event('input', { bubbles: true })); }
        catch (e2) {}
      }
      try { c.dispatchEvent(new Event('change', { bubbles: true })); }
      catch (e) {}
    }
    return fillOk();
  }
  function btnDisabled(el) {
    return !!(el.disabled || attr(el, 'aria-disabled') === 'true');
  }
  function sendButton(c) {
    var btns = buttons();
    var i, lb;
    /* 精确发送钮也分亲疏:反馈/编辑弹窗里的「发送」不在composer
       容器内,主发送钮在时不许先点中弹窗钮;容器内无精确钮才
       回落全页精确钮(composerScope认错容器时不至于找不到)。 */
    var scope443 = null;
    try { scope443 = composerScope431(); } catch (e) {}
    var exactOutside443 = null;
    for (i = 0; i < btns.length; i++) {
      /* aria-label缺席时按钮文本也是标签(纯文本发送钮) */
      lb = label(btns[i]) || norm(directText(btns[i]));
      if (/^(发送|发送消息|send( message)?)$/i.test(lb) && !btnDisabled(btns[i])) {
        if (!scope443 || (scope443.contains &&
            scope443.contains(btns[i]))) return btns[i];
        if (!exactOutside443) exactOutside443 = btns[i];
      }
    }
    if (exactOutside443 && !c) return exactOutside443;
    if (!c) return null;
    var cr = rect(c), best = null, bestD = 1e9;
    for (i = 0; i < btns.length; i++) {
      lb = label(btns[i]) || norm(directText(btns[i]));
      if (/语音|麦克风|mic|voice|添加|附件|attach|表情|emoji|停止|stop/i
            .test(lb)) continue;
      if (btnDisabled(btns[i])) continue;
      var r = rect(btns[i]);
      if (!r.width || r.width > 72 || r.height > 72) continue;
      var dy = Math.abs((r.top + r.height / 2) - (cr.top + cr.height / 2));
      if (dy > 60) continue;
      /* 几何兜底只认composer右端的小钮:左/中段的无标签图标钮
         多半是添加/选项/展开,点中不是发送 */
      if (cr.width > 0 && r.left < cr.right - 72) continue;
      var d = dy + Math.max(0, cr.right - r.left);
      if (r.left >= cr.left && d < bestD) { bestD = d; best = btns[i]; }
    }
    return best;
  }
  function enterKey(c) {
    ['keydown', 'keypress', 'keyup'].forEach(function (t) {
      try {
        var ev = new KeyboardEvent(t, { key: 'Enter', code: 'Enter',
          bubbles: true, cancelable: true });
        try {
          Object.defineProperty(ev, 'keyCode', { get: function () { return 13; } });
          Object.defineProperty(ev, 'which', { get: function () { return 13; } });
        } catch (e) {}
        c.dispatchEvent(ev);
      } catch (e) {}
    });
  }
  function stopButton() {
    /* 生成判定双信号之一,必须严:旧版任意钮标签含停止/stop
       (停止分享/停止播放/菜单残留钮/disabled钮)都判生成中,
       且gen在stop存在时不超时,一次误报永久卡生成态。
       只认停止生成类整词标签,disabled/aria-disabled不算,
       display:none的残留钮不算(后台离屏是移位不是display)。 */
    var btns = buttons();
    for (var i = 0; i < btns.length; i++) {
      if (btnDisabled(btns[i])) continue;
      var lb = label(btns[i]) || norm(directText(btns[i]));
      if (!/^(停止|停止生成|停止回复|停止输出|停止生成回复|stop|stop generating|stop generation|stop response|stop generating response)$/i
            .test(lb)) continue;
      var cs = style(btns[i]);
      if (cs.display === 'none' || cs.visibility === 'hidden') continue;
      return btns[i];
    }
    return null;
  }
  function thinkingClassEl() {
    var els = all('[class*="thinking"], [class*="reasoning"], ' +
                  '[class*="warm-up"], [class*="warmup"], ' +
                  '[class*="warming"], [class*="preheat"], ' +
                  '[data-testid*="thinking"], [data-testid*="warm"]');
    for (var j = 0; j < els.length; j++) {
      /* 已完成/折叠残留的思考容器不是生成信号:类名带done/
         complete或display:none的跳过,防gen永久卡住 */
      var hint = String(els[j].className || '') + ' ' +
                 attr(els[j], 'data-testid');
      if (/done|complete|finished/i.test(hint)) continue;
      var cs = style(els[j]);
      if (cs.display === 'none' || cs.visibility === 'hidden') continue;
      return els[j];
    }
    return null;
  }
  function thinkingEl() {
    /* 预热也认thinking/generating:预热期generatingState靠这里
       判gen,旧版只认思考词,预热时原生显空闲且状态词成气泡 */
    var byClass = thinkingClassEl();
    if (byClass) return byClass;
    var leaves = leafUnits();
    for (var i = 0; i < leaves.length; i++)
      if (/^(正在思考|思考中|thinking|正在预热|预热中|准备中|唤醒中|启动中|warming)/i
            .test(leaves[i].text))
        return leaves[i].el;
    return null;
  }

  /* Muse发送卡住(build442真机):乐观粉气泡先上屏,下方状态行
     「仍在发送中」+底部停止钮,服务端未确认。旧verify见用户条
     occ 0->1即报ok,gen又被停止钮永久撑住,原生已定案救不了。
     状态行只认整条精确词+小尺寸+不在composer内;用户真发同文
     时要求祖先容器还装着别的文本(状态行挂在气泡行下),纯气泡
     本体不误判成卡住。 */
  var SEND_PENDING_WORDS = ['仍在发送中', '仍在发送', '正在发送中',
    '正在发送', '发送中', 'stillsending', 'sending'];
  var SEND_FAILED_WORDS = ['发送失败', '未发送成功', '点击重试',
    '轻点重试', 'sendfailed', 'failedtosend', 'taptoretry'];
  var sendStateCache443 = { at: 0, pending: null, failed: null,
    pendingEls: [], failedEls: [] };
  var sendEpisode443 = null; /* {cid,since,tail,clickedStatus,clickedRetry} */
  /* Muse状态行形态:粉气泡下方一整行(可整屏宽),文案常与
     后缀拼在同一文本节点/同一行容器里(「仍在发送中，请稍候」
     「发送失败，点击重试」),也可能只挂aria-label。旧版整条
     精确词+宽<=320,组合文案/整行容器全漏,verify靠停止钮
     同秒报ok。现认:短文本(flat<=28)以状态词开头且后缀是
     状态类短语,或整条精确词;高度仍限小行,宽放宽到整屏。
     助手正文长句含此词不命中(长度+开头双门)。 */
  function sendStateMatch443(f, words) {
    if (!f || f.length > 28) return false;
    if (words.indexOf(f) >= 0) return true;
    for (var i = 0; i < words.length; i++) {
      var w = words[i];
      if (f.indexOf(w) !== 0 || f.length <= w.length) continue;
      var rest = f.slice(w.length).replace(/^[·•|/／，。…:：;；、\-—_()（）]+/, '');
      if (!rest) return true;
      if (/^(请稍候|请稍等|稍等|点击重试|轻点重试|重试|重新发送|检查网络|网络异常|网络不佳|请检查网络|pleasereconnect|tap|retry|resend|checkyourconnection)/i
            .test(rest)) return true;
    }
    return false;
  }
  function sendStateEls443(words) {
    var comp = composer();
    var els = all('span, div, p, li, button, [role="status"]');
    var out = [];
    for (var i = 0; i < els.length; i++) {
      var el = els[i];
      if (comp && (el === comp ||
          (comp.contains && comp.contains(el)) ||
          (el.contains && el.contains(comp)))) continue;
      var t = directText(el);
      if (!t && (el.children || []).length <= 4) t = inlineText(el);
      if (!t || flat(t).length > 28) {
        /* 行容器直文为空/过长时看全文本与aria:状态+重试钮拼行
           的fullText仍是短句;装着气泡正文的容器fullText长,靠
           内层状态span命中,不在此误认整行 */
        var ft = fullText(el);
        if (ft && flat(ft).length <= 28) t = ft;
        else if (label(el) && flat(label(el)).length <= 28) t = label(el);
      }
      var f = flat(t).toLowerCase().replace(/[.…。]+$/, '');
      if (!sendStateMatch443(f, words)) continue;
      var cs = style(el);
      if (cs.display === 'none' || cs.visibility === 'hidden' ||
          cs.opacity === '0') continue;
      var r = rect(el);
      if (r.height > 64) continue; /* 状态行是小行,宽可整屏 */
      if (sentTexts.indexOf(flat(t)) >= 0) {
        /* 与用户原文同文:须有结构证据才认状态行——role/class
           状态标记,或祖先行容器还装着气泡正文 */
        var marked = attr(el, 'role') === 'status' ||
          /status|pending|sending|send-state/i.test(
            String(el.className || '') + ' ' + attr(el, 'data-testid'));
        var inRow = false, n = el.parentElement;
        for (var up = 0; up < 5 && n && !inRow; up++) {
          if (flat(n.textContent || '').length > flat(t).length + 2)
            inRow = true;
          n = n.parentElement;
        }
        if (!marked && !inRow) continue;
      }
      out.push(el);
    }
    /* 同一行内层span与外层容器双命中只留最小面积者,基线
       元素集不被祖先/后代重复污染 */
    out.sort(function (a, b) {
      var ra = rect(a), rb = rect(b);
      return Math.max(1, ra.width) * Math.max(1, ra.height) -
             Math.max(1, rb.width) * Math.max(1, rb.height);
    });
    var kept = [];
    out.forEach(function (el) {
      var dup = kept.some(function (k) {
        return (k.contains && k.contains(el)) ||
               (el.contains && el.contains(k));
      });
      if (!dup) kept.push(el);
    });
    return kept;
  }
  function sendStateEl443(words) {
    var els = sendStateEls443(words);
    return els.length ? els[0] : null;
  }
  function sendState443(force443) {
    var now = Date.now();
    /* verify/重试判定必须force:缓存是点击前刮的「无状态行」,
       状态行刚挂上时用缓存会在pending在场时报ok */
    if (!force443 && now - sendStateCache443.at < 250)
      return sendStateCache443;
    var pEls = sendStateEls443(SEND_PENDING_WORDS);
    var fEls = sendStateEls443(SEND_FAILED_WORDS);
    sendStateCache443 = { at: now,
      pending: pEls.length ? pEls[0] : null,
      failed: fEls.length ? fEls[0] : null,
      pendingEls: pEls, failedEls: fEls };
    return sendStateCache443;
  }
  function sendRetryButton443(failedEl) {
    /* 只点无歧义的重新发送钮;「重试」须与失败状态行同行容器
       (共同祖先5层内且容器文本短),防点中助手重新生成类重试。
       Muse失败行本身可点(整行button「发送失败，点击重试」)
       时它就是重试入口。 */
    if (failedEl && (failedEl.tagName === 'BUTTON' ||
        attr(failedEl, 'role') === 'button') && !btnDisabled(failedEl))
      return failedEl;
    var btns = buttons();
    for (var i = 0; i < btns.length; i++) {
      if (btnDisabled(btns[i])) continue;
      var lb = flat(label(btns[i]) || directText(btns[i]) ||
                    fullText(btns[i]));
      var cs = style(btns[i]);
      if (cs.display === 'none' || cs.visibility === 'hidden') continue;
      if (/^(重新发送|再次发送|resend)$/i.test(lb)) return btns[i];
      if (/^(重试|点击重试|轻点重试|retry|taptoretry)$/i.test(lb) && failedEl) {
        var n = btns[i].parentElement;
        for (var up = 0; up < 5 && n; up++) {
          if (n.contains && n.contains(failedEl) &&
              flat(n.textContent || '').length <= 160) return btns[i];
          n = n.parentElement;
        }
      }
    }
    return null;
  }
  /* 卡住恢复:每集至多点一次失败重试钮、一次可交互状态行;
     绝不重填重发同一条(乐观气泡还在页上,重发=重复),绝不点
     停止钮(可能误杀服务端已开始的生成)。返回是否已卡死
     (pending>=25s且助手尾文未变),供gen判定放下停止钮假象。 */
  function sendStuck443(cid, tail) {
    var st = sendState443();
    var now = Date.now();
    if (!st.pending && !st.failed) { sendEpisode443 = null; return false; }
    tail = flat(tail || '');
    if (!sendEpisode443 || (cid && sendEpisode443.cid !== cid))
      sendEpisode443 = { cid: cid || '', since: now,
        tail: tail, clickedStatus: false, clickedRetry: false,
        retryAt: 0, statusAt: 0 };
    var ep = sendEpisode443;
    /* 网页重试钮点一次没救回来时,隔30s可再点:只点网页自己的
       重试入口,不重填重发,不算重复发送 */
    if (st.failed && (!ep.clickedRetry ||
        now - (ep.retryAt || 0) >= 30000)) {
      var rb = sendRetryButton443(st.failed);
      if (rb) {
        ep.clickedRetry = true;
        ep.retryAt = now;
        diag('muse-send-recovery click-retry');
        clickEl(rb);
      }
    }
    if (!st.pending) return !!st.failed && tail === ep.tail;
    var age = now - ep.since;
    if (age >= 15000 && (!ep.clickedStatus ||
        now - (ep.statusAt || 0) >= 30000)) {
      var el = st.pending;
      var interactive = el.tagName === 'BUTTON' ||
        attr(el, 'role') === 'button' ||
        style(el).cursor === 'pointer';
      if (interactive) {
        ep.clickedStatus = true;
        ep.statusAt = now;
        diag('muse-send-recovery click-status age=' + age);
        clickEl(el);
      } else { ep.clickedStatus = true; ep.statusAt = now; }
    }
    return age >= 25000 && tail === ep.tail;
  }

  var sending = false;
  /* build431 附件chip确认:注入file input不等于网页收下附件。
     发送前在composer容器内找文件名/chip/缩略图/移除钮新增,
     且无上传进度;确认不到不发(不许只发文本假报成功)。 */
  function composerScope431() {
    var c = composer();
    if (!c) return null;
    var n = c, prev431 = c;
    for (var up = 0; up < 6 && n && n !== document.body; up++) {
      if (up >= 2 && rect(n).height > 460) return prev431;
      if (n.tagName === 'FORM') return n;
      if (n.querySelector &&
          n.querySelector('input[type="file"]')) return n;
      prev431 = n;
      n = n.parentElement;
    }
    return c.parentElement || c;
  }
  /* 托盘范围:只认贴近composer的矮容器。scope误认成含消息的
     大容器时不拿它排叶子/媒体,防最后几条附件整批消失。 */
  function composerTray443() {
    try {
      var c = composer();
      var sc = composerScope431();
      if (!c || !sc) return null;
      var sr = rect(sc), cr = rect(c);
      if (sr.height > 520) return null;
      if (cr.height > 0 && (sr.top < cr.top - 280 ||
          sr.bottom > cr.bottom + 100)) return null;
      return sc;
    } catch (e) { return null; }
  }
  function chipSnapshot431() {
    var scope = composerScope431();
    if (!scope || !scope.querySelectorAll)
      return { scope: scope, text: '', chips: 0, imgs: 0, removes: 0 };
    /* 446 chip可能渲染在composer scope外(托盘在输入框上方兄弟
       容器),只查scope会全程0误判未确认(18:49日志txt+图
       chipWait恒0)。计数改全文档增量,基线差分防旧消息误认;
       文件名文本查body,旧消息同名靠chips增量第二分支把关。 */
    var chips = all('[class*="attachment"], [class*="file-chip"], ' +
      '[class*="upload"], [data-testid*="attachment"], ' +
      '[data-testid*="file"]').filter(function (el) {
        var cs = style(el), r = rect(el);
        return cs.display !== 'none' && cs.visibility !== 'hidden' &&
          r.width > 0 && r.height > 0;
      }).length;
    var imgs = all('img').filter(function (im) {
      var src = im.currentSrc || im.src || '';
      var r = rect(im);
      return /^(blob|data):/i.test(src) && r.width > 0 && r.height > 0 &&
        r.bottom > window.innerHeight * 0.35;
    }).length;
    var removes = buttons().filter(function (b) {
      return /(remove|delete|移除|删除).*(file|attachment|文件|附件|图片)|附件.*(删除|移除)/i
          .test(label(b));
    }).length;
    return { scope: scope,
             text: flat((document.body && document.body.textContent) || ''),
             chips: chips, imgs: imgs, removes: removes };
  }
  function chipEvidence431(files, before) {
    var now = chipSnapshot431();
    var nameHits = 0;
    (files || []).forEach(function (f) {
      var name = flat(String(f.name || '').replace(/\.[^.]+$/, ''));
      if (name.length > 10) name = name.slice(0, 10); /* chip文件名截断 */
      if (name && now.text.indexOf(name) >= 0 &&
          before.text.indexOf(name) < 0) nameHits++;
      else if (name && now.text.indexOf(name) >= 0 &&
               now.chips > before.chips) nameHits++;
    });
    var generic = Math.max(now.chips - before.chips,
      now.imgs - before.imgs, now.removes - before.removes);
    var scope = now.scope;
    var uploading = false;
    if (scope && scope.querySelector) {
      uploading = all('[role="progressbar"], [aria-busy="true"], ' +
        '[class*="uploading"], [class*="progress"], [class*="spinner"]')
        .some(function (el) { var r = rect(el), cs = style(el);
          return r.width > 0 && r.height > 0 &&
            r.bottom > window.innerHeight * 0.35 &&
            cs.display !== 'none' && cs.visibility !== 'hidden'; }) ||
        /上传中|uploading/i.test(scope.textContent || '');
    }
    return { found: nameHits >= (files || []).length ||
              (generic >= 1 && nameHits + generic >= (files || []).length) ||
              generic >= (files || []).length,
             nameHits: nameHits, generic: generic,
             uploading: uploading };
  }
  function doSend(text, isRetry, sig347, gated347, turnId443, fileInfo443) {
    turnId443 = turnId443 || '';
    if (!gated347 && !daMeaningful460(text)) {
      post('sendResult', { turnId: turnId443 || '', ok: false,
        method: 'empty460', detail: '消息是空的，没有发送' });
      return;
    }
    var epoch443 = window.__daSendEpoch443 || 0; /*347*/ try{document.dispatchEvent(new KeyboardEvent('keydown',{key:'Escape',bubbles:true}));}catch(e){} /*349 发送优先关左菜单*/
    text = String(text || '');
    /* build431 重试校验轮次:旧失败留档会话与当前会话不同,
       不许自动重试把旧消息发进当前对话;附件留档由cmd路转
       sendWithFiles,这里只拦串会话。 */
    if (isRetry && pendingSend431 &&
        flat(pendingSend431.text || '') === flat(text) &&
        pendingSend431.cid && convId333() &&
        pendingSend431.cid !== convId333()) {
      pendingSend431 = null;
      post('sendResult', { turnId: turnId443, ok: false, method: 'retry-stale-conversation',
        detail: 'build431 失败消息属于原对话，未发进当前对话' });
      return;
    }
    if (!text.trim()) {
      post('sendResult', { turnId: turnId443, ok: false, method: 'empty', detail: '空文本' });
      return;
    }
    var sendKey347 = '347|' +
      String(text).replace(/\s+/g, ' ').trim() + '|' + (sig347 || '') +
      '|' + turnId443; /* 键带turnId:同文连发不同轮不互吞,同轮重试才去重 */
    if (!gated347 && !daSendOnce347(sendKey347)) { /*347 同文本+附件签名短窗只发一次*/
      diag('build347 send-dup-skip');
      post('sendResult', { turnId: turnId443, ok: true, method: 'already-sent',
        detail: 'build347 同文本/附件短窗内已发送，未二次转发' });
      return;
    }
    /* 明确未发出的失败必须释放幂等键:旧版busy/no-composer/
       fill失败后3s内重试被dedup假报already-sent ok,消息丢失。
       unverified不释放(可能真已发出,防重复)。gated路键由
       sendWithFiles登记,同一键释放同样生效。 */
    if (sending && sendBusySince443 &&
        Date.now() - sendBusySince443 > 45000) {
      sending = false; fileSending443 = false; /* 异常卡死自愈 */
    }
    if (sending && !isRetry) { /* build339 busy真拦不并发verify互串 */
      daSendRelease347(sendKey347);
      post('sendResult', { turnId: turnId443, ok: false, method: 'busy', detail: '上一条发送未结束' }); return; }
    sending = true;
    sendBusySince443 = Date.now();
    if (!gated347 && !(isRetry && pendingSend431 &&
        flat(pendingSend431.text || '') === flat(text)))
      pendingSend431 = { text: text, files: null,
        cid: convId333(), at: Date.now(), turnId: turnId443 };
    else if (pendingSend431 &&
        flat(pendingSend431.text || '') === flat(text))
      pendingSend431.turnId = turnId443;
    if (sentTexts.indexOf(flat(text)) < 0) sentTexts.push(flat(text));
    if (sentTexts.length > 40) sentTexts.shift();
    /* build448 附件卡在粉气泡外(灰宽卡),文件名叶子无文本锚点
       被灰+左几何投成assistant成回声;登记发出附件名作锚点 */
    if (fileInfo443 && fileInfo443.files)
      fileInfo443.files.forEach(function (f448) {
        var nm448 = flat(f448.name || '');
        if (nm448 && sentAttNames448.indexOf(nm448) < 0)
          sentAttNames448.push(nm448);
      });
    if (sentAttNames448.length > 40)
      sentAttNames448 = sentAttNames448.slice(-40);
    var before = scrapeCore().list;
    var beforeUsers = before.filter(function (m) {
      return m.role === 'user' && flat(m.content) === flat(text);
    }).length;
    var beforeAsst443 = before.filter(function (m) {
      return m.role !== 'user'; }).length;
    var baseStopThink443 = !!(stopButton() || thinkingEl());
    var baseLatched443 = clDoneLatched443(convId333());
    /* 点击前状态行基线:上一条残留的pending/failed行不算本轮,
       本轮新挂上的行(元素不在基线集)才拦确认/报失败 */
    var baseState443 = sendState443(true);
    var basePendingEls443 = baseState443.pendingEls || [];
    var baseFailedEls443 = baseState443.failedEls || [];
    var beforeTail443 = '', beforeTailRaw443 = '';
    for (var bi443 = before.length - 1; bi443 >= 0; bi443--)
      if (before[bi443].role !== 'user') {
        beforeTail443 = flat(before[bi443].content || '') +
          '|' + flat(before[bi443].thinking || '');
        beforeTailRaw443 = before[bi443].content ||
          before[bi443].thinking || ''; break;
      }
    /* 重试防重复:乐观气泡还在「仍在发送中」/发送失败态时绝不
       重填重发同一条(会重复上屏);失败重试钮由sendStuck443
       每集点一次,这里只如实报卡住,不假成功 */
    if (isRetry && pendingSend431 &&
        flat(pendingSend431.text || '') === flat(text)) {
      var stRetry443 = sendState443(true);
      if (stRetry443.pending || stRetry443.failed) {
        sending = false;
        sendStuck443(convId333(), beforeTailRaw443);
        post('sendResult', { turnId: turnId443, ok: false,
          method: 'send-pending-stuck',
          detail: 'Muse网页仍显示发送中/发送失败，未重复发送，请稍后或展开网页版确认' });
        scrapeMessages(true);
        return;
      }
    }
    /* 重试防重复:留档时用户条数已增=其实已发出,不重发 */
    if (isRetry && pendingSend431 &&
        flat(pendingSend431.text || '') === flat(text) &&
        pendingSend431.beforeUsers != null &&
        beforeUsers > pendingSend431.beforeUsers) {
      sending = false;
      post('sendResult', { turnId: turnId443, ok: true, method: 'already-sent',
        detail: 'build431 网页上已有该条，未重复发送' });
      scrapeMessages(true);
      return;
    }
    if (pendingSend431 &&
        flat(pendingSend431.text || '') === flat(text) &&
        pendingSend431.beforeUsers == null)
      pendingSend431.beforeUsers = beforeUsers;
    var c = composer();
    if (!c) {
      sending = false;
      daSendRelease347(sendKey347);
      post('sendResult', { turnId: turnId443, ok: false, method: 'no-composer',
        detail: 'build319 没找到输入框（页面未加载/未登录）' });
      diag('build319 send断点 no-composer path=' + location.pathname);
      return;
    }
    var chipNames443 = (fileInfo443 && fileInfo443.files)
      ? fileInfo443.files.map(function (f) { return f.name || ''; })
      : null;
    var filled = fillComposer(c, text, chipNames443);
    post('sendLog', { step: 'fill', detail: filled ? 'ok' : 'verify-miss' });
    if (!filled) { sending = false; /* build339 填字未证不点发送防发旧草稿 */
      daSendRelease347(sendKey347);
      post('sendResult', { turnId: turnId443, ok: false, method: 'fill', detail: '填字未确认，未发送' }); return; }
    /* 带附件填字后复查chip:整框替换把chip抹掉时不许只发文本
       冒充带附件成功,明示失败留档重试 */
    if (fileInfo443 && fileInfo443.files && fileInfo443.files.length &&
        fileInfo443.chipBefore) {
      var chipAfter443 = chipEvidence431(fileInfo443.files,
        fileInfo443.chipBefore);
      if (!chipAfter443.found && !chipAfter443.nameHits &&
          chipAfter443.generic < 1) {
        sending = false;
        daSendRelease347(sendKey347);
        post('sendResult', { turnId: turnId443, ok: false,
          method: 'attachment-lost-on-fill',
          detail: '填字后附件预览消失，未单独发送文本，请重试' });
        return;
      }
    }
    var attempts = [
      { name: 'send-button', run: function () {
          var b = sendButton(c); return b ? clickEl(b) : false; } },
      { name: 'enter-key', run: function () {
          var cc = composer() || c;
          if (flat(composerText(cc)).indexOf(flat(text)) < 0)
            return false;
          enterKey(cc); return true; } },
      { name: 'refill-button', run: function () {
          /* 框里已无此文=可能已发出(只是证据没刮到),不重填
             防同一条发两遍;框里还有才重填逼编辑器提交 */
          var cc = composer() || c;
          if (flat(composerText(cc)).indexOf(flat(text)) < 0)
            return false;
          /* 带附件不重填:整框替换会抹chip,只再点一次发送钮 */
          if (!gated347) fillComposer(cc, text);
          var b = sendButton(cc); return b ? clickEl(b) : false; } }
    ];
    var idx = 0;
    var verifyStart443 = Date.now(), bubbleAt443 = 0, sawPending443 = false;
    var pendingClear443 = 0;
    function verify(left) {
      if (epoch443 !== (window.__daSendEpoch443 || 0)) {
        sending = false;
        daSendRelease347(sendKey347);
        post('sendResult', { turnId: turnId443, ok: false,
          method: 'stopped443', detail: '已停止，发送未完成' });
        return;
      }
      var list = scrapeCore().list;
      var users = list.filter(function (m) {
        return m.role === 'user' && flat(m.content) === flat(text);
      }).length;
      /* composer可能已remount:认新框文本,旧节点detach后文本
         永远含发送文,cleared证据恒假 */
      var cleared = flat(composerText(composer() || c))
        .indexOf(flat(text)) < 0;
      /* 发送确认口径:Muse乐观气泡出现≠服务端确认。状态行
         「仍在发送中」在场时不报ok、不走enter/refill下一尝试
         (防重复),只等状态消失或助手真出新文;状态消失后气泡
         在场即确认。无状态行时气泡须稳定1.2s或伴随停止/思考/
         助手增量才确认,防把刚上屏的乐观气泡当已送达。 */
      var stRaw443 = sendState443(true);
      var st443 = {
        pending: (stRaw443.pendingEls || []).filter(function (e) {
          return basePendingEls443.indexOf(e) < 0; })[0] || null,
        failed: (stRaw443.failedEls || []).filter(function (e) {
          return baseFailedEls443.indexOf(e) < 0; })[0] || null
      };
      if (st443.pending) { sawPending443 = true; pendingClear443 = 0; }
      else if (sawPending443) pendingClear443++;
      var asstNow443 = list.filter(function (m) {
        return m.role !== 'user'; }).length;
      var tailNow443 = '';
      for (var ti443 = list.length - 1; ti443 >= 0; ti443--)
        if (list[ti443].role !== 'user') {
          tailNow443 = flat(list[ti443].content || '') + '|' +
            flat(list[ti443].thinking || ''); break;
        }
      var asstGrew443 = asstNow443 > beforeAsst443 ||
        (tailNow443 && tailNow443 !== beforeTail443);
      if (users > beforeUsers && !bubbleAt443) bubbleAt443 = Date.now();
      /* 带附件验真:本轮用户条刮回附件数在1..n-1=部分上屏,
         不报ok等满窗明示x/y;刮回0可能是zip文件卡无href刮不到,
         不单独否决(由chip确认+气泡确认兜底) */
      var attPartial443 = false, attNow443 = 0;
      if (fileInfo443 && fileInfo443.files &&
          fileInfo443.files.length > 1 && users > beforeUsers) {
        for (var ui443 = list.length - 1; ui443 >= 0; ui443--)
          if (list[ui443].role === 'user' &&
              flat(list[ui443].content) === flat(text)) {
            attNow443 = (list[ui443].attachments || []).length;
            break;
          }
        attPartial443 = attNow443 > 0 &&
          attNow443 < fileInfo443.files.length;
      }
      /* 确认口径(Muse形态):停止钮在「仍在发送中」期间就已
         出现,停止/思考单独不算送达证据;pending/failed新行
         在场时任何证据(助手尾文增长含上一轮迟到流式)都不
         报ok。确认只认:助手真增长(且状态行不在场)/pending
         消失连续两拍/气泡稳定1.2s/框清空+新停止思考且已等
         1.2s(气泡刮不到的兜底)。 */
      var waitedNow443 = Date.now() - verifyStart443;
      /* 及时确认:pending行陈旧不消失但用户条已上屏+框已清+
         助手真增长持续8s,证据已闭环,不再等15s stuck定案
         (更不等原生42s timeout-scrape)。failed在场仍不确认。 */
      var confirmed443 = !st443.failed && !attPartial443 && (
        (!st443.pending && (
        (asstGrew443 &&
          (users > beforeUsers || (cleared && !baseLatched443))) ||
        (users > beforeUsers &&
         ((sawPending443 && pendingClear443 >= 2) ||
          Date.now() - bubbleAt443 >= 1200)) ||
        (cleared && !baseStopThink443 && waitedNow443 >= 1200 &&
         (stopButton() || thinkingEl())))) ||
        (st443.pending && users > beforeUsers && cleared &&
         asstGrew443 && waitedNow443 >= 8000));
      if (confirmed443) {
        clNewRound443(); /* 发送成功=新一轮清锁存 */
        sending = false;
        post('sendResult', { turnId: turnId443, ok: true, method: attempts[idx].name,
          detail: '证据确认 users=' + users +
            (st443.pending ? ' pending-stale-asst' :
             sawPending443 ? ' pending-cleared' : '') +
            (asstGrew443 ? ' asst-grew' : '') });
        scrapeMessages(true);
        return;
      }
      if (st443.failed) {
        sending = false;
        sendStuck443(convId333(), beforeTailRaw443); /* 点一次网页重试钮 */
        post('sendResult', { turnId: turnId443, ok: false,
          method: 'send-failed',
          detail: 'Muse网页显示发送失败，已尝试网页重试，未重复发送' });
        diag('muse-send-failed users=' + users);
        scrapeMessages(true);
        return;
      }
      var waited443 = Date.now() - verifyStart443;
      if (st443.pending || users > beforeUsers) {
        /* 气泡已上屏只等确认,总窗15s;超时如实报卡住不假成功,
           幂等键不释放(可能迟到送达,防原生重试重复发) */
        if (waited443 < 15000) {
          setTimeout(function () { verify(left); }, 300); return;
        }
        sending = false;
        post('sendResult', { turnId: turnId443, ok: false,
          method: attPartial443 && !st443.pending
            ? 'attachment-partial' : 'send-pending-stuck',
          detail: attPartial443 && !st443.pending
            ? '附件只确认上屏 ' + attNow443 + '/' +
              fileInfo443.files.length + ' 个，未确认全部发出，未重复发送'
            : 'Muse网页仍在发送中超过15秒，未确认送达，未重复发送' });
        diag('muse-send-pending-stuck users=' + users +
             ' waited=' + waited443);
        scrapeMessages(true);
        return;
      }
      if (left > 0) { setTimeout(function () { verify(left - 1); }, 300); return; }
      idx++;
      if (idx < attempts.length) {
        post('sendLog', { step: 'retry', detail: attempts[idx].name });
        try { attempts[idx].run(); } catch (e) {}
        setTimeout(function () { verify(16); }, 300);
      } else {
        sending = false;
        post('sendResult', { turnId: turnId443, ok: false, method: 'unverified',
          detail: 'build319 发送未获证据（气泡未现/框未清）' });
        diag('build319 send断点 unverified filled=' + (filled ? 1 : 0));
        scrapeMessages(true);
      }
    }
    try { attempts[0].run(); } catch (e) {}
    setTimeout(function () { verify(16); }, 300);
  }
  function sendWithFiles(args) {
    var capErr460 = daCapErr460((args && args.files) || []);
    if (capErr460) {
      post('sendResult', { turnId: (args && args.turnId) || '',
        ok: false, method: 'attach-cap460', detail: capErr460 });
      post('error', capErr460);
      return;
    }
    var turnId443 = (args && args.turnId) || '';
    var epoch443 = window.__daSendEpoch443 || 0;
    var files = (args && args.files) || [];
    var sig347 = daAttachSig347(files); /*347*/
    var sendKey347 = '347|' +
      String((args && args.text) || '').replace(/\s+/g, ' ').trim() +
      '|' + sig347 + '|' + turnId443; /*347 键带turnId同文连发不互吞*/
    /* 宿主附件路不带retry标记:靠失败留档同文+同附件签名认重试。
       在途/pending/failed时绝不重注入(旧版直接覆盖留档再注入,
       乐观气泡还在页上时重试=重复气泡+重复附件)。 */
    var archiveMatch443 = !!(pendingSend431 &&
      flat(pendingSend431.text || '') === flat((args && args.text) || '') &&
      daAttachSig347(pendingSend431.files || []) === sig347);
    var isRetryFiles443 = !!((args && args.retry) ||
      (archiveMatch443 && pendingSend431.failedAt));
    if ((sending || fileSending443) && sendBusySince443 &&
        Date.now() - sendBusySince443 > 45000) {
      sending = false; fileSending443 = false;
    }
    if (sending || fileSending443) {
      daSendRelease347(sendKey347);
      post('sendResult', { turnId: turnId443, ok: false, method: 'busy',
        detail: '上一条发送未结束，附件未重复注入' });
      return;
    }
    if (isRetryFiles443 && pendingSend431 && pendingSend431.cid &&
        convId333() && pendingSend431.cid !== convId333()) {
      pendingSend431 = null;
      post('sendResult', { turnId: turnId443, ok: false,
        method: 'retry-stale-conversation',
        detail: 'build431 失败消息属于原对话，未发进当前对话' });
      return;
    }
    if (isRetryFiles443) {
      var stFiles443 = sendState443(true);
      if (stFiles443.pending || stFiles443.failed) {
        if (pendingSend431) pendingSend431.turnId = turnId443;
        sendStuck443(convId333(), '');
        post('sendResult', { turnId: turnId443, ok: false,
          method: 'send-pending-stuck',
          detail: 'Muse网页仍显示发送中/发送失败，未重复注入附件，请稍后或展开网页版确认' });
        scrapeMessages(true);
        return;
      }
    }
    if (!daSendOnce347(sendKey347)) { /*347 附件发送幂等不二次注入*/
      diag('build347 send-files-dup-skip');
      post('sendResult', { turnId: turnId443, ok: true, method: 'already-sent',
        detail: 'build347 同文本/附件短窗内已发送，未二次转发' });
      return;
    }
    /* 留档保留基线:beforeUsers/cid是重试防重复的依据,覆盖即丢 */
    if (archiveMatch443) {
      pendingSend431.files = files.slice();
      pendingSend431.turnId = turnId443;
      pendingSend431.at = Date.now();
    } else {
      pendingSend431 = { text: (args && args.text) || '',
        files: files.slice(), cid: convId333(), at: Date.now(),
        turnId: turnId443 };
    }
    fileSending443 = true;
    sending = true; /* chip等待期文本发送也busy,不许插队只发文本 */
    sendBusySince443 = Date.now();
    function finishFiles443(data) {
      sending = false;
      fileSending443 = false;
      post('sendResult', data);
    }
    if (!files.length) {
      if (args && args.text) {
        sending = false; fileSending443 = false;
        doSend(args.text, isRetryFiles443, sig347, true, turnId443);
        return;
      }
      daSendRelease347(sendKey347);
      finishFiles443({ turnId: turnId443, ok: false, method: 'no-files',
        detail: 'build431 附件数据没传到网页层，没发送' });
      return;
    }
    /* file input打分选:Muse composer的「+」附件入口在composer
       容器内;头像/资料上传input在别处。旧版首个无accept者胜,
       头像input排前面就把附件注入错入口被吞。 */
    var input = null, inputScore443 = -1e9;
    var compScope443 = null;
    try { compScope443 = composerScope431(); } catch (e) {}
    all('input[type="file"]').forEach(function (inp) {
      if (inp.disabled) return;
      var score = 0;
      if (compScope443 && compScope443.contains &&
          compScope443.contains(inp)) score += 10;
      var acc = (attr(inp, 'accept') || '').toLowerCase();
      files.forEach(function (f) {
        var mime = String((f && (f.mime || f.type)) || '').toLowerCase();
        var ext = String((f && f.name) || '').split('.').pop().toLowerCase();
        if (!acc || acc === '*/*') score += 1;
        else if ((mime && (acc.indexOf(mime) >= 0 ||
              acc.indexOf(mime.split('/')[0] + '/*') >= 0)) ||
            (ext && acc.indexOf('.' + ext) >= 0)) score += 3;
        else score -= 5;
      });
      if (files.length > 1 && inp.multiple) score += 2;
      if (score > inputScore443) { inputScore443 = score; input = inp; }
    });
    if (input && inputScore443 < 0 && files.length) {
      daSendRelease347(sendKey347);
      finishFiles443({ turnId: turnId443, ok: false,
        method: 'attach-accept460',
        detail: 'Muse附件入口不接受这类文件，附件未发送' });
      return;
    }
    if (!input) {
      /* 有附件却无入口:不许退化成只发文本假报成功 */
      daSendRelease347(sendKey347);
      finishFiles443({ turnId: turnId443, ok: false, method: 'no-file-input',
        detail: 'build431 没找到文件输入，附件未发送（文本也未单独发送）' });
      return;
    }
    if (files.some(function (f) { return !(f.b64 || f.data); })) {
      daSendRelease347(sendKey347);
      finishFiles443({ turnId: turnId443, ok: false, method: 'file-data-missing',
        detail: 'build431 附件数据不完整，未发送' });
      return;
    }
    var chipBefore431 = chipSnapshot431();
    /* chip已在托盘(上次超时其实收下了/网页手动挂了同名附件):
       按文件名证据全命中就不再注入,防同一附件挂两份 */
    var chipEmpty443 = { scope: chipBefore431.scope, text: '',
      chips: 0, imgs: 0, removes: 0 };
    var chipAlready443 = chipEvidence431(files, chipEmpty443);
    var skipInject443 = chipAlready443.nameHits >= files.length;
    if (skipInject443) chipBefore431 = chipEmpty443;
    /* 446 注入三路:file input -> paste -> drop。首轮只注input,
       Muse React忽略合成change时chip永不出现等满15s失败
       (18:49 txt+图)。无证据3.2s粘贴兜底,7s拖放兜底,
       每路只试一次,chip证据出现即停。 */
    function buildFiles446() {
      return files.map(function (f) {
        var b64 = String(f.b64 || f.data || '')
          .replace(/^data:[^,]*,/, '').replace(/\s+/g, '');
        var pad = b64.endsWith('==') ? 2 : (b64.endsWith('=') ? 1 : 0);
        var total = Math.max(0, Math.floor(b64.length * 3 / 4) - pad);
        var bytes = new Uint8Array(total);
        var off = 0, CH = 262144;
        for (var q = 0; q < b64.length; q += CH) {
          var bin = atob(b64.slice(q, q + CH));
          for (var k = 0; k < bin.length && off < total; k++)
            bytes[off++] = bin.charCodeAt(k);
        }
        return new File([bytes], f.name || 'file',
          { type: f.mime || f.type || 'application/octet-stream' });
      });
    }
    var builtFiles446 = null;
    function injectInput446() {
      if (!builtFiles446) builtFiles446 = buildFiles446();
      var dt = new DataTransfer();
      builtFiles446.forEach(function (f) { dt.items.add(f); });
      try {
        var setter = Object.getOwnPropertyDescriptor(
          window.HTMLInputElement.prototype, 'files');
        if (setter && setter.set) setter.set.call(input, dt.files);
        else input.files = dt.files;
      } catch (e) { input.files = dt.files; }
      input.dispatchEvent(new Event('input', { bubbles: true }));
      input.dispatchEvent(new Event('change', { bubbles: true }));
    }
    function injectPaste446() {
      if (!builtFiles446) builtFiles446 = buildFiles446();
      var c = composer();
      var ed = c && typeof editableIn === 'function'
        ? (editableIn(c) || c) : c;
      if (!ed) return false;
      try { ed.focus({ preventScroll: true }); } catch (e) {}
      var dt = new DataTransfer();
      builtFiles446.forEach(function (f) { dt.items.add(f); });
      ed.dispatchEvent(new ClipboardEvent('paste',
        { bubbles: true, cancelable: true, clipboardData: dt }));
      return true;
    }
    function injectDrop446() {
      if (!builtFiles446) builtFiles446 = buildFiles446();
      var c = composerScope431() || composer();
      if (!c) return false;
      var dt = new DataTransfer();
      builtFiles446.forEach(function (f) { dt.items.add(f); });
      ['dragenter', 'dragover', 'drop'].forEach(function (t) {
        c.dispatchEvent(new DragEvent(t,
          { bubbles: true, cancelable: true, dataTransfer: dt }));
      });
      return true;
    }
    try {
      if (!skipInject443) injectInput446();
    } catch (e) {
      daSendRelease347(sendKey347);
      finishFiles443({ turnId: turnId443, ok: false, method: 'file-inject-fail',
        detail: 'build319 附件注入失败 ' + (e && e.message || e) });
      return;
    }
    diag('build446 inject input accept=' +
      (attr(input, 'accept') || '-') + ' multiple=' +
      (input.multiple ? 1 : 0) + ' score=' + inputScore443 +
      ' skip=' + (skipInject443 ? 1 : 0));
    /* build431 等附件chip确认+上传完成再发:chip未现/上传未完
       超时明示失败,不发文本冒充带附件成功。 */
    var waitStarted431 = Date.now();
    var stable431 = 0, diagAt431 = 0;
    diag('build440 sendWithFiles files=' + files.length +
      ' names=' + files.map(function (f) { return f.name; }).join(','));
    (function waitReady() {
      if (epoch443 !== (window.__daSendEpoch443 || 0)) {
        daSendRelease347(sendKey347);
        finishFiles443({ turnId: turnId443, ok: false,
          method: 'stopped443', detail: '已停止，附件未发送' });
        return;
      }
      var ev431 = chipEvidence431(files, chipBefore431);
      var exactBtn = null;
      buttons().forEach(function (b) {
        var lb = label(b) || norm(directText(b));
        if (/^(发送|发送消息|send( message)?)$/i.test(lb)) exactBtn = b;
      });
      var btnWait431 = exactBtn && btnDisabled(exactBtn);
      if (Date.now() - diagAt431 > 2000) { diagAt431 = Date.now();
        diag('build440 chipWait found=' + (ev431.found ? 1 : 0) +
          ' nameHits=' + ev431.nameHits + ' generic=' + ev431.generic +
          ' uploading=' + (ev431.uploading ? 1 : 0) +
          ' btnWait=' + (btnWait431 ? 1 : 0)); }
      /* 部分确认稳定放行:Muse可能合并chip/截断文件名,2件只
         显1件证据时旧版等满15s整条不发=没回复。证据>=1且不
         上传、发送钮可用、稳定3拍即发,真未收下由发送验证兜底。 */
      var partial431 = (ev431.nameHits >= 1 || ev431.generic >= 1) &&
        !ev431.uploading && !btnWait431;
      stable431 = partial431 ? stable431 + 1 : 0;
      if ((ev431.found || stable431 >= 3) &&
          !ev431.uploading && !btnWait431) {
        diag('build440 chipReady found=' + (ev431.found ? 1 : 0) +
          ' stable=' + stable431);
        if (args.text) {
          sending = false; fileSending443 = false;
          doSend(args.text, isRetryFiles443, sig347, true, turnId443,
            { files: files, chipBefore: chipBefore431 });
          return;
        }
        var beforeList431 = scrapeCore().list;
        var beforeUsers431 = beforeList431.filter(function (m) {
          return m.role === 'user'; }).length;
        var beforeGen431 = !!(stopButton() || thinkingEl());
        var baseFilesState443 = sendState443(true);
        if (pendingSend431 && pendingSend431.beforeUsersTotal == null)
          pendingSend431.beforeUsersTotal = beforeUsers431;
        var maxAtt443 = 0;
        var b = sendButton(composer());
        if (!b) {
          /* 445 chip已确认但发送钮未命中旧版立即失败且零日志。
             走Enter兜底再验真;生成中不点不发,明示。 */
          if (stopButton() || thinkingEl()) {
            daSendRelease347(sendKey347);
            post('sendLog', { step: 'files300-no-button445',
              detail: 'generating' });
            finishFiles443({ turnId: turnId443, ok: false,
              method: 'files-only',
              detail: '正在生成中，附件未发送，请等回复完重试' });
            return;
          }
          var c445 = composer();
          var ed445 = c445 && typeof editableIn === 'function'
            ? (editableIn(c445) || c445) : c445;
          if (!ed445) {
            daSendRelease347(sendKey347);
            post('sendLog', { step: 'files300-no-button445',
              detail: 'no-composer' });
            finishFiles443({ turnId: turnId443, ok: false,
              method: 'files-only',
              detail: '附件已确认但发送钮和输入框都不可用，未发送' });
            return;
          }
          try { ed445.focus({ preventScroll: true }); }
          catch (e445) { try { ed445.focus(); } catch (e445b) {} }
          ['keydown', 'keypress', 'keyup'].forEach(function (t445) {
            try { ed445.dispatchEvent(new KeyboardEvent(t445,
              { key: 'Enter', code: 'Enter', keyCode: 13, which: 13,
                bubbles: true, cancelable: true })); } catch (e445c) {}
          });
          post('sendLog', { step: 'files300-sent',
            detail: 'enter445（发送钮未命中）' });
        } else {
          clickEl(b);
          post('sendLog', { step: 'files300-sent', detail: 'send-button' });
        }
        var left431 = 43; /* ~15s,与文本发送pending确认窗一致 */
        (function verifyFiles431() {
          if (epoch443 !== (window.__daSendEpoch443 || 0)) {
            finishFiles443({ turnId: turnId443, ok: false,
              method: 'stopped443', detail: '已停止，附件发送未完成' });
            return;
          }
          var list431 = scrapeCore().list;
          var userList443 = list431.filter(function (m) {
            return m.role === 'user'; });
          var users431 = userList443.length;
          var lastUser443 = userList443[userList443.length - 1];
          var attN443 = (users431 > beforeUsers431 && lastUser443)
            ? (lastUser443.attachments || []).length : 0;
          if (attN443 > maxAtt443) maxAtt443 = attN443;
          var chipGone431 = !chipEvidence431(files, chipBefore431).found;
          var stFilesNow443 = sendState443(true);
          var pendFiles443 = (stFilesNow443.pendingEls || [])
            .filter(function (e) {
              return (baseFilesState443.pendingEls || []).indexOf(e) < 0;
            })[0] || null;
          var failFiles443 = (stFilesNow443.failedEls || [])
            .filter(function (e) {
              return (baseFilesState443.failedEls || []).indexOf(e) < 0;
            })[0] || null;
          if (failFiles443) {
            sendStuck443(convId333(), '');
            finishFiles443({ turnId: turnId443, ok: false,
              method: 'send-failed',
              detail: 'Muse网页显示发送失败，已尝试网页重试，未重复注入附件' });
            scrapeMessages(true);
            return;
          }
          /* 纯附件同样认「仍在发送中」:乐观气泡出现不算送达,
             状态在场只等不报ok(总窗由left431封顶不无限等) */
          if (pendFiles443 && left431 > 1) {
            left431--;
            setTimeout(verifyFiles431, 350);
            return;
          }
          /* build443 只认刮回证据:新用户轮带附件上屏,或新
             停止/思考+chip已清。旧版用户条数增长单独即算、
             chip消失+任意旧用户轮有附件也算,都会假成功;
             部分上屏继续等,超时明示x/y */
          var ev443 = '';
          if (attN443 >= files.length)
            ev443 = 'user-turn-attachments';
          else if (!beforeGen431 && (stopButton() || thinkingEl()) &&
                   chipGone431 && attN443 >= 1)
            ev443 = 'generation-started+chip-cleared';
          else if (!beforeGen431 && (stopButton() || thinkingEl()) &&
                   chipGone431 && users431 > beforeUsers431)
            ev443 = 'user-turn+generation+chip-cleared';
          if (!pendFiles443 && !failFiles443 && ev443) {
            clNewRound443(); /* 附件发送成功=新一轮清锁存 */
            finishFiles443({ turnId: turnId443, ok: true, method: 'files-only',
              detail: '附件已发送（' + ev443 + '）' });
            scrapeMessages(true);
            return;
          }
          if (--left431 <= 0) {
            finishFiles443({ turnId: turnId443, ok: false,
              method: pendFiles443 ? 'send-pending-stuck'
                : (maxAtt443 > 0 ? 'attachment-partial'
                   : 'files-only-unverified'),
              detail: pendFiles443
                ? 'Muse网页仍在发送中超过15秒，未确认送达，未重复注入附件'
                : (maxAtt443 > 0
                ? '附件只确认上屏 ' + maxAtt443 + '/' + files.length +
                  ' 个，未确认全部发出，请展开网页版确认（未重复发送）'
                : 'build431 附件已点发送但未获证据，请展开网页版确认') });
            scrapeMessages(true);
            return;
          }
          setTimeout(verifyFiles431, 350);
        })();
        return;
      }
      var elapsed446 = Date.now() - waitStarted431;
      if (!skipInject443 && ev431.nameHits === 0 && ev431.generic === 0 &&
          !ev431.uploading) {
        if (elapsed446 > 3200 && !waitReady.paste446) {
          waitReady.paste446 = true;
          try { diag('build446 paste-retry ok=' +
            (injectPaste446() ? 1 : 0)); }
          catch (e446) { diag('build446 paste-retry fail'); }
        } else if (elapsed446 > 7000 && !waitReady.drop446) {
          waitReady.drop446 = true;
          try { diag('build446 drop-retry ok=' +
            (injectDrop446() ? 1 : 0)); }
          catch (e446b) { diag('build446 drop-retry fail'); }
        }
      }
      if (Date.now() - waitStarted431 > 20000) {
        diag('build440 chipTimeout nameHits=' + ev431.nameHits +
          ' generic=' + ev431.generic +
          ' uploading=' + (ev431.uploading ? 1 : 0));
        daSendRelease347(sendKey347);
        finishFiles443({ turnId: turnId443, ok: false, method: 'attachment-unconfirmed',
          detail: ev431.found
            ? '附件上传未完成，未发送'
            : '网页未确认收到附件（' +
              files.map(function (f) { return f.name; }).join('、') +
              '），注入/粘贴/拖放三路都试过，未发送（文本未单独发送），请重试' });
        return;
      }
      setTimeout(waitReady, 400);
    })();
  }

  /* build329 chrome状态词:121159日志/截图实锤「空闲中」「消息\n空闲中」
     成气泡——连接状态区叶子不在nav/header内,词表又缺状态词,相邻
     叶子被分组拼成一条。词表补全+整条由chrome词拼合才丢,真消息
     长文含这些词不误杀。 */
  var CHROME_EXACT = ['…', '...', '复制', '分享', '朗读', '重新生成',
    '赞', '踩', '编辑', '已接受', '接受', '拒绝', 'JW', 'Muse',
    /* 长按菜单词:截图实锤「回复」不在词表被刮成气泡(复制在,
       回复不在);与五桥 MENU_CHROME_WORDS 同口径,锚点豁免
       在 isChromeText 开头,用户真发同文不误杀 */
    '回复', '引用', '转发', '删除', '撤回', '多选', '收藏', '置顶',
    '举报', '翻译', '点赞', '点踩', '好评', '差评', '更多',
    'Reply', 'Quote', 'Forward', 'Delete', 'Recall', 'Pin',
    'Report', 'Translate', 'Read aloud', 'More',
    '思考已完成', '来源', 'Copy', 'Share', 'Edit', 'Regenerate',
    '消息', '空闲中', '空闲', '忙碌中', '等待中', '排队中', '已就绪',
    '聊天', '旁聊', '助手', '旁聊助手', '打开聊天和旁聊', '打开聊天',
    '聊天和旁聊', '已登录', '已同步', '思考中', '正在思考',
    '正在预热', '预热中', '准备中', '唤醒中', '启动中', 'Warming up',
    '正在回复', '努力工作中', '工作中', '回复中', '正在处理',
    '处理中', '请稍候', '请稍等', '稍等一下',
    '生成中', '正在生成', '加载中', '正在加载', '连接中', '已连接',
    '未连接', '离线', '在线', '同步中', '发送中', '已发送',
    /* Muse乐观上屏状态行(build442真机:粉气泡下「仍在发送中」,
       旧词表只有发送中,整行未被识别成状态):整条精确匹配才丢,
       真消息长文含此词不误杀;用户真发同文有sentTexts锚点豁免 */
    '仍在发送中', '仍在发送', '正在发送', '正在发送中',
    '发送失败', '未发送成功', '点击重试', '轻点重试',
    'Sending', 'Still sending', 'Send failed', 'Failed to send',
    '新对话', '新建对话', '搜索', '设置', '登录', '网页版',
    '历史对话', '全部对话', '最近对话', '对话列表', '聊天列表',
    '暂无历史对话', '搜索对话', '侧边对话', '未读聊天',
    '发送消息', '输入消息', '停止生成', '深度思考', '智能搜索',
    '联网搜索', 'Idle', 'Online', 'Offline', 'Connected',
    'Disconnected', 'Loading', 'Generating', 'Thinking', 'Synced',
    'Logged in', 'Messages', 'New chat'];
  /* 思考计时整条:「思考了12秒」「已思考1:23」「用时12秒」
     「Thought for 12s」。纯时长(12秒/1分23秒)不在此判,可能是
     真回复,只在计时容器上下文里由scrapeCore排除。 */
  function isTimingText(t) {
    var f = flat(t).toLowerCase().replace(/[，。…]/g, '');
    if (!f) return false;
    var dur = '(\\d+分\\d+秒|\\d+小时\\d+分(\\d+秒)?|' +
              '\\d+(\\.\\d+)?(秒|分钟|分|小时|s|sec|secs|second|seconds|' +
              'min|mins|minute|minutes|h|hr|hrs)?|\\d{1,2}:\\d{2}(:\\d{2})?)';
    if (new RegExp('^(正在思考|思考中|已思考|思考了|思考完成|思考已完成|' +
          '深度思考|thinking|thought)(用时|耗时|时间|for)?[:：]?' + dur +
          '[.…]*$').test(f)) return true;
    if (new RegExp('^(用时|耗时|思考用时|思考耗时|思考时间|elapsed)[:：]?' +
          dur + '[.…]*$').test(f)) return true;
    return false;
  }
  function isPureDurationText(t) {
    var f = flat(t).toLowerCase();
    return /^(\d+(\.\d+)?(秒|分钟|分|小时|s|sec|secs|seconds?|mins?|minutes?|h|hrs?)|\d+分\d+秒|\d{1,2}:\d{2}(:\d{2})?)$/
      .test(f);
  }
  /* 纯表情/表情+计数(反应徽标形态)。返回{count}或null;
     是否反应由scrapeCore结合结构证据判,真表情回复不误杀。 */
  function pureEmojiInfo(t) {
    var f = flat(t).replace(/[\uFE0F\u200d]/g, '');
    if (!f) return null;
    var rest = f.replace(
      /[\uD83C-\uDBFF][\uDC00-\uDFFF]|[\u2600-\u27BF\u2B00-\u2BFF]|[\u203C\u2049\u3030\u303D\u3297\u3299]|[0-9#*]\u20E3/g,
      '');
    if (rest === f) return null; /* 一个表情都没有 */
    if (!rest) return { count: 0 };
    if (/^\+?\d{1,4}$/.test(rest))
      return { count: parseInt(rest.replace('+', ''), 10) };
    return null;
  }
  /* chrome拼合分词:整条能被chrome词完全切分才丢,如
     「聊天打开聊天和旁聊助手空闲中」=聊天+打开聊天和旁聊+助手+
     空闲中(相邻叶子被拼成一条时词表全等/分隔拆分都命不中)。
     真消息只要多一个非chrome字就切不完,不误杀;锚点豁免在前。 */
  var CHROME_SEG = null;
  function chromeSegmented(f) {
    var s = String(f || '').toLowerCase()
      .replace(/[·•|/／，。…:：;；、\-—_()（）\[\]【】'"“”‘’]/g, '');
    if (s.length < 4 || s.length > 48) return false;
    if (!CHROME_SEG) {
      CHROME_SEG = {};
      CHROME_EXACT.concat(['打开', '主聊天', '正在', 'chat', 'side',
        'sidechat', 'assistant', 'open', 'and', 'idle'])
        .forEach(function (w) {
          var fw = flat(w).toLowerCase();
          if (fw.length >= 2) CHROME_SEG[fw] = 1;
        });
    }
    /* DP:dp[i]=前i字可切分的段数(取最大,要求>=2段) */
    var dp = [0];
    for (var i = 1; i <= s.length; i++) {
      dp[i] = -1;
      for (var j = Math.max(0, i - 12); j < i; j++) {
        if (dp[j] >= 0 && CHROME_SEG[s.slice(j, i)])
          dp[i] = Math.max(dp[i], dp[j] + 1);
      }
    }
    return dp[s.length] >= 2;
  }
  /* A/B/C选项行:助手出题的选项常是独立li/按钮叶子,旧路小按钮
     被inExcludedTree整树排、或与题干不同容器被断组/判user吞掉。
     只认行首字母+分隔符+正文(或选项X:正文),正文句子里带A.不算。 */
  function isOptionLineText(t) {
    var s = norm(t);
    if (!s || s.length > 400) return false;
    /* Muse选项按钮形态:A-H/全角字母/数字编号/选项一二,
       分隔符可缺(「A 苹果」只在按钮判定里认,正文不劫持) */
    return /^[A-Ha-hＡ-Ｈａ-ｈ]\s*[.、)）:：]\s*\S/.test(s) ||
      /^[(（\[]\s*[A-Ha-h]\s*[)）\]]\s*\S/.test(s) ||
      /^[1-8]\s*[.、)）]\s*\S/.test(s) ||
      /^[①②③④⑤⑥⑦⑧]\s*\S/.test(s) ||
      /^选项\s*[A-Ha-h一二三四五六七八1-8]\s*[.、)）:：]?\s*\S/.test(s) ||
      /^[A-Ha-h]\s*选项\s*[.、)）:：]?\s*\S/.test(s);
  }
  /* 选项按钮结构证据:按钮本体+选项文案,或挂在选项/建议容器
     里的短按钮。纯文本选项行仍走isOptionLineText,不凭空归属。 */
  function isOptionButton443(u) {
    if (!u || !u.el) return false;
    var isBtn = u.el.tagName === 'BUTTON' ||
      attr(u.el, 'role') === 'button';
    if (!isBtn) return false;
    if (isOptionLineText(u.text)) return true;
    if (/^[A-Ha-h]\s+\S/.test(norm(u.text)) &&
        norm(u.text).length <= 80) return true;
    if (norm(u.text).length > 40) return false;
    var chain = ancestors(u.el, 4);
    return chain.some(function (n) {
      return /option|choice|suggest|quick-?reply|answer-?chip/i
        .test(String(n.className || '') + ' ' +
              attr(n, 'data-testid') + ' ' + attr(n, 'aria-label'));
    });
  }
  function isChromeText(t) {
    var f = flat(t);
    if (!f) return true;
    if (isOptionLineText(t)) return false; /* 选项行永不作chrome丢 */
    /* sentTexts锚点豁免:用户真发了「预热中」这类状态词原文,
       锚点命中不许当chrome误杀 */
    if (sentTexts.indexOf(f) >= 0) return false;
    if (CHROME_EXACT.indexOf(t.trim()) >= 0) return true;
    if (isTimingText(t)) return true;
    /* 纯标点/分隔符叶子不算内容(空气泡来源之一) */
    if (/^[·•|/\\\-—–_.,，。…:：;；'"“”‘’()（）\[\]【】+＋]+$/.test(f))
      return true;
    if (chromeSegmented(f)) return true;
    /* 整条由chrome词以换行/分隔符拼成才丢(消息\n空闲中/已登录·已同步;
       拆分符补，。…:「正在预热…」「预热中，请稍候」类拼合) */
    var parts = String(t).split(/[\n·•|/／，。…]+/)
      .map(function (x) { return x.trim(); }).filter(Boolean);
    if (parts.length > 1 && parts.every(function (p) {
          return CHROME_EXACT.indexOf(p) >= 0; })) return true;
    if (parts.length === 1 && CHROME_EXACT.indexOf(parts[0]) >= 0)
      return true;
    if (/^\d{1,2}:\d{2}$/.test(f)) return true;
    /* 长按菜单表情反应行/拼合:整条纯表情(>=2)或时间戳+表情+
       菜单词拼合=chrome;单表情可能是真回复不丢,靠浮层整树排 */
    var noTimeM = f.replace(/(今天|昨天|星期.|周.)?\d{1,2}:\d{2}(:\d{2})?/g, '');
    var emojiCntM = (noTimeM.match(
      /[\uD83C-\uDBFF][\uDC00-\uDFFF]|[\u2600-\u27BF]/g) || []).length;
    var restM = noTimeM.replace(
      /[\uD83C-\uDBFF][\uDC00-\uDFFF]|[\u2600-\u27BF\uFE0F+＋]/g, '');
    if (!restM && emojiCntM >= 2) return true;
    if (restM && restM !== f && CHROME_EXACT.indexOf(restM) >= 0)
      return true;
    if (/^(今天|昨天|星期.|周.)\s*\d{0,2}:?\d{0,2}$/.test(f)) return true;
    if (/允许我与对方|分享内容的方式|已接受前调整/.test(t)) return true;
    /* 整条状态词正则(flat已去空格,Warming up=flat后warmingup) */
    if (/^(正在思考|思考中|thinking|正在预热|预热中|准备中|唤醒中|启动中|warmingup)[.…]*$/i
          .test(f)) return true;
    if (/^(助手|muse|jw)?(正在思考|思考中|空闲中|工作中|正在回复|回复中|生成中|加载中|已登录|已同步)[.…]*$/i
          .test(f)) return true;
    /* Muse发送状态行组合文案不进气泡(锚点豁免在前) */
    if (f.length <= 28 &&
        /^(仍在发送中|仍在发送|正在发送中|正在发送|发送失败|未发送成功)([·•|/／，。…:：;；、\-—_()（）].*)?$/
          .test(f)) return true;
    return false;
  }
  function subtreeHasMedia(n) {
    if (/^(IMG|VIDEO)$/.test(n.tagName || '')) return true;
    try {
      return !!(n.querySelector && n.querySelector('img, video'));
    } catch (e) { return false; }
  }
  /* 反应小子树:只有表情/计数、没有图片视频的徽标容器。
     Muse给消息标表情后,反应标记可能挂在消息行祖先上
     (has-reaction类),旧版见reaction整树排除,把原消息文本
     和图片一起吞掉,只剩反应表情成气泡。判据:命中reaction
     的祖先若还装着正文/媒体,它是消息行不是徽标,不许整树排;
     徽标叶子本身再由scrapeCore按纯表情+结构证据排除。 */
  function isSmallReactionSubtree(n) {
    if (subtreeHasMedia(n)) return false;
    return flat(n.textContent || '').length <= 16;
  }
  function inExcludedTree(el, comp, forMedia) {
    var chain = ancestors(el, 10);
    for (var i = 0; i < chain.length; i++) {
      var n = chain[i], tag = n.tagName || '';
      /* 媒体排除口径:不排button/aria-live——图/视频常挂在可点
         按钮或aria-live消息区内,按文本口径排会整张丢 */
      if (/^(SCRIPT|STYLE|NOSCRIPT|NAV|HEADER|FOOTER|ASIDE|SELECT|TEXTAREA|INPUT)$/
            .test(tag)) return true;
      /* build338 历史用户条整条消失:用户气泡本体/祖先是BUTTON
         (可点开菜单)时旧版整树排除,只剩助手条。按钮装着气泡
         正文(非操作标签、非chrome、尺寸像气泡)不排除;操作钮
         (复制/删除/已接受等短标签)照旧排除。媒体路同口径。 */
      if (!forMedia && tag === 'BUTTON') {
        var btnT338 = flat(n.textContent || '');
        var btnR338 = rect(n);
        var btnBubble338 = btnT338 && !isChromeText(btnT338) &&
          (btnT338.length > 1 || isOptionLineText(btnT338)) &&
          /* 选项按钮常小于气泡尺寸门,选项行/选项容器短钮不整树排 */
          (isOptionLineText(btnT338) ||
           isOptionButton443({ el: n, text: btnT338 }) ||
           (btnR338.width >= 40 && btnR338.height >= 24)) &&
          !/^(复制|删除|编辑|分享|重试|重新生成|已接受|接受|拒绝|发送|停止|更多|菜单|返回|关闭|确认|取消|登录|设置|搜索|新对话|历史对话|网页版|收起|展开)$/
            .test(btnT338);
        if (!btnBubble338) return true;
      }
      var cls = String(n.className || '');
      if (/sidebar|drawer|bottom-nav|tab-?bar|composer|input-?bar/i
            .test(cls)) return true;
      /* build333 首页/历史列表/侧栏永不进消息模型:path=/主聊天
         消息区要刮,但同页历史列表容器/会话行整树排除(只排明确
         历史容器,不排chat-list/messages消息列表本体防误杀回复) */
      var hint333 = cls + ' ' + attr(n, 'data-testid');
      if (/history|conversation-?list|conversations|thread-?list|session-?list|recent-?chat|side-?chats/i
            .test(hint333)) return true;
      if (attr(n, 'data-conversation-id') || attr(n, 'data-chat-id') ||
          attr(n, 'data-thread-id') || attr(n, 'data-session-id'))
        return true;
      if (tag === 'A' && isConvHref333(attr(n, 'href'))) return true;
      /* build333 头像区媒体排除(thread页keep0却list1:顶部头像
         图/视频被当附件造幻影助手条);只排媒体路,文本口径不变 */
      if (forMedia && /avatar|profile|top-?bar|app-?header/i
            .test(hint333)) return true;
      /* build329 结构优先:状态/连接/在场区整树排除,不靠词表兜底;
         预热区class warm/preheat同样整树排除(词界匹配,防warm-theme
         类主题容器误排整页) */
      var role = attr(n, 'role');
      if (/^(status|alert|banner|navigation|complementary|toolbar)$/i
            .test(role)) return true;
      /* 长按菜单/浮层整树排除(与五桥 inMenuOverlay 同口径):
         role 语义、aria-modal、class/testid/id 浮层标记、fixed+
         高z小浮层(子树文本短且不含输入框,整页 shell 不误排);
         文本/媒体两路同排,菜单表情图不算附件 */
      if (/^(menu|menuitem|menubar|listbox|dialog|alertdialog|tooltip)$/i
            .test(role)) return true;
      if (attr(n, 'aria-modal') === 'true') return true;
      var hintMenu = cls + ' ' + attr(n, 'data-testid') + ' ' +
                     attr(n, 'id');
      /* reaction单独判:小徽标子树整树排;装着正文/图片的消息行
         (has-reaction等)不排,原消息+附件保留 */
      if (/reaction|react-badge|emoji-badge/i.test(hintMenu) &&
          isSmallReactionSubtree(n)) return true;
      if (/(context-?menu|menu-?item|menubar|popover|dropdown|drop-down|action-?sheet|emoji-?picker|long-?press|press-?menu|tooltip|toast|(^|[\s_-])(menu|overlay|modal|popup)([\s_-]|$))/i
            .test(hintMenu)) {
        /* class软标记装着图文消息时不整树吞(反应浮层锚在消息行
           上同理);role/aria-modal语义硬标记已在上面排掉 */
        if (!(subtreeHasMedia(n) &&
              flat(n.textContent || '').length > 40)) return true;
      }
      var csMenu = style(n);
      if (csMenu.position === 'fixed' &&
          parseInt(csMenu.zIndex, 10) >= 100 &&
          String(n.textContent || '').length <= 600 &&
          !(comp && n.contains && n.contains(comp)) &&
          !(n.querySelector &&
            n.querySelector('textarea, [contenteditable="true"]')))
        return true;
      /* aria-live短公告是chrome;长正文挂aria-live流式区不整树吞 */
      if (!forMedia && attr(n, 'aria-live') &&
          flat(el.textContent || '').length <= 120) return true;
      /* 状态/预热软标记同理:装着图文/长正文的是消息容器不是
         状态区,不整树吞;真状态区文本短且无媒体 */
      var softChromeTree =
        /presence|connection|conn-?status|status-?bar|status-?dot|idle|typing-?indicator/i
          .test(cls) ||
        /(^|[\s_-])(warm|preheat)([\s_-]|$)|warm-?up|warming|preheating/i
          .test(cls);
      if (softChromeTree && !subtreeHasMedia(n) &&
          flat(n.textContent || '').length <= 60) return true;
      if (comp && n === comp) return true;
    }
    return false;
  }
  function leafUnits() {
    var comp = composer();
    /* composer托盘chip文件名不是消息叶子:发送前刮进列表会
       污染beforeUsers与消息条数。矮scope才算托盘。 */
    var tray443 = composerTray443();
    var els = all('div, p, span, li, td, th, h1, h2, h3, h4, pre, code, ' +
                  'blockquote, a, section, article, hr, button');
    var out = [], order = 0;
    els.forEach(function (el) {
      order++;
      if (tray443 && el !== comp && tray443.contains &&
          tray443.contains(el) &&
          !(comp && el.contains && el.contains(comp))) return;
      /* 已被父叶子inlineText按序并入的span/a不重复出叶子;
         父不在叶子选择器内(strong等)或不可并时照常出 */
      if ((el.tagName === 'SPAN' || el.tagName === 'A') &&
          mergeableInline(el) && el.parentElement &&
          /^(DIV|P|SPAN|LI|TD|TH|H1|H2|H3|H4|BLOCKQUOTE|SECTION|ARTICLE|BUTTON|A)$/
            .test(el.parentElement.tagName || '') &&
          !(el.parentElement.closest &&
            el.parentElement.closest('pre')))
        return;
      /* 被排除分隔节点(hr/role=separator/divider)透出为separator
         标记:旧版直接丢,相邻两条同role消息无分隔被拼成巨型条 */
      if (el.tagName === 'HR' || attr(el, 'role') === 'separator' ||
          /(^|[\s_-])(divider|separator)([\s_-]|$)/i
            .test(String(el.className || ''))) {
        out.push({ el: el, text: '', separator: true,
                   order: order, rect: rect(el) });
        return;
      }
      /* build351 代码完整刮取:pre整块一单元,子行叶子不再逐行成段。
         build431:无pre包裹的多行code同路;行内code仍并入父叶子。
         代码文本不走norm(压平缩进毁Python/YAML),原样保留。 */
      if (el.tagName !== 'PRE' && el.closest && el.closest('pre')) return;
      var isCodeUnit431 = el.tagName === 'PRE' ||
        (el.tagName === 'CODE' &&
         (/\n/.test(el.textContent || '') ||
          /language-|lang-/i.test(String(el.className || '')) ||
          attr(el, 'data-language')));
      if (el.tagName === 'CODE' && !isCodeUnit431) return;
      if (isCodeUnit431 && el.tagName === 'CODE' && el.closest &&
          el.closest('pre')) return;
      var t = isCodeUnit431 ? codeTextOf431(el) : inlineText(el);
      if (!t || !t.trim()) return;
      var codeMeta431 = isCodeUnit431 ? codeMetaOf431(el, t) : null;
      if (isCodeUnit431) maybeExpandCode431(el, t);
      /* build338 按钮气泡放行后防双份:按钮直文与子叶子同文时
         只留子叶子(位置/底色信号更准),按钮本体不重复出条 */
      if (el.tagName === 'BUTTON' && el.querySelector &&
          el.querySelector('div, p')) {
        /* span/a已并入按钮inlineText且自身不出叶子,只认
           div/p子叶子同文才算重复(否则按钮与span双双被吞) */
        var dup338 = false;
        all('div, p', el).forEach(function (k338) {
          if (flat(inlineText(k338)) === flat(t)) dup338 = true;
        });
        if (dup338) return;
      }
      /* 父节点直文照常出叶子,不因孩子有文本就丢:反应徽标span
         挂进气泡div时,旧版气泡直文被孩子顶掉,只剩😂成气泡、
         原消息消失。直文与孩子文本是不同文本节点,不重复。 */
      if (inExcludedTree(el, comp)) {
        /* 被排除叶子(操作行按钮/状态区/时间戳等chrome)同样置
           separator,让scrapeCore置breakNext;非chrome的排除叶子
           (侧栏/导航文案)不算消息分隔,免得误拆 */
        if (!isCodeUnit431 && isChromeText(t))
          out.push({ el: el, text: t, separator: true,
                     order: order, rect: rect(el) });
        return;
      }
      out.push({ el: el, text: t, order: order, rect: rect(el),
                 pre: !!isCodeUnit431,
                 lang: codeMeta431 ? codeMeta431.lang : '',
                 run: codeMeta431 ? codeMeta431.run : false });
    });
    return out;
  }
  /* bubbleKey:消息容器身份。向上找气泡/消息行容器(角色标记/
     message·bubble·turn类/粉灰气泡底色),身份变=新组;长回复
     多段同容器不拆碎。找不到容器返回null,回落旧role/gap/
     breakNext逻辑,不凭空拆。列表级容器(messages/chat-list等)
     是整页身份,爬到即停,不拿它当气泡。 */
  function bubbleKey(el) {
    var chain = ancestors(el, 8);
    var best = null, bestScore = 0;
    for (var i = 0; i < chain.length; i++) {
      var n = chain[i];
      if (n === document.body || n.tagName === 'MAIN') break;
      var cls = String(n.className || '');
      var hint = cls + ' ' + attr(n, 'data-role') + ' ' +
                 attr(n, 'data-testid') + ' ' +
                 attr(n, 'data-message-author-role');
      if (/messages|message-list|msg-list|chat-list|conversation-list|conversations|thread-list/i
            .test(cls)) break;
      var score = 0;
      if (attr(n, 'data-role') || attr(n, 'data-message-author-role'))
        score += 3;
      if ((/message|bubble/i.test(hint) ||
           /(^|[\s_-])(turn|msg)([\s_-]|$)/i.test(hint)) &&
          !/paragraph|content|markdown|prose/i.test(cls)) score += 2;
      var bg = parseRgb(style(n).backgroundColor);
      var r = rect(n), W = window.innerWidth || 430;
      /* 底色只认窄于整页的气泡:整页浅灰底容器同色,拿它当key
         全页一个身份,分隔全被同容器豁免拼回巨型条 */
      if (bg && bg.a > 0.05 && r.width > 0 && r.width < W * 0.96 &&
          ((bg.r > 180 && bg.r - bg.g > 15 && bg.r - bg.b > 10) ||
           (Math.abs(bg.r - bg.g) < 12 && Math.abs(bg.g - bg.b) < 12 &&
            bg.r > 200 && bg.r < 252))) score += 2;
      /* 同分取最内层:气泡本体身份,长回复各段同气泡不拆;
         行容器同分不覆盖,免得爬到列表级 */
      if (score > bestScore) { best = n; bestScore = score; }
    }
    return best;
  }
  function parseRgb(s) {
    var m = /rgba?\((\d+),\s*(\d+),\s*(\d+)(?:,\s*([\d.]+))?\)/.exec(s || '');
    if (!m) return null;
    return { r: +m[1], g: +m[2], b: +m[3],
             a: m[4] == null ? 1 : parseFloat(m[4]) };
  }
  function roleVote(unit, prevRole) {
    /* build338 历史只剩助手条根因:旧版底色逐祖先累加(用户粉
       +3,外层整页灰+2)且几何认叶子框——用户叶子常是整行宽
       flex行(cx居中/left贴左)再给助手+2,粉气泡被灰+宽反超
       判成助手并入助手组,历史用户条整批消失(实发有sentTexts
       锚点+5才正常,重启/下拉历史无锚点全丢)。修:底色只认
       最近一层有色祖先;几何认气泡容器框(bubbleKey)不认叶子
       整行框;补右对齐/align-self/justify-content信号;祖先
       放宽10层+aria/data-author等角色标记。 */
    var score = { user: 0, assistant: 0 }, why = [];
    var chain = ancestors(unit.el, 10);
    var bgDone338 = false, clsDone339 = false, alignDone339 = false;
    chain.forEach(function (n) {
      var hint = String(n.className || '') + ' ' +
                 attr(n, 'data-role') + ' ' + attr(n, 'data-testid') +
                 ' ' + attr(n, 'data-message-author-role') + ' ' +
                 attr(n, 'data-author') + ' ' + attr(n, 'data-sender') +
                 ' ' + attr(n, 'aria-label');
      if (!clsDone339 && /user-message|message-user|outgoing|from-me|self-message|my-message|(^|[\s_-])(user|human|mine|sent)([\s_-]|$)/i
            .test(hint)) { score.user += 4; why.push('clsU'); clsDone339 = true; }
      else if (!clsDone339 && /assistant-message|message-assistant|incoming|bot-message|from-ai|from-assistant|(^|[\s_-])(assistant|bot|ai)([\s_-]|$)/i
            .test(hint)) { score.assistant += 4; why.push('clsA'); clsDone339 = true; }
      if (!bgDone338) {
        var bg = parseRgb(style(n).backgroundColor);
        if (bg && bg.a > 0.05) {
          if (bg.r > 180 && bg.r - bg.g > 15 && bg.r - bg.b > 10) {
            score.user += 4; why.push('pink'); bgDone338 = true;
          } else if (Math.abs(bg.r - bg.g) < 12 &&
                     Math.abs(bg.g - bg.b) < 12 &&
                     bg.r > 200 && bg.r < 252) {
            /* 最近灰只在窄于整页时算助手气泡底;整页浅灰底
               不算,不给助手白送分反超用户粉 */
            var nr338 = rect(n), W338 = window.innerWidth || 430;
            if (nr338.width > 0 && nr338.width < W338 * 0.96) {
              score.assistant += 3; why.push('grey'); bgDone338 = true;
            }
          }
        }
      }
      var cs338 = style(n);
      if (!alignDone339 && (cs338.textAlign === 'right' || cs338.alignSelf === 'flex-end' ||
          cs338.justifyContent === 'flex-end' ||
          cs338.marginLeft === 'auto')) {
        score.user += 2; why.push('alignR'); alignDone339 = true;
      }
    });
    var W = window.innerWidth || 430;
    var key338 = bubbleKey(unit.el);
    var r = key338 ? rect(key338) : unit.rect;
    if (r.width > 0 && r.width < W * 0.98) {
      var cx = r.left + r.width / 2;
      if (cx > W * 0.58 && r.left > W * 0.3) {
        score.user += 3; why.push('right');
      } else if (cx < W * 0.45) {
        score.assistant += 3; why.push('left');
      } else if (r.width > W * 0.75 && r.left < W * 0.12) {
        score.assistant += 2; why.push('wide');
      }
    } else if (unit.rect.width > 0 && unit.rect.width < W * 0.7) {
      var ucx338 = unit.rect.left + unit.rect.width / 2;
      if (ucx338 > W * 0.58 && unit.rect.left > W * 0.3) {
        score.user += 3; why.push('rightLeaf');
      } else if (ucx338 < W * 0.45) {
        score.assistant += 3; why.push('leftLeaf');
      }
    }
    if (sentTexts.indexOf(flat(unit.text)) >= 0) {
      score.user += 5; why.push('anchor');
    }
    /* build448 发出附件文件名叶子/卡内叶子锚点:压过灰卡+左几何 */
    var fn448 = '';
    try { fn448 = flat(fileNameOf443(unit.text || '')); } catch (e448) {}
    if (fn448 && sentAttNames448.indexOf(fn448) >= 0) {
      score.user += 6; why.push('attAnchor');
    }
    if (score.user === score.assistant) {
      /* build339 平局不继承prevRole:短caption被并入助手根因 */
      return { role: 'assistant', why: 'tie-independent' };
    }
    return { role: score.user > score.assistant ? 'user' : 'assistant',
             why: why.join('+') || 'vote' };
  }
  /* 媒体移植五桥attachmentsOf口径:source子元素/data-src/srcset/
     file-card/a[href]文件判定、blob图转data、blob视频url空+
     blob:true(原生点开走playMsg页内播)、cover/poster绝对化、
     媒体排除不排button/aria-live、去顶部小图绝对过滤(改五桥
     avatar/emoji+<32小图口径,顶部真图不再被位置误杀)。 */
  var imgDataCache = {};
  function absUrl(u) {
    if (!u) return '';
    if (/^data:/i.test(u)) return u;
    if (/^blob:/i.test(u)) return ''; /* blob出不了页面,给原生也是死链 */
    if (/^[a-z][\w+.-]*:/i.test(u) && !/^https?:/i.test(u)) return '';
    try { return new URL(u, location.href).href; } catch (e) { return u; }
  }
  function convertImg(img, src, maxBytes443) {
    var _c334=imgDataCache[src]; if (_c334 && !(_c334.indexOf && _c334.indexOf('fail:')===0 && Date.now()-parseInt(_c334.slice(5),10)>8000)) return; /* build334 失败隔轮重试不永久灰 */
    daImgPut346(src, 'pending');
    function done(d) {
      daImgPut346(src, d || ('fail:'+Date.now()));
      if (d) schedule();
    }
    try {
      var w = img.tagName === 'IMG'
        ? (img.naturalWidth || img.clientWidth || 0) : 0;
      var h = img.naturalHeight || img.clientHeight || 0;
      if (w && h) {
        var sc = Math.min(1, 1280 / Math.max(w, h));
        var cv = document.createElement('canvas');
        cv.width = Math.max(1, Math.round(w * sc));
        cv.height = Math.max(1, Math.round(h * sc));
        cv.getContext('2d').drawImage(img, 0, 0, cv.width, cv.height);
        done(cv.toDataURL('image/jpeg', 0.82));
        return;
      }
    } catch (e) {}
    try {
      fetch(src, { credentials: 'include' })
        .then(function (r) { return r.blob(); })
        .then(function (b) {
          if (b.size > (maxBytes443 || 3000000)) { done('oversized:' + b.size); return; }
          var fr = new FileReader();
          fr.onload = function () { done(fr.result); };
          fr.onerror = function () { done(''); };
          fr.readAsDataURL(b);
        }).catch(function () { done(''); });
    } catch (e) { done(''); }
  }
  function srcsetFirst(el) {
    var ss = attr(el, 'srcset') || attr(el, 'data-srcset') || '';
    if (!ss || /^data:/i.test(ss)) return '';
    /* 取最大w候选,不假设顺序;无w描述取最后一个 */
    var best = '', bestW = -1;
    ss.split(',').forEach(function (cand) {
      var parts = cand.trim().split(/\s+/);
      var wm = /^(\d+)w$/.exec(parts[1] || '');
      var w = wm ? parseInt(wm[1], 10) : 0;
      if (parts[0] && w >= bestW) { bestW = w; best = parts[0]; }
    });
    return best;
  }
  var FILE_EXT443 = 'pdf|docx?|xlsx?|pptx?|zip|rar|7z|tar|gz|txt|md|csv|json|mp3|wav|m4a|aac|ogg|mp4|mov|webm|png|jpe?g|gif|webp|svg|apk|ipa|dmg|exe';
  function fileNameOf443(text) {
    var m = new RegExp('[^\\s/\\\\]{1,80}\\.(' + FILE_EXT443 + ')\\b', 'i')
      .exec(String(text || ''));
    return m ? m[0] : '';
  }
  function fileSizeOf443(text) {
    var m = /(\d+(?:\.\d+)?\s*(?:B|KB|MB|GB|K|M|G))\b/i
      .exec(String(text || ''));
    return m ? m[1].replace(/\s+/g, '') : '';
  }
  function mediaUnits() {
    var comp = composer();
    var out = [], seenList443 = [];
    /* composer托盘里的chip不是消息附件:发送前刮到会挂到上一条
       消息上造幻影附件。scope只认矮容器(整页form不算托盘)。 */
    var trayScope443 = composerTray443();
    function inTray443(el) {
      return !!(trayScope443 && el !== comp &&
        trayScope443.contains && trayScope443.contains(el));
    }
    function blobData443(el, src, maxBytes) {
      var cached = imgDataCache[src];
      if (cached && cached !== 'pending' &&
          cached.indexOf('fail') !== 0 &&
            cached.indexOf('oversized:') !== 0) return cached;
      convertImg(el, src, maxBytes || 12000000);
      return '';
    }
    function push(u) {
      /* 同url只在同一气泡容器内去重:同图发两次/助手重复贴图
         是两条附件,旧版全局去重把第二张吞掉 */
      var box = bubbleKey(u.el) || u.el.parentElement || u.el;
      var dk = u.kind + '|' + (u.url || u.name || '');
      if ((u.url || u.name) && seenList443.some(function (x) {
            return x.dk === dk && (x.box === box ||
              (x.box.contains && x.box.contains(box)) ||
              (box.contains && box.contains(x.box)));
          })) return;
      seenList443.push({ dk: dk, box: box });
      out.push(u);
    }
    var skipImgs443 = [];
    /* Muse视频卡形态:无<video>元素,封面图+时长/播放标记的卡,
       点开才建播放器。旧版只刮到封面图当图片附件,点开不能播。
       认卡推kind=video+cover,封面图不再重复推image;playMsg
       点卡提取真流。 */
    all('[class*="video-card"], [class*="video-player"], ' +
        '[data-testid*="video"]').forEach(function (card) {
      if (card.tagName === 'VIDEO' || inTray443(card) ||
          inExcludedTree(card, comp, true)) return;
      if (card.querySelector && card.querySelector('video')) return;
      var cr = rect(card);
      if (cr.width < 80 || cr.height < 60) return;
      var cardText = fullText(card) + ' ' + label(card);
      if (!/\d{1,2}:\d{2}/.test(cardText) &&
          !/播放|play/i.test(cardText) &&
          !/video-card|video-player/i.test(String(card.className || '')))
        return;
      var coverImg = card.querySelector ? card.querySelector('img') : null;
      var coverSrc = coverImg
        ? (coverImg.currentSrc || coverImg.src ||
           attr(coverImg, 'data-src') || srcsetFirst(coverImg) || '')
        : '';
      if (coverImg) skipImgs443.push(coverImg);
      push({ el: card, kind: 'video', url: '',
        name: label(card) || '视频',
        cover: /^blob:/i.test(coverSrc)
          ? blobData443(coverImg || card, coverSrc, 3000000)
          : absUrl(coverSrc),
        blob: true });
    });
    all('video').forEach(function (vd) {
      if (inTray443(vd) || inExcludedTree(vd, comp, true)) return;
      var vr333 = rect(vd);
      /* build333 顶部小视频=头像(日志tag=VIDEO cy=40 w=56),
         不是消息视频;消息视频宽度远大于头像 */
      if (vr333.top < 160 && vr333.width > 0 && vr333.width <= 120)
        return;
      var vsrc = vd.currentSrc || vd.src || attr(vd, 'data-src') || '';
      if (!vsrc && vd.querySelector) {
        var sEl = vd.querySelector('source');
        if (sEl) vsrc = sEl.src || attr(sEl, 'src') ||
                       attr(sEl, 'data-src') || '';
      }
      var blob = /^(blob|data):/i.test(vsrc);
      var rawCover443 = vd.poster || attr(vd, 'poster') ||
        attr(vd, 'data-poster') || attr(vd, 'data-cover') ||
        attr(vd, 'data-thumb') || '';
      var cover = /^blob:/i.test(rawCover443)
        ? blobData443(vd, rawCover443, 3000000)
        : absUrl(rawCover443);
      push({ el: vd, kind: 'video', url: blob ? '' : absUrl(vsrc),
        name: attr(vd, 'title') || label(vd) || '视频',
        cover: cover, blob: blob || !vsrc });
    });
    /* 语音/音频条:旧版完全不刮audio元素,语音消息整条消失 */
    all('audio').forEach(function (au) {
      if (inTray443(au) || inExcludedTree(au, comp, true)) return;
      var asrc = au.currentSrc || au.src || attr(au, 'data-src') || '';
      if (!asrc && au.querySelector) {
        var aSe = au.querySelector('source');
        if (aSe) asrc = aSe.src || attr(aSe, 'src') ||
                        attr(aSe, 'data-src') || '';
      }
      var ablob = /^(blob|data):/i.test(asrc);
      push({ el: au, kind: 'audio',
        url: ablob ? blobData443(au, asrc, 12000000) : absUrl(asrc),
        name: attr(au, 'title') || label(au) || '语音',
        cover: '', blob: ablob || !asrc });
    });
    all('img[src], img[data-src], img[srcset]').forEach(function (im) {
      if (inTray443(im) || skipImgs443.indexOf(im) >= 0 ||
          inExcludedTree(im, comp, true)) return;
      var src = im.currentSrc || im.src || attr(im, 'data-src') ||
                attr(im, 'data-original') || srcsetFirst(im) || '';
      if ((!src || /placeholder|blank|loading/i.test(src)) &&
          im.parentElement && im.parentElement.tagName === 'PICTURE') {
        var picSrc = im.parentElement.querySelector('source');
        if (picSrc) src = srcsetFirst(picSrc) || attr(picSrc, 'src') || src;
      }
      if (!src || /^data:image\/svg/i.test(src)) return;
      /* 长签名URL不丢:旧版>8192整图消失 */
      var cls = String(im.className || '');
      if (/avatar|emoji/i.test(cls) || /\/avatar/i.test(src)) return;
      /* build431 头像抽动桥侧:alt为助手名的小方图/头像语义祖先图
         不当附件(滚动后top>=160旧门失效,头像进出附件致条数振荡) */
      var alt431 = norm(attr(im, 'alt') || '');
      var rAlt431 = rect(im);
      if ((alt431 === 'Muse' || alt431 === 'JW') &&
          rAlt431.width > 0 && rAlt431.width <= 110 &&
          Math.abs(rAlt431.width - rAlt431.height) <= 8) return;
      /* alt纯表情的图=反应/表情图,不是消息附件,不造幻影条 */
      if (pureEmojiInfo(attr(im, 'alt') || '')) return;
      var r = rect(im);
      if (r.width && r.width < 32 && r.height < 32) return;
      /* 文件卡图标(zip/pdf小图标)不是图片附件:卡内有非图片
         文件名且图小,跳过,文件卡本体在下面推file */
      var fileCardAnc443 = ancestors(im, 4).filter(function (n) {
        return /file-card|attachment/i.test(String(n.className || '') +
          ' ' + attr(n, 'data-testid'));
      })[0];
      if (fileCardAnc443 && r.width <= 64 &&
          fileNameOf443(fullText(fileCardAnc443)) &&
          !/\.(png|jpe?g|gif|webp)$/i
            .test(fileNameOf443(fullText(fileCardAnc443)))) return;
      /* 圆形小方头像(气泡旁助手头像,滚动后top门失效):圆角
         接近全圆+小方+alt非文件名才跳,真图圆角裁切多为大图 */
      var radius443 = parseFloat(style(im).borderRadius) || 0;
      if (r.width > 0 && r.width <= 56 &&
          Math.abs(r.width - r.height) <= 6 &&
          (radius443 >= r.width / 2 - 2 ||
           /%$/.test(String(style(im).borderRadius || '')) &&
           radius443 >= 40) &&
          !fileNameOf443(alt431)) return;
      if (r.top < 160 && r.width > 0 && r.width <= 96 &&
          r.height > 0 && r.height <= 96 &&
          Math.abs(r.width - r.height) <= 8 &&
          alt431 && alt431.length <= 20 && !fileNameOf443(alt431))
        return; /* 顶部小方头像图,顶部真图(非方/无alt名)保留 */
      var name = attr(im, 'alt') || '图片';
      if (/^(data|blob):/i.test(src)) {
        if (/^data:/i.test(src) && src.length < 1500000) {
          push({ el: im, kind: 'image', url: src, name: name, cover: '' });
        } else {
          var cached = imgDataCache[src];
          if (cached && cached !== 'pending' && cached.indexOf('fail')!==0 && cached.indexOf('oversized:')!==0)
            push({ el: im, kind: 'image', url: cached, name: name,
                   cover: '' });
          else {
            /* 转换失败也保留占位:旧版失败后撤占位、重试时又出现,
               附件数振荡触发骤降守卫。占位稳定,后台隔轮重试转换。 */
            convertImg(im, src);
            push({ el: im, kind: 'image', url: '', name: name,
                   cover: '', blob: true });
          }
        }
        return;
      }
      push({ el: im, kind: 'image', url: absUrl(src), name: name,
             cover: '' });
    });
    all('a[download], a[href], [class*="file-card"], ' +
        '[data-testid*="file"], [class*="attachment"], ' +
        '[class*="document"], [data-testid*="document"], ' +
        '[data-url], [data-href], [data-download-url], ' +
        'button[aria-label*="下载"], button[aria-label*="download" i], ' +
        '[role="button"]'
        ).forEach(function (fe) {
      if (inTray443(fe) || inExcludedTree(fe, comp, true)) return;
      var href = fe.href || attr(fe, 'data-download-url') ||
                 attr(fe, 'data-url') || attr(fe, 'data-href') || '';
      if (!href && fe.querySelector) {
        var innerA = fe.querySelector('a[href], [data-download-url]');
        if (innerA) href = innerA.href ||
          attr(innerA, 'data-download-url') || '';
      }
      var dl = fe.getAttribute ? fe.getAttribute('download') : null;
      var cardText443 = fullText(fe);
      var fname443 = fileNameOf443(dl || '') ||
        fileNameOf443(label(fe)) || fileNameOf443(cardText443) ||
        fileNameOf443(href.split('?')[0]);
      var isCard443 = /file-card|attachment/i
        .test(String(fe.className || '') + ' ' + attr(fe, 'data-testid'));
      var hrefIsFile443 = new RegExp('\\.(' + FILE_EXT443 +
        ')(\\?|#|$)', 'i').test(href) ||
        /\/download(\/|\\?|$)|download=1/i.test(href);
      /* Muse文件卡形态:zip/pdf卡常是无href的div/button,点开
         才走下载接口。旧版无href不推,文件整条消失且纯附件
         发送验真永远等不到附件数。认:卡形态+文件名,或
         download属性,或href是文件/下载端点。代码头栏下载钮
         无文件名不认。 */
      var isFile = (dl !== null && dl !== undefined && !!fname443) ||
        hrefIsFile443 || (isCard443 && !!fname443) ||
        (!!fname443 && !!fileSizeOf443(cardText443)) ||
        (!!fname443 && /下载|download/i.test(label(fe)));
      if (!isFile) return;
      var name443 = fname443 || dl ||
        cardText443.split('\n')[0].slice(0, 60) || '文件';
      var kind443 = /\.(mp3|wav|m4a|aac|ogg)$/i.test(name443)
        ? 'audio' : 'file';
      var size443 = fileSizeOf443(cardText443);
      if (/^blob:/i.test(href)) {
        /* blob文件转data回填(上限12MB),转出前占位上屏 */
        var cachedF443 = imgDataCache[href];
        if (cachedF443 && cachedF443 !== 'pending' &&
            cachedF443.indexOf('fail') !== 0 &&
            cachedF443.indexOf('oversized:') !== 0)
          push({ el: fe, kind: kind443, url: cachedF443,
                 name: name443, size: size443, cover: '' });
        else {
          convertImg(fe, href, 12000000);
          push({ el: fe, kind: kind443, url: '', name: name443,
                 size: size443, cover: '', blob: true });
        }
        return;
      }
      push({ el: fe, kind: kind443, url: absUrl(href),
             name: name443, size: size443, cover: '',
             blob: !href });
    });
    return out;
  }
  /* 反应徽标结构证据:纯表情叶子本身分不清反应/真回复,靠
     小反应子树/aria标记/绝对定位小徽标/压在上一条气泡角上/
     紧贴上一条的小药丸(无消息气泡容器或容器只比叶子大一圈)。
     真表情回复在粉/灰气泡里(容器明显大于叶子)不命中。 */
  function reactionEvidence(u, groups, lastBottom) {
    var chain = ancestors(u.el, 6);
    for (var i = 0; i < chain.length; i++) {
      var hint = String(chain[i].className || '') + ' ' +
                 attr(chain[i], 'data-testid') + ' ' +
                 attr(chain[i], 'id') + ' ' +
                 attr(chain[i], 'aria-label');
      if (/reaction|react-badge|emoji-badge|反应|标记表情/i.test(hint) &&
          isSmallReactionSubtree(chain[i])) return true;
    }
    var r = u.rect;
    var pos = style(u.el).position;
    if ((pos === 'absolute' || pos === 'fixed') &&
        r.width <= 72 && r.height <= 72) return true;
    var last = groups[groups.length - 1];
    if (last && r.width > 0 && r.width <= 72 && r.height <= 72) {
      var cx = r.left + r.width / 2, cy = r.top + r.height / 2;
      var prevRects = [rect(last.el)];
      if (last.key) prevRects.push(rect(last.key));
      for (var j = 0; j < prevRects.length; j++) {
        var p = prevRects[j];
        if (p.width > 0 && cx >= p.left - 14 && cx <= p.right + 14 &&
            cy >= p.top - 14 && cy <= p.bottom + 14) return true;
      }
    }
    if (last && r.height > 0 && r.height <= 34 && r.width <= 64 &&
        lastBottom >= 0 && r.top - lastBottom >= -24 &&
        r.top - lastBottom <= 40) {
      var fs = parseFloat(style(u.el).fontSize) || 0;
      if (fs && fs > 16.5) return false;
      var key = bubbleKey(u.el);
      if (!key) return true;
      var kr = rect(key);
      if (kr.width <= r.width + 20 && kr.height <= r.height + 12)
        return true;
    }
    return false;
  }
  /* 首尾junk行剥离:计时/chrome状态/表情计数行混进正文首尾时
     只剥首尾,中间行(真回复列表等)不动;整条junk返回空。 */
  function cleanJunkLines(content) {
    /* build431 围栏内原样保留:旧版整条norm把代码缩进压成单空格,
       Python/YAML直接毁;只对围栏外文本norm/剥首尾junk行。 */
    var raw = String(content == null ? '' : content);
    if (!raw.trim()) return '';
    if (sentTexts.indexOf(flat(raw)) >= 0) return norm(raw);
    /* 状态行粘进气泡尾(同叶子「正文 仍在发送中」):剥掉状态
       后缀后与发送锚点全等才剥,真消息正文以此词结尾不误伤 */
    var statusSuffix443 = /\s*(仍在发送中|仍在发送|正在发送中|正在发送|发送失败|未发送成功)([·•|/／，。…:：;；、\-—_()（）]*(请稍候|请稍等|点击重试|轻点重试|重试|检查网络)?)?[.…。]*\s*$/;
    if (statusSuffix443.test(raw)) {
      var stripped443 = raw.replace(statusSuffix443, '');
      if (sentTexts.indexOf(flat(stripped443)) >= 0)
        return norm(stripped443);
    }
    function junkLine(line) {
      var t = line.trim();
      if (!t) return true;
      if (isOptionLineText(t)) return false; /* 选项行首尾不剥 */
      if (/^`{3,}/.test(t)) return false;
      var pure = pureEmojiInfo(t);
      if (pure) return pure.count > 0;
      return isChromeText(t);
    }
    var lines = raw.split('\n');
    var out = [], inFence = 0;
    lines.forEach(function (line) {
      var fm = /^\s*(`{3,})/.exec(line);
      if (fm && (!inFence || fm[1].length >= inFence)) {
        inFence = inFence ? 0 : fm[1].length;
        out.push(line.trim());
        return;
      }
      out.push(inFence ? line.replace(/\s+$/, '') : norm(line));
    });
    while (out.length && junkLine(out[0])) out.shift();
    while (out.length && junkLine(out[out.length - 1])) out.pop();
    /* 围栏外连续空行收敛,围栏内空行保留 */
    var res = [], fence2 = 0, blankRun = 0;
    out.forEach(function (line) {
      var fm2 = /^(`{3,})/.exec(line);
      if (fm2 && (!fence2 || fm2[1].length >= fence2))
        fence2 = fence2 ? 0 : fm2[1].length;
      if (!fence2 && !line) { if (++blankRun > 1) return; }
      else blankRun = 0;
      res.push(line);
    });
    return res.join('\n').trim();
  }
  function scrapeCore() {
    var units = leafUnits();
    var cand = units.filter(function (u) { return !u.separator; }).length;
    var chrome = 0, keep = 0;
    var groups = [], prevRole = null, breakNext = true, pendingThink = '';
    var breakHard431 = true; /* 硬分隔(hr/操作行/思考)vs代码chrome软分隔 */
    var pendingThinkEl = null, thinkHint = false;
    var lastBottom = -1, afterReactionSkip = false;
    var lastWasOption443 = false;
    /* 代码块语言头叶子(「python」+复制钮在pre上方)不是正文:
       旧版成独立条或拼在```前。紧邻pre的语言名单词叶子跳过,
       且不置breakNext免得把代码从本条拆出去。 */
    var codeHeadSkip = {};
    var codeChromeSep431 = {};
    units.forEach(function (u, ui) {
      /* 代码头栏操作钮(复制/运行/下载)紧邻pre:是代码chrome不是
         消息分隔,旧版置breakNext把正文与代码拆成两条,流式时
         首段被原生前缀合并留住、代码段进不来 */
      if (u.separator &&
          /^(复制|复制代码|运行|下载|copy|copycode|run|download)$/i
            .test(flat(u.text || ''))) {
        for (var ci431 = ui + 1; ci431 < units.length &&
             ci431 <= ui + 3; ci431++) {
          if (units[ci431].pre ||
              (units[ci431].el && units[ci431].el.tagName === 'PRE')) {
            codeChromeSep431[ui] = 1; break;
          }
          if (!units[ci431].separator &&
              !/^(python|javascript|typescript|java|c|c\+\+|c#|go|rust|swift|kotlin|php|ruby|html|css|json|xml|sql|bash|shell|sh|yaml|yml|toml|markdown|md|text|plaintext|objective-c|objc|dart|lua|perl|r|scala|vue|jsx|tsx)$/i
                .test(flat(units[ci431].text || ''))) break;
        }
      }
    });
    units.forEach(function (u, ui) {
      if (u.separator) return;
      /* 用户真发了「python」且回复带代码块时不许跳过用户条 */
      if (sentTexts.indexOf(flat(u.text)) >= 0) return;
      if (!/^(python|javascript|typescript|java|c|c\+\+|c#|go|rust|swift|kotlin|php|ruby|html|css|json|xml|sql|bash|shell|sh|yaml|yml|toml|markdown|md|text|plaintext|objective-c|objc|dart|lua|perl|r|scala|vue|jsx|tsx)$/i
            .test(flat(u.text))) return;
      for (var ni = ui + 1; ni < units.length && ni <= ui + 3; ni++) {
        if (units[ni].separator) continue;
        var nel = units[ni].el;
        if (units[ni].pre || nel.tagName === 'PRE' ||
            (nel.closest && nel.closest('pre'))) {
          codeHeadSkip[ui] = 1;
          if (!units[ni].lang) units[ni].lang = flat(u.text).toLowerCase();
        }
        break;
      }
    });
    units.forEach(function (u, ui) {
      if (codeHeadSkip[ui]) { chrome++; return; }
      /* 被排除分隔节点置breakNext:操作行/状态区/hr夹在两条
         同role消息间时必须断组,防多条拼巨型条 */
      if (u.separator) {
        chrome++;
        if (!codeChromeSep431[ui]) { breakNext = true; breakHard431 = true; }
        if (/^(正在思考|思考中|thinking|正在预热|预热中|准备中|唤醒中|启动中|warming)/i
              .test(u.text || '')) thinkHint = true;
        return;
      }
      var chain = ancestors(u.el, 5);
      var anchored = sentTexts.indexOf(flat(u.text)) >= 0;
      /* 纯表情反应:计数形态(😂1)或结构证据命中才丢,且不置
         breakNext(徽标贴在原消息上,断组会把原消息拆碎);
         无证据的纯表情是真回复,照常进(绕过chrome多表情规则)。
         紧跟反应徽标的纯数字叶子是计数,一并丢。 */
      var pure = pureEmojiInfo(u.text);
      if (pure && !anchored &&
          (pure.count > 0 || reactionEvidence(u, groups, lastBottom))) {
        chrome++; afterReactionSkip = true; return;
      }
      if (afterReactionSkip && !anchored &&
          /^\+?\d{1,4}$/.test(flat(u.text))) {
        chrome++; afterReactionSkip = false; return;
      }
      afterReactionSkip = false;
      if (!pure && isChromeText(u.text)) {
        /* 「正在思考/预热中」状态叶被chrome吞时也要留生成信号:
           generatingState只认thinkHint+thinkingClass,无class的
           状态叶旧版gen=false,原生提前定稿丢增量 */
        if (!anchored &&
            /^(正在思考|思考中|thinking|正在预热|预热中|准备中|唤醒中|启动中|warming)/i
              .test(u.text)) thinkHint = true;
        chrome++; breakNext = true; breakHard431 = true; return;
      }
      /* 计时容器里的时长/思考词是计时不是正文,也不进thinking */
      var isTimer = !anchored && chain.some(function (n) {
        return /timer|elapsed|think(ing)?[-_ ]?time|计时/i
          .test(String(n.className || '') + ' ' +
                attr(n, 'data-testid'));
      });
      if (isTimer && flat(u.text).length <= 24 &&
          (isTimingText(u.text) || isPureDurationText(u.text) ||
           /思考|thinking|thought/i.test(u.text))) {
        chrome++; breakNext = true; breakHard431 = true; return;
      }
      var chain8_443 = ancestors(u.el, 8);
      var isThink = !anchored && chain8_443.some(function (n) {
        return /thinking|reasoning/i.test(String(n.className || '') +
          ' ' + attr(n, 'data-testid') + ' ' + attr(n, 'aria-label'));
      });
      if (isThink) {
        /* thinking容器内的计时叶子不许覆盖/冒充思考正文;
           多段思考累积保留,不被后一段顶掉 */
        if (isTimingText(u.text) || isPureDurationText(u.text)) {
          chrome++; breakNext = true; breakHard431 = true; return;
        }
        thinkHint = true;
        pendingThinkEl = u.el;
        pendingThink = pendingThink
          ? pendingThink + '\n' + u.text : u.text;
        breakNext = true; breakHard431 = true; return;
      }
      /* 预热叶子不进气泡也不当thinking正文,只断组;
         generating由thinkingEl认预热 */
      var isWarm = !anchored && chain8_443.some(function (n) {
        return /(^|[\s_-])(warm|preheat)([\s_-]|$)|warm-?up|warming|preheating/i
          .test(String(n.className || '') + ' ' + attr(n, 'data-testid'));
      });
      if (isWarm) { chrome++; breakNext = true; breakHard431 = true; thinkHint = true; return; }
      var v = roleVote(u, prevRole);
      /* A/B/C选项行归助手:选项卡常与题干不同容器、按钮几何
         还可能投user,旧路被断组/串成用户条。非锚点选项行且
         上一组是助手(或上一叶子也是选项)时强制助手并同组;
         用户真发选项行有锚点,不劫持。 */
      var isOptBtn443 = !anchored && isOptionButton443(u);
      var isOpt443 = !anchored &&
        (isOptionLineText(u.text) || isOptBtn443);
      /* 选项按钮是助手出的题:题干可能只剩思考/被chrome吞,
         prevRole还是user时旧版不强制,右对齐选项钮被投成
         用户条且把pendingThink清掉。按钮形态直接归助手;
         纯文本选项行仍要求上一组助手/上一叶子选项才并入。 */
      var optMerge443 = !!(isOpt443 && groups.length &&
        groups[groups.length - 1].role === 'assistant' &&
        (prevRole === 'assistant' || lastWasOption443 ||
         isOptBtn443));
      if (isOptBtn443 || (isOpt443 &&
          (optMerge443 || prevRole !== 'user')))
        v = { role: 'assistant', why: 'option-line' };
      /* 思考后紧跟用户条=该轮已取消/思考作废,不许把陈旧
         pendingThink挂到下一条助手回复上 */
      if (v.role === 'user') { pendingThink = ''; pendingThinkEl = null; }
      var gap = (lastBottom >= 0 && u.rect.height > 0)
        ? u.rect.top - lastBottom : 0;
      var last = groups[groups.length - 1];
      var sameLine = last && u.rect.height > 0 &&
        Math.abs(u.rect.top - last.lastTop) < 8;
      /* bubbleKey容器身份:变了即新组(同role相邻两条也断);
         同容器时长回复多段不被分隔/gap拆碎;任一侧无容器
         回落旧breakNext/gap逻辑 */
      var key = bubbleKey(u.el);
      var sameBox = !!(last && last.key && key && last.key === key);
      var boxChanged = !!(last && last.key && key && last.key !== key);
      /* build431 代码段并回本条助手:代码容器key与正文气泡不同/
         头栏软分隔时旧版拆条,原生只留首段。无硬分隔、无待挂
         思考、间隔不大时强制同组;硬分隔后新条以代码开头不并。 */
      var isPre431 = !!(u.pre || chain.some(function (n) {
        return n.tagName === 'PRE'; }));
      var forceCodeMerge431 = !!(isPre431 && last &&
        last.role === 'assistant' && v.role === 'assistant' &&
        !pendingThink && !breakHard431 && gap <= 160);
      if (!optMerge443 && (!last || v.role !== last.role ||
          ((boxChanged || (breakNext && !sameBox) ||
            (gap > 90 && !sameBox)) && !forceCodeMerge431))) {
        last = { role: v.role, parts: [], el: u.el, order: u.order,
                 thinking: '', sources: [], attachments: [], key: key,
                 lastTop: u.rect.top };
        if (v.role === 'assistant' && pendingThink) {
          last.thinking = pendingThink;
          pendingThink = ''; pendingThinkEl = null;
        }
        groups.push(last);
      }
      if (!last.key && key) last.key = key;
      last.parts.push({ text: u.text, sameLine: !!sameLine,
                        pre: isPre431,
                        run: !!u.run,
                        lang: u.lang || (function () {
                          for (var i = 0; i < chain.length; i++) {
                            var m = /language-([\w+#-]+)/
                              .exec(String(chain[i].className || ''));
                            if (m) return m[1];
                          }
                          return '';
                        })() });
      last.lastTop = u.rect.top;
      if (u.rect.height > 0) lastBottom = u.rect.bottom;
      prevRole = v.role;
      lastWasOption443 = isOpt443;
      breakNext = false; breakHard431 = false;
      keep++;
      if (v.role === 'assistant') {
        /* 链接已并入父叶子文本,来源从本叶子后代a[href]收;
           叶子本身是a时chain路照旧 */
        var anchors = chain.filter(function (n) {
          return n.tagName === 'A';
        });
        if (u.el.querySelectorAll)
          anchors = anchors.concat(
            Array.prototype.slice.call(u.el.querySelectorAll('a[href]')));
        anchors.forEach(function (n) {
          var href = attr(n, 'href');
          if (/^https?:/i.test(href) &&
              !last.sources.some(function (s) { return s.url === href; }))
            last.sources.push({
              title: norm(n.textContent || '') || u.text,
              url: href, site: '', date: '', snippet: '', icon: '' });
        });
      }
    });
    /* 尾部pendingThink(生成中只有思考、正文未出)旧版整段丢,
       原生只见generating不见思考。末组是用户/无组/仍有停止钮
       时建thinking-only助手组;末组已是助手且无停止信号时
       多半是排在回复下方的已完成思考,挂回该组不另造条。 */
    if (pendingThink) {
      var tailGroup = groups[groups.length - 1];
      if (!tailGroup || tailGroup.role === 'user' || stopButton()) {
        groups.push({ role: 'assistant', parts: [],
          el: pendingThinkEl || document.body, order: 0,
          thinking: pendingThink, sources: [], attachments: [],
          key: null, lastTop: pendingThinkEl
            ? rect(pendingThinkEl).top : 0 });
      } else if (!tailGroup.thinking) {
        tailGroup.thinking = pendingThink;
      } else if (tailGroup.thinking.indexOf(pendingThink) < 0) {
        tailGroup.thinking += '\n' + pendingThink;
      }
      pendingThink = ''; pendingThinkEl = null;
    }
    var media = mediaUnits();
    media.forEach(function (md) {
      /* build340 媒体按发送方归属:先认媒体自身发送方(标记/底色/
         右对齐几何 roleVote),强信号时只在同发送方组里选目标,
         用户发的图/视频不因最近距离串到上一条助手回复;同容器
         证据与发送方冲突时发送方为准。无强信号才同容器>最近。 */
      var mv340 = roleVote({ el: md.el, text: '', rect: rect(md.el) }, '');
      var strong340 = /clsU|clsA|pink|grey|alignR|right|left/.test(mv340.why || '');
      var target = null, mdKey339 = bubbleKey(md.el);
      groups.forEach(function (g) {
        if (target) return;
        if (strong340 && g.role !== mv340.role) return;
        if (mdKey339 && g.key && mdKey339 === g.key) target = g;
        else if (g.el && g.el.contains && g.el.contains(md.el)) target = g;
        else if (md.el && md.el.contains && md.el.contains(g.el)) target = g;
      });
      if (!target && groups.length) {
        var mr339 = rect(md.el), bestD339 = 1e18;
        groups.forEach(function (g) {
          if (strong340 && g.role !== mv340.role) return;
          var gr339 = rect(g.el);
          var d339 = Math.abs((gr339.top + gr339.height / 2) -
                              (mr339.top + mr339.height / 2));
          if (d339 < bestD339) { bestD339 = d339; target = g; }
        });
      }
      if (!target) {
        target = { role: mv340.role, parts: [], el: md.el, order: 0,
                   thinking: '', sources: [], attachments: [],
                   key: mdKey339, lastTop: rect(md.el).top };
        /* 按视觉位置插入,不堆到表尾串序 */
        var ins340 = groups.length, mt340 = rect(md.el).top;
        for (var gi340 = 0; gi340 < groups.length; gi340++) {
          if (rect(groups[gi340].el).top > mt340) { ins340 = gi340; break; }
        }
        groups.splice(ins340, 0, target);
      }
      /* url空的blob占位不按url去重(同组多张blob图各占一位,
         转data后schedule重刮回填);blob标记带给原生走playMsg */
      /* 组内媒体元素留档(不进post数据):playMsg按消息下标
         定位本条video,旧版拿消息下标当video序号还回落最后一
         个,点开的常是别条/头像视频 */
      if (!target.mediaEls) target.mediaEls = [];
      target.mediaEls.push(md.el);
      if (!md.url || !target.attachments.some(function (a) {
            return a.url === md.url; }))
        target.attachments.push({ kind: md.kind, url: md.url,
          link: md.url, name: md.name, size: md.size || '', cover: md.cover,
          blob: !!md.blob });
    });
    /* build448 回声组合并(历史/重启无附件锚点):assistant组
       正文只是文件名(±大小)或空文且附件与相邻user组同名/同url
       =用户附件卡被误判的回声,附件并回user组整组删。真回复
       文件名不同/带正文不碰。回声占assistant位还会让原生
       union弱对齐缩表保留旧模型,真回复进不来,删回声即解。 */
    var echo448 = 0;
    groups = groups.filter(function (g, gi) {
      if (g.role !== 'assistant') return true;
      var txt448 = flat(g.parts.map(function (p) {
        return p.text; }).join(' '));
      var fnOnly448 = '';
      try { fnOnly448 = flat(fileNameOf443(txt448)); } catch (e) {}
      var isFnOnly448 = !!fnOnly448 &&
        (txt448 === fnOnly448 ||
         txt448.indexOf(fnOnly448) === 0 &&
         /^[\d.]+(B|KB|MB|GB|K|M|G)?$/i
           .test(txt448.slice(fnOnly448.length)));
      if (!isFnOnly448 && txt448) return true;
      var near448 = [groups[gi - 1], groups[gi + 1]].filter(
        function (x) { return x && x.role === 'user'; });
      if (!near448.length) return true;
      var dup448 = isFnOnly448 && near448.some(function (u) {
        return u.attachments.some(function (a) {
          return flat(a.name || '') === fnOnly448; }) ||
          sentAttNames448.indexOf(fnOnly448) >= 0;
      });
      if (!dup448 && !txt448 && g.attachments.length)
        dup448 = g.attachments.every(function (a) {
          return near448.some(function (u) {
            return u.attachments.some(function (b) {
              return (a.name && flat(a.name) === flat(b.name || '')) ||
                (a.url && a.url === b.url); });
          });
        });
      if (!dup448) return true;
      var host448 = near448[0];
      g.attachments.forEach(function (a) {
        if (!host448.attachments.some(function (b) {
              return (a.name && flat(a.name) === flat(b.name || '')) ||
                (a.url && a.url === b.url); }))
          host448.attachments.push(a);
      });
      echo448++;
      return false;
    });
    if (echo448) diag('build448 muse附件回声合并 drop=' + echo448);
    /* 空条终检:正文剥首尾junk行后为空、且无可用附件
       (url/cover/blob任一)的组整条丢,不造空气泡;有附件时
       junk正文清成空串,图文消息只留图不留反应/chrome字。
       entries与groups平行过滤,原生按list下标找组不串位。 */
    var entries = groups.map(function (g, i) {
      var content = '';
      /* 文件卡叶子(文件名+大小)与附件卡重复:本组已有同名附件
         时正文不再带一遍文件名。用户真发同名文本有锚点不剥。 */
      var attNames443 = g.attachments.map(function (a) {
        return flat(a.name || '');
      }).filter(Boolean);
      var parts443 = g.parts.filter(function (p) {
        if (p.pre || !attNames443.length) return true;
        if (sentTexts.indexOf(flat(p.text)) >= 0) return true;
        var pf = flat(p.text);
        return !attNames443.some(function (nm) {
          return pf === nm ||
            (pf.indexOf(nm) === 0 &&
             /^[\d.]+(B|KB|MB|GB|K|M|G)?(下载|download)?$/i
               .test(pf.slice(nm.length)));
        });
      });
      parts443.forEach(function (p, pi) {
        var t = p.pre ? fence431(p.text, p.lang, p.run) : p.text;
        if (pi === 0) content = t;
        else content += (p.sameLine && !p.pre ? ' ' : '\n') + t;
      });
      var atts = g.attachments.filter(function (a) {
        return a.url || a.cover || a.blob;
      });
      /* 赞踩回读:旧版恒false,网页已赞/已踩原生永远显未选,
         再点变取消却以为是选中。只认本组容器内aria-pressed=
         true的赞/踩钮;容器装着别组时不读防串条。 */
      var liked = false, disliked = false;
      if (g.role !== 'user') {
        /* 操作行在气泡外:逐层上扩到装有别组元素的祖先为止 */
        var scope = g.key || g.el;
        for (var up = 0; up < 6 && scope && !liked && !disliked; up++) {
          all('button, [role="button"]', scope).forEach(function (b) {
            if (attr(b, 'aria-pressed') !== 'true') return;
            var lb = label(b) || norm(directText(b));
            if (/^(踩|点踩|dislike|没用|不喜欢)$/i.test(lb))
              disliked = true;
            else if (/^(赞|点赞|like|有用|喜欢)$/i.test(lb))
              liked = true;
          });
          if (liked || disliked) break;
          var parent = scope.parentElement;
          if (!parent || parent === document.body) break;
          if (groups.some(function (og) {
                return og !== g && og.el && parent.contains &&
                  parent.contains(og.el) &&
                  !(g.el && g.el.contains && g.el.contains(og.el));
              })) break;
          scope = parent;
        }
      }
      return { g: g, m: { role: g.role,
               content: cleanJunkLines(content),
               thinking: cleanJunkLines(g.thinking || ''),
               sources: g.sources, attachments: atts,
               messageId: (g.role === 'user' ? 'u_' : 'a_') + i,
               liked: liked, disliked: disliked } };
    }).filter(function (e) {
      return e.m.content || e.m.attachments.length || e.m.thinking; /* build339 thinking-only保留 */
    });
    var list = entries.map(function (e) { return e.m; });
    /* build333 历史标题过滤(全日志对账:抽屉/历史打开时cand62
       keep47 list39,历史整表成assistant进模型,关抽屉回list4
       触发骤降守卫):与已刮历史标题全等/以标题开头的助手条
       丢弃;锚点命中的用户原文豁免。标题缓存5s,刮取高频不重扫。 */
    if (Date.now() - convTitlesAt333 > 5000) {
      try { collectConversations333(); } catch (e) {}
    }
    var banned333 = convTitles333.filter(function (t) {
      return t && t !== '主聊天';
    }).map(function (t) { return flat(t); });
    if (banned333.length) {
      var before333 = list.length;
      entries = entries.filter(function (e) {
        var m = e.m;
        if (m.role === 'user' ||
            sentTexts.indexOf(flat(m.content)) >= 0) return true;
        var f = flat(m.content);
        return !banned333.some(function (b) {
          return f === b || (b.length >= 6 && f.indexOf(b) === 0);
        });
      });
      list = entries.map(function (e) { return e.m; });
      if (list.length !== before333)
        diag('build333 历史标题过滤丢=' + (before333 - list.length) +
             ' list=' + list.length + ' cid=' + convId333());
    }
    list.forEach(function (m, i) {
      m.messageId = (m.role === 'user' ? 'u_' : 'a_') + i;
    });
    return { list: list,
             groups: entries.map(function (e) { return e.g; }),
             cand: cand, chrome: chrome, keep: keep,
             thinkHint: thinkHint };
  }
  var lastGenCid = '';
  /* build443 定稿锁存(同病确认:Muse gen=停止钮/思考/尾文
     增长瞬时判定无锁存,定稿后残留停止钮/思考容器/迟到尾
     文变化会把已done轮次拉回gen=1)。按Muse信号适配:
     generatingState定稿帧(gen真->假且末条助手,发送卡住
     stuck放下gen不算定稿)锁存12s,窗内gen恒假、心跳不发;
     逃逸只认真新一轮(用户条数增加/桥发送成功/重新生成或
     编辑重发已点)或末条实质增长>定稿最大长64字。 */
  var clDone443 = { at: 0, cid: '', userN: 0, maxLen: 0 };
  var clMaxLen443 = 0;
  function clDoneLatched443(cid) {
    if (!clDone443.at) return false;
    if ((cid && clDone443.cid !== cid) ||
        Date.now() - clDone443.at > 12000) {
      clDone443.at = 0; return false;
    }
    return true;
  }
  function clNewRound443() {
    clDone443.at = 0; clMaxLen443 = 0;
  }
  function generatingState(list, cid, thinkHint) {
    var now = Date.now();
    /* 切会话重置尾文基线:旧版拿上一会话尾文比新会话,更长
       就误判生成中1.5s,wasGen也串到新会话 */
    if (cid && cid !== lastGenCid) {
      lastGenCid = cid;
      lastTail = ''; lastGrowAt = 0; wasGen = false; genSince = 0;
      clNewRound443(); /* 切会话不串定稿锁存 */
    }
    var tail = '';
    for (var i = list.length - 1; i >= 0; i--)
      if (list[i].role !== 'user') {
        tail = list[i].content || list[i].thinking || ''; break;
      }
    /* 尾文任意变化都算流式活动:旧版只认变长,流式改写/缩短
       (纠错重排)时growing熄火,stop/think又没刮到就误报完成 */
    if (tail && tail !== lastTail) {
      if (lastTail) lastGrowAt = now;
      lastTail = tail;
    }
    var stop = !!stopButton();
    /* thinkHint来自本轮scrapeCore叶子扫描,不再为thinkingEl
       整页leafUnits第二遍(流式50ms一刮时双倍开销) */
    var think = thinkHint != null
      ? (!!thinkHint || !!thinkingClassEl()) : !!thinkingEl();
    var growing = !!(lastGrowAt && now - lastGrowAt < 1500);
    /* 发送卡住时停止钮是假生成信号:「仍在发送中」>=25s且助手
       尾文未变(或已显发送失败)则gen放下,不永久卡生成态;
       恢复动作(失败重试/可交互状态行各一次)也在此触发。
       真送达后状态行消失/尾文增长,gen自然恢复。 */
    var stuck443 = sendStuck443(cid, tail);
    var userN443 = 0, lastAsst443 = null, li443;
    for (li443 = 0; li443 < list.length; li443++) {
      if (list[li443].role === 'user') userN443++;
      else lastAsst443 = list[li443];
    }
    var tailLen443 = lastAsst443
      ? (lastAsst443.content || '').length +
        (lastAsst443.thinking || '').length : 0;
    if (clDoneLatched443(cid) &&
        (userN443 > clDone443.userN ||
         tailLen443 > clDone443.maxLen + 64 ||
         /* 锁存时stop/think已缺席,之后再出现是新活动不是残留;
            小增量(选项按钮/短句)伴随新信号也逃逸,不被定稿吞 */
         ((stop || think) && tailLen443 !== clDone443.maxLen) ||
         (stop && think)))
      clNewRound443(); /* 网页直发新一轮/实质增长/新信号逃逸 */
    var gen = !stuck443 && !!(stop || think || growing);
    if (clDoneLatched443(cid)) gen = false; /* 定稿锁存压残留信号 */
    if (gen && tailLen443 > clMaxLen443) clMaxLen443 = tailLen443;
    if (wasGen && !gen && !stuck443 && lastAsst443 &&
        list.length && list[list.length - 1].role !== 'user') {
      clDone443 = { at: now, cid: cid, userN: userN443,
        maxLen: Math.max(clMaxLen443, tailLen443) };
      clMaxLen443 = 0;
    }
    if (gen && !wasGen) genSince = now;
    wasGen = gen;
    return { gen: gen, stop: stop, think: think };
  }
  function innerTextFallback320() {
    /* build320 兜底:叶子刮取全空但body有文本(结构全变/文本节点
       形态不同)时按innerText行序组条,锚点判user其余assistant合并,
       chrome行排除;只在主路list为空时用,不与主路叠加重复。
       build333:历史标题/侧栏标签行同样排除,首页兜底不许把
       历史列表刮成回复(锚点行豁免,用户真发同文不误杀)。 */
    var banned333 = {};
    try {
      collectConversations333().forEach(function (c) {
        if (c.title) banned333[flat(c.title)] = 1;
      });
      collectSideItems333().forEach(function (s) {
        if (s.label) banned333[flat(s.label)] = 1;
      });
    } catch (e) {}
    var lines = String((document.body && document.body.innerText) || '')
      .split(/\n+/).map(function (x) { return norm(x); })
      .filter(function (x) {
        return x && !isChromeText(x) &&
          (sentTexts.indexOf(flat(x)) >= 0 || !banned333[flat(x)]);
      });
    /* 兜底无结构证据分反应/真表情回复:有其它正文行时纯表情
       行按反应丢,只有表情行时保留(可能是真回复);
       表情+计数形态恒丢。 */
    if (lines.some(function (x) { return !pureEmojiInfo(x); }))
      lines = lines.filter(function (x) {
        return sentTexts.indexOf(flat(x)) >= 0 || !pureEmojiInfo(x);
      });
    else
      lines = lines.filter(function (x) {
        var p = pureEmojiInfo(x);
        return !p || !p.count;
      });
    var out = [], prev = '';
    lines.forEach(function (t) {
      if (t === prev) return; prev = t;
      var role = sentTexts.indexOf(flat(t)) >= 0 ? 'user' : 'assistant';
      var last = out[out.length - 1];
      if (last && last.role === role && role === 'assistant')
        last.content += '\n' + t;
      else out.push({ role: role, content: t, thinking: '',
        sources: [], attachments: [],
        messageId: (role === 'user' ? 'u_' : 'a_') + out.length,
        liked: false, disliked: false });
    });
    return out;
  }
  /* build333 会话身份修正(332误判):Muse主聊天就在path=/
     (125647日志cand16/keep11/list4/composer1/gen变化都在path=/,
     332把/当非会话整表skip,原生回复全没)。区分口径:
     path=/ 是主聊天当前会话,cid稳定=muse-main(与侧聊区分,
     切换不串,过统一提交门无cid拦截);侧聊路径(/chat/<id>、
     /side-chat/<id>等或?id=)cid=pathname+search;其余页面
     (历史列表/设置/登录等无会话id)不刮消息。首页历史列表/
     侧栏条目靠inExcludedTree整树排除永不进消息模型,不靠
     整页不刮。 */
  function isConvHref333(href) {
    if (!href) return false;
    var u = String(href);
    if (/\/(side-?chat|chat|c|conversation|thread|session)\/[^/?#]+/i
          .test(u)) return true;
    if (/[?&#](chat|conversation|thread|session|side-?chat)(Id|_id)?=[^&#]+/i
          .test(u)) return true;
    return false;
  }
  function convId333() {
    var p = location.pathname || '/';
    if (p === '/' || p === '') {
      /* 查询串带会话id时不是主聊天,是侧聊 */
      if (isConvHref333(location.search || '') ||
          isConvHref333(location.hash || ''))
        return p + (location.search || '') + (location.hash || '');
      if (convOverride333) return convOverride333;
      return 'muse-main';
    }
    if (isConvHref333(p) || isConvHref333(location.search || '')) {
      var routed = p + (location.search || '');
      if (convOverride333 && convOverride333 !== routed)
        convOverride333 = ''; /* 路由已定案,浮层覆盖失效 */
      return routed;
    }
    return '';
  }
  function validConv332() { return !!convId333(); }
  /* build458 Muse收不到回复(003829日志):虚拟列表窗口抖动
     list 9->8->9,缩表轮直接上报,原生弱对齐保留旧模型,
     新回复被旧模型盖住永不入屏。桥侧上报前先与上轮表做
     锚点合并:窗前/窗后保留,窗内以新刮为准,匹配对取
     正文更长者;缩表不删已抓到的新回复。切会话(cid变)
     整表重置,不串台。 */
  function fp458(m) {
    return (m.role || '') + '|' +
      String(m.content || '').replace(/\s+/g, ' ').slice(0, 120);
  }
  function merge458(list, cid) {
    if (!list.length || cid !== lastMergedCid458 || !lastMerged458 ||
        !lastMerged458.length) {
      if (list.length) {
        lastMerged458 = list; lastMergedCid458 = cid;
        mergedSuspect458 = 0;
      }
      return list;
    }
    var old = lastMerged458, n = old.length, m = list.length;
    /* 锚点对齐改投票计数(O(n+m)):旧版m>=n且尾指纹变就直报,
       虚拟窗平移(丢头+新尾)时窗前历史整段被直报表吞掉;
       现任何条数都先对齐合并,对不上才按骤降嫌疑处理。 */
    var oldFp = old.map(fp458), listFp = list.map(fp458);
    var posByFp = {};
    oldFp.forEach(function (f, i) {
      (posByFp[f] = posByFp[f] || []).push(i);
    });
    var votes = {}, bestK = n - m, bestScore = -1;
    listFp.forEach(function (f, j) {
      (posByFp[f] || []).forEach(function (i) {
        var k = i - j;
        votes[k] = (votes[k] || 0) + 1;
      });
    });
    Object.keys(votes).forEach(function (ks) {
      var k = Number(ks), score = votes[ks];
      if (score > bestScore ||
          (score === bestScore && k === n - m)) {
        bestScore = score; bestK = k;
      }
    });
    var need = Math.max(1, Math.floor(Math.min(n, m) / 2));
    if (bestScore < need) {
      /* 条数骤降且锚点对不上=半截渲染/虚拟窗抖动嫌疑:先保留
         旧表不提交缩表、不污染合并基线;连续3轮都对不上才认
         真删/真替换接受新表,防旧表永久盖住新内容。 */
      var suspectKey458 = m + '|' + bestScore + '|' +
        (listFp[0] || '') + '|' + (listFp[m - 1] || '');
      var suspectNow458 = Date.now();
      if (suspectKey458 !== mergedSuspectKey458 ||
          suspectNow458 - mergedSuspectAt458 >= 900) {
        mergedSuspectKey458 = suspectKey458;
        mergedSuspectAt458 = suspectNow458;
        mergedSuspect458++;
      } /* post/evaluate双路同表不重复计数 */
      if (m < n && mergedSuspect458 < 3) {
        diag('build458 刮取骤降保留旧表 刮回=' + m + ' 基线=' + n +
             ' score=' + bestScore + ' suspect=' + mergedSuspect458);
        return old;
      }
      mergedSuspect458 = 0;
      lastMerged458 = list; return list;
    }
    mergedSuspect458 = 0;
    var out = [], i, j;
    for (i = 0; i < bestK && i < n; i++) out.push(old[i]);
    for (j = 0; j < m; j++) {
      i = bestK + j;
      if (i >= 0 && i < n && oldFp[i] === listFp[j] &&
          String(old[i].content || '').length >
            String(list[j].content || '').length)
        out.push(old[i]); /* 变体缩水取长,不回退首段 */
      else out.push(list[j]);
    }
    for (i = bestK + m; i < n; i++) if (i >= 0) out.push(old[i]);
    if (out.length !== m)
      diag('build458 桥侧合并防吞 刮回=' + m + ' 合并=' + out.length +
           ' k=' + bestK + ' score=' + bestScore);
    lastMerged458 = out;
    return out;
  }
  function scrapeMessages(force) {
    try {
      var cid333 = convId333();
      if (!cid333) {
        diag('build333 非会话页不刮消息 path=' + location.pathname);
        checkLogin(); return;
      }
      /* build431 强登出证据(密码框/页眉或登录弹窗的登录钮)时不
         再post旧消息表:旧表每post一次原生就续一次登录证据,
         掉线被旧消息永久掩盖。先报needLogin,消息停报。 */
      if (!IN_FRAME && strongLogout431()) {
        checkLogin();
        diag('build431 强登出停报旧消息 path=' + location.pathname);
        return;
      }
      refreshLeft333(); /* build333 左卡数据源节流同步,不等打开抽屉 */
      var core = scrapeCore();
      var fallback320 = 0;
      /* build484 /thread/new 是真空旁聊:欢迎语/建议词不是消息,
         禁 innerText 兜底把空页刮成助手回复,否则落位验空永远不过。 */
      if (!core.list.length && location.pathname !== '/thread/new') {
        var fb = innerTextFallback320();
        if (fb.length) { core.list = fb; fallback320 = 1; }
      }
      if (IN_FRAME && !core.list.length) return; /* 子框架空表不覆盖 */
      if (!IN_FRAME) core.list = merge458(core.list, cid333);
      daNormAtts460(core.list);
      lastGroups = core.groups;
      var gs = generatingState(core.list, cid333, core.thinkHint);
      var asst = core.list.filter(function (m) {
        return m.role !== 'user'; }).length;
      /* 签名不整表JSON哈希:附件dataURL可达MB级,流式50ms一刮
         时每轮stringify+逐字hash纯浪费。附件只取kind/url长度/
         首尾指纹,正文/思考/赞踩照常入签。 */
      var sig = hash(core.list.map(function (m) {
        return m.role + '|' + m.content + '|' + m.thinking + '|' +
          (m.liked ? 1 : 0) + (m.disliked ? 1 : 0) + '|' +
          (m.sources || []).map(function (src443) {
            return src443.url || '';
          }).join(',') + '|' +
          m.attachments.map(function (a) {
            var u = a.url || '';
            return a.kind + ':' + u.length + ':' +
              u.slice(0, 48) + u.slice(-48) + ':' +
              (a.cover || '').length + ':' + (a.blob ? 1 : 0);
          }).join(',');
      }).join('\n') + '|' + gs.gen + '|' + cid333);
      scrapeSeq320++;
      diag('build320门 seq=' + scrapeSeq320 +
           ' frame=' + (IN_FRAME ? 'sub' : 'top') +
           ' vis=' + (document.visibilityState || '?') +
           ' cand=' + core.cand + ' chrome丢=' + core.chrome +
           ' keep=' + core.keep + ' list=' + core.list.length +
           ' asst=' + asst + ' user=' + (core.list.length - asst) + ' gen=' + (gs.gen ? 1 : 0) +
           ' stop=' + (gs.stop ? 1 : 0) + ' think=' + (gs.think ? 1 : 0) +
           ' sendPending=' + (sendState443().pending ? 1 : 0) +
           ' sendFailed=' + (sendState443().failed ? 1 : 0) +
           ' fb=' + fallback320 + ' path=' + location.pathname +
           ' cid=' + cid333);
      if (!force && sig === lastHash) {
        /* 消息没变也要节流复查登录:旧版直接return,登录态翻转
           (掉线/登录完成)若消息表不变永远不报,登录轮询停后
           无人发现 */
        if (Date.now() - lastLoginCheckAt > 5000) checkLogin();
        /* build431 刮取失效/条数骤降活锁:原生骤降守卫要同一低
           条数连续确认才提交,旧版签名去重把确认轮全吞,条数
           振荡时确认计数反复清零永不提交。有限次同表确认重报
           (骤降2轮/终局1轮),重报完即停不刷屏。 */
        if (repostLeft431 > 0 && Date.now() - lastPostAt431 >= 300) {
          repostLeft431--;
          lastPostAt431 = Date.now();
          post('messages', { list: core.list,
            conversationId: cid333, generating: gs.gen,
            cloud: { on: false } });
          if (repostLeft431 > 0)
            setTimeout(function () { scrapeMessages(false); }, 450);
        }
        return;
      }
      var countDrop431 = cid333 === lastPostedCid431 &&
        lastPostedCount431 >= 0 && core.list.length < lastPostedCount431;
      lastHash = sig;
      lastPostedCount431 = core.list.length;
      lastPostedCid431 = cid333;
      lastPostAt431 = Date.now();
      /* 非前缀续长(代码围栏插入改写首段)终局同表再确认一轮,
         原生合并有机会以全表覆盖首段,不卡在旧前缀 */
      repostLeft431 = countDrop431 ? 2 : (gs.gen ? 0 : 1);
      post('messages', { list: core.list,
        conversationId: cid333, generating: gs.gen,
        cloud: { on: false } });
      if (repostLeft431 > 0)
        setTimeout(function () { scrapeMessages(false); }, 450);
      checkLogin();
      avatarDiag();
    } catch (e) {
      diag('build319 scrape异常 ' + (e && e.message || e));
      post('error', 'Muse刮取异常：' + (e && e.message || e));
    }
  }
  function avatarDiag() {
    var imgs = all('img');
    var found = '';
    for (var i = 0; i < imgs.length; i++) {
      var r = rect(imgs[i]);
      var src = imgs[i].currentSrc || imgs[i].src || attr(imgs[i], 'src') || '';
      if (src && r.top < 220 && r.width > 24 && r.width < 140) {
        found = src; break;
      }
    }
    diag('build319 avatar=' + (found ? '有' : '无') +
         ' loginComposer=' + (composer() ? 1 : 0));
  }

  /* build431 强登出证据:只认密码框,或页眉/导航/登录弹窗内
     精确登录钮/登录链接;消息正文里的「登录」、菜单里的
     切换账号不算。旧消息存在不续证据,证据只由当前
     composer+无登出证据续,过期后判need。 */
  function strongLoginBtn431() {
    var els = all('button, [role="button"], a');
    for (var i = 0; i < els.length; i++) {
      var el = els[i];
      if (btnDisabled(el)) continue;
      var t = flat(label(el) || directText(el) || fullText(el));
      if (!/^(登录|立即登录|login|signin)$/i.test(t)) continue;
      var href = attr(el, 'href');
      if (isConvHref333(href)) continue;
      var cs = style(el);
      if (cs.display === 'none' || cs.visibility === 'hidden') continue;
      var r = rect(el);
      var inHead = !!(el.closest &&
        el.closest('header, nav, [role="banner"], [role="navigation"]'));
      var inDialog = !!(el.closest &&
        el.closest('[role="dialog"], [aria-modal="true"]'));
      var loginHref = /login|sign-?in|auth/i.test(href);
      /* 消息气泡里的「登录」选项钮不是登出证据:强登出会停报
         全部消息。气泡容器内的登录钮不算,页眉/弹窗/登录链才算 */
      var inBubble443 = !!bubbleKey(el);
      if (inHead || inDialog || loginHref ||
          (r.height > 0 && r.top < 220 && !inBubble443))
        return el;
    }
    return null;
  }
  function visiblePwd431() {
    var pwds = all('input[type="password"]');
    for (var i = 0; i < pwds.length; i++) {
      var cs = style(pwds[i]);
      var r = rect(pwds[i]);
      /* 隐藏的改密框/蜜罐框(零尺寸/全透明)不是登出证据;
         后台离屏是移位不是零尺寸,真登录框仍命中 */
      if (cs.display !== 'none' && cs.visibility !== 'hidden' &&
          cs.opacity !== '0' && r.width > 0 && r.height > 0)
        return pwds[i];
    }
    return null;
  }
  function strongLogout431() {
    return !!(visiblePwd431() || strongLoginBtn431());
  }
  /* build443 Muse已登录强证据:只认账号语义入口(个人中心/
     账号设置/退出登录/account/profile aria),不认泛头像 */
  function clAccountEvidence443() {
    var els = all('[aria-label*="个人中心"], [aria-label*="账号"], ' +
      '[aria-label*="账户"], [aria-label*="退出登录"], ' +
      '[aria-label*="account" i], [aria-label*="profile" i]');
    for (var i = 0; i < els.length; i++) {
      var cs = style(els[i]);
      if (cs.display === 'none' || cs.visibility === 'hidden') continue;
      /* 「切换账号/账号登录/未登录」含账号二字但恰是未登录态,
         旧版子串命中判已登录并停轮询 */
      var lab443 = flat(label(els[i]) || directText(els[i]));
      if (/切换账号|账号登录|账户登录|未登录|登录账号|switchaccount|signin/i
            .test(lab443)) continue;
      if (!/^(个人中心|账号设置|账户设置|退出登录|账号|账户|我的账号|account|profile|myaccount|accountsettings|profilesettings)$/i
            .test(lab443) &&
          !/个人中心|账号设置|账户设置|退出登录/.test(lab443)) continue;
      var r = rect(els[i]);
      if (r.width > 0 && r.width <= 200 && r.height <= 96)
        return els[i];
    }
    var btns = all('button, [role="button"], a');
    for (var j = 0; j < btns.length; j++) {
      var t = flat(label(btns[j]) || directText(btns[j]));
      if (!/^(个人中心|账号设置|账户设置|退出登录)$/.test(t)) continue;
      var cs2 = style(btns[j]);
      if (cs2.display !== 'none' && cs2.visibility !== 'hidden')
        return btns[j];
    }
    return null;
  }
  /* 登录态单一口径(与原生探针统一,消除login=unknown而原生
     loggedIn=1矛盾):Muse无游客聊天,底部聊天输入框在场+
     无密码框/登录钮=已登录(原生comp+bottom强判同口径);
     账号入口在场也算;密码框/强登录钮在场优先判need(原生
     Muse路同步加lb守卫)。checkLogin与pageDiag共用此函数,
     不再各判各的。搜索框不算composer证据。 */
  function museComposerBottom() {
    var c = composer();
    if (!c || /搜索|search/i.test(label(c))) return false;
    var r = rect(c), ih = window.innerHeight || 0;
    return r.width > 120 && r.height > 0 && ih > 0 &&
      r.bottom >= ih * 0.62;
  }
  function museLoginState() {
    if (visiblePwd431() || strongLoginBtn431()) return 'need';
    if (clAccountEvidence443() || museComposerBottom()) return 'in';
    return '';
  }
  /* Muse安全码已提交但页面不跳转:只认安全码页+验证码填满+
     「正在确认」禁用钮三证据同现。正在输入/未填满/已进聊天
     一律清计时,持续满5秒才刷新;同页5分钟最多刷2次防循环。 */
  function loginCodeInputs458() {
    return all('input').filter(function (el) {
      var cs = style(el), r = rect(el);
      if (cs.display === 'none' || cs.visibility === 'hidden' ||
          r.width <= 0 || r.height <= 0) return false;
      var hint = [attr(el, 'autocomplete'), attr(el, 'inputmode'),
        attr(el, 'name'), attr(el, 'id'), attr(el, 'aria-label'),
        attr(el, 'placeholder')].join(' ');
      return /one-time-code|otp|security.?code|verification.?code|安全码|验证码/i
          .test(hint) ||
        (String(attr(el, 'maxlength')) === '1' &&
         /numeric|decimal|tel/i.test(hint + ' ' + (el.type || ''))) ||
        (/^\d{1,8}$/.test(String(el.value || '')) &&
         !/password|email|search/i.test(el.type || ''));
    });
  }
  function loginConfirmStuck458() {
    if (IN_FRAME || !document.body) return false;
    if (composer() || clAccountEvidence443()) return false;
    var bodyText = flat(fullText(document.body)).slice(0, 6000);
    if (!/输入安全码并登录|安全码|securitycode|verificationcode/i
          .test(bodyText)) return false;
    var inputs = loginCodeInputs458();
    if (!inputs.length) return false;
    var filled = inputs.every(function (el) {
      return /\d/.test(String(el.value || ''));
    });
    var digitCount = inputs.reduce(function (n, el) {
      return n + String(el.value || '').replace(/\D/g, '').length;
    }, 0);
    if (!filled || digitCount < 4) return false;
    return all('button, [role="button"]').some(function (el) {
      var cs = style(el), r = rect(el);
      if (cs.display === 'none' || cs.visibility === 'hidden' ||
          r.width <= 0 || r.height <= 0) return false;
      var t = flat(label(el) || directText(el) || fullText(el));
      return /^(正在确认|确认中|正在验证|验证中|confirming|verifying|pleasewait)[.…]*$/i
          .test(t) && btnDisabled(el);
    });
  }
  function loginConfirmWatch458() {
    try {
      if (!loginConfirmStuck458()) {
        loginConfirmSince458 = 0;
        loginConfirmHref458 = '';
        return;
      }
      var now = Date.now();
      /* 用户刚改过码就重新计时,不在输入中途刷新 */
      if (loginCodeEditAt458 &&
          now - loginCodeEditAt458 < 5000 &&
          loginConfirmSince458 &&
          loginConfirmSince458 < loginCodeEditAt458) {
        loginConfirmSince458 = loginCodeEditAt458;
        loginConfirmHref458 = location.href;
        return;
      }
      if (!loginConfirmSince458 ||
          loginConfirmHref458 !== location.href) {
        loginConfirmSince458 = now;
        loginConfirmHref458 = location.href;
        return;
      }
      if (now - loginConfirmSince458 < 5000) return;
      var key = 'daClaudeLoginReload458';
      var rec = { at: 0, n: 0 };
      try {
        rec = JSON.parse(sessionStorage.getItem(key) || '{}') || rec;
      } catch (e) {}
      if (!rec.at || now - rec.at > 300000) rec = { at: now, n: 0 };
      if (rec.n >= 2) return;
      rec.n += 1;
      rec.at = now;
      try { sessionStorage.setItem(key, JSON.stringify(rec)); }
      catch (e2) {}
      loginConfirmSince458 = 0;
      diag('Muse登录确认超5秒未跳转自动刷新 n=' + rec.n);
      location.reload();
    } catch (e3) {}
  }
  function daEnsureLoginConfirmWatch458() {
    if (IN_FRAME || window.__daLoginConfirmWatch458) return;
    window.__daLoginConfirmWatch458 = setInterval(
      loginConfirmWatch458, 1000);
    document.addEventListener('input', function (e) {
      try {
        if (e.target && loginCodeInputs458().indexOf(e.target) >= 0)
          loginCodeEditAt458 = Date.now();
      } catch (err) {}
    }, true);
  }
  function checkLogin() {
    if (IN_FRAME) return false; /* build320 登录只认主框架 */
    lastLoginCheckAt = Date.now();
    var comp = composer();
    var pwd = visiblePwd431();
    var loginBtn = strongLoginBtn431();
    var bodyText = flat(fullText(document.body)).slice(0, 4000);
    var state = '';
    /* 验证码认元素/框架,不认正文:助手回复讨论验证码且composer
       暂未挂载时旧版误报blocked。真验证码有captcha容器/iframe,
       或与登录证据同现。 */
    var captchaEl443 = all('[class*="captcha" i], [id*="captcha" i], ' +
      'iframe[src*="captcha" i], iframe[title*="captcha" i], ' +
      'iframe[title*="验证码"]').some(function (e) {
        var cs = style(e), r = rect(e);
        return cs.display !== 'none' && cs.visibility !== 'hidden' &&
          r.width > 0 && r.height > 0;
      });
    if ((captchaEl443 ||
         (/验证码|captcha|verify you are human/i.test(bodyText) &&
          (pwd || loginBtn))) && !comp)
      state = 'blocked';
    else {
      state = museLoginState();
      if (state === 'in') loginEvidenceAt431 = Date.now();
      else if (!state && loginEvidenceAt431 &&
          Date.now() - loginEvidenceAt431 > 120000)
        state = 'need'; /* 证据过期:旧消息在场不续命 */
    }
    var flipped = state !== lastLoginState;
    lastLoginState = state;
    if (state === 'blocked') {
      if (flipped)
        post('loginBlocked', '网页版出现验证码，请展开网页版手动完成');
      return true;
    }
    if (state === 'in') {
      daStopLoginPoll347();
      if (flipped) post('loggedIn', {});
      return false;
    }
    if (state === 'need') {
      daEnsureLoginPoll347();
      /* 原生近120s证据会忽略首次needLogin;持续need时每30s
         重报,证据过期后原生能真正落态,不被翻转去重吞掉 */
      if (flipped || Date.now() - lastNeedPostAt431 > 30000) {
        lastNeedPostAt431 = Date.now();
        post('needLogin', {});
      }
      return true;
    }
    if (!state) daEnsureLoginPoll347(); /* unknown继续轮询等强证据 */
    return false;
  }
  /* build333 历史/侧栏分流(截图实锤:左卡暂无历史,侧栏功能区
     串入历史标题「IDIconStudio 2.1…」与底部导航「消息」):
     旧历史只认a[href*=/chat/等],/side-chat/与非锚点行全漏
     (conversations=0);旧侧栏把nav/aside内一切按钮照单全收。
     新口径:历史=主聊天条目+会话链接(扩side-chat/查询id)+
     历史/侧栏容器内会话行(data-id/会话类名/长标题截断行);
     侧栏功能=短标签且非导航词/非历史标题。两边同源去重,
     一条不许两处出现。 */
  var SIDE_BAN333 = ['消息', '发现', '我的', '主页', '首页', '新对话',
    '新建对话', '搜索', '搜索对话', '设置', '登录', '历史对话',
    '全部对话', '最近对话', 'Muse', 'JW', '网页版', '主聊天',
    '对话', '聊天', '侧聊', '未读', '通知', '个人中心', 'New chat'];
  function firstLine333(el) {
    var t = norm(fullText(el)).split('\n')[0].trim();
    return t.length > 80 ? t.slice(0, 80) : t;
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
  function collectConversations333() {
    var seen = {}, seenTitle = {}, out = [];
    var rowEls = [], titleCount = {};
    convIndex333 = {};
    function pushConv(id, title, el) {
      if (!id || !title || SIDE_BAN333.indexOf(title) >= 0) return;
      if (seen[id]) return; /* build339 同名侧聊不去重 */
      seen[id] = 1; seenTitle[flat(title)] = 1;
      if (el) convIndex333[id] = el;
      out.push({ id: id, title: title, group: daGroup422(el), active: id === convId333() });
    }
    all('a[href]').forEach(function (a) {
      var href = attr(a, 'href');
      if (!isConvHref333(href)) return;
      var id = href;
      try {
        var u = new URL(href, location.href);
        id = u.pathname + u.search;
      } catch (e) {}
      pushConv(id, firstLine333(a), a);
    });
    var roots = all('nav, aside, [class*="sidebar"], [class*="drawer"],' +
      ' [class*="history"], [class*="conversation-list"],' +
      ' [class*="thread-list"], [class*="session-list"]');
    roots.forEach(function (root) {
      all('button, a, [role="button"], [role="listitem"], li,' +
          ' [data-conversation-id], [data-chat-id], [data-thread-id]',
          root).forEach(function (el) {
        var title = firstLine333(el);
        if (!title || title.length < 2) return;
        if (el.querySelector) {
          var inner = el.querySelector('a[href]');
          if (inner && inner !== el && isConvHref333(attr(inner, 'href')))
            return; /* 内含会话链接,锚点路已收 */
        }
        var dataId = attr(el, 'data-conversation-id') ||
                     attr(el, 'data-chat-id') ||
                     attr(el, 'data-thread-id') ||
                     attr(el, 'data-session-id');
        var hint = String(el.className || '') + ' ' +
                   attr(el, 'data-testid');
        var convHint = /conversation|chat-?item|thread|session|side-?chat/i
          .test(hint);
        /* 长标题/截断省略行=历史标题,不是侧栏功能短标签。
           短标题历史行也收(build339),但侧栏功能钮(新建/搜索/
           历史/账号)与chrome状态词不许串进历史——旧条件
           title.length<2已被上方拦截恒假,nav里一切按钮都成
           了历史行。 */
        var longTitle = title.length > 16 || /…|\.\.\./.test(title);
        if (!dataId && !convHint && !longTitle &&
            (daSideKind346(title, el) || isChromeText(title))) return;
        /* 嵌套root/li>button同行重复收集只留一条;同名不同行
           按出现序编号——旧版id只hash标题,同名侧聊被seen去重
           只剩一条,第二条点不到/删错条 */
        var dupEl = rowEls.some(function (prev) {
          return prev.el === el ||
            (prev.title === title && prev.el.contains &&
             (prev.el.contains(el) ||
              (el.contains && el.contains(prev.el))));
        });
        if (dupEl) return;
        rowEls.push({ el: el, title: title });
        var rowId = dataId;
        if (!rowId) {
          var tk = flat(title);
          titleCount[tk] = (titleCount[tk] || 0) + 1;
          rowId = hash(tk) +
            (titleCount[tk] > 1 ? '#' + titleCount[tk] : '');
        }
        pushConv('muse-row:' + rowId, title, el);
      });
    });
    /* 主聊天条目:有输入框(已登录聊天面)或已刮到侧聊才给,
       登录/列表页不冒充有历史;active跟当前cid */
    if (composer() || out.length)
      out.unshift({ id: 'muse-main', title: '主聊天', group: '今天',
                    active: convId333() === 'muse-main' });
    convTitles333 = out.map(function (c) { return c.title; });
    convTitlesAt333 = Date.now();
    return out;
  }
  function collectSideItems333() {
    var out = [], convTitles = {}, seenKind = {};
    /* build346 历史标题2s内复用,不为侧栏再全量collect一遍 */
    if (Date.now() - convTitlesAt333 < 2000 && convTitles333.length) {
      convTitles333.forEach(function (t) { convTitles[flat(t)] = 1; });
    } else {
      collectConversations333().forEach(function (c) {
        convTitles[flat(c.title)] = 1;
      });
    }
    sideIndex = {};
    var roots = all('nav, aside, [class*="sidebar"], [class*="drawer"]');
    roots.forEach(function (root) {
      all('button, a, [role="button"]', root).forEach(function (el) {
        var t = firstLine333(el);
        if (!t && el.getAttribute)
          t = String(attr(el, 'aria-label') || attr(el, 'title') || '').trim();
        if (!t || t.length > 16 || /…|\.\.\./.test(t)) return;
        var kind346 = daSideKind346(t, el); /* build346 只留新建/搜索/历史/账号设置 */
        if (!kind346 || convTitles[flat(t)]) return;
        if (el.tagName === 'A' && isConvHref333(attr(el, 'href')) &&
            kind346 !== 'history') return;
        if (attr(el, 'data-conversation-id') ||
            attr(el, 'data-chat-id')) return;
        var inHistory = ancestors(el, 8).some(function (n) {
          return /history|conversation-?list|thread-?list/i
            .test(String(n.className || '') + ' ' +
                  attr(n, 'data-testid'));
        });
        if (inHistory) return;
        var r346 = rect(el);
        var vis346 = r346.width >= 8 && r346.height >= 8;
        var key = 'side_' + kind346;
        if (seenKind[kind346]) {
          if (seenKind[kind346].vis || !vis346) return;
          out[seenKind[kind346].idx] = { key: key, label: t, kind: kind346 };
          sideIndex[key] = el;
          seenKind[kind346].vis = true;
          return;
        }
        seenKind[kind346] = { idx: out.length, vis: vis346 };
        sideIndex[key] = el;
        out.push({ key: key, label: t, kind: kind346 });
      });
    });
    return out;
  }
  function scrapeConversations(force) {
    if (IN_FRAME) return; /* build320 会话只认主框架 */
    var out = collectConversations333();
    var sig = hash(JSON.stringify(out));
    if (!force && sig === lastConvHash) return;
    lastConvHash = sig;
    post('conversations', out);
    diag('build333 conversations=' + out.length +
         ' cid=' + convId333() + ' path=' + location.pathname);
  }
  function scrapeSideItems(force) {
    if (IN_FRAME) return; /* build320 侧栏只认主框架 */
    var out = collectSideItems333();
    var sig = hash(JSON.stringify(out));
    if (!force && sig === lastSideHash333) return;
    lastSideHash333 = sig;
    /* build333 空表也post:清原生陈旧串入条目,旧版只post非空,
       串入的标题/消息永远清不掉 */
    post('sideItems', out);
    diag('build333 sideItems=' + out.length);
  }
  function refreshLeft333() {
    if (IN_FRAME) return;
    var now = Date.now();
    if (now - lastLeftAt333 < 5000) return;
    lastLeftAt333 = now;
    scrapeConversations(false);
    scrapeSideItems(false);
  }
  function clickConv(id) {
    /* build333 主聊天回切:已在主聊天只重刮,不导航不丢消息;
       在侧聊则回HOME(path=/主聊天) */
    if (id === 'muse-main') {
      if (convId333() === 'muse-main') convOverride333 = '';
      /* 导航回HOME时不清override:清了之后导航完成前刮到的
         侧聊消息会被记成主聊天;新页桥重注override自然归零,
         导航失败则override保留与页面一致 */
      else location.href = HOME;
      return true;
    }
    /* 索引元素可能已detach(列表重渲染):旧版照点无反应却报
       成功,还把override设成目标行,当前页消息串到目标会话。
       detach先重刮历史重建索引。 */
    if (convIndex333[id] && !convIndex333[id].isConnected)
      collectConversations333();
    if (convIndex333[id] && convIndex333[id].isConnected) {
      /* href型id靠路由定cid,不预设override(预设后导航前
         当前页消息会被记到目标cid);只有无路由的muse-row
         浮层行才需要override */
      if (/^muse-row:/.test(id || '')) convOverride333 = id;
      return clickEl(convIndex333[id]);
    }
    var links = all('a[href]');
    for (var i = 0; i < links.length; i++) {
      var href = attr(links[i], 'href');
      var path = href;
      try {
        var u = new URL(href, location.href);
        path = u.pathname + u.search;
      } catch (e) {}
      if (path === id || href === id) {
        return clickEl(links[i]);
      }
    }
    /* muse-row行元素已换:重刮历史重建索引再点 */
    if (/^muse-row:/.test(id || '')) {
      collectConversations333();
      if (convIndex333[id] && convIndex333[id].isConnected) {
        convOverride333 = id;
        return clickEl(convIndex333[id]);
      }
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
    window.__daLoginPollN347 = 0;
    window.__daLoginPoll347 = setInterval(function () {
      try {
        /* unknown稳定降频:前30s每5s探,之后每15s探一轮
           (刮取路checkLogin与原生探针仍在,翻转不靠此轮询
           独撑);need态用户登录中保持5s及时发现完成。 */
        window.__daLoginPollN347++;
        if (lastLoginState === '' &&
            window.__daLoginPollN347 > 6 &&
            window.__daLoginPollN347 % 3 !== 0) return;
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
  function convMenu(id, words, done, fail) {
    convMenuAction(id, words, done, fail);
  }

  function schedule() {
    if (timer) return; /*347 schedule合并节流:50ms尾随不重置防饿死*/
    if (window.__daSched347 && Date.now() - window.__daSched347 < 200) return; /*435 50->200ms:三路刮取叠加抢主线程致evaluate超时*/
    window.__daSched347 = Date.now(); /*347*/
    timer = setTimeout(function () {
      timer = null; window.__daSched347 = null; /*347*/
      scrapeMessages(false);
    }, 200); /*435 合并窗200ms,流式增量仍够密*/
  }
  function startObserver() {
    if (!document.body) return;
    if ((observer || window.__daObserver347) && window.__daObsBody346 === document.body) { daEnsureLoginPoll347(); daEnsureLoginConfirmWatch458(); return; } /*347 Observer单例守卫*/
    if (observer) { try { observer.disconnect(); } catch (e346) {} observer = null; }
    if (window.__daObserver347) { try { window.__daObserver347.disconnect(); } catch (e347) {} window.__daObserver347 = null; } /*347*/
    window.__daObsBody346 = document.body;
    try {
      observer = new MutationObserver(function () { schedule(); });
      window.__daObserver347 = observer; /*347*/
      observer.observe(document.body,
        { childList: true, subtree: true, characterData: true });
    } catch (e) {
      diag('build319 observer异常 ' + (e && e.message || e));
    }
    daEnsureLoginPoll347(); /*347 登录轮询单例*/
    daEnsureLoginConfirmWatch458();
    if (!pollTimer) {
      var pollTickIdle = 0;
      pollTimer = setInterval(function () {
        /* 生成中force一刮即可:旧版先false再true背靠背双刮,
           第二刮还把相同表重复post给原生。空闲降频:非生成
           非发送时隔一轮刮(7s),DOM变化有observer 200ms路,
           原生evaluate路也在刮,桥内轮询只作兜底不抢主线程。 */
        pollTickIdle++;
        if (!wasGen && !sending && (pollTickIdle & 1)) return;
        scrapeMessages(wasGen);
        /* 生成心跳:长思考无变异时也报进展,看门狗按进展判活 */
        try {
          /* 发送卡死时不发进展心跳,免得看门狗被假生成永久续命 */
          if (!clDoneLatched443(convId333()) &&
              (stopButton() || thinkingEl()) &&
              !sendStuck443(convId333(),
                sendEpisode443 ? sendEpisode443.tail : ''))
            post('genProgress443', { generating: true, at: Date.now() });
        } catch (e443) {}
      }, 3500); /*435 原生evaluate为主路,桥内轮询降频减 contention*/
    }
  }
  /* build335 页面落点诊断(只读,不改刮取):视口尺寸/UA类/登录态/
     可见性随scrapeJSON回原生心跳,区分登录页/移动版错版/机器人
     拦截/错误路由。login与checkLogin共用museLoginState单一
     口径:in=账号入口或底部输入框且无登录证据,need=密码框/
     强登录钮,unknown=两者皆无。 */
  function pageDiag335() {
    var ua = navigator.userAgent || '';
    return {
      vw: window.innerWidth || 0, vh: window.innerHeight || 0,
      dpr: window.devicePixelRatio || 1,
      ua: (/Mobile|iPhone|Android/i.test(ua) ? 'mobile' : 'desktop') +
          (/Safari/i.test(ua) ? '/safari' : '/wk'),
      login: museLoginState() || 'unknown',
      vis: document.visibilityState || '?'
    };
  }
  function diagnostic() {
    var core = scrapeCore();
    post('diagnostic',
      'build319 diag path=' + location.pathname +
      ' cand=' + core.cand + ' keep=' + core.keep +
      ' list=' + core.list.length +
      ' composer=' + (composer() ? 1 : 0) +
      ' stop=' + (stopButton() ? 1 : 0));
    scrapeMessages(true);
    scrapeConversations(true);
  }

  function assistantGroup(index) {
    var asst = lastGroups.filter(function (g) { return g.role !== 'user'; });
    /* 下标越界不回落最后一组:列表已变时旧版默默对最后一条
       执行赞/踩/重新生成,点错条还报成功 */
    return asst[index] || null;
  }
  function groupAction(index, words, what) {
    var g = assistantGroup(index);
    if (!g) {
      post('error', 'build319 该条位置已变化，没找到' + what +
           '目标（请下拉刷新后再点）');
      return;
    }
    /* 操作行常在气泡容器之外(气泡下方"..."/赞踩行):从本组
       元素逐层向上扩scope,扩到装有别组元素的祖先为止,
       不扫全页点错条。标签整词匹配:旧版子串匹配且后命中
       覆盖先命中,「赞」会命中点踩/不赞类钮或同scope末钮。 */
    var btn = null;
    function scan(root) {
      var found = null;
      all('button, [role="button"]', root).forEach(function (b) {
        if (found || btnDisabled(b)) return;
        var t = flat(label(b) || directText(b) || fullText(b));
        if (words.some(function (w) { return t === flat(w); }))
          found = b;
      });
      return found;
    }
    var scope = g.key || g.el;
    for (var up = 0; up < 6 && scope && !btn; up++) {
      btn = scan(scope);
      if (btn) break;
      var parent = scope.parentElement;
      if (!parent || parent === document.body) break;
      var hasOther = lastGroups.some(function (og) {
        return og !== g && og.el && parent.contains &&
          parent.contains(og.el) &&
          !(g.el && g.el.contains && g.el.contains(og.el));
      });
      if (hasOther) break;
      scope = parent;
    }
    if (btn) {
      clickEl(btn);
      diag('build319 ' + what + ' clicked');
      setTimeout(function () { scrapeMessages(true); }, 800);
      return true;
    }
    post('error', 'build319 网页版没找到' + what + '按钮（该条可能不支持）');
    return false;
  }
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
      convMenu(id, ['删除', 'Delete'], afterMenu, fail); /* build340 失败回deleteResult */
    } else finish(false, 'unsupported', '此 AI 无删除入口');
  }


  /* ===== build460 七AI自测修复 helper(逐家参数 DA460) ===== */
  var DA460 = { pid: 'muse', name: 'Muse', home: 'https://muse.ai/',
    workLabel: '', video: 0, audio: 0,
    convSel: 'a[href*="/chat/"], aside a[href], nav a[href]',
    isHome: function (p, q) { return p==='/'||p===''; } };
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
  /* build484 茶话会旁聊专用:直达 /thread/new 开真空旁聊。
     build483 日志实锤:角色窗懒建首命令桥未注入被丢,5s 重试
     又因侧栏钮找不到导航首页,而 Muse 首页 path=/ 是第二账号
     主聊天并恢复 40 条历史,永远验不过。旁聊绝不导航首页。
     落位四证: /thread/new(或已分配 /thread/<id>)路由 +
     返回主聊天钮 + 输入框 + 消息日志/刮取为空;返回钮文案
     若改版缺席,路由+空+输入框稳定 3s 后仍可验,日志记 back=0。 */
  var daSideGen484 = 0;
  function daExact484(words, pred484) {
    var els = document.querySelectorAll(
      'button, [role="button"], a');
    var best = null, bestArea = 1e18;
    for (var i = 0; i < els.length && i < 8000; i++) {
      var el = els[i];
      if (!daVisible460(el)) continue;
      if (pred484 && !pred484(el)) continue;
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
    return best;
  }
  function daSideProof484() {
    var path = location.pathname || '/';
    var route = path === '/thread/new' ||
      /^\/thread\/[^\/]+$/.test(path);
    var back = !!daExact484(['返回主聊天', '回到主聊天',
      '返回主对话', '回到主对话', 'Back to main chat']);
    var comp = null, compOk = false;
    try { comp = composer(); } catch (e) {}
    if (comp) {
      var cr = comp.getBoundingClientRect();
      compOk = cr.width > 80 && cr.height > 20 &&
        daVisible460(comp);
    }
    var logEmpty = null;
    try {
      var logs = document.querySelectorAll('[role="log"]');
      for (var i = 0; i < logs.length; i++) {
        var lab = daNorm460(logs[i].getAttribute &&
          logs[i].getAttribute('aria-label'));
        if (!lab || /chat messages|聊天消息|消息记录/i.test(lab)) {
          logEmpty = !daNorm460(logs[i].innerText ||
            logs[i].textContent || '');
          break;
        }
      }
    } catch (e2) {}
    var cnt = daMsgCount460();
    var empty = logEmpty === true || (logEmpty !== false && cnt === 0);
    return { path: path, route: route, back: back, comp: compOk,
      cnt: cnt, logEmpty: logEmpty, empty: empty };
  }
  function daSideDrawerFallback484(gen484) {
    var open = daExact484(['打开聊天和旁聊', '打开旁聊',
      '聊天和旁聊', 'Open chats and side chats',
      'Open side chats'], function (el) {
        var r = el.getBoundingClientRect();
        return r.top < 180 && r.left < 220;
      });
    if (!open) {
      post('diagnostic', 'build484 sidechat drawer-open-not-found path=' +
        location.pathname);
      return;
    }
    if (!daClick460(open)) return;
    post('diagnostic', 'build484 sidechat drawer-opened path=' +
      location.pathname);
    setTimeout(function () {
      if (gen484 !== daSideGen484) return;
      var btn = daExact484(['新旁聊', '新建旁聊', '开启新旁聊',
        '开始新旁聊', 'New side chat']);
      if (!btn) {
        /* 图标钮:只认「旁聊/Side chats」标题同排附近的 +/铅笔钮,
           不碰输入区附件 +。 */
        var heads = document.querySelectorAll('div, span, h1, h2, h3');
        var head = null;
        for (var i = 0; i < heads.length && i < 8000; i++) {
          var t = daNorm460(heads[i].innerText ||
            heads[i].textContent || '');
          if ((t === '旁聊' || t === 'Side chats') &&
              daVisible460(heads[i])) { head = heads[i]; break; }
        }
        if (head) {
          var hr = head.getBoundingClientRect();
          btn = daExact484(['+', '新建', '新对话', 'New'],
            function (el) {
              if (el.closest && el.closest(
                  '[contenteditable="true"], textarea')) return false;
              var r = el.getBoundingClientRect();
              return Math.abs((r.top + r.height / 2) -
                (hr.top + hr.height / 2)) < 56 &&
                r.left > hr.left - 24;
            });
        }
      }
      if (btn && daClick460(btn))
        post('diagnostic', 'build484 sidechat drawer-new-clicked path=' +
          location.pathname);
      else
        post('diagnostic', 'build484 sidechat drawer-new-not-found path=' +
          location.pathname);
    }, 750);
  }
  function daNewSideChat484() {
    var gen484 = ++daSideGen484;
    convOverride333 = '';
    daMergeCache460 = { cid: '', list: [] };
    try { lastMerged458 = []; lastMergedCid458 = ''; } catch (e) {}
    var before = location.pathname + location.search;
    post('diagnostic', 'build484 sidechat start path=' + before);
    if (location.pathname !== '/thread/new') {
      post('diagnostic', 'build484 sidechat navigate-thread-new from=' +
        before);
      location.href = 'https://muse.ai/thread/new';
    }
    var tries = 0, drawerTried = false;
    (function poll484() {
      setTimeout(function () {
        if (gen484 !== daSideGen484) return;
        try { scrapeMessages(true); } catch (e2) {}
        setTimeout(function () {
          if (gen484 !== daSideGen484) return;
          var p = daSideProof484();
          if (p.route && p.comp && p.empty &&
              (p.back || tries >= 6)) {
            post('diagnostic', 'newSideChat-verified484 path=' + p.path +
              ' back=' + (p.back ? 1 : 0) +
              ' comp=1 cnt=' + p.cnt +
              ' logEmpty=' + (p.logEmpty === null ? -1 :
                (p.logEmpty ? 1 : 0)));
            try { scrapeConversations(true); } catch (e3) {}
            return;
          }
          tries++;
          if (!drawerTried && tries >= 12 && !p.route) {
            drawerTried = true;
            daSideDrawerFallback484(gen484);
          }
          if (tries >= 30) {
            post('diagnostic', 'build484 sidechat verify-failed path=' +
              p.path + ' route=' + (p.route ? 1 : 0) +
              ' back=' + (p.back ? 1 : 0) +
              ' comp=' + (p.comp ? 1 : 0) + ' cnt=' + p.cnt +
              ' logEmpty=' + (p.logEmpty === null ? -1 :
                (p.logEmpty ? 1 : 0)));
            return;
          }
          poll484();
        }, 250);
      }, 500);
    })();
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
    ver322: 322, /* build322 版本标记,探针区分新桥/旧标记残留 */
    /* build322 evaluate直取:原生evaluate返回值直接带回刮取结果,
       不依赖postMessage上报路(321日志实锤桥在但从未post到原生)。
       返回JSON字符串,原生解析后走同一合并链。 */
    ver333: 333,
    scrapeJSON322: function () {
      try {
        var cid333 = convId333();
        var d335 = pageDiag335(); /* build335 落点诊断随表回 */
        if (!cid333) {
          return JSON.stringify({ list: [], conversationId: '',
            generating: false, cand: 0, keep: 0, chrome: 0, ver: 333,
            skip: 1, frame: IN_FRAME ? 'sub' : 'top',
            path: location.pathname, vw: d335.vw, vh: d335.vh,
            ua: d335.ua, login: d335.login, vis: d335.vis });
        }
        checkLogin(); refreshLeft333(); /* build339 接口路也报登录翻转 */
        if (!IN_FRAME && strongLogout431()) {
          /* build431 强登出时evaluate路也不回旧表续登录证据 */
          return JSON.stringify({ list: [], conversationId: cid333,
            generating: false, cand: 0, keep: 0, chrome: 0, ver: 333,
            skip: 1, frame: 'top', path: location.pathname,
            vw: d335.vw, vh: d335.vh, ua: d335.ua,
            login: 'need', vis: d335.vis });
        }
        var core = scrapeCore();
        if (!core.list.length) {
          var fb = innerTextFallback320();
          if (fb.length) core.list = fb;
        }
        /* evaluate直取是原生1.5s轮询主路,旧版不走merge458,
           虚拟窗抖动条数骤降直达原生守卫震荡;与post路同合并。 */
        if (!IN_FRAME) core.list = merge458(core.list, cid333);
        var gs = generatingState(core.list, cid333, core.thinkHint);
        lastGroups = core.groups;
        return JSON.stringify({ list: core.list,
          conversationId: cid333, generating: gs.gen,
          cand: core.cand, keep: core.keep, chrome: core.chrome, ver: 333,
          skip: (IN_FRAME && !core.list.length) ? 1 : 0,
          frame: IN_FRAME ? 'sub' : 'top', path: location.pathname,
          vw: d335.vw, vh: d335.vh, ua: d335.ua,
          login: d335.login, vis: d335.vis }); /* build335 */
      } catch (e) {
        return JSON.stringify({ list: [], generating: false,
          error: String(e && e.message || e), ver: 322 });
      }
    },
    cmd: function (name, args) {
      args = args || {};
      var known460 = { refreshConversations:1, clickSide:1, playMsg:1,
        fetchSources:1, scrapeMessages:1, diagnostic:1,
        switchConversation:1, newConversation:1, newSideChat484:1,
        send:1, sendWithFiles:1,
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
      var turnId443 = args.turnId || '';
      try {
        if (name === 'send') {
          if (args.files && args.files.length) sendWithFiles(args);
          else if (args.retry && pendingSend431 &&
                   pendingSend431.files && pendingSend431.files.length &&
                   flat(pendingSend431.text || '') ===
                     flat(args.text || '')) {
            /* 重试只带文本时用留档附件,不丢附件 */
            if (pendingSend431.cid && convId333() &&
                pendingSend431.cid !== convId333()) {
              pendingSend431 = null;
              post('sendResult', { turnId: turnId443, ok: false,
                method: 'retry-stale-conversation',
                detail: 'build431 失败消息属于原对话，未发进当前对话' });
            } else {
              sendWithFiles({ text: args.text || '',
                              files: pendingSend431.files,
                              retry: true,
                              turnId: turnId443 });
            }
          } else doSend(args.text || '', !!args.retry, '', false, turnId443);
        }
        else if (name === 'sendWithFiles') sendWithFiles(args);
        else if (name === 'scrapeMessages') scrapeMessages(true);
        else if (name === 'refreshConversations') {
          checkLogin(); scrapeConversations(true);
          scrapeSideItems(true); scrapeMessages(true);
        }
        else if (name === 'diagnostic') diagnostic();
        else if (name === 'switchConversation') {
          var before = location.pathname;
          var clicked = clickConv(args.id);
          if (!clicked && args.id && /^(\/|https?:)/.test(args.id)) {
            location.href = args.id; clicked = true;
          }
          if (!clicked) post('error', 'build319 没找到该会话');
          setTimeout(function () {
            if (clicked && args.id && /^\//.test(args.id) &&
                location.pathname === before &&
                before.indexOf(args.id) < 0) location.href = args.id;
          }, 900);
          [500, 1400, 3000].forEach(function (ms) {
            setTimeout(function () {
              scrapeMessages(true);
              if (ms > 2000) scrapeConversations(true);
            }, ms);
          });
        }
        else if (name === 'newSideChat484') daNewSideChat484();
        else if (name === 'newConversation') {
          daMergeCache460 = { cid: '', list: [] };
          daNewConv460(function () {
            convOverride333 = '';
            /* build483 新对话入口就在侧栏,daExactEl460 把 aside/nav/
               sidebar 整树排除永远找不到,只能导航首页,而 Muse
               首页 path=/ 是主聊天会恢复旧历史,旁聊永远落不了位。
               这里专找侧栏新对话钮:整词全等+排除历史行/输入区。 */
            var words483 = ['新对话', '新建对话', '新旁聊', '新建旁聊',
              '新聊天', '新建聊天', '开启新对话', '开始新对话',
              'New chat', 'New side chat', 'New conversation'];
            var els483 = document.querySelectorAll(
              'button, [role="button"], a, div, span');
            var best483 = null, bestArea483 = 1e18;
            for (var i483 = 0; i483 < els483.length && i483 < 8000; i483++) {
              var el483 = els483[i483];
              if (!daVisible460(el483)) continue;
              if (el483.closest && el483.closest(
                  '[class*="conversation-item"], [class*="conv-item"], ' +
                  '[contenteditable="true"], textarea')) continue;
              var fields483 = [
                daNorm460(el483.innerText || el483.textContent || ''),
                daNorm460(el483.getAttribute &&
                  el483.getAttribute('aria-label')),
                daNorm460(el483.getAttribute &&
                  el483.getAttribute('title'))];
              var hit483 = false;
              for (var j483 = 0; j483 < words483.length && !hit483; j483++)
                for (var k483 = 0; k483 < fields483.length; k483++)
                  if (fields483[k483] &&
                      fields483[k483] === daNorm460(words483[j483]))
                    hit483 = true;
              if (!hit483) continue;
              var r483 = el483.getBoundingClientRect();
              var area483 = r483.width * r483.height;
              if (area483 > 0 && area483 < bestArea483) {
                bestArea483 = area483; best483 = el483;
              }
            }
            if (best483 && best483.closest) {
              var btn483 = best483.closest(
                'button, [role="button"], a');
              if (btn483) return btn483;
            }
            return best483 || daExactEl460(words483);
          }, DA460.home);
        }
        else if (name === 'stop') {
          window.__daSendEpoch443 = (window.__daSendEpoch443 || 0) + 1; /* 取消在途发送/附件等待 */
          var sb = stopButton();
          if (sb) clickEl(sb);
          else post('error', 'build319 网页版没找到停止按钮（可能已生成完）');
          setTimeout(function () { scrapeMessages(true); }, 600);
        }
        else if (name === 'regenerate') {
          if (groupAction(args.index || 0,
            ['重新生成', '重新回答', '重试', 'Regenerate', 'Retry'], '重新生成'))
            clNewRound443(); /* 重新生成已点=新一轮清锁存 */
        }
        else if (name === 'like') {
          groupAction(args.index || 0,
            args.dislike ? ['踩', '点踩', 'Dislike', '没用', '不喜欢']
                         : ['赞', '点赞', 'Like', '有用', '喜欢'],
            args.dislike ? '踩' : '赞');
        }
        else if (name === 'dislikeFeedback') {
          /* 点踩没成功就不进反馈窗流程,防在无关弹窗里点提交 */
          if (!groupAction(args.index || 0,
                ['踩', '点踩', 'Dislike', '没用', '不喜欢'], '踩'))
            return;
          setTimeout(function () {
            /* 反馈窗限定在dialog/popover内找:旧版querySelector
               拿第一个textarea常是主composer,guard后直接放弃填字;
               提交钮全页找可能点中主发送钮把草稿发出去 */
            var dlg = document.querySelector(
              '[role="dialog"], [aria-modal="true"], ' +
              '[class*="modal"], [class*="popover"]');
            if (args.category) {
              var chip = findByText([args.category], dlg || undefined);
              if (chip) clickEl(chip);
            }
            var mainComp = composer();
            var tas = all('textarea, input[type="text"], ' +
                          '[contenteditable="true"]', dlg || undefined)
              .filter(function (t) { return t !== mainComp; });
            var ta = tas[tas.length - 1] || null;
            if (args.text && ta) fillComposer(ta, args.text);
            var sub = (dlg || ta)
              ? findByText(['提交', 'Submit', '确定', '发送'],
                           dlg || undefined) : null;
            if (sub) clickEl(sub);
            else diag('build319 反馈窗未出现，只完成点踩');
            setTimeout(function () { scrapeMessages(true); }, 700);
          }, 600);
        }
        else if (name === 'editResend') {
          var users = lastGroups.filter(function (g) {
            return g.role === 'user'; });
          /* 下标越界不回落最后一条用户消息编辑 */
          var u = users[args.index] || null;
          var eb = null, scope = u ? (u.key || u.el) : null;
          for (var up = 0; up < 6 && scope && !eb; up++) {
            eb = findByText(['编辑', 'Edit'], scope);
            if (eb) break;
            var parent = scope.parentElement;
            if (!parent || parent === document.body) break;
            if (lastGroups.some(function (og) {
                  return og !== u && og.el && parent.contains &&
                    parent.contains(og.el) &&
                    !(u.el && u.el.contains && u.el.contains(og.el));
                })) break;
            scope = parent;
          }
          if (!eb) {
            post('error', 'build319 网页版没找到编辑按钮');
            return;
          }
          var origText = u.parts.map(function (p) {
            return p.text; }).join('');
          clickEl(eb);
          setTimeout(function () {
            /* 编辑框优先认非主composer的可编辑区:旧版直接拿
               composer()(主输入框评分最高),把改后文本当新消息
               发出,原消息没编辑。主框只有在已装着原文时才认
               (编辑复用主框的形态)。 */
            var mainComp = composer();
            var eds = all('textarea, [contenteditable="true"], ' +
                          '[role="textbox"]')
              .filter(function (t) { return t !== mainComp; });
            var c = eds.filter(function (t) {
              return flat(composerText(t)) === flat(origText) ||
                document.activeElement === t;
            })[0] || eds[eds.length - 1] || null;
            if (!c && mainComp &&
                flat(composerText(mainComp)) === flat(origText))
              c = mainComp;
            if (!c) {
              post('error', 'build319 编辑框没找到，未发送（防当新消息发出）');
              return;
            }
            if (fillComposer(c, args.text || '')) {
              var ok = (c === mainComp ? sendButton(c) : null) ||
                findByText(['发送', '确定', '保存', 'Send', 'Save'],
                           c.parentElement || undefined) ||
                sendButton(c);
              clNewRound443(); /* 编辑重发已点=新一轮清锁存 */
              if (ok) clickEl(ok);
              else enterKey(c);
            } else post('error', 'build319 编辑填字未确认，未发送');
            daLater346('final900', function () { scrapeMessages(true); }, 900);
          }, 500);
        }
        else if (name === 'deleteConversation') { daDeleteOne334(args.id); }
        else if (name === 'renameConversation') {
          convMenu(args.id, ['重命名', 'Rename'], function () {
            /* 重命名框优先dialog内、排除搜索框:旧版拿全页第一个
               text input,可能是搜索框,新标题被填进搜索 */
            var dlg = document.querySelector(
              '[role="dialog"], [aria-modal="true"], ' +
              '[class*="modal"], [class*="popover"]');
            var inputs = all('input[type="text"], input:not([type])',
                             dlg || undefined)
              .filter(function (t) {
                return !/搜索|search/i.test(label(t));
              });
            var input = inputs.filter(function (t) {
              return norm(t.value || '');
            })[0] || inputs[0] || null;
            if (input) {
              fillComposer(input, args.title || '');
              enterKey(input);
              var ok = findByText(['确定', '保存', 'Save']);
              if (ok) clickEl(ok);
            } else post('error', 'build319 重命名输入框没找到');
            setTimeout(function () { scrapeConversations(true); }, 800);
          });
        }
        else if (name === 'deleteAllConversations') { deleteAllConversations(); }
        else if (name === 'cancelDeleteAll' ||
                 name === 'cancelDeleteAllConversations') {
          daCancelDeleteAll346();
        }
        else if (name === 'search') {
          var sb3 = findByText(['搜索', 'Search']);
          if (sb3 && sb3.tagName !== 'INPUT') clickEl(sb3);
          setTimeout(function () {
            var input = document.querySelector(
              'input[type="search"], input[placeholder*="搜索"], ' +
              'input[placeholder*="Search"]');
            if (input) {
              fillComposer(input, args.keyword || '');
              /* 搜索结果异步渲染:两拍补刮,单拍900ms常刮到旧表 */
              [900, 2200].forEach(function (ms) {
                setTimeout(function () { scrapeConversations(true); }, ms);
              });
            } else if (!args.keyword) scrapeConversations(true);
            else post('error', 'build319 网页版搜索框没找到');
          }, 350);
        }
        else if (name === 'setToggle') {
          /* Muse无此开关,不假报生效。原生协议:hostSetToggle
             先乐观翻转,found=false时按!on回滚——故on必须回
             期望值args.on才回滚到原态。旧版恒回on:false:
             开->原生停在开(假生效),关->原生翻回开,两头错。 */
          post('toggleState', { name: args.name, on: !!args.on,
                                found: false });
          diag('build319 Muse无开关 ' + args.name);
        }
        else if (name === 'clickSide') {
          var sel = sideIndex[args.key];
          /* 索引元素detach(抽屉重渲染)先重刮侧栏重建索引,
             旧版照点无反应还当成功 */
          if (sel && !sel.isConnected) {
            collectSideItems333();
            sel = sideIndex[args.key];
          }
          /* label复核认文本或aria-label:图标钮label来自aria,
             只比firstLine会恒不匹配把图标侧栏项误杀 */
          if (sel && args.label &&
              flat(firstLine333(sel)) !== flat(args.label) &&
              flat(label(sel)) !== flat(args.label)) sel = null;
          if (sel) {
            clickEl(sel);
            setTimeout(function () {
              scrapeMessages(true); scrapeConversations(true);
              scrapeSideItems();
            }, 900);
          } else post('error', 'build319 左侧功能已变化，请重新打开抽屉');
        }
        else if (name === 'fetchSources') {
          /* 原生传的是消息表总下标(indexOfCell),不是助手序:
             旧版assistantGroup(index)串到后面某条的来源。
             lastGroups与list平行,直接按总下标取。 */
          var g = lastGroups[args.index || 0] || null;
          var srcs = g ? g.sources : [];
          post('sourcesDetail', { index: args.index || 0, sources: srcs });
          diag('build319 sources=' + srcs.length);
        }
        else if (name === 'playMsg') {
          /* 原生传消息表总下标:旧版拿它当video序号且越界回落
             最后一个video,点开别条/头像视频。按本组mediaEls
             定位,找不到明示不乱播。 */
          var pg = lastGroups[args.index || 0] || null;
          var vid = pg && pg.mediaEls
            ? pg.mediaEls.filter(function (e) {
                return e.tagName === 'VIDEO';
              })[0] : null;
          if (!vid && pg) {
            var pscope = pg.key || pg.el;
            for (var pup = 0; pup < 5 && pscope && !vid; pup++) {
              if (pscope.querySelector)
                vid = pscope.querySelector('video');
              if (vid) break;
              var pparent = pscope.parentElement;
              if (!pparent || pparent === document.body) break;
              /* 祖先装着别组时不许再扩,防播到别条的视频 */
              if (lastGroups.some(function (og) {
                    return og !== pg && og.el && pparent.contains &&
                      pparent.contains(og.el) &&
                      !(pg.el && pg.el.contains &&
                        pg.el.contains(og.el));
                  })) break;
              pscope = pparent;
            }
          }
          function playVid443(v) {
            try { v.scrollIntoView({ block: 'center' }); } catch (e) {}
            try {
              var pr = v.play && v.play();
              if (pr && pr.catch) pr.catch(function () {});
            } catch (e) {}
            var n = 0;
            (function poll() {
              var src = v.currentSrc || v.src || '';
              if (!src && v.querySelector) {
                var se443 = v.querySelector('source');
                if (se443) src = se443.src || attr(se443, 'src') || '';
              }
              if (/^https?:/i.test(src)) {
                post('videoStream', { url: src,
                  poster: v.poster || '', link: '' });
              } else if (++n < 8) setTimeout(poll, 400);
              else post('videoStream', { url: '', link: args.link || '' });
            })();
          }
          if (vid) playVid443(vid);
          else if (pg && pg.mediaEls && pg.mediaEls.length) {
            /* Muse视频卡无<video>:点卡建播放器,再找本组范围/
               全页新出现的video提取真流,不点别条的卡 */
            var card443 = pg.mediaEls[0];
            var beforeVids443 = all('video');
            try { card443.scrollIntoView({ block: 'center' }); } catch (e) {}
            clickEl(card443);
            var tries443 = 0;
            (function pollCard443() {
              var found443 = null;
              var scope443 = pg.key || pg.el;
              if (scope443 && scope443.querySelector)
                found443 = scope443.querySelector('video');
              if (!found443)
                found443 = all('video').filter(function (v) {
                  return beforeVids443.indexOf(v) < 0;
                })[0] || null;
              if (found443) { playVid443(found443); return; }
              if (++tries443 < 8) setTimeout(pollCard443, 400);
              else post('videoStream', { url: '', link: args.link || '' });
            })();
          } else post('videoStream',{url:'',link:args.link||''}); /* build435 回终局 */
        }
        else if (name === 'openAttachment') { daOpenAttach460(); }
        else diag('build319 未知cmd ' + name);
      } catch (e) {
        post('error', 'build319 Muse桥执行出错：' +
             (e && e.message || e));
        post('cmdAck', { name: name, state: 'failed', ok: false,
          detail: String((e && e.message) || e).slice(0, 180) });
        diag('build319 cmd异常 ' + name + ' ' + (e && e.message || e));
      }
      return true;
    }
  };
  window.__daBridge = api;
  /* build322 桥启动心跳:post路通不通一眼定案 */
  post('diagnostic', 'build322 Muse桥心跳 ver=322 path=' +
       location.pathname + ' frame=' + (IN_FRAME ? 'sub' : 'top'));
  startObserver();
  setTimeout(function () {
    startObserver();
    checkLogin();
    scrapeConversations(true);
    scrapeMessages(true);
    scrapeSideItems();
    diagnostic();
  }, 600);
  setTimeout(function () { scrapeMessages(true); }, 2500);
})();
