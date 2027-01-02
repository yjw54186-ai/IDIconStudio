#!/usr/bin/env node
/* 全 API 群聊自测：主持人选人、@、并行回复、互@、失败、插话、记忆、UI。 */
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
    function accountOf(idx){return ACCOUNT&&Array.isArray(ACCOUNT.ais)?ACCOUNT.ais.find(a=>a&&a.idx===idx)||null:null;}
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

function jsonResp(content){
  return{ok:true,status:200,headers:{get:()=> "application/json"},
    json:async()=>({choices:[{message:{content}}]})};}
const tick=()=>new Promise(r=>setTimeout(r,0));
async function until(fn){
  for(let i=0;i<200;i++){if(fn())return;await tick();}
  throw new Error("等待条件超时");}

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
test("没@由主持人模型选人并同时回复",async()=>{const c=load();allApi(c);const seen=[];
  c.__fetch=jsonFetch(body=>{
    if(body.messages[0].content.includes("只负责选人"))return'{"speakers":["kimi","doubao"],"reason":"相关"}';
    return body.model==="kimi-latest"?"Kimi先说":"豆包接上";},seen);
  await run(c,`apiGroupSend("聊聊长文")`);
  eq(run(c,`API_GROUP.messages.filter(m=>m.role==="ai").map(m=>[m.ai,m.text])`),
    [[3,"Kimi先说"],[1,"豆包接上"]]);
  eq(seen.length,3);});
test("同波并行互不见对方回复",async()=>{const c=load();allApi(c);const seen=[];
  c.__fetch=jsonFetch(body=>{
    if(body.messages[0].content.includes("只负责选人"))return'{"speakers":["kimi","doubao"]}';
    return body.model==="kimi-latest"?"第一句观点":"第二句";},seen);
  await run(c,`apiGroupSend("讨论")`);
  const kimi=seen.find(s=>s.body.model==="kimi-latest");
  const doubao=seen.find(s=>s.body.model==="doubao-seed-1-6");
  ok(!doubao.body.messages[1].content.includes("第一句观点"),
    "同波豆包不应看到 Kimi 的回复");
  ok(!kimi.body.messages[1].content.includes("第二句"),
    "同波 Kimi 不应看到豆包的回复");});
test("@谁只发被@且不调用主持人",async()=>{const c=load();allApi(c);const seen=[];
  c.__fetch=jsonFetch(()=> "豆包答",seen);
  await run(c,`apiGroupSend("@豆包 在吗")`);
  eq([seen.length,seen[0].body.model], [1,"doubao-seed-1-6"]);});
test("@未接入成员明示且不顶替",async()=>{const c=load();
  run(c,`API_CFG.ais.kimi={key:"k",model:"m"};`);
  let fetched=0;c.__fetch=async()=>{fetched++;throw new Error("x");};
  await run(c,`apiGroupSend("@豆包 在吗")`);
  eq(fetched,0);ok(run(c,`API_GROUP.messages.some(m=>m.text.includes("还没接入群聊"))`));});
test("@所有人全部同时回复",async()=>{const c=load();allApi(c);let n=0;
  c.__fetch=jsonFetch(()=> "答"+(++n));
  await run(c,`apiGroupSend("@所有人 报到")`);
  eq(run(c,`API_GROUP.messages.filter(m=>m.role==="ai").map(m=>m.ai)`),[0,1,2,3,4,5,6]);});
test("AI互@入下一波且整轮上限5",async()=>{const c=load();allApi(c);const seen=[];
  c.__fetch=jsonFetch(body=>{
    if(body.messages[0].content.includes("只负责选人"))return'{"speakers":["doubao"]}';
    if(body.model==="doubao-seed-1-6")return"@Kimi @DeepSeek @Gemini @ChatGPT @千问 @Muse 都来";
    return body.model+"到";},seen);
  await run(c,`apiGroupSend("开聊")`);
  eq(run(c,`API_GROUP.messages.filter(m=>m.role==="ai").length`),5);});
