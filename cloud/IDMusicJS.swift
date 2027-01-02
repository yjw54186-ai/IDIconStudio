// 插件 JS 运行时:JavaScriptCore + coda.* 宿主 API。
// 每插件独立 context/Cookie/存储;能力调用 Promise 桥 + 超时。
import CommonCrypto
import Foundation
import JavaScriptCore
import Security
import UIKit

@MainActor
final class IDMPluginRuntime {
    let manifest: IDMManifest
    let dir: URL
    private let context = JSContext()!
    private var definitions: [String: JSValue] = [:]
    private var timers: [Int: Timer] = [:]
    private var timerSeq = 0
    private weak var host: IDMusicHost?

    init(host: IDMusicHost, manifest: IDMManifest, dir: URL) throws {
        self.host = host; self.manifest = manifest; self.dir = dir
        context.exceptionHandler = { _, exc in
            NSLog("[IDMusicHost] %@ JS exception: %@",
                  manifest.id, exc?.toString() ?? "?")
        }
        installPrelude()
        installHostAPI()
        let mainURL = dir.appendingPathComponent(manifest.main)
        let script = try String(contentsOf: mainURL, encoding: .utf8)
        context.evaluateScript(
            "var module={exports:{}};var exports=module.exports;")
        context.evaluateScript(script, withSourceURL: mainURL)
        if let exc = context.exception {
            throw IDMError.message("插件脚本错误:\(exc.toString() ?? "")")
        }
        guard let activate = context.objectForKeyedSubscript("module")?
                .objectForKeyedSubscript("exports")?
                .objectForKeyedSubscript("activate"),
              !activate.isUndefined else {
            throw IDMError.message("插件缺 activate")
        }
        let coda = context.objectForKeyedSubscript("__idmCoda")!
        activate.call(withArguments: [coda])
        if let exc = context.exception {
            throw IDMError.message("插件 activate 错误:\(exc.toString() ?? "")")
        }
        NSLog("[IDMusicHost] runtime %@ sources=%@",
              manifest.id, definitions.keys.sorted().joined(separator: ","))
    }

    deinit { timers.values.forEach { $0.invalidate() } }
    /// 退出/卸载:清 storage/Cookie/全部 secret 槽。
    func clearAllData() {
        storageRef?.clearAll()
        cookiesRef?.clear()
        for slot in manifest.secrets ?? [] { secretSet(slot, nil) }
    }

    // MARK: 能力调用
    /// 只探不调:插件是否注册了该能力方法(如 auth@1.createQr)。
    func hasMethod(sourceID: String, capability: String,
                   method: String) -> Bool {
        guard let def = definitions[sourceID],
              let cap = def.objectForKeyedSubscript("capabilities")?
                .objectForKeyedSubscript(capability),
              !cap.isUndefined,
              let fn = cap.objectForKeyedSubscript(method),
              !fn.isUndefined, !fn.isNull else { return false }
        return true
    }
    func call(sourceID: String, capability: String, method: String,
              args: [Any], timeout: TimeInterval) async throws -> Any? {
        guard let def = definitions[sourceID],
              let cap = def.objectForKeyedSubscript("capabilities")?
                .objectForKeyedSubscript(capability),
              !cap.isUndefined,
              let fn = cap.objectForKeyedSubscript(method),
              !fn.isUndefined else {
            throw IDMError.message("unsupported:\(capability).\(method)")
        }
        let result = fn.call(withArguments: args)
        if let exc = context.exception {
            context.exception = nil
            throw IDMError.message(exc.toString() ?? "插件错误")
        }
        guard let result else { return nil }
        // 非 Promise 直接回。
        let then = result.objectForKeyedSubscript("then")
        if then == nil || then!.isUndefined {
            return result.toObject()
        }
        return try await withCheckedThrowingContinuation { cont in
            var done = false
            let finish: (Result<Any?, Error>) -> Void = { r in
                guard !done else { return }; done = true
                cont.resume(with: r)
            }
            let onOK: @convention(block) (JSValue) -> Void = { v in
                finish(.success(v.toObject()))
            }
            let onErr: @convention(block) (JSValue) -> Void = { v in
                let code = v.objectForKeyedSubscript("code")?.toString()
                let msg = v.objectForKeyedSubscript("message")?.toString()
                    ?? v.toString() ?? "插件错误"
                finish(.failure(IDMError.message(
                    code.map { "\($0):\(msg)" } ?? msg)))
            }
            _ = result.invokeMethod("then",
                                    withArguments: [onOK, onErr])
            DispatchQueue.main.asyncAfter(deadline: .now() + timeout) {
                finish(.failure(IDMError.message("timeout:插件调用超时:\(method)")))
            }
        }
    }

