#!/usr/bin/env node
/* 单聊 + 全 API 群聊入口自测:从 src/webui/index.html 按标记抽取
   真实函数段,在 Node vm 桩环境里跑。群聊引擎细测见
   tools/api-group-selftest.mjs。用法: node tools/chat-selftest.mjs
   退出码 0=全过,1=有失败。只读源码,不推不编译。 */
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
  if (b < 0) throw new Error("结束标记未找到: " + end + " (after " + start + ")");
  return html.slice(a, b);
}
const SEGMENTS = [
  slice("const AIS=[", "/* ===== 聚合 API"),
  slice("/* ===== 聚合 API", "function normApp("),
  slice("function accountOf(", "function toggleRowHTML"),
  slice("function applyUserAvatar(", "window.__onNativeAvatar"),
  slice("function overlayOpen(", "function syncBackBar"),
  slice("function syncAIChrome(", "function movePill"),
  slice("const CHAT_FOLLOW_STOP", "function setMsgsTop"),
  slice("function quickSettle(", "function openQuickSub"),
  slice("function wxEmojiAnim(", "function wxRecStart"),
  slice("function syncChatHead(", "/* ===== 对话流滚动引擎"),
  slice("function switchChatAI(", "/* ===== 气泡"),
  slice("function addMsg(", "function curConvInfo"),
  slice("function confirmClearChat(", "function addNotice"),
  slice("function addNotice(", "const vvOff"),
  slice("/* ===== API 群聊（全新重写）=====", "function sendChat(){"),
  slice("function sendChat(){", "let lastBgDone"),
  slice("let lastBgDone", "function quickAction"),
  slice("function closeOverlays(", "function showSheet"),
  slice("function openAISheet(", "/* 账号 sheet"),
  slice("function openModelSheet(", "/* API 额度页"),
  slice("function mediaKindOf(", "function openMediaView("),
  slice("async function copyText(", "function addMsg("),
];