test("主持人选出的成员同时发起不等先回者",async()=>{const c=load();allApi(c);
  const started=[],pending=new Map();
  c.__fetch=(url,opts)=>{
    const body=JSON.parse(opts.body);
    if(body.messages[0].content.includes("只负责选人"))
      return Promise.resolve(jsonResp('{"speakers":["kimi","doubao"]}'));
    started.push(body.model);
    return new Promise(res=>pending.set(body.model,res));};
  const p=run(c,`apiGroupSend("聊聊长文")`);
  await until(()=>started.length===2);
  eq(started,["kimi-latest","doubao-seed-1-6"],"两人应在谁都没回时都已发起");
  eq(run(c,`API_GROUP.speaking`),[3,1]);
  pending.get("doubao-seed-1-6")(sse("豆包先回完"));
  await until(()=>run(c,
    `API_GROUP.messages.some(m=>m.ai===1&&m.text==="豆包先回完")`));
  eq(run(c,`API_GROUP.messages.find(m=>m.ai===3).text`),"…",
    "Kimi 还没回时豆包正文应已上屏");
  eq(run(c,`API_GROUP.speaking`),[3]);
  pending.get("kimi-latest")(sse("Kimi后回完"));
  await p;
  eq(run(c,`API_GROUP.messages.filter(m=>m.role==="ai").map(m=>[m.ai,m.text])`),
    [[3,"Kimi后回完"],[1,"豆包先回完"]],"逆序回完显示顺序仍按选人顺序");
  eq(run(c,`[API_GROUP.active,API_GROUP.speaking.length]`),[false,0]);});
test("@所有人七人同时发起",async()=>{const c=load();allApi(c);
  const started=[],pending=new Map();
  c.__fetch=(url,opts)=>{
    const body=JSON.parse(opts.body);started.push(body.model);
    return new Promise(res=>pending.set(body.model,res));};
  const p=run(c,`apiGroupSend("@所有人 报到")`);
  await until(()=>started.length===7);
  eq(run(c,`API_GROUP.speaking`),[0,1,2,3,4,5,6],
    "七人应在谁都没回时都已发起");
  for(const model of [...started].reverse())
    pending.get(model)(jsonResp(model+"到"));
  await p;
  eq(run(c,`API_GROUP.messages.filter(m=>m.role==="ai").map(m=>m.ai)`),
    [0,1,2,3,4,5,6]);});
test("AI互@下一波并行且看到上一波原话",async()=>{const c=load();allApi(c);
  const started=[],pending=new Map(),seen=[];
  c.__fetch=(url,opts)=>{
    const body=JSON.parse(opts.body);seen.push(body);
    if(body.messages[0].content.includes("只负责选人"))
      return Promise.resolve(jsonResp('{"speakers":["doubao"]}'));
    if(body.model==="doubao-seed-1-6")
      return Promise.resolve(jsonResp("@Kimi @DeepSeek 你们看"));
    started.push(body.model);
    return new Promise(res=>pending.set(body.model,res));};
  const p=run(c,`apiGroupSend("开聊")`);
  await until(()=>started.length===2);
  eq(started,["kimi-latest","deepseek-chat"],
    "被互@的两人应在谁都没回时都已发起");
  for(const model of started){
    const req=seen.find(b=>b.model===model
      &&b.messages[0].content.includes("你正在一个 AI 群聊"));
    ok(req.messages[1].content.includes("豆包：@Kimi @DeepSeek 你们看"),
      model+" 应看到上一波豆包原话");}
  pending.get("deepseek-chat")(jsonResp("DeepSeek到"));
  pending.get("kimi-latest")(jsonResp("Kimi到"));
  await p;
  eq(run(c,`API_GROUP.messages.filter(m=>m.role==="ai").map(m=>m.ai)`),
    [1,3,2]);});