    // MARK: Prelude(JS 侧垫片:Headers/URL/Response/Promise 注册表)
    private func installPrelude() {
        context.evaluateScript("""
        var globalThis=this; var self=this; var window=this;
        var __idmPending={}; var __idmSeq=0;
        function __idmPromise(){var id=++__idmSeq;
          var p=new Promise(function(res,rej){
            __idmPending[id]={res:res,rej:rej};});
          p.__idmId=id; return p;}
        function __idmResolve(id,v){var e=__idmPending[id];
          if(e){delete __idmPending[id];e.res(v);}}
        function __idmReject(id,m){var e=__idmPending[id];
          if(e){delete __idmPending[id];
            var err=new Error(m);err.code='network';e.rej(err);}}
        function Headers(init){this._m={};
          if(init){for(var k in init)this.set(k,init[k]);}}
        Headers.prototype.set=function(k,v){
          this._m[String(k).toLowerCase()]=String(v);};
        Headers.prototype.get=function(k){
          var v=this._m[String(k).toLowerCase()];
          return v===undefined?null:v;};
        Headers.prototype.has=function(k){
          return this.get(k)!==null;};
        Headers.prototype.forEach=function(fn){
          for(var k in this._m)fn(this._m[k],k);};
        function URLSearchParams(init){this._p=[];
          if(typeof init==='string'){var s=init.replace(/^\\?/,'');
            if(s)s.split('&').forEach(function(pair){
              var i=pair.indexOf('=');
              this._p.push([decodeURIComponent(i<0?pair:pair.slice(0,i)),
                decodeURIComponent(i<0?'':pair.slice(i+1))]);},this);}
          else if(init){for(var k in init)this._p.push([k,String(init[k])]);}}
        URLSearchParams.prototype.append=function(k,v){
          this._p.push([String(k),String(v)]);};
        URLSearchParams.prototype.set=function(k,v){
          this._p=this._p.filter(function(p){return p[0]!==String(k);});
          this.append(k,v);};
        URLSearchParams.prototype.get=function(k){
          for(var i=0;i<this._p.length;i++)
            if(this._p[i][0]===String(k))return this._p[i][1];
          return null;};
        URLSearchParams.prototype.toString=function(){
          return this._p.map(function(p){
            return encodeURIComponent(p[0])+'='+encodeURIComponent(p[1]);
          }).join('&');};
        function URL(url,base){var s=String(url);
          if(base&&!/^https?:\\/\\//i.test(s)){
            var b=new URL(base);
            s=b.origin+(s.charAt(0)==='/'?s:b.pathname.replace(/[^/]*$/,'')+s);}
          var m=s.match(/^(https?):\\/\\/([^/?#]+)([^?#]*)(\\?[^#]*)?(#.*)?$/i);
          if(!m)throw new Error('Invalid URL: '+s);
          this.href=s;this.protocol=m[1]+':';this.host=m[2];
          this.hostname=m[2].split(':')[0];
          this.pathname=m[3]||'/';this.search=m[4]||'';
          this.hash=m[5]||'';this.origin=m[1]+'://'+m[2];
          this.searchParams=new URLSearchParams(this.search);}
        URL.prototype.toString=function(){return this.href;};
        function TextEncoder(){}
        TextEncoder.prototype.encode=function(s){
          return __idmUtf8Encode(String(s));};
        function TextDecoder(label){this.encoding=label||'utf-8';}
        TextDecoder.prototype.decode=function(b){
          return __idmUtf8Decode(b);};
        function __idmMakeResponse(r){
          var bytes=__idmB64Decode(r.bodyBase64||'');
          return {status:r.status,statusText:r.statusText||'',
            ok:r.status>=200&&r.status<300,url:r.url,
            redirected:!!r.redirected,
            headers:new Headers(r.headers||{}),
            bytes:function(){return Promise.resolve(bytes);},
            arrayBuffer:function(){
              return Promise.resolve(bytes.buffer.slice(
                bytes.byteOffset,bytes.byteOffset+bytes.byteLength));},
            text:function(){
              return Promise.resolve(__idmUtf8Decode(bytes));},
            json:function(){return Promise.resolve(
              JSON.parse(__idmUtf8Decode(bytes)));}};}
        var console={log:function(){__idmLog('info',Array.prototype.slice.call(arguments));},
          info:function(){__idmLog('info',Array.prototype.slice.call(arguments));},
          warn:function(){__idmLog('warn',Array.prototype.slice.call(arguments));},
          error:function(){__idmLog('error',Array.prototype.slice.call(arguments));},
          debug:function(){__idmLog('debug',Array.prototype.slice.call(arguments));}};
        function queueMicrotask(fn){Promise.resolve().then(fn);}
        """)
    }