class El {
  constructor(tag = "div") {
    this.tagName = String(tag).toUpperCase();
    this.children = []; this.parent = null; this.removed = false;
    this.style = {}; this.dataset = {}; this.attrs = {};
    this._cls = new Set(); this._q = {}; this._qa = {};
    this._innerHTML = ""; this._textContent = "";
    this.value = ""; this.disabled = false; this.scrollTop = 0;
    this.scrollHeight = 1000; this.clientHeight = 500; this.offsetHeight = 100;
    this.offsetWidth = 100; this.isConnected = true;
    const s = this._cls;
    this.classList = {
      add: (...c) => c.forEach(x => s.add(x)),
      remove: (...c) => c.forEach(x => s.delete(x)),
      contains: c => s.has(c),
      toggle: (c, force) => { const on = force === undefined ? !s.has(c) : !!force;
        on ? s.add(c) : s.delete(c); return on; },
    };
  }
  get className() { return [...this._cls].join(" "); }
  set className(v) { this._cls = new Set(String(v).split(/\s+/).filter(Boolean));
    const s = this._cls;
    this.classList = { add: (...c) => c.forEach(x => s.add(x)),
      remove: (...c) => c.forEach(x => s.delete(x)), contains: c => s.has(c),
      toggle: (c, f) => { const on = f === undefined ? !s.has(c) : !!f;
        on ? s.add(c) : s.delete(c); return on; } }; }
  get innerHTML() { return this._innerHTML; }
  set innerHTML(v) {
    this._innerHTML = String(v);
    this.children = []; this._q = {};
    if (v === "") return;
    if (/class="bubble"/.test(v)) {
      const bubble = new El("div"); bubble.className = "bubble";
      const md = new El("div"); md.className = "md";
      const typing = new El("div"); typing.className = "typing";
      bubble._q[".md"] = md; bubble._q[".typing"] = typing;
      bubble.children = [md, typing]; md.parent = bubble; typing.parent = bubble;
      this._q[".bubble"] = bubble; this.children.push(bubble); bubble.parent = this;
    }
    if (/id="chatEmpty"/.test(v)) { const e = new El("div"); e.id = "chatEmpty";
      this._q["#chatEmpty"] = e; e.parent = this; this.children.push(e); }
  }
  get textContent() { return this._textContent; }
  set textContent(v) { this._textContent = String(v); }
  _matchSel(sel) {
    return sel.split(",").some(part => {
      part = part.trim();
      if (part.startsWith("#")) return this.id === part.slice(1);
      const cls = part.split(".").filter(Boolean);
      return cls.length && cls.every(c => this._cls.has(c)); }); }
  _desc() { const out = [];
    for (const c of this.children) { out.push(c, ...c._desc()); }
    return out; }
  querySelector(sel) {
    const hit = this._desc().find(e => e._matchSel(sel));
    if (hit) return hit;
    if (this._q[sel]) return this._q[sel];
    if (/^#api/.test(sel)) { const e = new El("input"); e.parent = this; this._q[sel] = e; return e; }
    if (/^\[data-/.test(sel) || /^\.(retryBtn|stallBox|errLine|grpReact|thinkBox|searchLine|typing|md|bubble|stT|thHead|thT|thSec|thBody|lpMenu)/.test(sel)) {
      const e = new El("button"); e.parent = this; this._q[sel] = e; return e;
    }
    return null;
  }
  querySelectorAll(sel) {
    const hits = this._desc().filter(e => e._matchSel(sel));
    return hits.length ? hits : (this._qa[sel] || []); }
  appendChild(c) { if (c.parent) c.parent.children = c.parent.children.filter(x => x !== c);
    c.parent = this; c.removed = false; this.children.push(c); return c; }
  insertBefore(c, ref) { c.parent = this; this.children.unshift(c); return c; }
  insertAdjacentHTML(pos, h) { this._innerHTML += h; }
  remove() { this.removed = true; this.isConnected = false;
    if (this.parent) { this.parent.children = this.parent.children.filter(x => x !== this);
      for (const k of Object.keys(this.parent._q)) if (this.parent._q[k] === this) delete this.parent._q[k]; } }
  setAttribute(k, v) { this.attrs[k] = String(v); if (k === "src") this.src = v; }
  hasAttribute(k) { return k in this.attrs; }
  addEventListener() {}
  select() {} setSelectionRange() {}
  getAttribute(k) { return k in this.attrs ? this.attrs[k] : (k === "src" ? (this.src || null) : null); }
  animate() { return { onfinish: null, oncancel: null, cancel() {} }; }
  getAnimations() { return []; }
  closest() { return null; }
  click() { if (this.onclick) this.onclick(); }
  focus() {} blur() {}
  dispatchEvent() { return true; }
  getBoundingClientRect() { return { top: 0, bottom: 100, left: 0, right: 100, width: 100, height: 100 }; }
}

function load() {
  const timers = []; let timerSeq = 0, now = 0;
  class FakeDate extends Date {
    constructor(...a) { super(...(a.length ? a : [Date.now() + now])); }
    static now() { return Date.now() + now; }
  }
  const registry = {};
  const reg = (sel, el) => { registry[sel] = el || new El(); return registry[sel]; };
  const msgs = reg("#msgs"); msgs.scrollHeight = 1000; msgs.clientHeight = 500;
  reg("#chatInput"); reg("#sendBtn"); reg("#toast"); 
  reg("#aiSwitch"); reg("#topAva"); reg("#topAvaBtn"); reg("#centerAva"); reg("#centerAvaWrap");
  reg("#quickAI"); reg("#scrim"); reg("#drawerL"); reg("#drawerR"); reg("#sheet");
  reg("#songSearch"); reg("#quickBar"); reg("#emojiBar"); reg("#plusBtn");
  reg("#voiceBtn"); reg("#emojiBtn"); reg("#wxHint"); reg("#wxInEmoBtn");
  reg("#wxMicBtn"); reg("#wxInKbBtn"); reg("#chatHead .headR");
  const store = new Map();
  const ctx = {
    console, URL, Blob, TextDecoder, TextEncoder, AbortController, atob, btoa, Date: FakeDate,
    Event: class { constructor(t) { this.type = t; } },
    localStorage: {
      getItem: k => store.has(k) ? store.get(k) : null,
      setItem: (k, v) => store.set(k, String(v)),
      removeItem: k => store.delete(k),
    },
    setTimeout: (fn, ms = 0) => { const id = ++timerSeq;
      timers.push({ id, at: now + ms, fn, interval: 0 }); return id; },
    clearTimeout: id => { const i = timers.findIndex(t => t.id === id);
      if (i >= 0) timers.splice(i, 1); },
    setInterval: (fn, ms = 0) => { const id = ++timerSeq;
      timers.push({ id, at: now + ms, fn, interval: ms }); return id; },
    clearInterval: id => { const i = timers.findIndex(t => t.id === id);
      if (i >= 0) timers.splice(i, 1); },
    requestAnimationFrame: fn => ctx.setTimeout(() => fn(now), 16),
    cancelAnimationFrame: id => ctx.clearTimeout(id),
    __advance: ms => { const end = now + ms;
      for (;;) { timers.sort((a, b) => a.at - b.at || a.id - b.id);
        const t = timers[0]; if (!t || t.at > end) break;
        now = t.at; timers.shift();
        if (t.interval) timers.push({ ...t, at: now + t.interval });
        t.fn(); }
      now = end; },
    __timers: () => timers.length,
    __reg: registry, __store: store, __El: El, __created: [],
    __docListeners: {}, __execCopy: true,
    navigator: {}, innerWidth: 390, innerHeight: 844,
    matchMedia: () => ({ matches: true }),
    addEventListener: () => {},
    __fetch: async () => { throw new Error("no fetch stub"); },
  };
  ctx.window = ctx; ctx.globalThis = ctx;
  ctx.fetch = (...a) => ctx.__fetch(...a);
  ctx.document = {
    createElement: t => { const e = new El(t); ctx.__created.push(e); return e; },
    addEventListener: (t, fn) => { (ctx.__docListeners[t] ||= []).push(fn); },
    execCommand: () => ctx.__execCopy,
    getSelection: () => null,
    querySelector: sel => registry[sel] || null,
    querySelectorAll: sel => ctx.__docQA?.[sel] || [],
    body: new El("body"),
    documentElement: new El("html"),
    activeElement: null,
  };
  ctx.document.documentElement.style.setProperty = () => {};
  vm.createContext(ctx);
  const prelude = `
    const $=sel=>__reg[sel]||null;
    let state={ai:"muse",thinking:false,screen:"chat"};
    let ACCOUNT=null, ACCOUNT_AT=0, chatSession=null, chatTurnSeq=0;
    let TRAY={n:0,names:[],items:[]}, pendingChatOp=null, chatClearGuard=null;
    let chatClearGen=0, HIST={}, expandOpen=false, quickSub=null, wxMode="text";
    let followMsgs=true, chatProgTop=0, chatProgAt=0, quickGen=0, wxEmojiGen=0;
    const ignoreChatAi=new Set(), lastStopAt={}, chatCache={}, chatScrollByAi={};
    let __toasts=[], __bridges=[], __bridgeOk=true, __hasBridge=true;
    let __userAva="blob:user-ava", __sheetEl=null, __confirm=null, __acctReply=true;
    function toast(m){__toasts.push(String(m));}
    function bridge(p,opts){__bridges.push({p,opts:opts||{}});
      if(p&&p.action==="accountInfo"&&__acctReply)ACCOUNT_AT=Date.now();
      return __bridgeOk;}
    function hasBridge(){return __hasBridge;}
    function esc(s){return String(s??"").replace(/&/g,"&amp;").replace(/</g,"&lt;");}
    function ic(){return "<i></i>";}
    function curAI(){return AIS.find(a=>a.key===state.ai)||AIS[0];}
    function aiIdx(){return Math.max(0,AIS.findIndex(a=>a.key===state.ai));}
    function userAvaSrc(){return __userAva;}
    function mdHTML(t){return esc(t);}
    function attHTML(){return "";}
    function animateMsgIn(){} function followAgain(){} function pinMsgsBottom(){}
    function glideFollow(){} function addCopyAct(){} function flushStreamPaint(){}
    function paintAtts(){} function paintSrcs(){} function placeBackBottom(){}
    function syncPanelSpace(){} function syncHeadRSize(){} function kbStuckCheck(){}
    function wxCodePanelRender(){} function reducedMotion(){return true;}
    function resetChatScroll(){} function appendAnimText(el,t){el.textContent=t;return 1;}
    function textAnimWait(){return 0;}
    function finalizeBubbleText(sess,cb){if(sess.mdEl)sess.mdEl.textContent=sess.text;if(cb)cb();}
    function queueStreamPaint(sess,patch){if(patch&&patch.think)paintThink(sess,patch.think,patch.search||"",false);}
    function curPrompt(){return {on:false,text:""};}
    function save(){} function saveDraft(){} function restoreDraft(){}
    function renderQuick(){} function renderQuickSub(){} function renderTray(){} function trayUploadStart(){}
    function trayUploadSettle(){} function snapshotChatScroll(){return null;}
    function applyChatScroll(){} function curConvInfo(){return {cid:"c1",title:"t",main:false};}
    function confirmSheet(t,m,onOk){__confirm={t,m,onOk};}
    function showSheet(html,kind){const s=__sheetEl||new __El("div");
      s.dataset.kind=kind||"";s.classList.add("show");__reg["#sheet"]=s;return s;}
    function openDrawer(){} function closeSongSearch(){}
    function wlog(){}
    function lsSaveFail(){}
    function renderDrawerRIfOpen(){}
    function promptSheet(t,p,d,ok){ok(d);}
    const CSS={escape:s=>String(s).replace(/[^a-zA-Z0-9_-]/g,"\\$&")};
  `;
  vm.runInContext(prelude + "\n" + SEGMENTS.join("\n"), ctx, { filename: "extracted.js" });
  return ctx;
}
const run = (ctx, code) => vm.runInContext(code, ctx);

let pass = 0, fail = 0; const failures = [];
const _tests = [];
function test(name, fn) { _tests.push([name, fn]); }
async function runTests() {
  for (const [name, fn] of _tests) {
    try { await fn(); pass++; if (verbose) console.log("  ok  " + name); }
    catch (e) { fail++; failures.push(name + " :: " + (e && e.stack ? e.stack.split("\n").slice(0,4).join(" | ") : e));
      console.log("FAIL  " + name + " :: " + (e && e.message || e)); }
  }
}
function eq(a, b, msg) { const safe = v => { try { return JSON.stringify(v); }
    catch { return Array.isArray(v) ? "[" + v.map(x => x && x.tagName ? "<el>" : String(x)).join(",") + "]" : String(v); } };
  const x = safe(a), y = safe(b);
  if (x !== y) throw new Error((msg || "") + " 期望 " + y + " 实际 " + x); }
function ok(v, msg) { if (!v) throw new Error(msg || "期望为真"); }
function onlineAll(ctx, except = []) {
  run(ctx, `ACCOUNT={ais:AIS.map((a,i)=>({idx:i,known:true,loggedIn:true,onlineState:1,onlineAt:Date.now()/1000,lastKnown:1,lastKnownAt:Date.now()/1000}))};ACCOUNT_AT=Date.now();`);
  for (const i of except)
    run(ctx, `ACCOUNT.ais[${i}]={idx:${i},known:true,loggedIn:false,onlineState:-1,lastKnown:0,lastKnownAt:Date.now()/1000};`);
}


test("单聊:发送载荷带turnId/preserveText且气泡上屏", () => { const c = load();
  run(c, `__reg["#chatInput"].value="你好世界";sendChat();`);
  const p = run(c, `__bridges.find(x=>x.p.action==="chatSend").p`);
  ok(p.turnId && p.preserveText === 1 && p.isIdList === 0 && p.text === "你好世界");
  eq(run(c, `__reg["#chatInput"].value`), ""); });
test("单聊:空消息不发送", () => { const c = load();
  run(c, `__reg["#chatInput"].value="   ";sendChat();`);
  eq(run(c, `__bridges.length`), 0); });
test("单聊:生成中再发被拦", () => { const c = load();
  run(c, `startReply("第一");__reg["#chatInput"].value="第二";sendChat();`);
  eq(run(c, `__bridges.filter(x=>x.p.action==="chatSend").length`), 1); });
test("单聊:桥失败回滚输入与气泡", () => { const c = load();
  run(c, `__bridgeOk=false;__reg["#chatInput"].value="别丢";sendChat();`);
  eq(run(c, `__reg["#chatInput"].value`), "别丢");
  eq(run(c, `chatSession`), null); });
test("单聊:无桥不清空输入", () => { const c = load();
  run(c, `__hasBridge=false;__reg["#chatInput"].value="留着";sendChat();`);
  eq(run(c, `[__reg["#chatInput"].value,chatSession]`), ["留着", null]); });
test("单聊:done定稿清会话", () => { const c = load();
  run(c, `startReply("问");handleNativeChat({ai:0,state:"done",text:"答",turnId:chatSession.turnId});`);
  eq(run(c, `[chatSession,lastAiFinalByAi[0]]`), [null, "答"]); });
test("单聊:旧turnId回调不落新气泡", () => { const c = load();
  run(c, `startReply("问");const t=chatSession.turnId;
    handleNativeChat({ai:0,state:"done",text:"旧答",turnId:"t-old"});`);
  ok(run(c, `chatSession&&chatSession.text===""`), "旧轮回调应忽略"); });
test("单聊:别家回调不串话", () => { const c = load();
  run(c, `startReply("问");handleNativeChat({ai:1,state:"done",text:"豆包答"});`);
  ok(run(c, `chatSession&&chatSession.ai===0&&chatSession.text===""`)); });
test("单聊:空done给重试不留空白假成功", () => { const c = load();
  run(c, `startReply("问");const s=chatSession;
    handleNativeChat({ai:0,state:"done",text:"",turnId:s.turnId});`);
  eq(run(c, `chatSession`), null);
  ok(run(c, `__reg["#msgs"].children.length>0`)); });
test("单聊:error保留已生成+重试入口", () => { const c = load();
  run(c, `startReply("问");chatSession.text="半句";
    handleNativeChat({ai:0,state:"error",reason:"network",turnId:chatSession.turnId});`);
  eq(run(c, `chatSession`), null); });
test("单聊:停止等终态确认才报已停止", () => { const c = load();
  run(c, `startReply("问");chatSession.text="半";stopChat();`);
  ok(run(c, `chatSession&&chatSession.stopPending`), "停止等待期会话保留");
  run(c, `handleNativeChat({ai:0,state:"done",text:"半句",turnId:chatSession.turnId});`);
  eq(run(c, `chatSession`), null);
  ok(run(c, `__toasts.includes("已停止生成")`)); });
test("单聊:停止3s无终态报未确认不假成功", () => { const c = load();
  run(c, `startReply("问");stopChat();`);
  c.__advance(3100);
  eq(run(c, `chatSession`), null);
  ok(run(c, `__toasts.some(t=>t.includes("停止未确认"))`)); });
test("单聊:重试载荷幂等同turnId带useTray标记", () => { const c = load();
  const p = run(c, `chatRetryPayload({ai:0,sendText:"x",userText:"x",turnId:"t1",hadTray:true})`);
  eq([p.action, p.turnId, p.useTray], ["chatRetry", "t1", 1]); });
test("单聊:retryResend只重发一次", () => { const c = load();
  run(c, `startReply("问");const t=chatSession.turnId;
    handleNativeChat({ai:0,state:"retryResend",turnId:t});
    handleNativeChat({ai:0,state:"retryResend",turnId:t});`);
  eq(run(c, `__bridges.filter(x=>x.p.action==="chatSend").length`), 2, "首发+一次重发"); });
test("单聊:错误文案映射与可重试判定", () => { const c = load();
  eq(run(c, `chatErrorInfo({reason:"queue-full"}).retryable`), true);
  eq(run(c, `chatErrorInfo({reason:"attachment-too-large"}).retryable`), false);
  ok(run(c, `chatErrorInfo({reason:"expired"}).msg.includes("过期")`)); });
test("单聊:重复error只报一次", () => { const c = load();
  run(c, `handleNativeChat({ai:0,state:"error",reason:"network",turnId:"t9",text:""});
          handleNativeChat({ai:0,state:"error",reason:"network",turnId:"t9",text:""});`);
  eq(run(c, `__reg["#msgs"].children.filter(e=>e.className.includes("chatNotice")).length`), 1); });
test("单聊:后台done只进当前AI视图", () => { const c = load();
  run(c, `state.ai="muse";handleNativeChat({ai:1,state:"done",text:"豆包后台答"});`);
  eq(run(c, `__reg["#msgs"].children.length`), 0); });
test("单聊:思考前缀不漏进正文", () => { const c = load();
  const clean = run(c, `guardChatText({ai:0,userText:"q",sendText:"q",prevFinal:"",think:"我先想想这个问题"}, "我先想想这个问题\\n正式回答","我先想想这个问题")`);
  ok(clean.includes("正式回答") && !clean.includes("我先想想")); });
test("单聊:上一条答复前缀复述被剥", () => { const c = load();
  const prev = "上一条很长的答复内容在这里啊这是一段足够长的旧答复";
  const clean = run(c, `guardChatText({ai:0,userText:"q",sendText:"q",prevFinal:${JSON.stringify(prev)},think:""},${JSON.stringify(prev + "\n新答复")},"")`);
  eq(clean.trim(), "新答复"); });
test("单聊:切AI缓存隔离恢复各自记录", () => { const c = load();
  run(c, `__reg["#msgs"].innerHTML="<div>Claude记录</div>";switchChatAI("doubao");`);
  eq(run(c, `chatCache.muse`), "<div>Claude记录</div>");
  run(c, `__reg["#msgs"].innerHTML="<div>豆包记录</div>";switchChatAI("muse");`);
  eq(run(c, `__reg["#msgs"].innerHTML`), "<div>Claude记录</div>"); });
test("单聊:草稿按AI隔离(源码口径)", () => {
  ok(/DRAFTS\[state\.ai\]/.test(html), "草稿应按state.ai存取"); });
test("单聊:重试按钮恢复认原AI不串当前AI", () => { const c = load();
  run(c, `const sess={ai:1,userText:"问",sendText:"问",text:"",think:"",
      bubble:new __El("div"),mdEl:new __El("div"),turnId:"tg1",hadTray:false};
    addRetry(sess);const btn=sess.bubble.children[sess.bubble.children.length-1]
      .querySelector('[data-rt="retry"]');
    state.ai="muse";
    const row=new __El("div");row._q[".bubble"]=sess.bubble;
    btn.closest=()=>row;reviveRetry(btn);`);
  const p = run(c, `__bridges.filter(x=>x.p.action==="chatRetry").pop().p`);
  eq(p.ai, 1, "豆包重试不应发给当前单聊Claude"); });
test("占位:空对话占位文案与发送后移除", () => { const c = load();
  run(c, `showChatEmpty();`);
  ok(run(c, `__reg["#msgs"].innerHTML.includes("发消息给 Muse")`));
  run(c, `addMsg("me","hi");`);
  eq(run(c, `__reg["#msgs"].querySelector("#chatEmpty")`), null); });
test("占位:输入提示有字/聚焦时隐藏", () => { const c = load();
  run(c, `__reg["#chatInput"].value="字";wxSyncBar();`);
  ok(run(c, `__reg["#wxHint"].classList.contains("wxHintOff")`)); });
test("跟随:迟滞区间保持原态", () => { const c = load();
  eq(run(c, `[chatFollowNext(true,40),chatFollowNext(false,40),chatFollowNext(false,10),chatFollowNext(true,100)]`),
    [true, false, true, false]); });

/* ================= 面板互斥 ================= */
test("面板:工具/代码/语音模式互斥", () => { const c = load();
  run(c, `wxSetMode("tool");`);
  eq(run(c, `[expandOpen,__reg["#quickBar"].classList.contains("show"),__reg["#emojiBar"].classList.contains("show")]`),
    [true, true, false]);
  run(c, `wxSetMode("emoji");`);
  eq(run(c, `[expandOpen,__reg["#quickBar"].classList.contains("show"),__reg["#emojiBar"].classList.contains("show")]`),
    [false, false, true]);
  run(c, `wxSetMode("voice");`);
  eq(run(c, `[__reg["#emojiBar"].classList.contains("show"),__reg["#chatInput"].readOnly]`), [false, true]);
  run(c, `wxSetMode("text");`);
  eq(run(c, `[expandOpen,__reg["#chatInput"].readOnly]`), [false, false]); });
test("面板:打开快捷面板不抛错(instant未定义)", () => { const c = load();
  run(c, `setExpand(true);`);
  eq(run(c, `[expandOpen,__reg["#quickBar"].classList.contains("show")]`), [true, true]); });
test("面板:ghost面板可关", () => { const c = load();
  run(c, `expandOpen=false;__reg["#quickBar"].classList.add("show");closeQuickPanel();`);
  c.__advance(500);
  eq(run(c, `__reg["#quickBar"].classList.contains("show")`), false); });
test("面板:overlay互斥关闭清全部", () => { const c = load();
  run(c, `["#scrim","#drawerL","#sheet"].forEach(s=>__reg[s].classList.add("show"));`);
  eq(run(c, `overlayOpen()`), true);
  run(c, `closeOverlays();`);
  eq(run(c, `overlayOpen()`), false); });
test("面板:showSheet先关旧overlay(源码口径)", () => {
  ok(/function showSheet\(html,kind\)\{\s*closeOverlays\(\);/.test(html)); });
test("面板:openDrawer先关旧overlay(源码口径)", () => {
  ok(/function openDrawer\(side\)\{\s*closeOverlays\(\);/.test(html)); });

/* ================= 原生槽位7/排队(源码口径) ================= */
test("群聊:入口打开独立全API群聊房", () => {
  ok(html.includes('id="apiGroupRow"') && html.includes("openApiGroup()"));
  ok(!html.includes("setGroupMode") && !html.includes("lorecraft")); });
test("原生:排队90s过期有失败回传不静默", () => {
  const m = fs.readFileSync(path.join(root, "src/dualchat/DAWebBridge.m"), "utf8");
  ok(m.includes("排队超90秒") && m.includes("expireQueued443")); });
test("版本:478", () => {
  const y = fs.readFileSync(path.join(root, "cloud/project.yml"), "utf8");
  ok((y.match(/CURRENT_PROJECT_VERSION: "478"/g) || []).length >= 1 &&
     !/CURRENT_PROJECT_VERSION: "(?!478")/.test(y)); });

/* ================= ChatGPT 连通实证 ================= */
test("ChatGPT:已登录但无连通实证(onlineState未知)标离线不派活", () => { const c = load(); onlineAll(c);
  run(c, `ACCOUNT.ais[5].onlineState=-1;delete ACCOUNT.ais[5].onlineAt;`);
  eq(run(c, `aiOnline(5)`), false); });
test("ChatGPT:连不上(onlineState=0)离线", () => { const c = load(); onlineAll(c);
  run(c, `ACCOUNT.ais[5].onlineState=0;`);
  eq(run(c, `aiOnline(5)`), false); });
test("ChatGPT:页面可达实证新鲜+已登录才在线", () => { const c = load(); onlineAll(c);
  eq(run(c, `aiOnline(5)`), true); });
test("ChatGPT:连通实证过期(2小时前)标离线", () => { const c = load(); onlineAll(c);
  run(c, `ACCOUNT.ais[5].onlineAt=Date.now()/1000-7200;`);
  eq(run(c, `aiOnline(5)`), false); });
test("ChatGPT:近期真回复成功算连通实证", () => { const c = load(); onlineAll(c);
  run(c, `ACCOUNT.ais[5].onlineState=-1;CHAT_EVIDENCE[5]=Date.now();`);
  eq(run(c, `aiOnline(5)`), true); });
/* ================= 聚合 API 模式 ================= */
const flush = () => new Promise(r => setTimeout(r, 30));
function setApi(c, key, cfg, baseAll = "") {
  run(c, `API_CFG={base:${JSON.stringify(baseAll)},key:"",ais:{${key}:${JSON.stringify(cfg)}}};apiCfgSave();`);
}
function sseFetch(chunks, seen) {
  return async (url, opts) => { if (seen) seen.push({ url, opts });
    const enc = new TextEncoder(); let i = 0;
    return { ok: true, status: 200,
      headers: { get: () => "text/event-stream" },
      body: { getReader: () => ({ read: async () =>
        i < chunks.length ? { done: false, value: enc.encode(chunks[i++]) }
                          : { done: true } }) } }; };
}
test("API:只填一个聚合密钥七家全接入+默认模型,本家覆盖", () => { const c = load();
  eq(run(c, `AIS.map((_,i)=>apiCfgFor(i))`), [null,null,null,null,null,null,null]);
  run(c, `API_CFG={base:"https://agg.example/v1",key:"sk-one",ais:{}};apiCfgSave();`);
  eq(run(c, `AIS.map((_,i)=>apiCfgFor(i)&&[apiCfgFor(i).key,apiCfgFor(i).base])`),
    Array(7).fill(0).map(() => ["sk-one", "https://agg.example/v1"]), "一个密钥七家同址接入");
  ok(run(c, `AIS.every((_,i)=>!!apiCfgFor(i).model)`), "七家都有默认模型名");
  run(c, `API_CFG.ais.doubao={key:"sk-own",model:"m-own",base:"https://own.example/v1"};`);
  eq(run(c, `[apiCfgFor(1).key,apiCfgFor(1).model,apiCfgFor(1).base]`),
    ["sk-own", "m-own", "https://own.example/v1"], "本家覆盖聚合");
  eq(run(c, `apiCfgFor(2).key`), "sk-one", "其余家仍用聚合密钥"); });
test("API:本家只填密钥用默认模型启用,地址优先级本家>聚合>官方", () => { const c = load();
  eq(run(c, `apiCfgFor(1)`), null);
  setApi(c, "doubao", { key: "k", model: "" });
  eq(run(c, `apiCfgFor(1).model`), "doubao-seed-1-6", "只填密钥默认模型启用");
  setApi(c, "doubao", { key: "k", model: "m1" });
  eq(run(c, `apiCfgFor(1).base`), "https://ark.cn-beijing.volces.com/api/v3");
  setApi(c, "doubao", { key: "k", model: "m1" }, "https://agg.example/v1/");
  eq(run(c, `[apiCfgFor(1).base,apiChatUrl(apiCfgFor(1).base)]`),
    ["https://agg.example/v1", "https://agg.example/v1/chat/completions"]);
  setApi(c, "doubao", { key: "k", model: "m1", base: "https://own.example/v1/chat/completions" },
    "https://agg.example/v1");
  eq(run(c, `apiCfgFor(1).base`), "https://own.example/v1", "本家优先且剥后缀");
  setApi(c, "doubao", { key: "k", model: "m1", base: "ftp://x" });
  eq(run(c, `apiCfgFor(1)`), null, "非http地址不启用"); });
test("API:请求体OpenAI兼容+增量解析(思考字段丢弃不显示)", () => { const c = load();
  setApi(c, "kimi", { key: "k", model: "moon-x" });
  eq(run(c, `apiReqBody(apiCfgFor(3),"你好")`),
    { model: "moon-x", stream: true, messages: [{ role: "user", content: "你好" }] });
  eq(run(c, `apiDeltaText({choices:[{delta:{content:"答",reasoning_content:"想"}}]})`),
    { content: "答", think: "" }, "reasoning_content不进气泡");
  eq(run(c, `apiDeltaText({choices:[{delta:{reasoning:"想",thinking:"再想"}}]})`),
    { content: "", think: "" }, "纯思考增量不上屏");
  eq(run(c, `apiDeltaText({choices:[{message:{content:[
    {type:"thinking",thinking:"想"},{type:"text",text:"整答"}],
    reasoning_content:"想"}}]})`),
    { content: "整答", think: "" }, "非流式思考段丢弃");
  eq(run(c, `apiStripThink("<think>想</think>答")`), "答", "内嵌think剥掉");
  eq(run(c, `apiStripThink("答<think>还没想完")`), "答", "未闭合think扣住"); });
test("API:所有AI私聊只走网页,即使已接入群聊API", async () => {
  const c = load(); let fetched = 0;
  run(c, `API_CFG={base:"https://agg.example/v1",key:"sk-one",ais:{}};apiCfgSave();`);
  c.__fetch = async () => { fetched++; throw new Error("x"); };
  for (const key of ["muse","doubao","deepseek","kimi","gemini","chatgpt","qianwen"]) {
    run(c, `state.ai="${key}";startReply("你好");`);
    const ai = run(c, `aiIdx()`);
    run(c, `handleNativeChat({ai:${ai},state:"done",text:"网页答",turnId:chatSession.turnId});`);
  }
  eq(fetched, 0, "私聊不许请求API");
  eq(run(c, `__bridges.filter(x=>x.p.action==="chatSend").length`), 7, "七家私聊都发网页桥");
  run(c, `CHAT_EVIDENCE[1]=0;ACCOUNT={ais:[{idx:1,known:true,loggedIn:false,onlineState:0,lastKnown:0}]};`);
  eq(run(c, `aiOnline(1)`), false, "API接入不算私聊在线"); });
test("API:私聊带附件同样走网页", async () => { const c = load(); let fetched = 0;
  setApi(c, "doubao", { key: "k", model: "m1" });
  c.__fetch = async () => { fetched++; throw new Error("x"); };
  run(c, `state.ai="doubao";startReply("看附件",true);`);
  await flush();
  eq([fetched, run(c, `__bridges.filter(x=>x.p.action==="chatSend")[0].p.useTray`)],
    [0, 1]); });
test("API:群聊只走API主持人选人", async () => { const c = load();
  run(c, `API_CFG={base:"https://agg.example/v1",key:"sk-one",ais:{}};apiCfgSave();`);
  c.__fetch = async (url, opts) => {
    const body = JSON.parse(opts.body);
    const text = body.messages[0].content.includes("只负责选人")
      ? '{"speakers":["doubao"]}' : "群API答";
    return { ok:true,status:200,headers:{get:()=>"application/json"},
      json:async()=>({choices:[{message:{content:text}}]})}; };
  await run(c, `apiGroupSend("有人吗")`);
  eq(run(c, `__bridges.filter(x=>x.p.action==="chatSend").length`), 0);
  eq(run(c, `API_GROUP.messages.filter(m=>m.role==="ai").map(m=>m.text)`), ["群API答"]); });
test("API:群聊API失败明示不回退网页", async () => { const c = load();
  setApi(c, "kimi", { key: "k", model: "m1" });
  c.__fetch = async () => { throw new Error("cors"); };
  await run(c, `apiGroupSend("@Kimi 说")`);
  eq(run(c, `__bridges.filter(x=>x.p.action==="chatSend").length`), 0);
  ok(run(c, `API_GROUP.messages.some(m=>m.error)`)); });
test("API:私聊停止走网页chatStop,不请求API", async () => { const c = load();
  setApi(c, "doubao", { key: "k", model: "m1" }); let fetched=0;
  c.__fetch = async () => { fetched++; throw new Error("x"); };
  run(c, `state.ai="doubao";startReply("你好");stopChat();`);
  await flush();
  eq([fetched, run(c, `__bridges.filter(x=>x.p.action==="chatStop").length`)], [0,1]); });
test("API:设置页保存/清除落localStorage且启用判定跟随", () => { const c = load();
  run(c, `state.ai="qianwen";__sheetEl=new __El("div");openApiSheet();
    const s=__reg["#sheet"];
    s.querySelector("#apiBaseAll").value="https://agg.example/v1";
    s.querySelector("#apiKey").value="sk-qw";
    s.querySelector("#apiModel").value="qwen-x";
    s.querySelector("#apiSave").onclick();`);
  eq(run(c, `[apiCfgFor(6).model,apiCfgFor(6).base,
    JSON.parse(localStorage.getItem("ids27apicfg")).ais.qianwen.key]`),
    ["qwen-x", "https://agg.example/v1", "sk-qw"]);
  run(c, `__sheetEl=new __El("div");openApiSheet();
    __reg["#sheet"].querySelector("#apiClear").onclick();`);
  eq(run(c, `apiCfgFor(6)`), null); });
test("API:密钥不进日志/导出(源码口径)", () => {
  ok(html.includes('el.type==="password"?"":'), "点击日志须脱敏password");
  ok(!/wlog\("API"[^;]*cfg\.key/.test(html), "API日志不许带密钥");
  ok(!/exportLog[^}]*API_CFG/.test(html), "导出日志不许带API配置");
  ok(html.includes('data-s="api"') && html.includes('id="apiKey" type="password"'),
    "设置页应有聚合API入口与密码框"); });

/* ================= 群聊记忆导出 ================= */
test("导出:群记忆走原生saveMedia下载管理不走a.download", () => { const c = load();
  setApi(c, "doubao", { key: "sk-secret-2", model: "m1" });
  run(c, `apiGroupAddMsg("user","周六爬山");apiGroupExport();`);
  const p = run(c, `__bridges.filter(x=>x.p.action==="saveMedia").pop().p`);
  eq([p.kind, p.mode, p.name], ["file", "download", "AI茶话会记忆.txt"]);
  const md = Buffer.from(p.url.split(",")[1], "base64").toString("utf8");
  ok(md.includes("AI茶话会记忆")&&!md.includes("# AI茶话会记忆") && md.includes("周六爬山"), md);
  ok(!md.includes("sk-secret-2") && !JSON.stringify(p).includes("sk-secret-2"),
    "导出不许带密钥"); });

/* ================= 长按气泡复制 ================= */
function fakeBubble(c, text) {
  const bub = run(c, `(()=>{const b=new __El("div");b.className="bubble";
    const md=new __El("div");md.className="md";return b;})()`);
  bub.querySelector(".md").textContent = text;
  return bub;
}
function fakeTarget(bub, opts = {}) {
  return { tagName: "DIV", closest: sel => {
    if (sel.includes(".bubble")) return bub;
    if (sel.includes("data-lp-kind")) return opts.att || null;
    if (sel.startsWith("button")) return opts.interactive || null;
    return null; } };
}
test("长按复制:纯文本气泡命中,空文本/气泡内按钮不抢", () => { const c = load();
  const bub = fakeBubble(c, "你好世界"); c.__bub = bub;
  c.__t1 = fakeTarget(bub);
  ok(run(c, `lpTarget({target:__t1})===__bub`), "文本气泡应可长按");
  c.__t2 = fakeTarget(bub, { interactive: {} });
  eq(run(c, `lpTarget({target:__t2})`), null, "气泡内按钮不抢长按");
  const empty = fakeBubble(c, "   "); c.__t3 = fakeTarget(empty);
  eq(run(c, `lpTarget({target:__t3})`), null, "空文本不弹菜单"); });
test("长按复制:附件长按优先于气泡复制", () => { const c = load();
  const bub = fakeBubble(c, "带图回复"); c.__bub = bub;
  const att = run(c, `(()=>{const a=new __El("button");
    a.setAttribute("data-att","https://x/y.png");a.dataset.att="https://x/y.png";
    a.dataset.kind="image";a.dataset.name="图";a.closest=()=>({});return a;})()`);
  c.__att = att; c.__t = fakeTarget(bub, { att });
  ok(run(c, `lpTarget({target:__t})===__att`), "附件应走下载菜单");
  eq(run(c, `lpInfoFromEl(__att).kind`), "image"); });
test("长按复制:气泡信息kind=text且正文只取.md", () => { const c = load();
  const bub = fakeBubble(c, "第一行\n第二行"); c.__bub = bub;
  const info = run(c, `lpInfoFromEl(__bub)`);
  eq([info.kind, info.text, info.from], ["text", "第一行\n第二行", "msg"]); });
test("长按复制:长按450ms弹复制菜单,点复制写入剪贴板,松手click被抑制", async () => {
  const c = load(); const bub = fakeBubble(c, "要复制的话"); c.__bub = bub;
  let copied = "";
  c.navigator.clipboard = { writeText: async t => { copied = t; } };
  const target = fakeTarget(bub);
  const down = c.__docListeners.pointerdown[0];
  down({ target, button: 0, isPrimary: true, pointerId: 1, clientX: 100, clientY: 200 });
  c.__advance(500);
  ok(run(c, `lpMenuEl&&lpMenuEl.innerHTML.includes("复制文本")`),
    "长按应弹复制菜单: " + run(c, `lpMenuEl&&lpMenuEl.innerHTML`));
  const up = c.__docListeners.pointerup[0];
  up({ pointerId: 1 });
  let prevented = false;
  c.__docListeners.click[0]({ target,
    preventDefault: () => { prevented = true; }, stopPropagation: () => {} });
  ok(prevented, "长按松手click应被抑制");
  run(c, `lpDo("copyText",lpInfoFromEl(__bub))`);
  await flush();
  eq([copied, run(c, `__toasts.includes("已复制")`)], ["要复制的话", true]); });
test("长按复制:clipboard不可用时execCommand兜底,空文本明示", async () => {
  const c = load(); c.navigator.clipboard = undefined; c.__execCopy = true;
  eq(await run(c, `copyText("兜底文本","已复制")`), true);
  ok(run(c, `__toasts.includes("已复制")`));
  c.__execCopy = false;
  eq(await run(c, `copyText("兜底文本","已复制")`), false);
  eq(await run(c, `copyText("  ","已复制")`), false);
  ok(run(c, `__toasts.includes("没有可复制的文本")`)); });
test("长按复制:CSS压系统callout+contextmenu走自有菜单(源码口径)", () => {
  ok(html.includes("#msgs .msg .bubble{-webkit-touch-callout:none}"));
  ok(/contextmenu[\s\S]{0,200}lpTarget\(e\)/.test(html)); });

test("旧群代码:第二账号/导演引擎已删除", () => {
  for (const bad of ["groupMuse","GROUP_MUSE_AVA","decideSpeakers","setGroupMode","lorecraft"])
    ok(!html.includes(bad), bad + " 应已删除"); });

await runTests();
console.log(`\n${pass} passed, ${fail} failed`);
if (failures.length) { console.log("失败清单:"); failures.forEach(f => console.log(" - " + f)); }
process.exit(fail ? 1 : 0);