test("并行一人失败不影响其他人",async()=>{const c=load();allApi(c);
  const started=[];let releaseDoubao=null;
  c.__fetch=(url,opts)=>{
    const body=JSON.parse(opts.body);started.push(body.model);
    if(body.model==="kimi-latest")
      return Promise.resolve({ok:false,status:401,
        headers:{get:()=> "application/json"},
        json:async()=>({error:{message:"bad key"}})});
    return new Promise(res=>releaseDoubao=res);};
  const p=run(c,`apiGroupSend("@Kimi @豆包 一起说")`);
  await until(()=>run(c,`API_GROUP.messages.some(m=>m.ai===3&&m.error)`));
  eq(started,["kimi-latest","doubao-seed-1-6"]);
  eq(run(c,`API_GROUP.speaking`),[1],"Kimi 失败后豆包应仍在回复");
  releaseDoubao(sse("豆包照常"));
  await p;
  eq(run(c,`API_GROUP.messages.filter(m=>m.role==="ai").map(m=>[m.ai,m.error])`),
    [[3,true],[1,false]]);
  eq(run(c,`API_GROUP.messages.find(m=>m.ai===1).text`),"豆包照常");});
test("停止取消全部并行回复",async()=>{const c=load();allApi(c);
  const started=[];let aborted=0;
  c.__fetch=(url,opts)=>new Promise((resolve,reject)=>{
    started.push(JSON.parse(opts.body).model);
    opts.signal.addEventListener("abort",()=>{aborted++;
      const e=new Error("aborted");e.name="AbortError";reject(e);});});
  const p=run(c,`apiGroupSend("@Kimi @豆包 一起说")`);
  await until(()=>started.length===2);
  run(c,`apiGroupInterrupt(true)`);await p;
  eq(aborted,2,"停止应取消全部在途请求");
  eq(run(c,`[API_GROUP.active,API_GROUP.speaking.length,
    API_GROUP.messages.filter(m=>m.role==="ai").length,
    API_GROUP.messages.some(m=>m.text.includes("已停止"))]`),
    [false,0,0,true]);});
test("插话取消全部并行回复且新消息优先",async()=>{const c=load();allApi(c);
  const started=[];let aborted=0;
  c.__fetch=(url,opts)=>new Promise((resolve,reject)=>{
    started.push(JSON.parse(opts.body).model);
    if(started.length>2){resolve(sse("新回复"));return;}
    opts.signal.addEventListener("abort",()=>{aborted++;
      const e=new Error("aborted");e.name="AbortError";reject(e);});});
  const p1=run(c,`apiGroupSend("@Kimi @豆包 第一条")`);
  await until(()=>started.length===2);
  const p2=run(c,`apiGroupSend("@豆包 第二条")`);
  await Promise.all([p1,p2]);
  eq(aborted,2,"插话应取消旧轮全部在途请求");
  ok(run(c,`API_GROUP.messages.some(m=>m.text==="新回复")`));
  eq(run(c,`[API_GROUP.active,
    API_GROUP.messages.some(m=>m.text==="…")]`),[false,false]);});
test("切到群聊自动滚到底部",async()=>{const c=load();allApi(c);
  const room=new El("section"),box=new El("main");
  box.scrollHeight=5000;box.scrollTop=0;
  c.__reg["#apiGroupRoom"]=room;c.__reg["#agMsgs"]=box;
  run(c,`apiGroupBuilt=true;apiGroupAddMsg("user","最新一条");`);
  run(c,`openApiGroup()`);
  eq(box.scrollTop,5000,"切入时应立刻滚到底");
  box.scrollHeight=8000;
  await until(()=>box.scrollTop===8000);
  box.scrollHeight=9000;
  await new Promise(r=>setTimeout(r,460));
  eq(box.scrollTop,9000,"入场过渡后内容变高应补滚到底");});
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
test("旧记录本轮小结系统消息恢复时过滤且不删正常消息",()=>{
  const c=load({"ids-api-group-v2":JSON.stringify({messages:[
    {id:"a",role:"user",text:"本轮小结是什么",t:1},
    {id:"b",role:"sys",text:"本轮小结：大家聊了爬山",t:2},
    {id:"c",role:"ai",ai:1,text:"我来做本轮小结吧",t:3},
    {id:"d",role:"sys",text:"📝【本轮小结】豆包占上风",t:4},
    {id:"e",role:"sys",text:"主持人本轮小结：结论一致",t:5},
    {id:"f",role:"sys",text:"群聊总结：用户问爬山",t:6},
    {id:"g",role:"sys",text:"已停止本轮群聊",t:7},
    {id:"h",role:"sys",text:"提醒：本轮小结功能已关闭",t:8}]})});
  eq(run(c,`API_GROUP.messages.map(m=>m.id)`),["a","c","f","g","h"],
    "只过滤系统小结，用户/AI原话与普通系统消息保留");});
