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
    __store:store,__reg:registry,__toasts:[],__bridges:[],__fetch:null,__roleAuto:null,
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
    function bridge(p){__bridges.push(p);
      if(p.action==="chatSend"&&p.group&&__roleAuto){
        const t=typeof __roleAuto==="function"?__roleAuto(p):__roleAuto;
        if(t!==null&&t!==undefined)setTimeout(()=>
          apiGroupHandleWebTurn({ai:p.ai,turnId:p.turnId,state:"done",text:t}),0);}
      return true;}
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
    +slice("const AIS=[","/* ===== 小豆 API")+"\n"
    +slice("/* ===== 小豆 API","function normApp(")+"\n"
    +slice("/* ===== AI茶话会 =====","function sendChat(){");
  vm.runInContext(code,ctx,{filename:"api-group-extracted.js"});
  return ctx;
}
const run=(c,code)=>vm.runInContext(code,c);
let pass=0,fail=0;const tests=[];
const test=(name,fn)=>tests.push([name,fn]);
function eq(a,b,msg=""){const x=JSON.stringify(a),y=JSON.stringify(b);
  if(x!==y)throw new Error(msg+" 期望 "+y+" 实际 "+x);}
function ok(v,msg="期望为真"){if(!v)throw new Error(msg);}
function allApi(c){run(c,`API_CFG={base:"https://agg.example/v1",key:"sk-one",ais:{}};
  ACCOUNT={ais:[{idx:0,known:true,loggedIn:true,onlineState:1}],
    groupMuse:{known:true,loggedIn:true,onlineState:1}};apiCfgSave();`);
  c.__roleAuto=p=>["老大·Muse","运营·小豆","技术·阿深","产品·小月",
    "设计·小彩","测试·小严","客服·小千"][p.ai]+"到";}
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

test("成员判定豆包API其余Claude扮演",()=>{const c=load();eq(run(c,`apiGroupMembers()`),[]);
  run(c,`API_CFG.ais.doubao={key:"k",model:"m"};API_CFG.ais.kimi={key:"k",model:"m"};`);
  eq(run(c,`apiGroupMembers()`),[1],"只有豆包API算接入,Kimi的API不再算");
  run(c,`ACCOUNT={ais:[{idx:0,known:true,loggedIn:true,onlineState:1}]};`);
  eq(run(c,`apiGroupMembers()`),[1],"只有主账号在线不算接入,六角色走第二账号");
  run(c,`ACCOUNT={ais:[],groupMuse:{known:true,loggedIn:true,onlineState:1}};`);
  eq(run(c,`apiGroupMembers()`),[0,1,2,3,4,5,6],"第二账号在线六角色全接入");});
test("职位命名老大带队",()=>{const c=load();
  eq(run(c,`AIS.map((_,i)=>apiGroupName(i))`),
    ["老大·Muse","运营·小豆","技术·阿深","产品·小月",
     "设计·小彩","测试·小严","客服·小千"]);
  eq(run(c,`apiGroupMentions("@老大 @产品经理 @技术·阿深 @客服")`),[0,3,2,6],
    "@职位/职位·名字都能认");
  eq(run(c,`apiGroupMentions("@小豆 @豆包 @运营")`),[1],
    "小豆改名后@小豆/@豆包/@运营都认且去重");
  eq(run(c,`apiGroupMentions("@DeepSeek @Kimi @OpenAI @深度求索")`),[],
    "旧品牌/公司名不再触发职位成员");
  eq(run(c,`parseHostDecision('{"speakers":["老大","产品","运营"]}',apiGroupMembers().length?[0,1,2,3,4,5,6]:[0,1,2,3,4,5,6])`),[0,3,1],
    "主持人JSON认职位名");});
test("每角色装skill技能包",()=>{const c=load();allApi(c);
  const skills=run(c,`AIS.map(a=>API_GROUP_SKILL[a.key])`);
  eq(skills.length,7);ok(skills.every(x=>x&&x.includes("·")),"七人各有技能包");
  const msgs=run(c,`AIS.map((_,i)=>apiGroupMemberMessages(i,"聊聊",[],{direct:true,context:""})[0].content)`);
  ok(msgs.every((m,i)=>m.includes("你的职位技能包："+skills[i])),"技能注入每人提示词");
  ok(msgs.every(m=>m.includes("工作流：")),"技能含工作流");
  ok(msgs[1].includes("中间传话"),"小豆技能含中间传话");});
test("群回复不占私聊终止状态",()=>{const c=load();allApi(c);
  run(c,`API_GROUP.active=true;API_GROUP.speaking=[0,2,3];`);
  eq(run(c,`foregroundSess()`),null,"群回复中私聊无会话");
  eq(run(c,`chatSessions.size`),0,"群回复不注册私聊会话");
  ok(html.includes('String(_gt).startsWith("agweb-"))return;'),
    "迟到群回调吞掉不落私聊");
  ok(html.includes("群聊回复中"),"终止钮只认私聊会话注释在");});
