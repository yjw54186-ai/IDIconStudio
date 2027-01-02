#!/usr/bin/env node
/* 全 API 群聊自测：主持人选人、@、依次回复、互@、失败、插话、记忆、UI。 */
import fs from "node:fs";
import path from "node:path";
import vm from "node:vm";
import { fileURLToPath } from "node:url";

const root = path.dirname(path.dirname(fileURLToPath(import.meta.url)));
const html = fs.readFileSync(path.join(root, "src/webui/index.html"), "utf8");
function slice(a, b) {
  const i = html.indexOf(a), j = html.indexOf(b, i);
  if (i < 0 || j < 0) throw new Error("标记未找到 " + a + " / " + b);
  return html.slice(i, j);
}
class El {
  constructor(tag="div"){this.tagName=tag.toUpperCase();this.children=[];this.parent=null;
    this.style={};this.dataset={};this.attrs={};this._cls=new Set();this._q={};
    this.value="";this.hidden=false;this.scrollTop=0;this.scrollHeight=1000;this.clientHeight=500;
    const s=this._cls;this.classList={add:(...c)=>c.forEach(x=>s.add(x)),
      remove:(...c)=>c.forEach(x=>s.delete(x)),contains:c=>s.has(c),
      toggle:(c,f)=>{const on=f===undefined?!s.has(c):!!f;on?s.add(c):s.delete(c);return on;}};}
  get className(){return [...this._cls].join(" ");}
  set className(v){this._cls=new Set(String(v).split(/\s+/).filter(Boolean));
    const s=this._cls;this.classList={add:(...c)=>c.forEach(x=>s.add(x)),
      remove:(...c)=>c.forEach(x=>s.delete(x)),contains:c=>s.has(c),
      toggle:(c,f)=>{const on=f===undefined?!s.has(c):!!f;on?s.add(c):s.delete(c);return on;}};}
  set innerHTML(v){this._innerHTML=String(v);this.children=[];}
  get innerHTML(){return this._innerHTML||"";}
  set textContent(v){this._textContent=String(v);}
  get textContent(){return this._textContent||"";}
  querySelector(sel){return this._q[sel]||(this._q[sel]=new El(sel.includes("Input")?"textarea":"div"));}
  querySelectorAll(){return [];}
  appendChild(c){c.parent=this;this.children.push(c);return c;}
  remove(){this.removed=true;if(this.parent)this.parent.children=this.parent.children.filter(x=>x!==this);}
  setAttribute(k,v){this.attrs[k]=String(v);}
  addEventListener(){}
  focus(){} blur(){}
  dispatchEvent(){return true;}
}
function load(seed={}) {
  const store=new Map(Object.entries(seed));
  const registry={};
  const ctx={console,URL,Blob,TextEncoder,TextDecoder,AbortController,atob,btoa,Date,
    Event:class{constructor(t){this.type=t;}},
    CSS:{escape:s=>String(s).replace(/[^a-zA-Z0-9_-]/g,"\\$&")},
    localStorage:{getItem:k=>store.has(k)?store.get(k):null,
      setItem:(k,v)=>store.set(k,String(v)),removeItem:k=>store.delete(k)},
    setTimeout,clearTimeout,setInterval,clearInterval,
    requestAnimationFrame:fn=>setTimeout(fn,0),
    __store:store,__reg:registry,__toasts:[],__bridges:[],__fetch:null,
    navigator:{},innerWidth:390,innerHeight:844};
  ctx.window=ctx;ctx.globalThis=ctx;
  ctx.fetch=(...a)=>ctx.__fetch(...a);
  ctx.document={createElement:t=>new El(t),addEventListener(){},
    querySelector:sel=>registry[sel]||null,querySelectorAll:()=>[],
    body:new El("body"),documentElement:new El("html"),activeElement:null};
  vm.createContext(ctx);
  const prelude=`
    const $=sel=>__reg[sel]||null;
    let state={ai:"muse",thinking:false,screen:"chat"},ACCOUNT=null,chatSession=null;
    let __hasBridge=true;
    function toast(m){__toasts.push(String(m));}
    function bridge(p){__bridges.push(p);return true;}
    function hasBridge(){return __hasBridge;}
    function esc(s){return String(s??"").replace(/&/g,"&amp;").replace(/</g,"&lt;");}
    function ic(){return "<i></i>";}
    function curAI(){return AIS.find(a=>a.key===state.ai)||AIS[0];}
    function aiIdx(){return Math.max(0,AIS.findIndex(a=>a.key===state.ai));}
    function userAvaSrc(){return "user.png";}
    function mdHTML(t){return esc(t);}
    function accountOf(){return null;}
    function wlog(){} function lsSaveFail(){}
    function showSheet(){return new __El("div");}
    function closeOverlays(){} function confirmSheet(t,m,ok){ok();}
    function promptSheet(t,p,d,ok){ok(d);}
  `;
  ctx.__El=El;
  const code=prelude+"\n"
    +slice("const AIS=[","/* ===== 聚合 API")+"\n"
    +slice("/* ===== 聚合 API","function normApp(")+"\n"
    +slice("/* ===== API 群聊（全新重写）=====","function sendChat(){");
  vm.runInContext(code,ctx,{filename:"api-group-extracted.js"});
  return ctx;
}
const run=(c,code)=>vm.runInContext(code,c);
let pass=0,fail=0;const tests=[];
const test=(name,fn)=>tests.push([name,fn]);
function eq(a,b,msg=""){const x=JSON.stringify(a),y=JSON.stringify(b);
  if(x!==y)throw new Error(msg+" 期望 "+y+" 实际 "+x);}