test("旧记忆迁移同样过滤本轮小结",()=>{
  const c=load({"ids-group-memory-v1":JSON.stringify([
    {who:"用户",text:"旧问题",t:1},
    {who:"系统",text:"本轮小结：旧结论",t:2},
    {who:"豆包",text:"旧回答",t:3}])});
  eq(run(c,`API_GROUP.messages.map(m=>m.text)`),["旧问题","旧回答"]);});
test("渲染时兜底过滤本轮小结",()=>{const c=load();
  const box=new El("main");c.__reg["#agMsgs"]=box;
  run(c,`API_GROUP.messages.push(
    {id:"s1",role:"sys",ai:-1,text:"本轮小结：不该出现",t:1,reactions:{},mine:[]},
    {id:"u1",role:"user",ai:-1,text:"正常一条",t:2,reactions:{},mine:[]});
    apiGroupRenderAll();`);
  ok(!box.innerHTML.includes("不该出现")&&box.innerHTML.includes("正常一条"),
    "渲染不应出现本轮小结，正常消息照常显示");});
test("/总结命令保留且不再新增本轮小结",async()=>{const c=load();allApi(c);
  run(c,`apiGroupAddMsg("user","周六爬山");`);
  eq(run(c,`apiGroupAddMsg("sys","本轮小结：新生成")`),null);
  await run(c,`apiGroupSend("/总结")`);
  ok(run(c,`API_GROUP.messages.some(m=>m.role==="sys"
    &&m.text.startsWith("群聊总结："))`),"/总结应照常给出群聊总结");
  ok(run(c,`!API_GROUP.messages.some(m=>m.text.includes("本轮小结"))`));});
test("清空记录",()=>{const c=load();run(c,`apiGroupAddMsg("user","x");apiGroupClear();`);
  eq(run(c,`API_GROUP.messages.length`),0);});
test("导出txt纯文本走saveMedia且不带密钥",()=>{const c=load();allApi(c);
  run(c,`apiGroupAddMsg("user","周六爬山");apiGroupExport();`);
  const p=run(c,`__bridges.filter(x=>x.action==="saveMedia").pop()`);
  eq([p.kind,p.mode,p.name],["file","download","AI茶话会记忆.txt"]);
  ok(p.url.startsWith("data:text/plain;charset=utf-8;base64,"),p.url.slice(0,48));
  const txt=Buffer.from(p.url.split(",")[1],"base64").toString("utf8");
  eq(txt,"AI茶话会记忆\n\n用户：周六爬山\n");
  ok(!txt.includes("# ")&&!txt.includes("**")&&!txt.startsWith("- "),
    "导出内容应为纯文本，不带 Markdown 标记");
  ok(!JSON.stringify(p).includes("sk-one"));});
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
test("群聊房返回按钮可见且保留Dock",()=>{
  ok(html.includes("chevL:'<path"),"chevL 图标须有定义,否则返回箭头不显示");
  ok(html.includes('id="agBack" aria-label="返回"')&&html.includes('ic("chevL",22)'));
  ok(html.includes('room.querySelector("#agBack").onclick=closeApiGroup'));
  ok(!html.includes("body.api-group-open #tabbar{opacity:0"),"群聊不得隐藏 Dock");
  ok(html.includes("body.api-group-open #tabbar{z-index:56}"),"Dock 须压在群聊房之上可点");
  ok(html.includes(".agComposer{flex:none;margin:4px 12px calc(84px"),"群输入栏须在 Dock 上方");
  ok(html.includes("body.kb-open .agComposer{margin-bottom:calc(8px"),"键盘打开时群输入栏贴键盘");
  ok(html.includes("API_GROUP.open)closeApiGroup();go(t.id)"),"点 Dock 先关群聊房再切屏");});