test("七成员职位头像",()=>{const c=load();
  const htmls=run(c,`AIS.map((_,i)=>apiGroupAvaHTML(i))`);
  eq(new Set(htmls).size,7,"七成员头像互不相同");
  ok(htmls[0].includes('data-role-ava="muse"')&&htmls[0].includes("muse-avatar.png"),
    "老大·Muse用静态图不串主账号poster");
  ok(htmls.slice(1).every(h=>h.includes("agAvaFace")&&h.includes("<svg")
    &&!h.includes("aiicons")&&!h.includes("<img")),
    "其余六人真换脸:职位渐变脸+线图标,不用各家品牌图标");
  ok(htmls[2].includes("--role-c:#4d6bfe")&&htmls[2].includes("<em>技</em>"),
    "技术专属色+职位角标");
  ok(htmls[0].includes("<em>老</em>")&&htmls[1].includes("<em>运</em>"),"老大/运营角标");
  ok(html.includes('im.hasAttribute("data-role-ava")'),"poster换图跳过角色头像");});
test("后台窗口是Muse旁聊不对接各家网页",()=>{
  const shell=fs.readFileSync(path.join(root,
    "src/modules/38-webui-shell.inc.m"),"utf8");
  const provider=fs.readFileSync(path.join(root,
    "src/dualchat/DAProvider.m"),"utf8");
  ok(shell.includes("static const int roleSlot[7] = { 13, 1, 8, 9, 10, 11, 12 }"),
    "group派活落Muse角色槽8..13,豆包槽1走API");
  ok(provider.includes('@"muse-role-%@"')&&provider.includes('@"https://muse.ai/"')
    &&provider.includes('@"bridge-claude"'),
    "角色窗provider恒muse.ai+bridge-claude,不对接各家网页后台");
  ok(shell.includes("wuiRoleSideChatArm474")&&shell.includes("角色旁聊开新对话")
    &&shell.includes("needSide474"),
    "角色窗首次使用先开各自旁聊,不落主聊天");});
test("旁聊地址存下复用不重建",()=>{
  const shell=fs.readFileSync(path.join(root,
    "src/modules/38-webui-shell.inc.m"),"utf8");
  const vcH=fs.readFileSync(path.join(root,
    "src/dualchat/DAChatViewController.h"),"utf8");
  const vcM=fs.readFileSync(path.join(root,
    "src/dualchat/DAChatViewController.m"),"utf8");
  ok(vcH.includes("hostCurrentURL474")&&vcM.includes("hostCurrentURL474")
    &&vcM.includes("[[_bridge webView] URL]"),
    "VC暴露当前网页地址供捕获旁聊URL");
  ok(shell.includes("ceRoleSideChatURL474_%s_%s")
    &&shell.includes('store474 && store474[0] ? "group" : "main"'),
    "旁聊地址按角色+账号store分开落盘");
  ok(shell.includes('"/thread/"')&&shell.includes("https://muse.ai")
    &&shell.includes("wuiRoleSidePath474"),
    "只认muse.ai真会话地址,首页主聊天不存");
  ok(shell.includes("lastCapture482")&&shell.includes("wuiRoleSideCaptureAll474();")
    &&shell.includes("角色旁聊地址已存"),
    "轮询捕获新旁聊地址并落盘");
  ok(shell.includes("角色旁聊切回已存地址复用")
    &&shell.includes("hostSwitchConversation:")
    &&shell.includes("落位轮询门控"),
    "下次切回已存旁聊复用并轮询落位,不重建");
  ok(shell.includes("角色旁聊已存地址失效清存开新")
    &&shell.includes("角色旁聊复用未落位重试"),
    "已存地址失效重试后清存开新条");});
test("老大不一直回复轮换选人",()=>{const c=load();allApi(c);
  const members=run(c,`apiGroupMembers()`);
  ok(!run(c,`apiGroupFallbackSpeakers("今天天气不错",${JSON.stringify(members)})`).includes(0),
    "无关键词不默认老大");
  ok(!run(c,`apiGroupFallbackSpeakers("怎么办啊",${JSON.stringify(members)})`).includes(0),
    "怎么办不叫老大");
  ok(run(c,`apiGroupFallbackSpeakers("这个事拍板决定一下",${JSON.stringify(members)})`).includes(0),
    "明确拍板才带老大");
  run(c,`API_GROUP.messages=Array.from({length:6},(_,k)=>({id:"m"+k,role:"ai",ai:2,text:"答",t:k,reactions:{},mine:[]}));`);
  ok(!run(c,`apiGroupFallbackSpeakers("代码报错了",${JSON.stringify(members)})`).includes(2)
    ||run(c,`apiGroupRecentSpeakerCount(2)`)===6,"最近发言多被轮换降权");
  ok(html.includes("不要每轮都选老大")&&html.includes("!plan.mentioned"),
    "主持人不每轮选老大,@直达不加收口");});
test("豆包当主持人",()=>{const c=load();allApi(c);
  eq(run(c,`[apiGroupMembers().length,apiGroupHostIdx()]`),[7,1]);
  eq(run(c,`apiGroupHostIdx()`),1,"主持人恒运营·小豆");});