    private func setGlobal(_ name: String, _ value: Any) {
        context.setObject(value, forKeyedSubscript: name as NSString)
    }

    private func installHostAPI() {
        // 基础桥
        let log: @convention(block) (String, [Any]) -> Void = { [weak self] level, args in
            NSLog("[IDMusicHost] %@ %@ %@", self?.manifest.id ?? "?",
                  level, args.map { "\($0)" }.joined(separator: " "))
        }
        setGlobal("__idmLog", log)
        let utf8Enc: @convention(block) (String) -> JSValue = { [weak self] s in
            self!.bytesValue([UInt8](s.utf8))
        }
        setGlobal("__idmUtf8Encode", utf8Enc)
        let utf8Dec: @convention(block) (JSValue) -> String = { [weak self] v in
            String(bytes: self?.bytes(from: v) ?? [], encoding: .utf8) ?? ""
        }
        setGlobal("__idmUtf8Decode", utf8Dec)
        let b64Dec: @convention(block) (String) -> JSValue = { [weak self] s in
            self!.bytesValue([UInt8](Data(base64Encoded: s) ?? Data()))
        }
        setGlobal("__idmB64Decode", b64Dec)

        // timers
        let setTimeout: @convention(block) (JSValue, Double) -> Int = { [weak self] fn, ms in
            guard let self else { return 0 }
            self.timerSeq += 1; let id = self.timerSeq
            let timer = Timer.scheduledTimer(
                withTimeInterval: max(ms, 0) / 1000, repeats: false) { _ in
                MainActor.assumeIsolated { fn.call(withArguments: []) }
            }
            self.timers[id] = timer; return id
        }
        setGlobal("setTimeout", setTimeout)
        let setInterval: @convention(block) (JSValue, Double) -> Int = { [weak self] fn, ms in
            guard let self else { return 0 }
            self.timerSeq += 1; let id = self.timerSeq
            let timer = Timer.scheduledTimer(
                withTimeInterval: max(ms, 10) / 1000, repeats: true) { _ in
                MainActor.assumeIsolated { fn.call(withArguments: []) }
            }
            self.timers[id] = timer; return id
        }
        setGlobal("setInterval", setInterval)
        let clearTimer: @convention(block) (Int) -> Void = { [weak self] id in
            self?.timers[id]?.invalidate(); self?.timers[id] = nil
        }
        setGlobal("clearTimeout", clearTimer)
        setGlobal("clearInterval", clearTimer)

        // coda 对象在 JS 侧组装,原生函数挂 __idmNative。
        setGlobal("__idmNative", nativeTable())
        context.evaluateScript("""
        var __idmCoda={
          version:'1.0.0',
          plugin:{id:'\(manifest.id)',version:'\(manifest.version)'},
          sources:{
            register:function(def){__idmNative.register(def);
              return {id:def.id,changed:function(){}};},
            error:function(code,message,details){
              var e=new Error(message||code);e.code=code;
              e.details=details;return e;}},
          net:{fetch:function(url,init){
              var p=__idmPromise();
              __idmNative.fetch(p.__idmId,String(url),init||{});
              return p.then(__idmMakeResponse);},
            cookies:{
              list:function(d){return __idmNative.cookieList(d||null);},
              get:function(n,d){return __idmNative.cookieGet(n,d||null);},
              set:function(c){__idmNative.cookieSet(c);},
              remove:function(n,d){__idmNative.cookieRemove(n||null,d||null);},
              clear:function(){__idmNative.cookieClear();}},
            multipart:function(fields){
              return {__idmMultipart:fields};},
            upload:function(){return Promise.reject(
              new Error('unsupported:upload'));}},
          crypto:__idmNative.crypto,
          codec:__idmNative.codec,
          decrypt:{schemes:function(){
              return {audio:[],lyrics:['krc']};},
            lyrics:function(s,p){return __idmNative.decryptLyrics(s,p);},
            lrcxTiming:function(){return function(){return null;};}},
          storage:{get:function(k,f){
              var v=__idmNative.storageGet(k);
              return v===null||v===undefined?(f===undefined?null:f):v;},
            set:function(k,v){__idmNative.storageSet(k,v);},
            remove:function(k){__idmNative.storageRemove(k);},
            keys:function(){return __idmNative.storageKeys();}},
          secrets:{get:function(s){return __idmNative.secretGet(s);},
            set:function(s,v){__idmNative.secretSet(s,v);},
            remove:function(s){__idmNative.secretSet(s,null);},
            legacy:function(){return null;}},
          files:{pick:function(){return Promise.resolve(null);},
            describe:function(){return Promise.reject(
              new Error('unsupported:files'));},
            read:function(){return Promise.reject(
              new Error('unsupported:files'));}},
          ui:{openWebSession:function(o){
              var p=__idmPromise();
              __idmNative.openWebSession(p.__idmId,o||{});
              return p;},
            openPage:function(){return Promise.reject(
              new Error('unsupported:openPage'));},
            openExternal:function(u){
              __idmNative.openExternal(String(u));
              return Promise.resolve();},
            toast:function(t){__idmNative.toast(String(t));}},
          device:{platform:'ios',
            osVersion:'\(UIDevice.current.systemVersion)',
            appVersion:'1.0',language:'zh-Hans',
            deviceId:__idmNative.deviceId()},
          i18n:{language:function(){return 'zh-Hans';},
            text:function(k){return k;}},
          log:console};
        var fetch=__idmCoda.net.fetch;
        """)
    }

