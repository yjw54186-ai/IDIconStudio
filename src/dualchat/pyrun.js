/* build348 Python本地子集解释(转JS执行,输出捕获) */
/* build351 input交互:编译成generator,input() yield提示词,
   宿主页面输入框提交后resume继续执行,输出逐行回调完整显示。
   旧版__input走window.prompt,WKWebView无UIDelegate恒空/无弹窗,
   带input代码要么空输入跑完要么无输出。 */
function __pyCompile351(src){
 var __steps348=0; function __tick348(){ if(++__steps348>2000000) throw new Error('运行步数超上限,已停止(疑似死循环)'); }
 var out=[]; var __onOut351=null;
 function ps(v){ if(v===null||v===undefined)return 'None'; if(v===true)return 'True'; if(v===false)return 'False';
  if(Array.isArray(v))return '['+v.map(function(x){return typeof x==='string'?"'"+x+"'":ps(x);}).join(', ')+']';
  if(typeof v==='object')return '{'+Object.keys(v).map(function(k){return "'"+k+"': "+(typeof v[k]==='string'?"'"+v[k]+"'":ps(v[k]));}).join(', ')+'}';
  return String(v); }
 function __print(){ var line=Array.prototype.map.call(arguments,ps).join(' '); out.push(line); if(__onOut351)__onOut351(line); }
 function __range(a,b,c){ var r=[]; if(b===undefined){b=a;a=0;} c=c||1; if(c>0){for(var i=a;i<b;i+=c)r.push(i);}else{for(var i=a;i>b;i+=c)r.push(i);} return r; }
 function __len(x){ return x==null?0:(x.length!==undefined?x.length:Object.keys(x).length); }
 function __str(x){ return x===undefined?'':ps(x); }
 function __int(x){ return typeof x==='string'?parseInt(x,10):Math.trunc(x); }
 function __float(x){ return parseFloat(x); }
 function __list(x){ return x?Array.from(x):[]; }
 function __iter(x){ if(typeof x==='string')return x.split(''); if(x&&typeof x==='object'&&!Array.isArray(x))return Object.keys(x); return x||[]; }
 function __in(a,b){ if(typeof b==='string')return b.indexOf(a)>=0; if(Array.isArray(b))return b.indexOf(a)>=0; return b&&a in b; }
 function __slice(x,a,b,c){ if(x==null)return x; var n=x.length; a=(a===undefined||a===null||a==='')?0:(a<0?n+a:a); b=(b===undefined||b===null||b==='')?n:(b<0?n+b:b); c=c||1; var r=[]; if(c>0){for(var i=a;i<b&&i<n;i+=c)r.push(x[i]);}else{for(var i=a;i>b&&i>=0;i+=c)r.push(x[i]);} return typeof x==='string'?r.join(''):r; }
 function __sum(x){ return __iter(x).reduce(function(s,v){return s+v;},0); }
 function __sorted(x){ return __iter(x).slice().sort(function(a,b){return a<b?-1:a>b?1:0;}); }
 function __enumerate(x){ return __iter(x).map(function(v,i){return [i,v];}); }
 function __zip(){ var a=Array.prototype.map.call(arguments,__iter),n=Math.min.apply(null,a.map(function(x){return x.length;})); var r=[]; for(var i=0;i<n;i++)r.push(a.map(function(x){return x[i];})); return r; }
 function __fdiv(a,b){ return Math.floor(a/b); } function __mod(a,b){ return ((a%b)+b)%b; }
 function* __input(p){ var v=yield (p==null?'':String(p)); return v==null?'':String(v); }
 var math=Math; math.pi=Math.PI; math.e=Math.E;
 var random={randint:function(a,b){return a+Math.floor(Math.random()*(b-a+1));},
  random:function(){return Math.random();},
  choice:function(x){return x[Math.floor(Math.random()*x.length)];},
  shuffle:function(x){for(var i=x.length-1;i>0;i--){var j=Math.floor(Math.random()*(i+1));var t=x[i];x[i]=x[j];x[j]=t;}return x;},
  uniform:function(a,b){return a+Math.random()*(b-a);},seed:function(){}};
 function* __sleep351(sec){ yield {__sleep351:Math.max(0,Number(sec)||0)}; }
 var time={sleep:null,time:function(){return Date.now()/1000;}};
 var json={dumps:function(x){return JSON.stringify(x);},loads:function(x){return JSON.parse(x);}};
 var __genFuncs351={};
 (function(){ var ls=src.replace(/\r\n?/g,'\n').split('\n');
  for(var i=0;i<ls.length;i++){ var mm=ls[i].match(/^(\s*)def\s+(\w+)\s*\(/); if(!mm)continue;
   var ind=mm[1].length;
   for(var j=i+1;j<ls.length;j++){ if(!ls[j].trim())continue;
     var ind2=ls[j].length-ls[j].replace(/^ +/,'').length;
     if(ind2<=ind)break;
     if(/\binput\s*\(/.test(ls[j])){ __genFuncs351[mm[2]]=1; break; } } } })();
 function __yieldify351(e){
  /* input(/含input的def调用 -> (yield* fn(...)),按括号配平补右括 */
  var names=['input','__sleep351'].concat(Object.keys(__genFuncs351));
  for(var ni=0;ni<names.length;ni++){ var nm=names[ni], re=new RegExp('\\b'+nm+'\\s*\\(','g'), m;
   var guard=0;
   while((m=re.exec(e))&&guard++<50){
    if(e.slice(Math.max(0,m.index-7),m.index).indexOf('yield*')>=0)continue;
    var open=m.index+m[0].length-1, depth=0, q=null, end=-1;
    for(var i=open;i<e.length;i++){ var ch=e[i];
     if(q){ if(ch==='\\')i++; else if(ch===q)q=null; continue; }
     if(ch==='"'||ch==="'"){q=ch;continue;}
     if(ch==='(')depth++; else if(ch===')'){depth--; if(!depth){end=i;break;}} }
    if(end<0)break;
    var fn=(nm==='input'?'__input':nm);
    e=e.slice(0,m.index)+'(yield* '+fn+e.slice(open,end+1)+')'+e.slice(end+1);
    re.lastIndex=m.index+10;
   } }
  return e;
 }

 var lines=src.replace(/\r\n?/g,'\n').split('\n'), js=[], stack=[0];
 function expr(e){
  e=e.trim();
  // f-string
  e=e.replace(/f"([^"]*)"|f'([^']*)'/g,function(m,a,b){ var s=(a!==undefined?a:b); s=s.replace(/\{([^}]+)\}/g,function(mm,x){ return '"+__str('+expr(x)+')+"'; }); return '"'+s+'"'; });
  e=e.replace(/\bTrue\b/g,'true').replace(/\bFalse\b/g,'false').replace(/\bNone\b/g,'null');
  e=e.replace(/\band\b/g,'&&').replace(/\bor\b/g,'||').replace(/\bnot\s+/g,'!');
  e=e.replace(/\.append\(/g,'.push(').replace(/\.strip\(\)/g,'.trim()').replace(/\.upper\(\)/g,'.toUpperCase()').replace(/\.lower\(\)/g,'.toLowerCase()');
  e=e.replace(/\blen\(/g,'__len(').replace(/\bstr\(/g,'__str(').replace(/\bint\(/g,'__int(').replace(/\bfloat\(/g,'__float(')
     .replace(/\blist\(/g,'__list(').replace(/\brange\(/g,'__range(').replace(/\bsum\(/g,'__sum(').replace(/\bsorted\(/g,'__sorted(')
     .replace(/\benumerate\(/g,'__enumerate(').replace(/\bzip\(/g,'__zip(')
     .replace(/\bprint\(/g,'__print(');
  // slice a[x:y] simple
  e=e.replace(/([A-Za-z_$][\w$]*)\[([^:\]]*):([^\]]*)\]/g,function(m,v,a,b){ return '__slice('+v+','+(a.trim()?expr(a):'null')+','+(b.trim()?expr(b):'null')+')'; });
  // x in y (simple, not in for header handled before)
  e=e.replace(/^(.+?)\s+in\s+(.+)$/,function(m,a,b){ if(/[<>=!]=|&&|\|\|/.test(a))return m; return '__in('+a+','+b+')'; });
  e=e.replace(/(^|[\s=(:,+\-*\/<>&|!])(-?\d+(?:\.\d+)?|[A-Za-z_$][\w$]*)\s*\/\/\s*(-?\d+(?:\.\d+)?|[A-Za-z_$][\w$]*)/g,'$1__fdiv($2,$3)'); e=e.replace(/(^|[\s=(:,+\-*\/<>&|!])(-?\d+(?:\.\d+)?|[A-Za-z_$][\w$]*)\s*%\s*(-?\d+(?:\.\d+)?|[A-Za-z_$][\w$]*)/g,'$1__mod($2,$3)');
  e=e.replace(/\btime\.sleep\s*\(/g,'__sleep351(').replace(/\bsleep\s*\(/g,'__sleep351(');
  return __yieldify351(e);
 }
 for(var li=0;li<lines.length;li++){
  var raw=lines[li].replace(/\t/g,'    ');
  if(!raw.trim()||raw.trim().charAt(0)==='#')continue;
  var indent=raw.length-raw.replace(/^ +/,'').length;
  var line=raw.trim().replace(/\s+#.*$/,'');
  if(!/^(elif\b|else\s*:)/.test(line)) while(stack.length>1&&indent<stack[stack.length-1]){ stack.pop(); js.push('}'); } /* build351 elif/else不先闭块 */
  var m;
  if(m=line.match(/^import\s+math\b/)){ js.push('var math=Math;math.pi=Math.PI;'); continue; }
  if(m=line.match(/^from\s+math\s+import\s+(.+)$/)){ m[1].split(',').forEach(function(n){ n=n.trim(); js.push('var '+n+'=Math.'+n+';'); }); continue; }
  if(m=line.match(/^import\s+(random|time|json)(\s*,\s*(random|time|json))*\b/)){ continue; } /* build351 猜数字random/time真跑 */
  if(m=line.match(/^from\s+(random|time)\s+import\s+(.+)$/)){ m[2].split(',').forEach(function(n){ n=n.trim().split(/\s+as\s+/); var src351=n[0],dst351=n[1]||n[0];
    if(src351==='sleep') js.push('var '+dst351+'=__sleep351;');
    else js.push('var '+dst351+'=random.'+src351+';'); }); continue; }
  if(/^import\s+/.test(line)||/^from\s+\w+\s+import\s+/.test(line)){ throw new Error('本地运行不支持该 import: '+line); }
  if(m=line.match(/^def\s+(\w+)\s*\(([^)]*)\)\s*:$/)){ js.push('function'+(__genFuncs351[m[1]]?'*':'')+' '+m[1]+'('+m[2].replace(/=[^,)]+/g,'')+'){'); stack.push(indent+1); continue; }
  if(m=line.match(/^for\s+([\w,\s]+)\s+in\s+(.+):$/)){
    var vars=m[1].split(',').map(function(s){return s.trim();});
    if(vars.length>1) js.push('for(var __t of __iter('+expr(m[2])+')){ __tick348(); var '+vars.map(function(v,i){return v+'=__t['+i+']';}).join(',')+';');
    else js.push('for(var '+vars[0]+' of __iter('+expr(m[2])+')){ __tick348();');
    stack.push(indent+1); continue; }
  if(m=line.match(/^while\s+(.+):$/)){ js.push('while('+expr(m[1])+'){ __tick348();'); stack.push(indent+1); continue; }
  if(m=line.match(/^if\s+(.+):$/)){ js.push('if('+expr(m[1])+'){'); stack.push(indent+1); continue; }
  if(m=line.match(/^elif\s+(.+):$/)){ js.push('}else if('+expr(m[1])+'){'); continue; }
  if(/^else\s*:$/.test(line)){ js.push('}else{'); continue; }
  if(line==='pass')continue;
  if(/^(break|continue)$/.test(line)){ js.push(line+';'); continue; }
  if(m=line.match(/^return\b\s*(.*)$/)){ js.push('return '+(m[1]?expr(m[1]):'')+';'); continue; }
  // tuple unpack a,b = expr
  if(m=line.match(/^([\w]+(?:\s*,\s*[\w]+)+)\s*=\s*(.+)$/)){ var vs=m[1].split(',').map(function(s){return s.trim();}); js.push('var __u='+expr(m[2])+';'+vs.map(function(v,i){return 'var '+v+'=__u['+i+'];';}).join('')); continue; }
  js.push(expr(line)+';');
 }
 while(stack.length>1){ stack.pop(); js.push('}'); }
 var code=js.join('\n');
 var __main351=eval('(function*(){\n'+code+'\n})');
 return { out:out,
  setOnOut:function(f){ __onOut351=f; },
  start:function(){ return __main351(); } };
}
function __pyRun348(src, inputs){
 var c=__pyCompile351(src), g=c.start(), q=(inputs||[]).slice(), r=g.next();
 while(!r.done){ r=(r.value&&typeof r.value==='object'&&r.value.__sleep351!==undefined)?g.next():g.next(q.length?q.shift():''); }
 return c.out.join('\n');
}

if(typeof window!=='undefined')window.__daPyRun=__pyRun348;