test("@解析全角/顺序/去重/邮箱不误认",()=>{const c=load();
  eq(run(c,`apiGroupMentions("＠客服 @豆包 @客服 a@Kimi.com")`),[6,1]);
  eq(run(c,`apiGroupMentions("不要@所有人，也别@技术；代码 \`@产品\` 是举例")`),[],
    "否定/代码里的@不触发");
  eq(run(c,`apiGroupAllMention("不要@所有人")`),false);});
test("@所有人识别",()=>{const c=load();
  eq(run(c,`[apiGroupAllMention("@所有人 开会"),apiGroupAllMention("@豆包")]`),[true,false]);});
test("主持人JSON解析容忍代码块/名字/下标/未知/截断",()=>{const c=load();allApi(c);
  eq(run(c,`parseHostDecision('\`\`\`json {"relay":"转述","speakers":["产品","小豆","不存在","技术","客服"]}\`\`\`',apiGroupMembers())`),[3,1,2]);
  eq(run(c,`parseHostDecision('{"speakers":[0,1]}',[2,3,6])`),[2,3]);});
test("主持人提示词只选人不答题",()=>{const c=load();allApi(c);
  const m=run(c,`apiGroupHostMessages("聊代码",apiGroupMembers())`);
  ok(m[0].content.includes("中间传话人")&&m[0].content.includes("relay")
    &&m[1].content.includes("技术·阿深"));});
test("没@由主持人模型选人并同时回复",async()=>{const c=load();allApi(c);const seen=[];
  c.__roleAuto=()=>"Kimi先说";
  c.__fetch=jsonFetch(body=>{
    if(body.messages[0].content.includes("只输出 JSON"))return'{"relay":"用户想聊长文","speakers":["产品","运营"]}';
    return "豆包接上";},seen);
  await run(c,`apiGroupSend("聊聊长文")`);
  eq(run(c,`API_GROUP.messages.filter(m=>m.role==="ai").map(m=>[m.ai,m.text])`),
    [[3,"Kimi先说"],[1,"豆包接上"]]);
  eq(seen.length,2,"主持+豆包两次API,Kimi走角色窗口");});
test("同波并行互不见对方回复",async()=>{const c=load();allApi(c);const seen=[];
  c.__roleAuto=()=>"第一句观点";
  c.__fetch=jsonFetch(body=>{
    if(body.messages[0].content.includes("只输出 JSON"))return'{"relay":"用户想讨论","speakers":["产品","运营"]}';
    return "第二句";},seen);
  await run(c,`apiGroupSend("讨论")`);
  const kimi=c.__bridges.find(b=>b.action==="chatSend"&&b.ai===3);
  const doubao=seen.find(s=>s.body.model==="doubao-seed-1-6");
  ok(kimi&&kimi.group===1,"Kimi应走Claude角色窗口");
  ok(kimi.text.includes("产品·小月")&&kimi.text.includes("运营·小豆中间传话：用户想讨论"),"职位人设+小豆真传话");
  ok(!kimi.text.includes("用户刚说：讨论"),"传话后不重复原话");
  ok(!doubao.body.messages[1].content.includes("第一句观点"),
    "同波豆包不应看到 Kimi 的回复");
  ok(!kimi.text.includes("第二句"),"同波 Kimi 不应看到豆包的回复");});
test("@谁只发被@且不调用主持人",async()=>{const c=load();allApi(c);const seen=[];
  c.__fetch=jsonFetch(()=> "豆包答",seen);
  await run(c,`apiGroupSend("@豆包 在吗")`);
  eq([seen.length,seen[0].body.model], [1,"doubao-seed-1-6"]);});
test("@未接入成员明示且不顶替",async()=>{const c=load();
  run(c,`API_CFG.ais.doubao={key:"k",model:"m"};`);
  let fetched=0;c.__fetch=async()=>{fetched++;throw new Error("x");};
  await run(c,`apiGroupSend("@产品 在吗")`);
  eq(fetched,0);ok(run(c,`API_GROUP.messages.some(m=>m.text.includes("还没接入群聊"))`));});
test("@所有人全部同时回复",async()=>{const c=load();allApi(c);let n=0;
  c.__fetch=jsonFetch(()=> "答"+(++n));
  await run(c,`apiGroupSend("@所有人 报到")`);
  eq(run(c,`API_GROUP.messages.filter(m=>m.role==="ai").map(m=>m.ai)`),[0,1,2,3,4,5,6]);});
test("AI互@入下一波且整轮上限5",async()=>{const c=load();allApi(c);const seen=[];
  c.__fetch=jsonFetch(body=>{
    if(body.messages[0].content.includes("只输出 JSON"))return'{"relay":"用户想开聊","speakers":["运营"]}';
    if(body.model==="doubao-seed-1-6")return"@产品 @技术 @设计 @测试 @客服 @老大 都来";
    return body.model+"到";},seen);
  await run(c,`apiGroupSend("开聊")`);
  eq(run(c,`API_GROUP.messages.filter(m=>m.role==="ai").length`),5);});