    // MARK: bytes 互转
    func bytesValue(_ bytes: [UInt8]) -> JSValue {
        let array = context.objectForKeyedSubscript("Uint8Array")!
        return array.construct(withArguments: [bytes.map { Int($0) }])
    }
    func bytes(from value: JSValue) -> [UInt8] {
        if value.isString { return [UInt8](value.toString().utf8) }
        if let dict = value.toObject() as? IDMJSON {
            if let b64 = dict["base64"] as? String {
                return [UInt8](Data(base64Encoded: b64) ?? Data())
            }
            if let hex = dict["hex"] as? String {
                return IDMCrypto.hexDecode(hex)
            }
        }
        if let arr = value.toArray() {
            return arr.compactMap { ($0 as? NSNumber)?.uint8Value }
        }
        return []
    }
    func encodeBytes(_ bytes: [UInt8], encoding: String?) -> Any {
        switch encoding {
        case "hex": return IDMCrypto.hexEncode(bytes)
        case "base64": return Data(bytes).base64EncodedString()
        case "utf8": return String(bytes: bytes, encoding: .utf8) ?? ""
        default: return bytesValue(bytes)
        }
    }

    // MARK: 原生函数表
    private func nativeTable() -> IDMJSON {
        let register: @convention(block) (JSValue) -> Void = { [weak self] def in
            guard let self,
                  let id = def.objectForKeyedSubscript("id")?.toString()
            else { return }
            self.definitions[id] = def
        }
        let fetch: @convention(block) (Int, String, JSValue) -> Void = { [weak self] pid, url, initValue in
            guard let self else { return }
            Task { @MainActor in
                do {
                    let resp = try await self.performFetch(
                        url: url, init: initValue.toObject() as? IDMJSON ?? [:])
                    self.context.objectForKeyedSubscript("__idmResolve")?
                        .call(withArguments: [pid, resp])
                } catch {
                    self.context.objectForKeyedSubscript("__idmReject")?
                        .call(withArguments: [pid, error.localizedDescription])
                }
            }
        }
        let storage = IDMPluginStorage(pluginID: manifest.id)
        let cookies = IDMPluginCookies(pluginID: manifest.id)
        self.storageRef = storage; self.cookiesRef = cookies
        return [
            "register": register,
            "fetch": fetch,
            "crypto": IDMCrypto.table(runtime: self),
            "codec": IDMCodec.table(runtime: self),
            "decryptLyrics": { (scheme: String, payload: String) -> String in
                IDMLyricDecrypt.decrypt(scheme: scheme, payload: payload)
            } as @convention(block) (String, String) -> String,
            "storageGet": { (k: String) -> Any? in storage.get(k) }
                as @convention(block) (String) -> Any?,
            "storageSet": { (k: String, v: JSValue) in
                storage.set(k, v.isUndefined ? nil : v.toObject())
            } as @convention(block) (String, JSValue) -> Void,
            "storageRemove": { (k: String) in storage.remove(k) }
                as @convention(block) (String) -> Void,
            "storageKeys": { storage.keys() }
                as @convention(block) () -> [String],
            "secretGet": { [weak self] (s: String) -> String? in
                self?.secretGet(s)
            } as @convention(block) (String) -> String?,
            "secretSet": { [weak self] (s: String, v: JSValue) in
                self?.secretSet(s, v.isNull || v.isUndefined
                                ? nil : v.toString())
            } as @convention(block) (String, JSValue) -> Void,
            "cookieList": { (d: JSValue) -> [IDMJSON] in
                cookies.list(domain: d.isNull ? nil : d.toString())
            } as @convention(block) (JSValue) -> [IDMJSON],
            "cookieGet": { (n: String, d: JSValue) -> IDMJSON? in
                cookies.get(name: n, domain: d.isNull ? nil : d.toString())
            } as @convention(block) (String, JSValue) -> IDMJSON?,
            "cookieSet": { (c: JSValue) in
                if let dict = c.toObject() as? IDMJSON { cookies.set(dict) }
            } as @convention(block) (JSValue) -> Void,
            "cookieRemove": { (n: JSValue, d: JSValue) in
                cookies.remove(name: n.isNull ? nil : n.toString(),
                               domain: d.isNull ? nil : d.toString())
            } as @convention(block) (JSValue, JSValue) -> Void,
            "cookieClear": { cookies.clear() }
                as @convention(block) () -> Void,
            "openWebSession": { [weak self] (pid: Int, opts: JSValue) in
                self?.openWebSession(
                    promiseID: pid,
                    options: opts.toObject() as? IDMJSON ?? [:])
            } as @convention(block) (Int, JSValue) -> Void,
            "openExternal": { (u: String) in
                if let url = URL(string: u) {
                    UIApplication.shared.open(url)
                }
            } as @convention(block) (String) -> Void,
            "toast": { (t: String) in
                NSLog("[IDMusicHost] toast %@", t)
                NotificationCenter.default.post(
                    name: Notification.Name("IDMusicToast"),
                    object: nil, userInfo: ["text": t])
            } as @convention(block) (String) -> Void,
            "deviceId": { [weak self] () -> String in
                self?.deviceID() ?? ""
            } as @convention(block) () -> String,
        ]
    }
    private var storageRef: IDMPluginStorage?
    private var cookiesRef: IDMPluginCookies?