function ok(v,msg="期望为真"){if(!v)throw new Error(msg);}
function allApi(c){run(c,`API_CFG={base:"https://agg.example/v1",key:"sk-one",ais:{}};apiCfgSave();`);}
function jsonFetch(handler,seen=[]){
  return async(url,opts)=>{
    const body=JSON.parse(opts.body);seen.push({url,opts,body});
    const out=await handler(body,seen.length);
    if(out&&out.__status)return{ok:false,status:out.__status,
      headers:{get:()=> "application/json"},
      json:async()=>({error:{message:out.__msg||"bad"}})};
    return{ok:true,status:200,headers:{get:()=> "application/json"},
      json:async()=>({choices:[{message:{content:out}}]})};}
}
function sse(text){
  const enc=new TextEncoder();let sent=false;
  return{ok:true,status:200,headers:{get:()=> "text/event-stream"},
    body:{getReader:()=>({read:async()=>{
      if(sent)return{done:true};sent=true;
      return{done:false,value:enc.encode(
        'data: {"choices":[{"delta":{"content":'+JSON.stringify(text)+'}}]}\n')};}})}};
}

test("成员只认已接入API",()=>{const c=load();eq(run(c,`apiGroupMembers()`),[]);
  run(c,`API_CFG.ais.doubao={key:"k",model:"m"};`);
  eq(run(c,`apiGroupMembers()`),[1]);});
test("单密钥七家接入且默认主持DeepSeek",()=>{const c=load();allApi(c);
  eq(run(c,`[apiGroupMembers().length,apiGroupHostIdx()]`),[7,2]);});
test("可指定主持人",()=>{const c=load();allApi(c);
  run(c,`API_GROUP.hostKey="kimi";`);eq(run(c,`apiGroupHostIdx()`),3);});
test("@解析全角/顺序/去重/邮箱不误认",()=>{const c=load();
  eq(run(c,`apiGroupMentions("＠千问 @豆包 @千问 a@Kimi.com")`),[6,1]);});
test("@所有人识别",()=>{const c=load();
  eq(run(c,`[apiGroupAllMention("@所有人 开会"),apiGroupAllMention("@豆包")]`),[true,false]);});
test("主持人JSON解析容忍代码块/名字/下标/未知/截断",()=>{const c=load();allApi(c);
  eq(run(c,`parseHostDecision('\`\`\`json {"speakers":["kimi","豆包","不存在","deepseek","qianwen"]}\`\`\`',apiGroupMembers())`),[3,1,2]);
  eq(run(c,`parseHostDecision('{"speakers":[0,1]}',[2,3,6])`),[2,3]);});
test("主持人提示词只选人不答题",()=>{const c=load();allApi(c);
  const m=run(c,`apiGroupHostMessages("聊代码",apiGroupMembers())`);
  ok(m[0].content.includes("只负责选人")&&m[1].content.includes("deepseek=DeepSeek"));});
test("没@由主持人模型选人并依次回复",async()=>{const c=load();allApi(c);const seen=[];
  c.__fetch=jsonFetch(body=>{
    if(body.messages[0].content.includes("只负责选人"))return'{"speakers":["kimi","doubao"],"reason":"相关"}';
    return body.model==="kimi-latest"?"Kimi先说":"豆包接上";},seen);
  await run(c,`apiGroupSend("聊聊长文")`);
  eq(run(c,`API_GROUP.messages.filter(m=>m.role==="ai").map(m=>[m.ai,m.text])`),
    [[3,"Kimi先说"],[1,"豆包接上"]]);
  eq(seen.length,3);});
test("后说者看到先说者原话",async()=>{const c=load();allApi(c);const seen=[];
  c.__fetch=jsonFetch(body=>{
    if(body.messages[0].content.includes("只负责选人"))return'{"speakers":["kimi","doubao"]}';
    return body.model==="kimi-latest"?"第一句观点":"第二句";},seen);
  await run(c,`apiGroupSend("讨论")`);
  ok(seen[2].body.messages[1].content.includes("Kimi：第一句观点"));});
