#!/usr/bin/env node
/* AI茶话会群聊逻辑独立审计自测(重写版,不复用 chat-selftest 的用例):
   从 src/webui/index.html 抽取真实群聊段(sessSlotKey..setGroupMode)
   与提示词泄漏守卫(stripPrefixSeg..guardChatText),在 Node vm 桩环境
   里做对抗/边界/模糊测试。覆盖:在线判定(ChatGPT实证/第二账号/熔断/
   API)、@解析、导演选人、导演JSON解析、群记忆/召回/清/导出、提示词
   组装与泄漏剥离、插件(工具命令/知识条目/群文件/表情反应)、轮次
   推进(依次/互@/失败跳过/离线掉队/冲突等待/冷却/看门狗/插话/连发)、
   单群隔离、存储损坏/配额、垃圾输入。
   用法: node tools/group-audit-selftest.mjs [--verbose]
   退出码 0=全过,1=有失败(失败项即发现的问题)。只读源码,不推不编译。 */
import fs from "node:fs";
import path from "node:path";
import vm from "node:vm";
import { fileURLToPath } from "node:url";

const root = path.dirname(path.dirname(fileURLToPath(import.meta.url)));
const html = fs.readFileSync(path.join(root, "src/webui/index.html"), "utf8");
const verbose = process.argv.includes("--verbose");
function slice(start, end) {
  const a = html.indexOf(start);
  if (a < 0) throw new Error("标记未找到: " + start);
  const b = html.indexOf(end, a);
  if (b < 0) throw new Error("结束标记未找到: " + end);
  return html.slice(a, b);
}
const SEG_AIS = slice("const AIS=[", "/* 群 Muse 第二账号头像独立");
const SEG_GROUP = slice("function sessSlotKey(", "function setGroupMode(");
const SEG_GUARD = slice("function stripPrefixSeg(", "/* 发送定案失败");
const SEG_AVA = slice("const GROUP_MUSE_AVA=", "function groupAvaAttr");
const SEG_AVA2 = slice("function groupAvaAttr(", "\n");
const SEG_WXBAR = slice("function wxSyncBar(", "function wxSetMode(");
const SEG_SENDBTN = slice("function syncSendBtn(", "function setThinking(");
const SEG_FINISH = slice("function finishSession(", "function settleStopChat(");

/* 确定性随机,保证可复现 */
let seed = 20270102;
const seededRandom = () => {
  seed = (seed * 1103515245 + 12345) & 0x7fffffff;
  return seed / 0x80000000;
};