    private func deviceID() -> String {
        let key = "id.music.device.\(manifest.id)"
        if let v = UserDefaults.standard.string(forKey: key) { return v }
        let v = UUID().uuidString
        UserDefaults.standard.set(v, forKey: key); return v
    }

    // MARK: secrets(Keychain)
    private func secretGet(_ slot: String) -> String? {
        guard manifest.secrets?.contains(slot) == true else { return nil }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "idmusic.\(manifest.id)",
            kSecAttrAccount as String: slot,
            kSecReturnData as String: true]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item)
                == errSecSuccess,
              let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }
    private func secretSet(_ slot: String, _ value: String?) {
        guard manifest.secrets?.contains(slot) == true else { return }
        let base: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "idmusic.\(manifest.id)",
            kSecAttrAccount as String: slot]
        SecItemDelete(base as CFDictionary)
        guard let value else { return }
        var add = base
        add[kSecValueData as String] = Data(value.utf8)
        SecItemAdd(add as CFDictionary, nil)
    }

    // MARK: net.fetch
    private func hostAllowed(_ url: URL) -> Bool {
        guard manifest.permissions?.contains("net") == true,
              let host = url.host else { return false }
        for pattern in manifest.hosts ?? [] {
            if pattern == "*" { return true }
            if pattern.hasPrefix("*.") {
                let suffix = String(pattern.dropFirst(1)) // .example.com
                if host == String(pattern.dropFirst(2))
                    || host.hasSuffix(suffix) { return true }
            } else if host == pattern { return true }
        }
        return false
    }

    private func performFetch(url: String, init opts: IDMJSON)
        async throws -> IDMJSON {
        var target = url
        // 严格编码:& = + 等必须转义(urlQueryAllowed 会放行串参)。
        let strict = CharacterSet.alphanumerics
            .union(CharacterSet(charactersIn: "-._~"))
        func enc(_ raw: String) -> String {
            raw.addingPercentEncoding(withAllowedCharacters: strict) ?? ""
        }
        if let query = opts["query"] as? IDMJSON, !query.isEmpty {
            let pairs = query.map { pair in
                "\(enc(pair.key))=\(enc("\(pair.value)"))"
            }.joined(separator: "&")
            target += (target.contains("?") ? "&" : "?") + pairs
        }
        guard let u = URL(string: target) else {
            throw IDMError.message("URL 无效")
        }
        guard hostAllowed(u) else {
            throw IDMError.message("permission-denied:host \(u.host ?? "")")
        }
        var req = URLRequest(url: u)
        req.httpMethod = (opts["method"] as? String) ?? "GET"
        req.timeoutInterval = min(
            ((opts["timeout"] as? NSNumber)?.doubleValue ?? 20000) / 1000, 60)
        var headers: [String: String] = [:]
        if let h = opts["headers"] as? IDMJSON {
            // 头名大小写不敏感去重,后写覆盖先写不发双份。
            for (k, v) in h {
                let canonical = headers.keys.first {
                    $0.lowercased() == k.lowercased()
                }
                if let canonical, canonical != k {
                    headers[canonical] = nil
                }
                headers[k] = "\(v)"
            }
        }
        func hasHeader(_ name: String) -> Bool {
            headers.keys.contains { $0.lowercased() == name.lowercased() }
        }
        if let ua = opts["userAgent"] as? String {
            headers["User-Agent"] = ua
        } else if !hasHeader("User-Agent") {
            headers["User-Agent"] =
                "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) "
                + "AppleWebKit/605.1.15 (KHTML, like Gecko) "
                + "Version/17.0 Mobile/15E148 Safari/604.1"
        }
        let useCookies = (opts["cookies"] as? Bool) ?? true
        if useCookies, let jar = cookiesRef {
            let cookieHeader = jar.header(for: u)
            if !cookieHeader.isEmpty { headers["Cookie"] = cookieHeader }
        }
        for (k, v) in headers { req.setValue(v, forHTTPHeaderField: k) }
        if let json = opts["json"] {
            req.httpBody = IDMJSONSafe.bodyData(json)
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        } else if let form = opts["form"] as? IDMJSON {
            let body = form.map { pair in
                "\(enc(pair.key))=\(enc("\(pair.value)"))"
            }.joined(separator: "&")
            req.httpBody = Data(body.utf8)
            req.setValue("application/x-www-form-urlencoded",
                         forHTTPHeaderField: "Content-Type")
        } else if let body = opts["body"] {
            if let s = body as? String { req.httpBody = Data(s.utf8) }
            else if let dict = body as? IDMJSON,
                    let fields = dict["__idmMultipart"] as? [IDMJSON] {
                let boundary = "----IDM\(UUID().uuidString)"
                var data = Data()
                for f in fields {
                    data.append(Data(
                        "--\(boundary)\r\nContent-Disposition: form-data; "
                        .utf8))
                    data.append(Data(
                        "name=\"\(f["name"] ?? "")\"".utf8))
                    if let fn = f["filename"] {
                        data.append(Data("; filename=\"\(fn)\"".utf8))
                    }
                    data.append(Data("\r\n\r\n".utf8))
                    data.append(Data("\(f["value"] ?? "")".utf8))
                    data.append(Data("\r\n".utf8))
                }
                data.append(Data("--\(boundary)--\r\n".utf8))
                req.httpBody = data
                req.setValue("multipart/form-data; boundary=\(boundary)",
                             forHTTPHeaderField: "Content-Type")
            }
        }
        let config = URLSessionConfiguration.ephemeral
        config.httpShouldSetCookies = false
        config.httpCookieAcceptPolicy = .never
        let session = URLSession(configuration: config)
        let (data, resp) = try await session.data(for: req)
        guard let http = resp as? HTTPURLResponse else {
            throw IDMError.message("网络无响应")
        }
        var respHeaders: [String: String] = [:]
        for (k, v) in http.allHeaderFields {
            respHeaders["\(k)".lowercased()] = "\(v)"
        }
        if useCookies, let jar = cookiesRef {
            jar.store(from: http, url: u)
        }
        return ["status": http.statusCode,
                "statusText": HTTPURLResponse.localizedString(
                    forStatusCode: http.statusCode),
                "url": http.url?.absoluteString ?? target,
                "redirected": http.url?.absoluteString != target,
                "headers": respHeaders,
                "bodyBase64": data.base64EncodedString()]
    }

    // MARK: ui.openWebSession(网页登录)
    private func openWebSession(promiseID: Int, options: IDMJSON) {
        IDMWebLogin.present(options: options) { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let payload):
                self.context.objectForKeyedSubscript("__idmResolve")?
                    .call(withArguments: [promiseID, payload])
            case .failure(let error):
                self.context.objectForKeyedSubscript("__idmReject")?
                    .call(withArguments: [promiseID,
                                          error.localizedDescription])
            }
        }
    }
}