test("@谁只发被@且不调用主持人",async()=>{const c=load();allApi(c);const seen=[];
  c.__fetch=jsonFetch(()=> "豆包答",seen);
  await run(c,`apiGroupSend("@豆包 在吗")`);
  eq([seen.length,seen[0].body.model], [1,"doubao-seed-1-6"]);});
test("@未接入成员明示且不顶替",async()=>{const c=load();
  run(c,`API_CFG.ais.kimi={key:"k",model:"m"};`);
  let fetched=0;c.__fetch=async()=>{fetched++;throw new Error("x");};
  await run(c,`apiGroupSend("@豆包 在吗")`);
  eq(fetched,0);ok(run(c,`API_GROUP.messages.some(m=>m.text.includes("还没接入 API"))`));});
test("@所有人全部依次回复",async()=>{const c=load();allApi(c);let n=0;
  c.__fetch=jsonFetch(()=> "答"+(++n));
  await run(c,`apiGroupSend("@所有人 报到")`);
  eq(run(c,`API_GROUP.messages.filter(m=>m.role==="ai").map(m=>m.ai)`),[0,1,2,3,4,5,6]);});
test("AI互@入队且整轮上限5",async()=>{const c=load();allApi(c);const seen=[];
  c.__fetch=jsonFetch(body=>{
    if(body.messages[0].content.includes("只负责选人"))return'{"speakers":["doubao"]}';
    if(body.model==="doubao-seed-1-6")return"@Kimi @DeepSeek @Gemini @ChatGPT @千问 @Muse 都来";
    return body.model+"到";},seen);
  await run(c,`apiGroupSend("开聊")`);
  eq(run(c,`API_GROUP.messages.filter(m=>m.role==="ai").length`),5);});
test("主持人失败按话题兜底并明示",async()=>{const c=load();allApi(c);
  c.__fetch=jsonFetch(body=>{
    if(body.messages[0].content.includes("只负责选人"))return{__status:500,__msg:"host down"};
    return"兜底答";});
  await run(c,`apiGroupSend("代码编程算法")`);
  ok(run(c,`API_GROUP.messages.some(m=>m.text.includes("选人失败"))`));
  ok(run(c,`API_GROUP.messages.some(m=>m.role==="ai")`));});
test("成员API失败明示且下一位继续不回退网页",async()=>{const c=load();allApi(c);
  c.__fetch=jsonFetch(body=>{
    if(body.messages[0].content.includes("只负责选人"))return'{"speakers":["kimi","doubao"]}';
    if(body.model==="kimi-latest")return{__status:401,__msg:"bad key"};
    return"豆包继续";});
  await run(c,`apiGroupSend("讨论")`);
  eq(run(c,`API_GROUP.messages.filter(m=>m.role==="ai").map(m=>[m.ai,m.error])`),
    [[3,true],[1,false]]);
  eq(run(c,`__bridges.filter(p=>p.action==="chatSend").length`),0);});
test("流式正文上屏且思考字段不显示",async()=>{const c=load();allApi(c);
  c.__fetch=async(url,opts)=>{
    const body=JSON.parse(opts.body);
    if(body.messages[0].content.includes("只负责选人"))
      return jsonFetch(()=> '{"speakers":["doubao"]}')(url,opts);
    const enc=new TextEncoder();let i=0;
    const chunks=[
      'data: {"choices":[{"delta":{"reasoning_content":"秘密思考","content":""}}]}\n',
      'data: {"choices":[{"delta":{"content":"正文"}}]}\n'];
    return{ok:true,status:200,headers:{get:()=> "text/event-stream"},
      body:{getReader:()=>({read:async()=>i<chunks.length
        ?{done:false,value:enc.encode(chunks[i++])}:{done:true}})}};};
  await run(c,`apiGroupSend("你好")`);
  eq(run(c,`API_GROUP.messages.filter(m=>m.role==="ai")[0].text`),"正文");});
test("插话打断旧轮且新消息优先",async()=>{const c=load();allApi(c);let calls=0;
  c.__fetch=(url,opts)=>new Promise((resolve,reject)=>{
    calls++;
    const body=JSON.parse(opts.body);
    if(body.messages[0].content.includes("只负责选人")){
      resolve({ok:true,status:200,headers:{get:()=> "application/json"},
        json:async()=>({choices:[{message:{content:'{"speakers":["doubao"]}'}}]})});
      return;}
    if(calls<=2){opts.signal.addEventListener("abort",()=>{
      const e=new Error("aborted");e.name="AbortError";reject(e);});return;}
    resolve(sse("新回复"));});
  const p1=run(c,`apiGroupSend("第一条")`);
  await new Promise(r=>setTimeout(r,10));
  const p2=run(c,`apiGroupSend("@豆包 第二条")`);
  await Promise.all([p1,p2]);
  ok(run(c,`API_GROUP.messages.some(m=>m.text==="新回复")`));
  eq(run(c,`API_GROUP.active`),false);});