test("主持人选出的成员同时发起不等先回者",async()=>{const c=load();allApi(c);
  c.__roleAuto=null;let releaseDoubao=null;
  c.__fetch=(url,opts)=>{
    const body=JSON.parse(opts.body);
    if(body.messages[0].content.includes("只输出 JSON"))
      return Promise.resolve(jsonResp('{"relay":"用户想聊长文","speakers":["产品","运营"]}'));
    return new Promise(res=>releaseDoubao=res);};
  const p=run(c,`apiGroupSend("聊聊长文")`);
  await until(()=>releaseDoubao&&c.__bridges.some(b=>b.action==="chatSend"&&b.ai===3));
  eq(run(c,`API_GROUP.speaking`),[3,1],"角色窗口与豆包API应同时发起");
  releaseDoubao(sse("豆包先回完"));
  await until(()=>run(c,`API_GROUP.messages.some(m=>m.ai===1&&m.text==="豆包先回完")`));
  eq(run(c,`API_GROUP.messages.find(m=>m.ai===3).text`),"…");
  eq(run(c,`API_GROUP.speaking`),[3]);
  const send=c.__bridges.find(b=>b.action==="chatSend"&&b.ai===3);
  run(c,`apiGroupHandleWebTurn({ai:3,turnId:${JSON.stringify(send.turnId)},state:"done",text:"Kimi后回完"})`);
  await p;
  eq(run(c,`API_GROUP.messages.filter(m=>m.role==="ai").map(m=>[m.ai,m.text])`),
    [[3,"Kimi后回完"],[1,"豆包先回完"]]);
  eq(run(c,`[API_GROUP.active,API_GROUP.speaking.length]`),[false,0]);});test("@所有人有限并行最多3条旁聊",async()=>{const c=load();allApi(c);
  c.__roleAuto=null;let releaseDoubao=null;
  c.__fetch=()=>new Promise(res=>releaseDoubao=res);
  const p=run(c,`apiGroupSend("@所有人 报到")`);
  await until(()=>releaseDoubao&&c.__bridges.filter(b=>b.action==="chatSend").length===3);
  eq(c.__bridges.filter(b=>b.action==="chatSend").map(b=>b.ai),[0,2,3],
    "同账号最多3条旁聊同时生成,其余排队");
  for(const ai of [0,2,3]){
    const b=c.__bridges.find(x=>x.action==="chatSend"&&x.ai===ai);
    run(c,`apiGroupHandleWebTurn({ai:${ai},turnId:${JSON.stringify(b.turnId)},state:"done",text:"到"})`);}
  await until(()=>c.__bridges.filter(b=>b.action==="chatSend").length===6);
  for(const b of c.__bridges.filter(b=>b.action==="chatSend"&&![0,2,3].includes(b.ai)))
    run(c,`apiGroupHandleWebTurn({ai:${b.ai},turnId:${JSON.stringify(b.turnId)},state:"done",text:"到"})`);
  releaseDoubao(jsonResp("豆包到"));
  await p;
  eq(run(c,`API_GROUP.messages.filter(m=>m.role==="ai").map(m=>m.ai)`),[0,1,2,3,4,5,6]);});