function makeEnv(opts = {}) {
  const store = new Map(Object.entries(opts.storage || {}));
  const timers = [];
  const notices = [], toasts = [], bridges = [], prompts = [];
  const env = {
    store, timers, notices, toasts, bridges, prompts,
    accounts: {}, apiCfg: {}, startBehavior: {}, // ai -> "ok"|"fail"|"nosess"
    now: Date.now(), vnow: Date.now(),
  };
  const localStorage = {
    getItem: k => (store.has(k) ? store.get(k) : null),
    setItem: (k, v) => {
      if (opts.quotaFail) throw new Error("QuotaExceeded");
      if (opts.quotaOnce && !env._quotaUsed) {
        env._quotaUsed = true; throw new Error("QuotaExceeded");
      }
      store.set(k, String(v));
    },
    removeItem: k => store.delete(k),
  };
  class El {
    constructor() {
      this.children = []; this.dataset = {}; this.style = {}; this.value=''; this.disabled=false; this.attrs={};
      this._cls = new Set(); this.removed = false; this._html = "";
      const s = this._cls;
      this.classList = { add: (...c) => c.forEach(x => s.add(x)),
        remove: (...c) => c.forEach(x => s.delete(x)),
        contains: c => s.has(c),
        toggle: (c, f) => { const on = f === undefined ? !s.has(c) : !!f;
          on ? s.add(c) : s.delete(c); return on; } };
    }
    set className(v) { this._cls = new Set(String(v).split(/\s+/).filter(Boolean));
      const s = this._cls;
      this.classList = { add: (...c) => c.forEach(x => s.add(x)),
        remove: (...c) => c.forEach(x => s.delete(x)),
        contains: c => s.has(c),
        toggle: (c, f) => { const on = f === undefined ? !s.has(c) : !!f;
          on ? s.add(c) : s.delete(c); return on; } }; }
    get className() { return [...this._cls].join(" "); }
    set innerHTML(v) { this._html = String(v); }
    get innerHTML() { return this._html; }
    setAttribute(k,v){this.attrs[k]=v;}
    appendChild(c) { c.parent = this; this.children.push(c); return c; }
    remove() { this.removed = true;
      if (this.parent) this.parent.children =
        this.parent.children.filter(x => x !== this); }
    querySelector(sel) { return this.querySelectorAll(sel)[0] || null; }
    querySelectorAll(sel) {
      const want = sel.split(",").map(s => s.trim()
        .split(".").filter(Boolean));
      const out = [];
      const walk = e => { for (const c of e.children) {
        if (want.some(w => w.every(x => c._cls.has(x)))) out.push(c);
        walk(c); } };
      walk(this); return out;
    }
  }
  env.El = El;
  const msgsBox = new El();
  env.msgsBox = msgsBox;
  env.els = { "#msgs": msgsBox, "#sendBtn": new El(),
    "#chatInput": new El(), "#wxHint": new El() };
  env.bodyCls = new Set();
  class FakeDate extends Date {
    constructor(...a) { super(...(a.length ? a : [env.vnow])); }
    static now() { return env.vnow; }
  }
  const ctx = {
    console, TextEncoder, TextDecoder, atob, btoa, Date: FakeDate,
    Math: Object.assign(Object.create(Math), { random: seededRandom }),
    localStorage,
    setTimeout: (fn, ms) => { const t = { fn, ms, cleared: false,
        due: env.vnow + (ms || 0) };
      timers.push(t); return t; },
    clearTimeout: t => { if (t && typeof t === "object") t.cleared = true; },
    setInterval: () => 0, clearInterval: () => {},
    document: { createElement: () => new El(), activeElement: null,
      body: { classList: {
        toggle: (c, f) => { const on = f === undefined ?
          !env.bodyCls.has(c) : !!f;
          on ? env.bodyCls.add(c) : env.bodyCls.delete(c); return on; },
        contains: c => env.bodyCls.has(c),
        add: c => env.bodyCls.add(c), remove: c => env.bodyCls.delete(c) } } },
    $: sel => env.els[sel] || null,
    TRAY: { n: 0 },
    requestAnimationFrame: fn => fn(),
    esc: s => String(s ?? "").replace(/[&<>"]/g,
      c => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" }[c])),
    ic: () => "<svg></svg>",
    toast: m => toasts.push(String(m)),
    addNotice: (m, grp) => notices.push({ m: String(m), grp: !!grp }),
    bridge: (p, o) => { bridges.push(p); return true; },
    hasBridge: () => true,
    pinMsgsBottom: () => {},
    setThinking: () => {}, followAgain: () => {},
    userAvaSrc: () => "u.png", mdHTML: t => String(t),
    addCopyAct: () => {}, finalizeBubbleText: (s, cb) => cb && cb(),
    flushStreamPaint: () => {}, paintThink: () => {},
    apiAbortSess: () => {},
    accountOf: i => env.accounts[i] || null,
    apiCfgFor: i => env.apiCfg[i] || null,
    aiIdx: () => 1,
    ACCOUNT: null, ACCOUNT_AT: 0,
    chatSessions: new Map(), chatSession: null,
    state: { thinking: false },
    ignoreChatAi: new Set(), lastStopAt: {},
  };
  ctx.window = ctx; ctx.globalThis = ctx;
  vm.createContext(ctx);
  /* const/let 不挂 vm 全局,加导出垫片供测试读写真实状态 */
  const SHIM = `
;Object.defineProperties(globalThis,{
  GROUP:{get:()=>GROUP}, GROUP_PLUG_ON:{get:()=>GROUP_PLUG_ON},
  GROUP_REACT:{get:()=>GROUP_REACT},
  GROUP_MEM:{get:()=>GROUP_MEM,set:v=>{GROUP_MEM=v;}},
  GROUP_LORE:{get:()=>GROUP_LORE,set:v=>{GROUP_LORE=v;}},
  GROUP_FILES:{get:()=>GROUP_FILES,set:v=>{GROUP_FILES=v;}},
  GROUP_ANN:{get:()=>GROUP_ANN,set:v=>{GROUP_ANN=v;}},
});`;
  vm.runInContext(SEG_AIS + "\n" + SEG_AVA + SEG_AVA2 + "\n" + SEG_GROUP + "\n" + SEG_WXBAR + "\n" + SEG_SENDBTN + "\n" + SEG_GUARD + "\n" + SEG_FINISH + SHIM, ctx);
  /* startReply 桩:记录提示词,按 startBehavior 决定成败;成功即注册会话
     (与真实 startReply 同步 registerSess 的行为一致) */
  ctx.startReply = (text, useTray, rollback, ai, isGroup) => {
    prompts.push({ ai, text });
    const b = env.startBehavior[ai] || "ok";
    if (b === "fail") return false;
    if (b === "nosess") return true; // 声称成功但没注册会话(异常路径)
    const sess = { ai, _isGroup: !!isGroup, text: "", userText: text,
      sendText: text, row: new El(), bubble: new El() };
    sess.bubble.querySelector = () => null;
    ctx.registerSess(sess);
    env.lastSess = sess;
    return true;
  };
  env.ctx = ctx;
  env.flushTimers = (maxMs = Infinity) => {
    const horizon = env.vnow + maxMs;
    let guard = 0;
    for (;;) {
      const pending = timers.filter(t => !t.cleared && !t.done &&
        t.due <= horizon).sort((a, b) => a.due - b.due);
      if (!pending.length || ++guard > 2000) break;
      const t = pending[0]; t.done = true;
      if (t.due > env.vnow) env.vnow = t.due;
      t.fn();
    }
    if (maxMs !== Infinity && env.vnow < horizon) env.vnow = horizon;
  };
  env.onlineAll = () => {
    for (let i = 0; i < 7; i++)
      env.accounts[i] = { known: true, loggedIn: true, onlineState: 1,
        onlineAt: env.vnow / 1000 };
    ctx.ACCOUNT = { groupMuse: { known: true, loggedIn: true,
      onlineState: 1, onlineAt: env.vnow / 1000 } };
    ctx.ACCOUNT_AT = env.vnow;
  };
  env.finishSess = (sess, text) => {
    sess.text = text;
    ctx.unregisterSess(sess);
    ctx.groupAfterReply(sess);
  };
  return env;
}

let pass = 0; const failures = [];
function check(name, fn) {
  try { const r = fn();
    if (r === false) throw new Error("断言为假");
    pass++; if (verbose) console.log("  ok " + name);
  } catch (e) { failures.push(name + " :: " + (e && e.message || e));
    console.log("FAIL " + name + " :: " + (e && e.message || e)); }
}
function eq(a, b, msg) {
  const x = JSON.stringify(a), y = JSON.stringify(b);
  if (x !== y) throw new Error((msg || "") + " 期望 " + y + " 实际 " + x);
}
function ok(v, msg) { if (!v) throw new Error(msg || "期望为真"); }

/* ============ 1. 在线判定 ============ */
{
  const e = makeEnv(); const c = e.ctx; e.onlineAll();
  check("在线:全员已登录+页面可达=全在线", () =>
    eq(c.groupOnlineIdx(), [0,1,2,3,4,5,6]));
  check("在线:onlineState=0 立即离线(即使已登录)", () => {
    e.accounts[1].onlineState = 0; ok(!c.groupAiOnline(1)); });
  check("在线:未知/未登录=离线", () => {
    e.accounts[2] = null; ok(!c.groupAiOnline(2));
    e.accounts[2] = { known: true, loggedIn: false, onlineState: 1 };
    ok(!c.groupAiOnline(2)); });
  check("在线:上次已登录新鲜(<=15min)+页面可达=在线", () => {
    e.accounts[3] = { onlineState: 1, lastKnown: 1,
      lastKnownAt: Date.now()/1000 - 600 }; ok(c.groupAiOnline(3)); });
  check("在线:上次已登录过期(>15min)=离线", () => {
    e.accounts[3] = { onlineState: 1, lastKnown: 1,
      lastKnownAt: Date.now()/1000 - 1000 }; ok(!c.groupAiOnline(3)); });
  check("在线:失败熔断2分钟内离线,过后恢复", () => {
    e.accounts[1].onlineState = 1;
    c.GROUP.failedAt[1] = Date.now() - 60000; ok(!c.groupAiOnline(1));
    c.GROUP.failedAt[1] = Date.now() - 121000; ok(c.groupAiOnline(1));
    delete c.GROUP.failedAt[1]; });
  check("在线:近10分钟真回复=在线实证", () => {
    e.accounts[4] = null;
    c.GROUP.evidence[4] = Date.now() - 300000; ok(c.groupAiOnline(4));
    c.GROUP.evidence[4] = Date.now() - 601000; ok(!c.groupAiOnline(4));
    delete c.GROUP.evidence[4]; });
  check("在线:真回复实证不敌 onlineState=0", () => {
    e.accounts[4] = { onlineState: 0 };
    c.GROUP.evidence[4] = Date.now(); ok(!c.groupAiOnline(4));
    delete c.GROUP.evidence[4]; });
  check("ChatGPT:仅已登录旧记录无连通实证=离线", () => {
    e.accounts[5] = { known: true, loggedIn: true };
    ok(!c.groupAiOnline(5)); });
  check("ChatGPT:onlineState=1且实证新鲜=在线", () => {
    e.accounts[5] = { known: true, loggedIn: true, onlineState: 1,
      onlineAt: Date.now()/1000 - 60 }; ok(c.groupAiOnline(5)); });
  check("ChatGPT:实证超30分钟=离线", () => {
    e.accounts[5].onlineAt = Date.now()/1000 - 1900;
    ok(!c.groupAiOnline(5)); });
  check("ChatGPT:onlineAt 缺失但 onlineState=1+已登录=在线(口径?)", () => {
    e.accounts[5] = { known: true, loggedIn: true, onlineState: 1 };
    ok(c.groupAiOnline(5)); });
  check("群Claude:只认第二账号,主账号在线不算", () => {
    c.ACCOUNT = { groupMuse: null };
    ok(c.aiOnline(0) && !c.groupAiOnline(0)); });
  check("群Claude:第二账号未登录=离线不回退", () => {
    c.ACCOUNT = { groupMuse: { known: true, loggedIn: false } };
    ok(!c.groupAiOnline(0)); });
  check("群Claude:失败熔断与单聊分开记(g0键)", () => {
    e.onlineAll();
    c.GROUP.failedAt.g0 = Date.now();
    ok(!c.groupAiOnline(0) && c.aiOnline(0));
    delete c.GROUP.failedAt.g0; });
  check("API:填了聚合API=在线(不依赖登录态)", () => {
    e.accounts[5] = null; e.apiCfg[5] = { key: "k" };
    ok(c.groupAiOnline(5)); delete e.apiCfg[5]; });
  check("API:群Claude填API可参与(不依赖第二账号)", () => {
    c.ACCOUNT = { groupMuse: null }; e.apiCfg[0] = { key: "k" };
    ok(c.groupAiOnline(0)); delete e.apiCfg[0]; e.onlineAll(); });
}

/* ============ 2. @ 解析 ============ */
{
  const e = makeEnv(); const c = e.ctx; e.onlineAll();
  const M = t => c.groupMentions(t);
  check("@:中文名后跟汉字照认", () => eq(M("@豆包你好"), [1]));
  check("@:英文名后跟字母不认(@KimiX)", () => eq(M("@KimiX 来"), []));
  check("@:英文名大小写不敏感", () => eq(M("@kimi @DEEPSEEK"), [3,2]));
  check("@:按出现先后排序+去重", () =>
    eq(M("@千问 @豆包 @千问"), [6,1]));
  check("@:@所有人=全员在线", () => eq(M("@所有人 出来"), [0,1,2,3,4,5,6]));
  check("@:@所有人只含在线", () => {
    e.accounts[2].onlineState = 0;
    eq(M("@大家"), [0,1,3,4,5,6]); e.accounts[2].onlineState = 1; });
  check("@:只@离线成员(onlineOnly)为空", () => {
    e.accounts[2].onlineState = 0;
    eq(M("@DeepSeek"), []); eq(c.groupMentions("@DeepSeek", false), [2]);
    e.accounts[2].onlineState = 1; });
  check("@:全角＠应能识别(中文输入法常见)", () =>
    eq(M("＠豆包 你好"), [1]));
  check("@:邮箱样式 a@豆包.com 不误认?", () =>
    eq(M("邮箱 a@豆包.com"), []));
  check("@:空/垃圾输入不抛错", () => {
    eq(M(""), []); eq(M(null), []); eq(M(undefined), []);
    eq(M("@"), []); eq(M("@@@@"), []); });
  check("@:名字是另一名字前缀时不串(@Muse)", () =>
    eq(M("@Muse 在吗"), [0]));
}

/* ============ 3. 导演选人 decideSpeakers ============ */
{
  const e = makeEnv(); const c = e.ctx; e.onlineAll();
  const conv = c.groupConv();
  check("导演:没@选1-3人且只选在线无重复(模糊2000轮)", () => {
    e.accounts[4].onlineState = 0;
    for (let n = 0; n < 2000; n++) {
      const s = c.decideSpeakers(conv, "随便聊聊今天的事").speakers;
      ok(s.length >= 1 && s.length <= 3, "人数 " + s.length);
      ok(new Set(s).size === s.length, "重复");
      ok(!s.includes(4), "选了离线者");
    }
    e.accounts[4].onlineState = 1; });
  check("导演:@谁只发谁(按先后)", () =>
    eq(c.decideSpeakers(conv, "@千问 @豆包 你们说").speakers, [6,1]));
  check("导演:只@离线=无人,不顶替", () => {
    e.accounts[2].onlineState = 0;
    eq(c.decideSpeakers(conv, "@DeepSeek 在吗").speakers, []);
    e.accounts[2].onlineState = 1; });
  check("导演:混@在线+离线时离线者应有明示(不静默吞)", () => {
    e.accounts[2].onlineState = 0;
    const d = c.decideSpeakers(conv, "@豆包 @DeepSeek 你们说");
    e.accounts[2].onlineState = 1;
    eq(d.speakers, [1]);
    ok(/离线|DeepSeek/.test(d.note), "note 未提离线者: " + d.note); });
  check("导演:@所有人全回依次", () =>
    eq(c.decideSpeakers(conv, "@所有人 报到").speakers, [0,1,2,3,4,5,6]));
  check("导演:无人在线返回空", () => {
    for (let i = 0; i < 7; i++) e.accounts[i].onlineState = 0;
    c.ACCOUNT.groupMuse.onlineState = 0;
    eq(c.decideSpeakers(conv, "有人吗").speakers, []);
    e.onlineAll(); });
  check("导演:只剩1人在线时只选他", () => {
    for (let i = 0; i < 7; i++) if (i !== 6) e.accounts[i].onlineState = 0;
    c.ACCOUNT.groupMuse.onlineState = 0;
    eq(c.decideSpeakers(conv, "聊聊").speakers, [6]);
    e.onlineAll(); });
  check("导演:话题相关者优先(代码话题首选代码向成员)", () => {
    let first = {};
    for (let n = 0; n < 200; n++) {
      const s = c.decideSpeakers(conv, "这段代码编程有bug怎么改").speakers;
      first[s[0]] = (first[s[0]] || 0) + 1;
    }
    ok((first[0]||0) + (first[2]||0) + (first[5]||0) >= 190,
      "首选分布 " + JSON.stringify(first)); });
  check("导演:selector插件关时仍选1-3人", () => {
    c.GROUP_PLUG_ON.selector = 0;
    const s = c.decideSpeakers(conv, "聊聊").speakers;
    ok(s.length >= 1 && s.length <= 3);
    c.GROUP_PLUG_ON.selector = 1; });
  check("导演:垃圾输入不抛错(null/undefined/数字)", () => {
    c.decideSpeakers(conv, null);
    c.decideSpeakers(conv, undefined);
    c.decideSpeakers(conv, 123);
  });
  check("导演:conv成员含无效下标不抛错", () => {
    const bad = { memberIds: [1, 99, -1, "x", null], messages: [] };
    const s = c.decideSpeakers(bad, "聊聊").speakers;
    eq(s, [1]); });
}

/* ============ 4. parseDirectorDecision ============ */
{
  const e = makeEnv(); const c = e.ctx;
  const P = t => c.parseDirectorDecision(t).speakers;
  check("导演JSON:下标/名字/key混排", () =>
    eq(P('{"speakers":[1,"豆包","kimi"]}'), [1,3]));
  check("导演JSON:截断3人+去重+丢未知", () =>
    eq(P('{"speakers":[0,0,1,2,3,99,"不存在"]}'), [0,1,2]));
  check("导演JSON:markdown围栏/前后废话", () =>
    eq(P('好的```json\n{"speakers":[2]}\n```'), [2]));
  check("导演JSON:垃圾输入返回空不抛错", () => {
    eq(P(""), []); eq(P(null), []); eq(P("不是json"), []);
    eq(P('{"speakers":"豆包"}'), []); eq(P('{"speakers":[1.5,-1]}'), []); });
  check("导演JSON:名字大小写(DEEPSEEK/Deepseek)", () =>
    eq(P('{"speakers":["DEEPSEEK","Deepseek"]}'), [2]));
}

/* ============ 5. 群记忆 ============ */
{
  const e = makeEnv(); const c = e.ctx; e.onlineAll();
  check("记忆:写入/截断600字/封顶800条", () => {
    c.groupMemAdd("用户", "x".repeat(1000));
    ok(c.GROUP_MEM.at(-1).text.length === 600);
    for (let i = 0; i < 900; i++) c.groupMemAdd("用户", "第" + i + "条");
    ok(c.GROUP_MEM.length === 800);
    ok(c.GROUP_MEM.at(-1).text === "第899条"); });
  check("记忆:空文本不记", () => {
    const n = c.GROUP_MEM.length;
    c.groupMemAdd("用户", ""); c.groupMemAdd("用户", null);
    eq(c.GROUP_MEM.length, n); });
  check("记忆:召回保最近条目不被旧召回挤掉", () => {
    const t = c.groupMemText("第899条");
    ok(t.includes("第899条")); ok(t.length <= 6100); });
  check("记忆:导出md含全部且base64可解回中文", () => {
    c.groupMemExport();
    const call = e.bridges.at(-1);
    ok(call && call.action === "saveMedia" && call.name === "AI茶话会记忆.md");
    const md = Buffer.from(call.url.split(",")[1], "base64").toString("utf8");
    ok(md.includes("第899条") && md.startsWith("# AI茶话会记忆")); });
  check("记忆:一键清后全新(记忆/总结/事实全清)", () => {
    const conv = c.groupConv();
    conv.summary = "旧总结"; conv.facts = ["旧事实"];
    c.groupMemClear();
    eq(c.GROUP_MEM.length, 0);
    eq(conv.summary, ""); eq(conv.facts, []);
    ok(!e.store.has("ids-group-memory-v1")); });
  check("记忆:配额满时降级保留300条不抛错", () => {
    const e2 = makeEnv({ quotaOnce: true });
    for (let i = 0; i < 400; i++) e2.ctx.groupMemAdd("用户", "m" + i);
    ok(e2.ctx.GROUP_MEM.length > 0); });
  check("记忆:存储损坏(JSON坏)启动不崩", () => {
    const e3 = makeEnv({ storage: {
      "ids-group-memory-v1": "{坏json",
      "ids-group-conv-v1": "[[[",
      "ids-group-plugins-v1": "nullx",
      "ids-group-lore-v1": '{"不是":"数组"}',
      "ids-group-files-v1": "42",
      "ids-group-reactions-v1": "[1,2]",
    }});
    eq(e3.ctx.GROUP_MEM, []);
    ok(e3.ctx.groupConv()); });
  check("记忆:总结抽取事实+封顶", () => {
    const conv = c.groupConv();
    c.groupMemAdd("用户", "记住我叫小明,生日是明天");
    c.groupMemAdd("豆包", "好的记住了");
    c.summarizeGroupConversation(conv);
    ok(conv.summary.includes("小明"));
    ok(conv.facts.some(f => f.includes("小明"))); });
}

/* ============ 6. 提示词组装与泄漏守卫 ============ */
{
  const e = makeEnv(); const c = e.ctx; e.onlineAll();
  e.accounts[5].onlineState = 0; // ChatGPT 离线
  check("提示词:只列在线成员+身份+隐藏指令", () => {
    const p = c.groupPrompt(1, "有人吗", []);
    ok(p.includes("豆包") && !p.includes("ChatGPT、") &&
       !/在线成员：[^。]*ChatGPT/.test(p), "离线者进了名单");
    ok(p.includes("隐藏指令")); });
  check("提示词:后说者带先说者原话", () => {
    const p = c.groupPrompt(2, "你们说", [{ name: "豆包", text: "我先说" }]);
    ok(p.includes("前面已经有人回了") && p.includes("我先说")); });
  check("提示词:公告/知识条目/群文件注入", () => {
    c.GROUP_ANN = "今晚开会";
    c.GROUP_LORE = [{ k: "生日", c: "用户生日是明天" }];
    const data = "data:text/plain;base64," +
      Buffer.from("文件内容abc", "utf8").toString("base64");
    c.GROUP_FILES = [{ name: "资料.txt", size: 10, t: 1, data }];
    const p = c.groupPrompt(1, "生日那天看资料.txt", []);
    ok(p.includes("今晚开会") && p.includes("用户生日是明天") &&
       p.includes("文件内容abc"));
    c.GROUP_ANN = ""; c.GROUP_LORE = []; c.GROUP_FILES = []; });
  check("提示词:超长用户文本应有上限(防撑爆网页输入框)", () => {
    const p = c.groupPrompt(1, "长".repeat(50000), []);
    ok(p.length < 20000, "提示词长 " + p.length); });
  check("泄漏:整段提示词原样发回被剥净", () => {
    const prompt = c.groupPrompt(1, "有人吗", []);
    const out = c.guardChatText(
      { _isGroup: true, sendText: prompt, userText: "有人吗" }, prompt, "");
    ok(!out.includes("隐藏指令") && !out.includes("【群聊】"),
      "残留: " + out.slice(0, 80)); });
  check("泄漏:提示词+正文时只留正文", () => {
    const prompt = c.groupPrompt(1, "有人吗", []);
    const out = c.guardChatText(
      { _isGroup: true, sendText: prompt, userText: "有人吗" },
      prompt + "\n在的在的", "");
    ok(out.includes("在的在的") && !out.includes("隐藏指令")); });
  check("泄漏:改写转述式泄漏(已知残留,记录)", () => {
    const out = c.guardChatText({ _isGroup: true, sendText: "x",
      userText: "y" },
      "系统让我只聊群里正在聊的话题,不要扯无关的,还要简短口语化", "");
    ok(!out.includes("只聊群里"), "转述泄漏未剥: " + out); });
  check("泄漏:单聊正常回复含'群聊记忆'字样不被误删", () => {
    c.GROUP.on = true; // 人在群界面,单聊后台回复
    const out = c.guardChatText({ _isGroup: false, sendText: "讲讲记忆",
      userText: "讲讲记忆" },
      "群聊记忆是一种功能\n第二行正常内容", "");
    c.GROUP.on = false;
    ok(out.includes("第二行正常内容") && out.includes("群聊记忆是一种"),
      "误删: " + out); });
  check("群文件:空文件名/纯扩展名不应恒注入", () => {
    const data = "data:text/plain;base64," +
      Buffer.from("秘密内容", "utf8").toString("base64");
    c.GROUP_FILES = [{ name: "", size: 1, t: 1, data },
                     { name: ".txt", size: 1, t: 1, data }];
    const p = c.groupPrompt(1, "随便聊聊天气", []);
    c.GROUP_FILES = [];
    ok(!p.includes("秘密内容"), "无关话题注入了群文件"); });
  check("群文件:短文件名(a.txt)不应因单字母命中恒注入", () => {
    const data = "data:text/plain;base64," +
      Buffer.from("秘密内容", "utf8").toString("base64");
    c.GROUP_FILES = [{ name: "a.txt", size: 1, t: 1, data }];
    const p = c.groupPrompt(1, "banana好吃吗", []);
    c.GROUP_FILES = [];
    ok(!p.includes("秘密内容"), "单字母文件名误注入"); });
  check("知识条目:空关键词不恒命中", () => {
    c.GROUP_LORE = [{ k: "", c: "不该出现" }, { k: ",，", c: "也不该" }];
    const p = c.groupPrompt(1, "聊聊天气", []);
    c.GROUP_LORE = [];
    ok(!p.includes("不该出现") && !p.includes("也不该")); });
}

/* ============ 7. 插件工具命令 ============ */
{
  const e = makeEnv(); const c = e.ctx; e.onlineAll();
  check("工具:/骰子范围与参数钳制(模糊500)", () => {
    for (const arg of ["", "0", "-5", "999", "abc", "3.9", "100000"]) {
      eq(c.groupToolCommand("/骰子 " + arg), "");
      const m = e.notices.at(-1).m.match(/骰子\((\d+)面\):(\d+)/);
      ok(m && +m[2] >= 1 && +m[2] <= +m[1], e.notices.at(-1).m);
    } });
  check("工具:/抽签至少2个名字", () => {
    eq(c.groupToolCommand("/抽签 甲"), "");
    ok(e.notices.at(-1).m.includes("用法"));
    eq(c.groupToolCommand("/抽签 甲 乙 丙"), "");
    ok(/抽签结果:(甲|乙|丙)/.test(e.notices.at(-1).m)); });
  check("工具:/投票需标题+2选项,选项封顶8", () => {
    eq(c.groupToolCommand("/投票 标题|甲"), "");
    ok(e.notices.at(-1).m.includes("用法"));
    eq(c.groupToolCommand("/投票 吃啥|面|饭|粥|粉|饼|汤|饺|包|馒"), "");
    const poll = e.msgsBox.children.at(-1);
    ok(poll && (poll.innerHTML.match(/grpPollOpt/g) || []).length <= 8); });
  check("工具:/大家投票改写派活+提示", () => {
    const out = c.groupToolCommand("/大家投票 面|饭");
    ok(out && out.includes("大家投票"));
    ok(c.GROUP._toolHint.includes("群投票")); });
  check("工具:未知命令当普通消息派活(null)", () =>
    eq(c.groupToolCommand("/不存在的命令 abc"), null));
  check("工具:普通文本不是命令", () =>
    eq(c.groupToolCommand("今天吃什么"), null));
  check("工具:tools插件关时命令当普通文本", () => {
    c.GROUP_PLUG_ON.tools = 0;
    eq(c.groupToolCommand("/骰子"), null);
    c.GROUP_PLUG_ON.tools = 1; });
  check("工具:垃圾输入不抛错", () => {
    eq(c.groupToolCommand(""), null);
    c.groupToolCommand("/");
  });
}

/* ============ 8. 表情反应 ============ */
{
  const e = makeEnv(); const c = e.ctx; e.onlineAll();
  check("反应:AI不给自己点/至多2位/不重复点", () => {
    let total = 0;
    for (let n = 0; n < 50; n++) {
      const sess = { ai: 1, text: "哈哈这个段子" + n };
      const added = c.groupAiReactions(sess);
      ok(added <= 2, "added=" + added);
      total += added;
      const key = c.groupReactKey(sess);
      const who = c.GROUP_REACT[key + "#who"] || {};
      const names = Object.values(who).flat();
      ok(!names.includes("豆包"), "给自己点了");
      eq(new Set(names).size, names.length, "重复点");
    }
    ok(total > 0, "50条无一反应"); });
  check("反应:同一成员同文案不同轮次不应串计数", () => {
    const s1 = { ai: 2, text: "好的" };
    c.groupAiReactions(s1);
    const k1 = c.groupReactKey(s1);
    const before = JSON.stringify(c.GROUP_REACT[k1] || {});
    const s2 = { ai: 2, text: "好的" }; // 另一轮又说一模一样的话
    ok(c.groupReactKey(s2) !== k1 || before === "{}",
      "同文案共用反应key,旧计数串到新气泡"); });
  check("反应:react插件关时不点", () => {
    c.GROUP_PLUG_ON.react = 0;
    eq(c.groupAiReactions({ ai: 1, text: "哈哈" }), 0);
    c.GROUP_PLUG_ON.react = 1; });
  check("反应:空文本/无sess不抛错", () => {
    eq(c.groupAiReactions(null), 0);
    eq(c.groupAiReactions({ ai: 1, text: "" }), 0); });
}

/* ============ 9. 轮次推进(集成) ============ */
function freshGroup() {
  const e = makeEnv(); e.onlineAll();
  e.ctx.GROUP.on = true; e.ctx.ACCOUNT_AT = e.vnow;
  return e;
}
{
  // @指定两人依次发言,后者看前者
  const e = freshGroup(); const c = e.ctx;
  c.groupSend("@豆包 @DeepSeek 你们说");
  e.flushTimers(1000);
  check("轮次:@两人依次派活,先豆包", () => {
    eq(e.prompts.map(p => p.ai), [1]); });
  e.finishSess(e.lastSess, "豆包先说");
  e.flushTimers(3000);
  check("轮次:豆包说完才派DeepSeek且提示含豆包原话", () => {
    eq(e.prompts.map(p => p.ai), [1, 2]);
    ok(e.prompts[1].text.includes("豆包先说")); });
  e.finishSess(e.lastSess, "DeepSeek接话");
  e.flushTimers(3000);
  check("轮次:整轮结束 active=false/phase空/记录进记忆", () => {
    ok(!c.GROUP.active && c.GROUP.phase === "");
    ok(c.GROUP_MEM.some(x => x.who === "豆包"));
    ok(c.GROUP_MEM.some(x => x.who === "用户")); });
}
{
  // AI互@入队,上限5
  const e = freshGroup(); const c = e.ctx;
  c.groupSend("@豆包 说");
  e.flushTimers(1000);
  e.finishSess(e.lastSess, "@DeepSeek @Kimi @Gemini @ChatGPT @千问 都来");
  e.flushTimers(3000);
  check("互@:被@者入队但整轮上限5人", () => {
    ok(c.GROUP.log.length + c.GROUP.queue.length +
       c.groupSessions().length <= 5,
       "log=" + c.GROUP.log.length + " queue=" + c.GROUP.queue);
  });
  // 把队列跑完
  for (let guard = 0; guard < 10 && c.groupSessions().length; guard++) {
    e.finishSess(e.lastSess, "接话" + guard);
    e.flushTimers(3000);
  }
  check("互@:跑完后总发言<=5且轮次结束", () => {
    ok(c.GROUP.log.length <= 5, "log=" + c.GROUP.log.length);
    ok(!c.GROUP.active); });
}
{
  // 失败跳过:一家 startReply 失败,下一家继续
  const e = freshGroup(); const c = e.ctx;
  e.startBehavior[1] = "fail";
  c.groupSend("@豆包 @DeepSeek 说");
  e.flushTimers(2000);
  check("失败:豆包没接上自动跳到DeepSeek", () => {
    eq(e.prompts.map(p => p.ai), [1, 2]);
    ok(e.notices.some(n => n.m.includes("豆包") && n.m.includes("没接上")));
    ok(c.GROUP.failedAt[1] > 0, "失败熔断未记"); });
  e.finishSess(e.lastSess, "我来");
  e.flushTimers(3000);
  check("失败:轮次正常收尾不卡死", () => ok(!c.GROUP.active));
}
{
  // 全失败明示
  const e = freshGroup(); const c = e.ctx;
  e.startBehavior[1] = "fail"; e.startBehavior[2] = "fail";
  c.groupSend("@豆包 @DeepSeek 说");
  e.flushTimers(5000);
  check("失败:全没接上明示且active复位", () => {
    ok(!c.GROUP.active);
    ok(e.notices.some(n => n.m.includes("都没接上"))); });
}
{
  // 中途掉线:排队者离线被跳过并明示
  const e = freshGroup(); const c = e.ctx;
  c.groupSend("@豆包 @DeepSeek @Kimi 说");
  e.flushTimers(1000);
  e.accounts[2].onlineState = 0; // DeepSeek 中途掉线
  e.finishSess(e.lastSess, "豆包说完");
  e.flushTimers(3000);
  check("掉线:排队中离线者跳过明示,后面的人继续", () => {
    ok(e.notices.some(n => n.m.includes("DeepSeek") &&
       n.m.includes("离线")));
    eq(e.prompts.map(p => p.ai), [1, 3]); });
  e.finishSess(e.lastSess, "Kimi接");
  e.flushTimers(3000);
}
{
  // 插话:生成中用户再发,旧轮次让路,迟到回复不串
  const e = freshGroup(); const c = e.ctx;
  c.groupSend("@豆包 说个长的");
  e.flushTimers(1000);
  const oldSess = e.lastSess; oldSess.text = "说了一半";
  c.groupSend("@Kimi 换你说");
  check("插话:旧会话被打断并下发chatStop", () => {
    ok(oldSess._interrupted);
    ok(e.bridges.some(b => b.action === "chatStop" && b.ai === 1)); });
  e.flushTimers(2000);
  check("插话:新话派活给Kimi", () =>
    eq(e.prompts.at(-1).ai, 3));
  // 旧会话迟到定稿
  const logBefore = c.GROUP.log.length;
  c.groupAfterReply(oldSess);
  check("插话:旧轮次迟到回复不进新轮次log", () =>
    eq(c.GROUP.log.length, logBefore));
  e.finishSess(e.lastSess, "Kimi回");
  e.flushTimers(3000);
  check("插话:新轮次正常收尾", () => ok(!c.GROUP.active));
}
{
  // 连续插话以最后一条为准
  const e = freshGroup(); const c = e.ctx;
  c.groupSend("第一句");
  c.groupSend("第二句");
  c.groupSend("@千问 第三句");
  e.flushTimers(3000);
  check("连发:只按最后一条派活,三句都在记忆", () => {
    eq(e.prompts.map(p => p.ai), [6]);
    for (const t of ["第一句", "第二句", "@千问 第三句"])
      ok(c.GROUP_MEM.some(x => x.text === t), "记忆缺 " + t); });
  e.finishSess(e.lastSess, "回");
  e.flushTimers(3000);
}
{
  // 同家单聊冲突:群里等单聊回完
  const e = freshGroup(); const c = e.ctx;
  const single = { ai: 2, _isGroup: false, text: "" };
  c.registerSess(single);
  c.groupSend("@DeepSeek 说");
  e.flushTimers(1000);
  check("冲突:同家单聊生成中群聊等待不明示派活", () => {
    eq(e.prompts.length, 0);
    ok(e.notices.some(n => n.m.includes("正在单聊回复"))); });
  c.unregisterSess(single);
  e.flushTimers(3000);
  check("冲突:单聊回完后群聊继续派活", () =>
    eq(e.prompts.map(p => p.ai), [2]));
  e.finishSess(e.lastSess, "回");
  e.flushTimers(3000);
}
{
  // 冷却:刚打断的成员3秒内不派
  const e = freshGroup(); const c = e.ctx;
  c.GROUP.coolUntil[1] = Date.now() + 2500;
  c.groupSend("@豆包 说");
  e.flushTimers(1000);
  check("冷却:冷却期内不派活", () => eq(e.prompts.length, 0));
  c.GROUP.coolUntil[1] = Date.now() - 1;
  e.flushTimers(5000);
  check("冷却:冷却结束派活", () => eq(e.prompts.map(p => p.ai), [1]));
  e.finishSess(e.lastSess, "回");
  e.flushTimers(3000);
}
{
  // 看门狗:当前发言者卡死150s淘汰下一位
  const e = freshGroup(); const c = e.ctx;
  c.groupSend("@豆包 @Kimi 说");
  e.flushTimers(1000);
  const stuck = e.lastSess;
  e.flushTimers(154000); /* 看门狗150s+顺话延迟上限2.1s */
  check("看门狗:卡死150s停原生并推进下一位", () => {
    ok(e.bridges.some(b => b.action === "chatStop" && b.ai === 1));
    eq(e.prompts.map(p => p.ai), [1, 3]); });
  e.finishSess(e.lastSess, "Kimi回");
  e.flushTimers(3000);
  check("看门狗:轮次收尾", () => ok(!c.GROUP.active));
}
{
  // startReply 声称成功但没注册会话:不能卡死
  const e = freshGroup(); const c = e.ctx;
  e.startBehavior[1] = "nosess";
  c.groupSend("@豆包 @Kimi 说");
  e.flushTimers(200000);
  check("异常:startReply成功但无会话时轮次不永久卡死", () => {
    ok(!c.GROUP.active || e.prompts.length > 1,
      "active=" + c.GROUP.active + " prompts=" + e.prompts.length); });
}
{
  // 无人在线/@离线:明示不假发送
  const e = freshGroup(); const c = e.ctx;
  for (let i = 0; i < 7; i++) e.accounts[i].onlineState = 0;
  c.ACCOUNT.groupMuse.onlineState = 0;
  c.groupSend("有人吗");
  e.flushTimers(2000);
  check("无人在线:明示且不派活不卡active", () => {
    eq(e.prompts.length, 0); ok(!c.GROUP.active);
    ok(e.notices.some(n => n.m.includes("没有在线"))); });
  e.onlineAll(); e.accounts[2].onlineState = 0;
  c.groupSend("@DeepSeek 在吗");
  e.flushTimers(2000);
  check("只@离线:明示不顶替不派活", () => {
    eq(e.prompts.length, 0); ok(!c.GROUP.active);
    ok(e.notices.some(n => n.m.includes("离线"))); });
}
{
  // 本地工具命令不打断正在进行的轮次
  const e = freshGroup(); const c = e.ctx;
  c.groupSend("@豆包 说个长的");
  e.flushTimers(1000);
  const sess = e.lastSess;
  c.groupSend("/骰子");
  check("工具命令:生成中发/骰子不打断当前发言", () => {
    ok(!sess._interrupted);
    ok(e.notices.some(n => n.m.includes("骰子"))); });
  e.finishSess(sess, "说完");
  e.flushTimers(3000);
}
{
  // 大家投票:全员依次+提示注入
  const e = freshGroup(); const c = e.ctx;
  c.groupSend("/大家投票 面|饭");
  e.flushTimers(1000);
  check("大家投票:全员排队依次", () => {
    ok(c.GROUP.queue.length + c.groupSessions().length === 7);
    ok(e.prompts[0].text.includes("群投票")); });
  for (let g = 0; g < 10 && c.groupSessions().length; g++) {
    e.finishSess(e.lastSess, "我投面");
    e.flushTimers(3000);
  }
  check("大家投票:7人全回后收尾,_toolHint不残留到下一轮", () => {
    eq(c.GROUP.log.length, 7); ok(!c.GROUP.active);
    c.groupSend("@豆包 聊聊");
    e.flushTimers(1000);
    ok(!e.prompts.at(-1).text.includes("群投票"), "投票提示残留");
    e.finishSess(e.lastSess, "回"); e.flushTimers(3000); });
}

/* ============ 10. 单群隔离 ============ */
{
  const e = makeEnv(); const c = e.ctx; e.onlineAll();
  check("隔离:槽位键单/群分开", () => {
    eq(c.sessSlotKey(2, false), "s2");
    eq(c.sessSlotKey(2, true), "g2"); });
  check("隔离:Muse单群可并行(第二账号)", () => {
    c.registerSess({ ai: 0, _isGroup: false, text: "" });
    eq(c.slotConflict(0, true), null);
    c.chatSessions.clear(); });
  check("隔离:同家网页单群冲突/API可并行", () => {
    const web = { ai: 2, _isGroup: false, text: "", _webSent: true };
    c.registerSess(web);
    ok(c.slotConflict(2, true, false), "网页对网页应冲突");
    eq(c.slotConflict(2, true, true), null, "本方API应可并行");
    c.chatSessions.clear();
    const api = { ai: 2, _isGroup: false, text: "", _api: true };
    c.registerSess(api);
    eq(c.slotConflict(2, true, false), null, "对方API应可并行");
    c.chatSessions.clear(); });
  check("隔离:群记录摘下/挂回不丢不串单聊", () => {
    const box = e.msgsBox;
    const mk = cls => { const d = new e.El(); d.className = cls;
      box.appendChild(d); return d; };
    const g1 = mk("msg ai grp"), s1 = mk("msg ai"), g2 = mk("chatNotice grp");
    const rows = c.detachGroupRows(box);
    eq(rows.length, 2);
    ok(box.children.includes(s1) && !box.children.includes(g1));
    ok(c.hasSingleMsg(box));
    c.reattachGroupRows(box, rows);
    ok(box.children.includes(g1) && box.children.includes(g2)); });
  check("隔离:恢复群历史只恢复一次且跳过损坏条目", () => {
    const e2 = makeEnv(); e2.onlineAll();
    e2.ctx.GROUP_MEM = [
      { t: 1, who: "用户", text: "你好" },
      { t: 2, who: "豆包", text: "在的" },
      { t: 3, who: "不存在的人", text: "?" },
      null, { t: 4, who: "Kimi", text: "" },
    ];
    const n = e2.ctx.restoreGroupHistory();
    ok(n >= 2, "恢复条数 " + n);
    eq(e2.ctx.restoreGroupHistory(), 0, "重复恢复"); });
}

/* ============ 11. 模糊/压力 ============ */
{
  const e = freshGroup(); const c = e.ctx;
  check("模糊:随机文本1000条选人/解析/@不抛错不变量成立", () => {
    const pieces = ["@豆包", "@Kimi", "@所有人", "代码", "哈哈", "？",
      "@", "＠千问", "/骰子", "记住", "x".repeat(500), "😂", "@Muse",
      "@ChatGPT", "生日", "|", "\\", "\n", "群文件"];
    for (let n = 0; n < 1000; n++) {
      let t = "";
      const k = 1 + Math.floor(seededRandom() * 5);
      for (let j = 0; j < k; j++)
        t += pieces[Math.floor(seededRandom() * pieces.length)] + " ";
      const d = c.decideSpeakers(c.groupConv(), t);
      ok(Array.isArray(d.speakers));
      ok(new Set(d.speakers).size === d.speakers.length);
      ok(d.speakers.every(i => i >= 0 && i < 7 && c.groupAiOnline(i)),
        "选了离线/无效: " + t + " -> " + d.speakers);
      if (!/@所有人|@全体|@大家/.test(t))
        ok(d.speakers.length <= 3 || c.groupMentions(t).length > 3);
      c.parseDirectorDecision(t);
      c.groupPrompt(1, t, []);
      c.groupToolCommand(t);
    } });
  check("压力:连发50条插话最后一条派活且不卡", () => {
    for (let i = 0; i < 50; i++) c.groupSend("第" + i + "句");
    c.groupSend("@豆包 最后一句");
    e.flushTimers(2000);
    eq(e.prompts.at(-1).ai, 1);
    e.finishSess(e.lastSess, "回");
    e.flushTimers(3000);
    ok(!c.GROUP.active); });
}

/* ============ 12. 群聊输入状态不显示终止钮 ============ */
{
  const e = freshGroup(); const c = e.ctx;
  const btn = e.els["#sendBtn"], input = e.els["#chatInput"];
  c.GROUP.active = true; // 群里正在生成
  check("终止钮:群生成中+有输入内容=发送钮不是终止", () => {
    input.value = "插一句"; c.syncSendBtn();
    ok(!btn.classList.contains("stop") && !btn.disabled);
    eq(btn.attrs["aria-label"], "发送"); });
  check("终止钮:群生成中+输入聚焦(空)=不显示终止钮", () => {
    input.value = ""; c.document.activeElement = input;
    c.syncSendBtn();
    ok(!btn.classList.contains("stop"), "聚焦空输入还显示终止");
    ok(!btn.classList.contains("wxShow"), "空输入按钮未收起"); });
  check("终止钮:群生成中+键盘开(空)=不显示终止钮", () => {
    c.document.activeElement = null; e.bodyCls.add("kb-open");
    c.syncSendBtn();
    ok(!btn.classList.contains("stop"));
    ok(!btn.classList.contains("wxShow"));
    e.bodyCls.delete("kb-open"); });
  check("终止钮:群生成中+没在输入=显示终止钮可停", () => {
    input.value = ""; c.document.activeElement = null;
    c.syncSendBtn();
    ok(btn.classList.contains("stop") && btn.classList.contains("wxShow")); });
  check("终止钮:群生成结束+空输入=按钮收起无残留", () => {
    c.GROUP.active = false; c.syncSendBtn();
    ok(!btn.classList.contains("stop") &&
       !btn.classList.contains("wxShow")); });
  check("终止钮:单聊生成中+聚焦仍显示终止(不误伤单聊)", () => {
    c.GROUP.on = false;
    c.registerSess({ ai: 1, _isGroup: false, text: "" });
    input.value = ""; c.document.activeElement = input;
    c.syncSendBtn();
    ok(btn.classList.contains("stop"));
    c.chatSessions.clear(); c.GROUP.on = true; });
}


/* ============ 13. 扩审计:登录自动刷新 + 更多边界 ============ */
{
  const e = makeEnv(); const c = e.ctx; e.onlineAll();
  const M = t => c.groupMentions(t);
  check("扩:@全角所有人/全体", () => {
    eq(M("＠所有人 出来"), [0,1,2,3,4,5,6]);
    eq(M("＠全体 出来"), [0,1,2,3,4,5,6]); });
  check("扩:@全角混半角按先后", () => eq(M("＠千问 @豆包"), [6,1]));
  check("扩:@邮箱英文名不误认", () => eq(M("mail x@Kimi.com"), []));
  check("扩:@中文前置照认(你好@豆包)", () => eq(M("你好@豆包"), [1]));
  check("扩:@名字后跟域名不误认", () => eq(M("@豆包.com 是网站"), []));
  check("扩:导演conv为null不抛错", () =>
    ok(c.decideSpeakers(null, "聊聊").speakers.length >= 1));
  check("扩:导演成员重复下标去重", () => {
    const d = c.decideSpeakers({ memberIds: [1,1,1], messages: [] }, "聊聊");
    eq(d.speakers, [1]); });
  check("扩:导演@非群成员不派", () => {
    const d = c.decideSpeakers({ memberIds: [1], messages: [] }, "@Kimi 说");
    ok(!d.speakers.includes(3), JSON.stringify(d)); });
  check("扩:导演@所有人只含群成员", () => {
    const d = c.decideSpeakers({ memberIds: [1,2], messages: [] }, "@所有人");
    eq(d.speakers, [1,2]); });
  check("扩:工具垃圾类型不抛错", () => {
    eq(c.groupToolCommand(null), null);
    eq(c.groupToolCommand(123), null);
    eq(c.groupToolCommand({}), null); });
  check("扩:大家投票选项封顶8", () => {
    const out = c.groupToolCommand("/大家投票 a|b|c|d|e|f|g|h|i|j");
    ok(out && !out.includes(" / i"), out); });
  check("扩:提示词各段叠满仍封顶", () => {
    c.GROUP_ANN = "公告".repeat(2000);
    const conv = c.groupConv();
    conv.summary = "总".repeat(5000);
    conv.facts = ["事实".repeat(1000)];
    c.GROUP_MEM = Array.from({length: 50},
      (_, i) => ({ t: Date.now(), who: "用户", text: "记忆".repeat(300) + i }));
    const data = "data:text/plain;base64," +
      Buffer.from("文件".repeat(5000), "utf8").toString("base64");
    c.GROUP_FILES = [{ name: "资料.txt", size: 1, t: 1, data },
                     { name: "数据.txt", size: 1, t: 1, data }];
    c.GROUP_LORE = [{ k: "生日", c: "条目".repeat(1000) }];
    const p = c.groupPrompt(1, "生日看资料.txt和数据.txt" + "长".repeat(20000),
      [{ name: "豆包", text: "话".repeat(5000) }]);
    c.GROUP_ANN = ""; c.GROUP_FILES = []; c.GROUP_LORE = [];
    conv.summary = ""; conv.facts = []; c.GROUP_MEM = [];
    ok(p.length < 20000, "提示词长 " + p.length); });
  check("扩:提示词无效ai/null文本不抛错", () => {
    ok(c.groupPrompt(99, null, null).includes("隐藏指令"));
    ok(c.groupPrompt(-1, 123, "垃圾").includes("隐藏指令")); });
  check("扩:群文件主名2字命中/英文短主名词界", () => {
    const data = "data:text/plain;base64," +
      Buffer.from("内容XYZ", "utf8").toString("base64");
    c.GROUP_FILES = [{ name: "资料.txt", size: 1, t: 1, data },
                     { name: "ab.txt", size: 1, t: 1, data }];
    ok(c.groupPrompt(1, "看资料", []).includes("内容XYZ"));
    ok(!c.groupPrompt(1, "abcdef", []).includes("内容XYZ"));
    ok(c.groupPrompt(1, "看 ab 这个", []).includes("内容XYZ"));
    ok(c.groupPrompt(1, "看a.txt", []).length > 0);
    c.GROUP_FILES = [{ name: "a.txt", size: 1, t: 1, data }];
    ok(c.groupPrompt(1, "看a.txt", []).includes("内容XYZ"),
      "全名提及应命中");
    c.GROUP_FILES = []; });
  check("扩:知识条目单字关键词不恒命中/坏条目不抛错", () => {
    c.GROUP_LORE = [{ k: "天", c: "不该出现" }, null, "垃圾", {}];
    const p = c.groupPrompt(1, "今天天气", []);
    c.GROUP_LORE = [];
    ok(!p.includes("不该出现")); });
  check("扩:反应key同会话稳定/异会话不同/坏sess不抛错", () => {
    const s1 = { ai: 1, text: "好的" };
    eq(c.groupReactKey(s1), c.groupReactKey(s1));
    ok(c.groupReactKey({ ai: 1, text: "好的" }) !== c.groupReactKey(s1));
    eq(c.groupReactKey(null), "r0");
    eq(c.groupReactKey({ ai: 99, text: "x" }), "r0"); });
  check("扩:亲和度无效下标/null文本不抛错", () => {
    eq(c.groupAffinityScore(99, "代码"), 0);
    eq(c.groupAffinityScore(1, null), 0); });
  check("扩:群上下文坏消息不抛错", () => {
    const t = c.buildGroupContext({ messages: [null, "x",
      { role: "assistant", ai: 99, content: "hi" },
      { role: "user", content: "你好" }] });
    ok(t.includes("你好") && t.includes("hi")); });
  check("扩:总结坏输入不抛错", () => {
    c.summarizeGroupConversation(null);
    c.GROUP_MEM = [null, { who: "用户", text: "记住我叫小明" }];
    const conv = { facts: "坏" };
    c.summarizeGroupConversation(conv);
    ok(Array.isArray(conv.facts)); c.GROUP_MEM = []; });
  check("扩:记忆召回坏条目不抛错", () => {
    c.GROUP_MEM = [null, { t: "坏", who: null, text: "你好世界" }, {}];
    ok(c.groupMemText("你好").includes("你好世界"));
    c.GROUP_MEM = []; });
  check("扩:导演JSON memberCount=0返回空", () =>
    eq(c.parseDirectorDecision('{"speakers":[1]}', 0).speakers, []));
  check("扩:未来时间戳不作在线实证", () => {
    e.accounts[4] = null;
    c.GROUP.evidence[4] = Date.now() + 3600000;
    ok(!c.groupAiOnline(4)); delete c.GROUP.evidence[4];
    e.accounts[5] = { known: true, loggedIn: true, onlineState: 1,
      onlineAt: Date.now()/1000 + 3600 };
    ok(!c.groupAiOnline(5)); e.onlineAll(); });
  check("扩:未来失败时刻不熔断", () => {
    c.GROUP.failedAt[1] = Date.now() + 3600000;
    ok(c.groupAiOnline(1)); delete c.GROUP.failedAt[1]; });
  check("扩:队列无效下标不抛错且继续", () => {
    const e2 = freshGroup();
    e2.ctx.GROUP.active = true; e2.ctx.GROUP.queue = [99, -1, 1];
    e2.ctx.GROUP.userText = "说";
    e2.ctx.groupNext(e2.ctx.GROUP.round);
    eq(e2.prompts.map(p => p.ai), [1]);
    e2.finishSess(e2.lastSess, "回"); e2.flushTimers(3000); });
  check("扩:定稿无效ai不抛错", () => {
    c.groupAfterReply({ ai: 99, text: "x", groupRound: c.GROUP.round }); });
}
{
  const e = freshGroup(); const c = e.ctx;
  check("扩:群发空/空白/null不派活", () => {
    c.groupSend(""); c.groupSend("   "); c.groupSend(null);
    e.flushTimers(2000); eq(e.prompts.length, 0); });
  check("扩:混@离线有明示提示且只派在线", () => {
    e.accounts[2].onlineState = 0;
    c.groupSend("@豆包 @DeepSeek 说");
    e.flushTimers(1500);
    eq(e.prompts.map(p => p.ai), [1]);
    ok(e.notices.some(n => n.m.includes("DeepSeek") && n.m.includes("离线")),
      JSON.stringify(e.notices));
    e.finishSess(e.lastSess, "回"); e.flushTimers(3000);
    e.accounts[2].onlineState = 1; });
}
{
  /* 登录还在自动确认:先等预热探完再派,不误判全员离线 */
  const e = freshGroup(); const c = e.ctx;
  for (let i = 0; i < 7; i++) e.accounts[i] = { known: false };
  c.ACCOUNT = { groupMuse: { known: false } };
  c.groupSend("有人吗");
  e.flushTimers(2500);
  check("登录:确认中群发先等不误判离线", () => eq(e.prompts.length, 0));
  e.onlineAll();
  e.flushTimers(3000);
  check("登录:确认完成自动派活不用手动点", () =>
    ok(e.prompts.length >= 1, "prompts=" + e.prompts.length));
  if (e.lastSess) { e.finishSess(e.lastSess, "回"); e.flushTimers(4000); }
}
{
  const shell = fs.readFileSync(path.join(root,
    "src/modules/38-webui-shell.inc.m"), "utf8");
  const core = fs.readFileSync(path.join(root,
    "src/modules/36b-chat-core.inc.m"), "utf8");
  const vc = fs.readFileSync(path.join(root,
    "src/dualchat/DAChatViewController.m"), "utf8");
  check("登录:原生错峰预热各家+探登录+停轮询保活", () => {
    ok(shell.includes("wuiWarmAllLogin474"));
    ok(shell.includes("hostRefreshLogin474"));
    ok(shell.includes("daVCDeactivate(idx)"));
    ok(shell.includes("1600LL")); });
  check("登录:第二账号从未登录不白建", () =>
    ok(shell.includes("wuiLastKnownLogin474(7) != 1")));
  check("登录:预热不打断生成/当前AI", () => {
    ok(shell.includes('mBool0(vc, "generating")'));
    ok(shell.includes("idx != aiCurIdx()")); });
  check("登录:变化推网页+online哨兵不动生成态", () => {
    ok(core.includes("prevLogged474 != loggedIn"));
    ok(core.includes("generating == 2")); });
  check("登录:VC探针出口", () => ok(vc.includes("hostRefreshLogin474")));
  check("登录:网页前台定时+回前台自动刷新", () => {
    ok(html.includes("},45000);"));
    ok(html.includes("回前台自动刷新各家登录态")); });
}

console.log("\n" + pass + " passed, " + failures.length + " failed");
if (failures.length) {
  console.log("发现的问题:");
  failures.forEach((f, i) => console.log(" " + (i + 1) + ". " + f));
}
process.exit(failures.length ? 1 : 0);