test("停止本轮",async()=>{const c=load();allApi(c);
  c.__fetch=(url,opts)=>new Promise((resolve,reject)=>{
    const body=JSON.parse(opts.body);
    if(body.messages[0].content.includes("只负责选人")){
      resolve({ok:true,status:200,headers:{get:()=> "application/json"},
        json:async()=>({choices:[{message:{content:'{"speakers":["doubao"]}'}}]})});return;}
    opts.signal.addEventListener("abort",()=>{
      const e=new Error("aborted");e.name="AbortError";reject(e);});});
  const p=run(c,`apiGroupSend("停一下")`);
  await new Promise(r=>setTimeout(r,10));
  run(c,`apiGroupInterrupt(true)`);await p;
  eq(run(c,`[API_GROUP.active,API_GROUP.messages.some(m=>m.text.includes("已停止"))]`),[false,true]);});
test("记录持久化与旧记忆迁移",()=>{const c=load({
  "ids-group-memory-v1":JSON.stringify([{who:"用户",text:"旧问题",t:1},{who:"豆包",text:"旧回答",t:2}]),
  "ids-group-announce-v1":"不准吵架"});
  eq(run(c,`[API_GROUP.messages.map(m=>m.text),API_GROUP.announcement]`),
    [["旧问题","旧回答"],"不准吵架"]);
  run(c,`apiGroupAddMsg("user","新问题")`);
  ok(JSON.parse(c.__store.get("ids-api-group-v2")).messages.some(m=>m.text==="新问题"));});
test("清空记录",()=>{const c=load();run(c,`apiGroupAddMsg("user","x");apiGroupClear();`);
  eq(run(c,`API_GROUP.messages.length`),0);});
test("导出走saveMedia且不带密钥",()=>{const c=load();allApi(c);
  run(c,`apiGroupAddMsg("user","周六爬山");apiGroupExport();`);
  const p=run(c,`__bridges.filter(x=>x.action==="saveMedia").pop()`);
  eq([p.kind,p.mode,p.name],["file","download","AI茶话会记忆.md"]);
  const md=Buffer.from(p.url.split(",")[1],"base64").toString("utf8");
  ok(md.includes("周六爬山")&&!JSON.stringify(p).includes("sk-one"));});
test("工具命令本地执行不调用API",async()=>{const c=load();allApi(c);let n=0;
  c.__fetch=async()=>{n++;throw new Error("x");};
  await run(c,`apiGroupSend("/骰子 6")`);
  eq(n,0);ok(run(c,`API_GROUP.messages.some(m=>m.text.includes("骰子"))`));});
test("AI自动表情反应",async()=>{const c=load();allApi(c);
  c.__fetch=jsonFetch(body=>body.messages[0].content.includes("只负责选人")
    ?'{"speakers":["doubao"]}':"哈哈太好笑了");
  await run(c,`apiGroupSend("讲笑话")`);
  ok(run(c,`Object.values(API_GROUP.messages.find(m=>m.role==="ai").reactions).reduce((a,b)=>a+b,0)>0`));});
test("独立群聊房UI沿用现有风格变量",()=>{
  ok(html.includes('id="apiGroupRoom"')||html.includes('room.id="apiGroupRoom"'));
  ok(html.includes("#apiGroupRoom{")&&html.includes("var(--bg)")
    &&html.includes("var(--glass)")&&html.includes("var(--acc)"));
  ok(html.includes('class="agComposer glass"')&&html.includes('class="agHead glass"'));
  ok(!html.includes('id="groupBanner"'));});
test("旧群引擎代码已删除",()=>{
  for(const bad of ["lorecraft","decideSpeakers","groupPickSpeakers","setGroupMode",
    "groupSend(","GROUP_MEM","groupAiOnline","groupMuse","ids-group-plugins"])
    ok(!html.includes(bad),bad+" 应已删除");});
test("入口打开独立群聊房",()=>{
  ok(html.includes('id="apiGroupRow"')&&html.includes("openApiGroup()"));
  ok(html.includes("全 API 群聊 · 主持人选人"));});

for(const [name,fn] of tests){
  try{await fn();pass++;}catch(e){fail++;console.log("FAIL "+name+" :: "+(e.stack||e));}
}
console.log(`\n${pass} passed, ${fail} failed`);
process.exit(fail?1:0);