test("AI互@下一波并行且看到上一波原话",async()=>{const c=load();allApi(c);
  c.__roleAuto=null;
  c.__fetch=jsonFetch(body=>body.messages[0].content.includes("只输出 JSON")
    ?'{"relay":"用户想开聊","speakers":["运营"]}':"@产品 @技术 你们看");
  const p=run(c,`apiGroupSend("开聊")`);
  await until(()=>c.__bridges.filter(b=>b.action==="chatSend").length===2);
  const sends=c.__bridges.filter(b=>b.action==="chatSend");
  eq(sends.map(b=>b.ai),[3,2],"被互@两人角色窗口同时发起");
  for(const b of sends)
    ok(b.text.includes("运营·小豆：@产品 @技术 你们看"),
      "应看到上一波小豆原话(职位命名)");
  for(const b of [...sends].reverse())
    run(c,`apiGroupHandleWebTurn({ai:${b.ai},turnId:${JSON.stringify(b.turnId)},state:"done",text:"到"})`);
  await p;
  eq(run(c,`API_GROUP.messages.filter(m=>m.role==="ai").map(m=>m.ai)`),[1,3,2]);});test("并行一人失败不影响其他人",async()=>{const c=load();allApi(c);
  c.__roleAuto=null;let releaseDoubao=null;
  c.__fetch=()=>new Promise(res=>releaseDoubao=res);
  const p=run(c,`apiGroupSend("@产品 @小豆 一起说")`);
  await until(()=>releaseDoubao&&c.__bridges.some(b=>b.action==="chatSend"));
  const send=c.__bridges.find(b=>b.action==="chatSend");
  run(c,`apiGroupHandleWebTurn({ai:3,turnId:${JSON.stringify(send.turnId)},state:"error",reason:"x"})`);
  await until(()=>run(c,`API_GROUP.speaking.length===1`));
  eq(run(c,`API_GROUP.speaking`),[1],"Kimi角色失败后豆包应仍在回复");
  releaseDoubao(sse("豆包照常"));
  await p;
  eq(run(c,`API_GROUP.messages.filter(m=>m.role==="ai").map(m=>[m.ai,m.error])`),
    [[3,true],[1,false]]);});test("停止取消全部并行回复",async()=>{const c=load();allApi(c);
  c.__roleAuto=null;let aborted=0;
  c.__fetch=(url,opts)=>new Promise((resolve,reject)=>{
    opts.signal.addEventListener("abort",()=>{aborted++;
      const e=new Error("aborted");e.name="AbortError";reject(e);});});
  const p=run(c,`apiGroupSend("@产品 @小豆 一起说")`);
  await until(()=>c.__bridges.some(b=>b.action==="chatSend"));
  run(c,`apiGroupInterrupt(true)`);await p;
  eq(aborted,1,"豆包API应被取消");
  eq(c.__bridges.filter(b=>b.action==="chatStop"&&b.ai===3&&b.group===1).length,1,
    "Kimi角色窗口应收到停止");
  eq(run(c,`[API_GROUP.active,API_GROUP.speaking.length,
    API_GROUP.messages.filter(m=>m.role==="ai").length,
    API_GROUP.messages.some(m=>m.text.includes("已停止"))]`),
    [false,0,0,true]);});test("插话取消全部并行回复且新消息优先",async()=>{const c=load();allApi(c);
  c.__roleAuto=null;let aborted=0,calls=0;
  c.__fetch=(url,opts)=>new Promise((resolve,reject)=>{
    calls++;
    if(calls>1){resolve(sse("新回复"));return;}
    opts.signal.addEventListener("abort",()=>{aborted++;
      const e=new Error("aborted");e.name="AbortError";reject(e);});});
  const p1=run(c,`apiGroupSend("@产品 @小豆 第一条")`);
  await until(()=>c.__bridges.some(b=>b.action==="chatSend"));
  const p2=run(c,`apiGroupSend("@豆包 第二条")`);
  await Promise.all([p1,p2]);
  eq(aborted,1);
  eq(c.__bridges.filter(b=>b.action==="chatStop"&&b.ai===3).length,1);
  ok(run(c,`API_GROUP.messages.some(m=>m.text==="新回复")`));
  eq(run(c,`[API_GROUP.active,API_GROUP.messages.some(m=>m.text==="…")]`),[false,false]);});test("切到群聊自动滚到底部",async()=>{const c=load();allApi(c);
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
    if(body.messages[0].content.includes("只输出 JSON"))return{__status:500,__msg:"host down"};
    return"兜底答";});
  await run(c,`apiGroupSend("代码编程算法")`);
  ok(run(c,`API_GROUP.messages.some(m=>m.text.includes("选人失败"))`));
  ok(run(c,`API_GROUP.messages.some(m=>m.role==="ai")`));});