test("Muse无API走网页版加入群聊",async()=>{const c=load();
  run(c,`ACCOUNT={ais:[{idx:0,known:true,loggedIn:true,onlineState:1}]};`);
  eq(run(c,`apiGroupMembers()`),[0]);
  eq(run(c,`apiGroupHostIdx()`),-1,"无API成员时无主持人");
  const p=run(c,`apiGroupSend("@Muse 在吗")`);
  await until(()=>c.__bridges.some(b=>b.action==="chatSend"));
  const send=c.__bridges.find(b=>b.action==="chatSend");
  eq([send.ai,send.group],[0,0]);
  ok(send.text.includes("用户刚说：@Muse 在吗"));
  run(c,`apiGroupHandleWebTurn({ai:0,turnId:${JSON.stringify("x")},state:"streaming",text:"在呢"})`.replace('"x"',JSON.stringify(send.turnId)));
  run(c,`apiGroupHandleWebTurn({ai:0,turnId:${JSON.stringify(send.turnId)},state:"done",text:"在呢，大家好"})`);
  await p;
  eq(run(c,`API_GROUP.messages.filter(m=>m.role==="ai").map(m=>[m.ai,m.text])`),
    [[0,"在呢，大家好"]]);});
test("Muse第二账号已登录优先用第二账号",async()=>{const c=load();
  run(c,`ACCOUNT={ais:[{idx:0,known:true,loggedIn:true,onlineState:1}],
    groupMuse:{known:true,loggedIn:true,onlineState:1}};`);
  const p=run(c,`apiGroupSend("@Muse 在吗")`);
  await until(()=>c.__bridges.some(b=>b.action==="chatSend"));
  const send=c.__bridges.find(b=>b.action==="chatSend");
  eq(send.group,1);
  run(c,`apiGroupHandleWebTurn({ai:0,turnId:${JSON.stringify(send.turnId)},state:"done",text:"第二账号在"})`);
  await p;});
test("Muse有API配置优先走API不走网页",async()=>{const c=load();
  run(c,`ACCOUNT={ais:[{idx:0,known:true,loggedIn:true,onlineState:1}]};
    API_CFG.ais.muse={key:"k",model:"m"};`);
  c.__fetch=jsonFetch(()=>"API答");
  await run(c,`apiGroupSend("@Muse 在吗")`);
  eq(c.__bridges.filter(b=>b.action==="chatSend").length,0);
  eq(run(c,`API_GROUP.messages.find(m=>m.role==="ai").text`),"API答");});
test("Muse网页版与API成员同波并行",async()=>{const c=load();
  run(c,`ACCOUNT={ais:[{idx:0,known:true,loggedIn:true,onlineState:1}]};
    API_CFG.ais.doubao={key:"k",model:"m"};`);
  c.__fetch=jsonFetch(()=>"豆包答");
  const p=run(c,`apiGroupSend("@所有人 报到")`);
  await until(()=>c.__bridges.some(b=>b.action==="chatSend"));
  const send=c.__bridges.find(b=>b.action==="chatSend");
  run(c,`apiGroupHandleWebTurn({ai:0,turnId:${JSON.stringify(send.turnId)},state:"done",text:"Muse到"})`);
  await p;
  eq(run(c,`API_GROUP.messages.filter(m=>m.role==="ai").map(m=>m.ai)`),[0,1]);});
test("旧群引擎代码已删除",()=>{
  for(const bad of ["lorecraft","decideSpeakers","groupPickSpeakers","setGroupMode",
    "groupSend(","GROUP_MEM","groupAiOnline","ids-group-plugins"])
    ok(!html.includes(bad),bad+" 应已删除");});
test("入口打开独立群聊房",()=>{
  ok(html.includes('id="apiGroupRow"')&&html.includes("openApiGroup()"));
  ok(html.includes("群聊 · 主持人选人 · Muse网页版"));});

for(const [name,fn] of tests){
  try{await fn();pass++;}catch(e){fail++;console.log("FAIL "+name+" :: "+(e.stack||e));}
}
console.log(`\n${pass} passed, ${fail} failed`);
process.exit(fail?1:0);