// MARK: - JSON 安全序列化
// 插件 JS 值可为裸字符串/数字/布尔、NaN、Date 等,
// NSJSONSerialization 对非法顶层/嵌套值抛 NSException,
// try? 拦不住会直接闪退(build456 实机)。序列化前一律清洗。
enum IDMJSONSafe {
    static func sanitize(_ value: Any) -> Any {
        // Bool 与 NSNumber 桥接互通,先按 CF 类型保住布尔。
        if CFGetTypeID(value as CFTypeRef) == CFBooleanGetTypeID() {
            return (value as? Bool) ?? false
        }
        switch value {
        case is NSNull, is String:
            return value
        case let n as NSNumber:
            return n.doubleValue.isFinite ? n : NSNull()
        case let d as Date:
            return NSNumber(value: d.timeIntervalSince1970 * 1000)
        case let u as URL:
            return u.absoluteString
        case let data as Data:
            return data.base64EncodedString()
        case let arr as [Any]:
            return arr.map { sanitize($0) }
        case let dict as [String: Any]:
            return dict.mapValues { sanitize($0) }
        case let dict as NSDictionary:
            var out: [String: Any] = [:]
            for (k, v) in dict { out["\(k)"] = sanitize(v) }
            return out
        case let arr as NSArray:
            return arr.map { sanitize($0) }
        default:
            return "\(value)"
        }
    }
    /// 任意值转 JSON Data:字典/数组直写,裸值包一层标记字典。
    static func data(wrapping value: Any) -> Data? {
        let clean = sanitize(value)
        let top: Any = (clean is [String: Any] || clean is [Any])
            ? clean
            : ["__idmFragment": true, "value": clean]
        guard JSONSerialization.isValidJSONObject(top) else { return nil }
        return try? JSONSerialization.data(withJSONObject: top)
    }
    /// data(wrapping:) 的逆操作,旧版直存的字典/数组原样返回。
    static func unwrap(_ obj: Any?) -> Any? {
        if let dict = obj as? [String: Any], dict.count == 2,
           (dict["__idmFragment"] as? Bool) == true {
            return dict["value"]
        }
        return obj
    }
    /// HTTP json 体:裸值用 fragmentsAllowed 写合法 JSON 片段。
    static func bodyData(_ value: Any) -> Data? {
        let clean = sanitize(value)
        if clean is [String: Any] || clean is [Any] {
            guard JSONSerialization.isValidJSONObject(clean)
            else { return nil }
            return try? JSONSerialization.data(withJSONObject: clean)
        }
        return try? JSONSerialization.data(
            withJSONObject: clean, options: [.fragmentsAllowed])
    }
}