test("豆包API失败明示且角色继续",async()=>{const c=load();allApi(c);
  c.__fetch=jsonFetch(body=>body.messages[0].content.includes("只输出 JSON")
    ?'{"relay":"用户想讨论","speakers":["产品","运营"]}':{__status:401,__msg:"bad key"});
  await run(c,`apiGroupSend("讨论")`);
  eq(run(c,`API_GROUP.messages.filter(m=>m.role==="ai").map(m=>[m.ai,m.error])`),
    [[3,false],[1,true]],"讨论类不带老大收口,老大不一直回复");
  eq(run(c,`__bridges.filter(p=>p.action==="chatSend").length`),1);});test("流式正文上屏且思考字段不显示",async()=>{const c=load();allApi(c);
  c.__fetch=async(url,opts)=>{
    const body=JSON.parse(opts.body);
    if(body.messages[0].content.includes("只输出 JSON"))
      return jsonFetch(()=> '{"relay":"用户问好","speakers":["运营"]}')(url,opts);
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
    if(body.messages[0].content.includes("只输出 JSON")){
      resolve({ok:true,status:200,headers:{get:()=> "application/json"},
        json:async()=>({choices:[{message:{content:'{"relay":"转述","speakers":["运营"]}'}}]})});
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
    if(body.messages[0].content.includes("只输出 JSON")){
      resolve({ok:true,status:200,headers:{get:()=> "application/json"},
        json:async()=>({choices:[{message:{content:'{"relay":"转述","speakers":["运营"]}'}}]})});return;}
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
  run(c,`apiGroupAddMsg("user","新问题");apiGroupSave(true);`);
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
test("/总结由老大真总结且不新增本轮小结",async()=>{const c=load();allApi(c);
  run(c,`apiGroupAddMsg("user","周六爬山");`);
  eq(run(c,`apiGroupAddMsg("sys","本轮小结：新生成")`),null);
  await run(c,`apiGroupSend("/总结")`);
  ok(run(c,`API_GROUP.messages.some(m=>m.role==="ai"&&m.ai===0
    &&m.text.includes("老大·Muse"))`),"/总结应由老大旁聊回复");
  ok(run(c,`!API_GROUP.messages.some(m=>m.text.includes("本轮小结"))`));
  ok(!html.includes("apiGroupUpdateSummary")&&!html.includes("群记忆摘要"),
    "伪摘要已删除");});
test("清空记录并重置旁聊",()=>{const c=load();
  run(c,`API_GROUP.announcement="群主点歌";apiGroupAddMsg("user","x");apiGroupClear();`);
  eq(run(c,`[API_GROUP.messages.length,API_GROUP.announcement]`),[0,""],
    "清空同时清旧公告,不再续话题");
  eq(c.__bridges.filter(b=>b.action==="groupResetRoles").length,1);});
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
test("不伪造AI表情反应",async()=>{const c=load();allApi(c);
  c.__fetch=jsonFetch(body=>body.messages[0].content.includes("只输出 JSON")
    ?'{"relay":"讲笑话","speakers":["运营"]}':"哈哈太好笑了");
  await run(c,`apiGroupSend("讲笑话")`);
  eq(run(c,`Object.keys(API_GROUP.messages.find(m=>m.role==="ai").reactions).length`),0);});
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
test("Muse角色窗口加入群聊",async()=>{const c=load();
  run(c,`ACCOUNT={ais:[],groupMuse:{known:true,loggedIn:true,onlineState:1}};`);
  eq(run(c,`apiGroupMembers()`),[0,2,3,4,5,6],"无豆包API时六角色在");
  eq(run(c,`apiGroupHostIdx()`),-1,"无豆包API时无主持人");
  const p=run(c,`apiGroupSend("@老大 在吗")`);
  await until(()=>c.__bridges.some(b=>b.action==="chatSend"));
  const send=c.__bridges.find(b=>b.action==="chatSend");
  eq([send.ai,send.group],[0,1],"Muse走角色窗口不占私聊");
  ok(send.text.includes("老大·Muse")&&send.text.includes("你是这个群的老大"));
  run(c,`apiGroupHandleWebTurn({ai:0,turnId:${JSON.stringify(send.turnId)},state:"done",text:"在呢，大家好"})`);
  await p;
  eq(run(c,`API_GROUP.messages.filter(m=>m.role==="ai").map(m=>[m.ai,m.text])`),
    [[0,"在呢，大家好"]]);});test("六角色各走独立窗口派活",async()=>{const c=load();allApi(c);
  c.__roleAuto=null;c.__fetch=jsonFetch(()=>"豆包到");
  const p=run(c,`apiGroupSend("@所有人 报到")`);
  await until(()=>c.__bridges.filter(b=>b.action==="chatSend").length===3);
  for(const b of [...c.__bridges.filter(b=>b.action==="chatSend")])
    run(c,`apiGroupHandleWebTurn({ai:${b.ai},turnId:${JSON.stringify(b.turnId)},state:"done",text:"到"})`);
  await until(()=>c.__bridges.filter(b=>b.action==="chatSend").length===6);
  const sends=c.__bridges.filter(b=>b.action==="chatSend");
  eq(sends.map(b=>[b.ai,b.group]),[[0,1],[2,1],[3,1],[4,1],[5,1],[6,1]]);
  eq(new Set(sends.map(b=>b.turnId)).size,6,"每角色独立turn");
  for(const b of sends.slice(3))
    run(c,`apiGroupHandleWebTurn({ai:${b.ai},turnId:${JSON.stringify(b.turnId)},state:"done",text:"到"})`);
  await p;});
test("其他家API配置不影响角色扮演",async()=>{const c=load();
  run(c,`ACCOUNT={ais:[],groupMuse:{known:true,loggedIn:true,onlineState:1}};
    API_CFG.ais.muse={key:"k",model:"m"};API_CFG.ais.deepseek={key:"k",model:"m"};`);
  let fetched=0;c.__fetch=async()=>{fetched++;throw new Error("x");};
  c.__roleAuto=()=>"角色答";
  await run(c,`apiGroupSend("@技术 在吗")`);
  eq(fetched,0,"DeepSeek不走自己API");
  eq(c.__bridges.filter(b=>b.action==="chatSend").map(b=>b.ai),[2]);
  eq(run(c,`API_GROUP.messages.find(m=>m.role==="ai").text`),"角色答");});test("角色与豆包同波并行",async()=>{const c=load();allApi(c);
  c.__fetch=jsonFetch(()=>"豆包答");
  await run(c,`apiGroupSend("@所有人 报到")`);
  eq(run(c,`API_GROUP.messages.filter(m=>m.role==="ai").map(m=>m.ai)`),
    [0,1,2,3,4,5,6]);});test("旧群引擎代码已删除",()=>{
  for(const bad of ["lorecraft","decideSpeakers","groupPickSpeakers","setGroupMode",
    "groupSend(","GROUP_MEM","groupAiOnline","ids-group-plugins"])
    ok(!html.includes(bad),bad+" 应已删除");});
test("入口打开独立群聊房",()=>{
  ok(html.includes('id="apiGroupRow"')&&html.includes("openApiGroup()"));
  ok(html.includes("群聊 · 小豆传话主持 · 老大旁聊拍板"));});

test("上下文去重不含当前句占位错误系统",()=>{const c=load();
  run(c,`API_GROUP.messages=[
    {id:"1",role:"user",ai:-1,text:"旧问题",t:1,reactions:{},mine:[]},
    {id:"2",role:"ai",ai:2,text:"…",t:2,reactions:{},mine:[],pending:true},
    {id:"3",role:"ai",ai:3,text:"失败",t:3,reactions:{},mine:[],error:true},
    {id:"4",role:"sys",ai:-1,text:"系统",t:4,reactions:{},mine:[]}];`);
  eq(run(c,`apiGroupRecentText(8)`),"用户：旧问题");
  run(c,`API_GROUP.messages.push(
    {id:"5",role:"ai",ai:2,text:"群主点歌吧",t:5,reactions:{},mine:[]},
    {id:"6",role:"ai",ai:3,text:"群主点歌吧",t:6,reactions:{},mine:[]},
    {id:"7",role:"ai",ai:4,text:"群主点歌吧",t:7,reactions:{},mine:[]});`);
  eq(run(c,`apiGroupRecentText(8).match(/群主点歌吧/g).length`),1,
    "复读旧话题只注入一次");});
test("占位气泡重启不永久…",()=>{const c=load({"ids-api-group-v2":
  JSON.stringify({messages:[{id:"p",role:"ai",ai:2,text:"…",t:1,pending:true}]})});
  eq(run(c,`API_GROUP.messages[0].text`),"（上次回复被中断）");});
test("群回复不给旧品牌记在线证据",()=>{
  ok(!html.includes("CHAT_EVIDENCE[idx]=Date.now()")
    &&!html.includes("CHAT_EVIDENCE[entry.idx]"));});
test("原生第二账号隔离懒建重置落位真校验",()=>{
  const shell=fs.readFileSync(path.join(root,"src/modules/38-webui-shell.inc.m"),"utf8");
  const core=fs.readFileSync(path.join(root,"src/modules/36b-chat-core.inc.m"),"utf8");
  ok(core.includes("int useGroup = 1;"),"角色窗固定第二账号store与主私聊隔离");
  ok(shell.includes("wuiRoleSideLanded481")&&shell.includes("hostNewSideChatVerifiedAt484"),
    "落位认旁聊专用verified+消息归零,不拿首页URL猜");
  ok(!shell.includes("(!hasCurSend474 || !preSend474"),
    "480恒真校验式已删");
  ok(html.includes("ACCOUNT.groupMuse")&&html.includes("Muse 第二账号"),
    "网页认第二账号且账号页有入口");
  ok(shell.includes("六个角色窗仍懒建"),"进群不预建六窗");
  ok(shell.includes("wuiGroupResetRoles474")&&shell.includes("groupResetRoles"));
  ok(shell.includes("角色旁聊落位失败不派活"),"落位失败不派活");
  ok(shell.includes("只认已存地址本身"),"不收养普通对话");});
test("群聊卡顿节流与原生隔离",()=>{
  ok(html.includes("apiGroupPaintTimers")&&html.includes("md.textContent=m.text"),
    "流式节流纯文本,定稿才Markdown");
  ok(html.includes("apiGroupSaveTimer")&&html.includes("slice(-120)"),
    "存盘合并+DOM只渲最近120");
  const shell=fs.readFileSync(path.join(root,"src/modules/38-webui-shell.inc.m"),"utf8");
  const vc=fs.readFileSync(path.join(root,"src/dualchat/DAChatViewController.m"),"utf8");
  ok(shell.includes("群里不预热私聊")&&shell.includes("lastCapture482"),
    "群里停私聊预热+地址捕获节流");
  ok(shell.includes("落位后重抓基线")&&shell.includes("不留轮询认旧回复"),
    "旧回复不冒充本轮");
  ok(vc.includes("_idleTicks482")&&!vc.includes("static int idleTicks435"),
    "轮询空闲计数按窗口实例");});
test("假定稿门控未真发不认回复",()=>{
  const shell=fs.readFileSync(path.join(root,"src/modules/38-webui-shell.inc.m"),"utf8");
  const bridge=fs.readFileSync(path.join(root,"src/dualchat/bridge-claude.js"),"utf8");
  ok(shell.includes("g_wuiChatHold483")&&shell.includes("if (g_wuiChatHold483[idx]) continue;"),
    "门控中轮询跳过,不认旧回复定稿");
  ok(shell.includes("真发前才开认领")&&shell.includes("门控中停止未派活"),
    "落位真发才开认领,门控中停止取消派活");
  ok(shell.includes("门控作废,绝不迟到派活"),"被取代的门控不迟到派活");
  ok(bridge.includes("https://muse.ai/thread/new")&&
     bridge.includes("newSideChat-verified484"),
    "旁聊直达/thread/new并专用verified,不导航首页恢复主聊天");
  ok(html.includes("读体中断自动重试一次")&&html.includes("SSE data:"),
    "小豆200读体中断重试+SSE兜底解析");});

test("build484旁聊直达验空重试不串主聊天",()=>{
  const shell=fs.readFileSync(path.join(root,"src/modules/38-webui-shell.inc.m"),"utf8");
  const bridge=fs.readFileSync(path.join(root,"src/dualchat/bridge-claude.js"),"utf8");
  const vc=fs.readFileSync(path.join(root,"src/dualchat/DAChatViewController.m"),"utf8");
  const webBridge=fs.readFileSync(path.join(root,"src/dualchat/DAWebBridge.m"),"utf8");
  ok(bridge.includes("location.href = 'https://muse.ai/thread/new'"),
    "新旁聊直达/thread/new");
  ok(bridge.includes("返回主聊天")&&bridge.includes("Back to main chat")&&
     bridge.includes("logEmpty")&&bridge.includes("compOk"),
    "落位验路由+返回钮+输入框+空消息");
  ok(bridge.includes("location.pathname !== '/thread/new'")&&
     bridge.includes("禁 innerText 兜底把空页刮成助手回复"),
    "空旁聊欢迎语不刮成旧回复");
  ok(bridge.includes("daSideDrawerFallback484")&&
     bridge.includes("打开聊天和旁聊"),
    "直达失败有抽屉新旁聊兜底");
  ok(shell.includes("wuiRoleSideNew484")&&
     shell.includes("tries481 == 2 || tries481 == 6")&&
     shell.includes("tries481 >= 36"),
    "懒建首命令丢失1/3/6/10s重试,18s超时");
  ok(shell.includes('!strcmp(raw484, "/thread/new")')&&
     shell.includes("hostNewSideChatVerifiedAt484"),
    "原生只认/thread路由+专用verified");
  ok(!shell.includes('else if (ceSafeSel(vc474, "hostNewConversation"))'),
    "角色门控不再退回普通新对话导航首页");
  ok(vc.includes("hostNewSideChat484")&&webBridge.includes("newSideChat484"),
    "VC/桥专用旁聊命令贯通");
  ok(shell.includes("不收养角色窗偶然漂到的陌生旁聊"),
    "地址捕获不收养陌生旁聊");});
test("build484小豆API钥匙串持久化迁移恢复",()=>{
  const shell=fs.readFileSync(path.join(root,"src/modules/38-webui-shell.inc.m"),"utf8");
  const swift=fs.readFileSync(path.join(root,"cloud/IDAvatarBridge.swift"),"utf8");
  ok(swift.includes("com.bsngss.JW1.xiaodou-api")&&
     swift.includes("SecItemUpdate")&&swift.includes("SecItemAdd")&&
     swift.includes("kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly"),
    "小豆配置真存Keychain");
  ok(shell.includes("apiConfigGet484")&&shell.includes("apiConfigSet484")&&
     shell.includes("apiConfigClear484")&&
     shell.includes("__onNativeApiConfig484"),
    "原生Keychain桥贯通");
  const c=load({"ids27apicfg":JSON.stringify(
    {ais:{doubao:{base:"https://ark.example/v3",key:"sk-old",model:"m1"}}})});
  ok(c.__bridges.some(b=>b.action==="apiConfigGet484"),
    "启动主动从钥匙串恢复");
  run(c,`window.__onNativeApiConfig484({op:"get",
    result:{ok:true,found:false,config:null}})`);
  const mig=c.__bridges.filter(b=>b.action==="apiConfigSet484").pop();
  ok(mig&&JSON.parse(mig.configJson).ais.doubao.key==="sk-old",
    "旧localStorage配置自动迁移钥匙串");
  const c2=load();
  run(c2,`window.__onNativeApiConfig484({op:"get",result:{ok:true,
    found:true,config:{ais:{doubao:{base:"https://ark.example/v3",
    key:"sk-saved",model:"m2"}}}}})`);
  eq(run(c2,`apiCfgFor(1).key`),"sk-saved","重装后钥匙串回填小豆");
  eq(run(c2,`apiCfgFor(1).model`),"m2","模型名一并恢复不用重填");
  run(c2,`API_CFG={base:"",key:"",ais:{}};apiCfgSave();`);
  ok(c2.__bridges.some(b=>b.action==="apiConfigClear484"),
    "清除配置同步清钥匙串");
  ok(html.includes("重装不用重填")&&!html.includes("密钥只存\n   本机 localStorage"),
    "界面明示钥匙串持久化");});
for(const [name,fn] of tests){
  try{await fn();pass++;}catch(e){fail++;console.log("FAIL "+name+" :: "+(e.stack||e));}
}
console.log(`\n${pass} passed, ${fail} failed`);
process.exit(fail?1:0);