// MARK: - 存储 / Cookie
final class IDMPluginStorage {
    private let defaults: UserDefaults
    private let prefix: String
    init(pluginID: String) {
        defaults = .standard
        prefix = "id.music.storage.\(pluginID)."
    }
    func get(_ key: String) -> Any? {
        guard let data = defaults.data(forKey: prefix + key) else { return nil }
        let obj = try? JSONSerialization.jsonObject(
            with: data, options: [.allowFragments])
        return IDMJSONSafe.unwrap(obj)
    }
    func set(_ key: String, _ value: Any?) {
        guard let value, !(value is NSNull),
              let data = IDMJSONSafe.data(wrapping: value) else {
            defaults.removeObject(forKey: prefix + key); return
        }
        defaults.set(data, forKey: prefix + key)
    }
    func remove(_ key: String) { defaults.removeObject(forKey: prefix + key) }
    func clearAll() {
        for key in defaults.dictionaryRepresentation().keys
        where key.hasPrefix(prefix) {
            defaults.removeObject(forKey: key)
        }
    }
    func keys() -> [String] {
        defaults.dictionaryRepresentation().keys
            .filter { $0.hasPrefix(prefix) }
            .map { String($0.dropFirst(prefix.count)) }
    }
}

final class IDMPluginCookies {
    private let key: String
    private var jar: [IDMJSON]
    init(pluginID: String) {
        key = "id.music.cookies.\(pluginID)"
        let data = UserDefaults.standard.data(forKey: key) ?? Data()
        jar = (try? JSONSerialization.jsonObject(with: data)
               as? [IDMJSON]) ?? []
    }
    private func save() {
        if let data = IDMJSONSafe.data(wrapping: jar) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
    func list(domain: String?) -> [IDMJSON] {
        jar.filter { domain == nil || ($0["domain"] as? String) == domain }
    }
    func get(name: String, domain: String?) -> IDMJSON? {
        jar.first { ($0["name"] as? String) == name
            && (domain == nil || ($0["domain"] as? String) == domain) }
    }
    func set(_ cookie: IDMJSON) {
        jar.removeAll { ($0["name"] as? String) == (cookie["name"] as? String)
            && ($0["domain"] as? String) == (cookie["domain"] as? String) }
        let exp = (cookie["expires"] as? NSNumber)?.doubleValue ?? 0
        let expired = exp > 0 && exp < Date().timeIntervalSince1970
        if !expired { jar.append(cookie) }
        save()
    }
    func remove(name: String?, domain: String?) {
        jar.removeAll {
            (name == nil || ($0["name"] as? String) == name)
                && (domain == nil || ($0["domain"] as? String) == domain)
        }
        save()
    }
    func clear() { jar = []; save() }
    func header(for url: URL) -> String {
        guard let host = url.host else { return "" }
        let now = Date().timeIntervalSince1970
        return jar.filter {
            guard let d = $0["domain"] as? String else { return false }
            let bare = d.hasPrefix(".") ? String(d.dropFirst()) : d
            guard host == bare || host.hasSuffix("." + bare)
            else { return false }
            if ($0["secure"] as? Bool) == true,
               url.scheme?.lowercased() != "https" { return false }
            if let exp = ($0["expires"] as? NSNumber)?.doubleValue,
               exp > 0, exp < now { return false }
            if let path = $0["path"] as? String, !path.isEmpty,
               path != "/", !url.path.hasPrefix(path) { return false }
            return true
        }.compactMap {
            guard let n = $0["name"] as? String,
                  let v = $0["value"] as? String else { return nil }
            return "\(n)=\(v)"
        }.joined(separator: "; ")
    }
    func store(from response: HTTPURLResponse, url: URL) {
        guard let fields = response.allHeaderFields as? [String: String]
        else { return }
        for cookie in HTTPCookie.cookies(
            withResponseHeaderFields: fields, for: url) {
            var row: IDMJSON = ["name": cookie.name,
                                "value": cookie.value,
                                "domain": cookie.domain,
                                "path": cookie.path,
                                "secure": cookie.isSecure,
                                "httpOnly": cookie.isHTTPOnly]
            if let exp = cookie.expiresDate {
                row["expires"] = exp.timeIntervalSince1970
            }
            set(row)
        }
    }
}
