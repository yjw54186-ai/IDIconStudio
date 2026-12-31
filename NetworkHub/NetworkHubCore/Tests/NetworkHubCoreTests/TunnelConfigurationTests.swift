// SPDX-License-Identifier: GPL-3.0-only
import Foundation
import XCTest
@testable import NetworkHubCore

final class TunnelConfigurationTests: XCTestCase {
    func testRealityVisionPreservesPublicKeySNIAndFingerprint() throws {
        let key = Data(repeating: 17, count: 32).base64EncodedString()
        let uri = "vless://a4f0665f-8f72-4f9b-b278-f61a2e85e567@example.test:443?security=reality&type=tcp&flow=xtls-rprx-vision&fp=chrome&sni=example.org&pbk=\(key)&sid=aa"
        let result = try configuration(uri, mode: .rules)
        let routes = try XCTUnwrap(result["route"] as? [String: Any])
        XCTAssertEqual(routes["final"] as? String, "proxy")
        let out = try self.proxy(in: result)
        XCTAssertEqual(out["flow"] as? String, "xtls-rprx-vision")
        let tls = try XCTUnwrap(out["tls"] as? [String: Any])
        XCTAssertEqual(tls["server_name"] as? String, "example.org")
        XCTAssertEqual((tls["utls"] as? [String: Any])?["fingerprint"] as? String, "chrome")
        XCTAssertEqual((tls["reality"] as? [String: Any])?["public_key"] as? String, key.trimmingCharacters(in: CharacterSet(charactersIn: "=")))
    }

    func testRealityServerNameAliasAndModeConvert() throws {
        // 部分订阅 sni 与 servername 同时下发并带 mode=multi,
        // 残留参数曾让整节点转换失败。
        let key = Data(repeating: 17, count: 32).base64EncodedString()
        let uri = "vless://a4f0665f-8f72-4f9b-b278-f61a2e85e567@example.test:443?encryption=none&flow=xtls-rprx-vision&fp=ios&mode=multi&pbk=\(key)&security=reality&servername=example.org&sni=example.org&spx=%2F&type=tcp"
        let out = try proxy(in: configuration(uri, mode: .proxy))
        XCTAssertEqual((out["tls"] as? [String: Any])?["server_name"] as? String, "example.org")
    }

    func testHysteria2InsecurePreservedAcrossFormats() throws {
        let uri = "hysteria2://fixture@example.test:443?insecure=1&sni=example.org"
        let fromURI = try proxy(in: configuration(uri, mode: .proxy))
        XCTAssertEqual((fromURI["tls"] as? [String: Any])?["insecure"] as? Bool, true)
        let yaml = """
        proxies:
          - {name: HY2, type: hysteria2, server: example.test, port: 443, password: fixture, sni: example.org, skip-cert-verify: true}
        """
        let fromClash = try proxy(in: configuration(yaml, mode: .proxy))
        XCTAssertEqual((fromClash["tls"] as? [String: Any])?["insecure"] as? Bool, true)
        let json = #"{"type":"hysteria2","server":"example.test","server_port":443,"password":"fixture","tls":{"enabled":true,"server_name":"example.org","insecure":true}}"#
        let fromSingBox = try proxy(in: configuration(json, mode: .proxy))
        XCTAssertEqual((fromSingBox["tls"] as? [String: Any])?["insecure"] as? Bool, true)
    }

    func testGlobalDirectDoesNotCreateProxyOrDetouredResolver() throws {
        let data = try HubTunnelConfiguration.make(mode: .direct, node: nil)
        let config = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let outbounds = try XCTUnwrap(config["outbounds"] as? [[String: Any]])
        XCTAssertEqual(outbounds.map { $0["tag"] as? String }, ["direct"])
        XCTAssertFalse(String(decoding: data, as: UTF8.self).contains("detour"))
    }

    func testFailsClosedOnUnrecognizedAndInsecureParameters() throws {
        for uri in [
            "trojan://fixture@example.test:443?allowInsecure=true",
            "ss://YWVzLTEyOC1nY206Zml4dHVyZQ@example.test:8388?plugin=unsupported",
            #"{"type":"trojan","server":"example.test","server_port":443,"password":"fixture","tls":{"enabled":true,"insecure":true}}"#,
            #"{"type":"trojan","server":"example.test","server_port":443,"password":"fixture","detour":"direct"}"#,
            #"{"type":"trojan","server":"example.test","server_port":443,"password":"fixture","tls":{"enabled":true,"ech":{"config_path":"local-file"}}}"#,
            #"{"type":"trojan","server":"example.test","server_port":443,"password":"fixture","tls":{"enabled":true,"spoof":"example.test"}}"#
        ] {
            XCTAssertThrowsError(try configuration(uri, mode: .proxy))
        }
    }

    func testShadowsocksSIP002KeepsCipherAndPassword() throws {
        let input = "ss://YWVzLTEyOC1nY206Zml4dHVyZQ@example.test:8388"
        let proxy = try proxy(in: configuration(input, mode: .proxy))
        XCTAssertEqual(proxy["type"] as? String, "shadowsocks")
        XCTAssertEqual(proxy["method"] as? String, "aes-128-gcm")
        XCTAssertEqual(proxy["password"] as? String, "fixture")
    }

    func testCustomRulesPreserveOrderBeforeDefaultsAndDNSUsesTLS() throws {
        let input = "trojan://fixture@example.test:443"
        let node = try XCTUnwrap(HubSubscriptionParser.parse(Data(input.utf8)).nodes.first)
        let policy = "DOMAIN-SUFFIX, apple.com, PROXY\nIP-CIDR6, fd00::/8, REJECT"
        let data = try HubTunnelConfiguration.make(mode: .rules, node: node, dns: .tls, customRules: policy)
        let config = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let dns = try XCTUnwrap(config["dns"] as? [String: Any])
        let servers = try XCTUnwrap(dns["servers"] as? [[String: Any]])
        XCTAssertEqual(servers.last?["type"] as? String, "tls")
        XCTAssertEqual(servers.last?["server_port"] as? Int, 853)
        XCTAssertEqual(servers.last?["detour"] as? String, "proxy")
        let route = try XCTUnwrap(config["route"] as? [String: Any])
        let rules = try XCTUnwrap(route["rules"] as? [[String: Any]])
        XCTAssertEqual(rules[3]["domain_suffix"] as? [String], ["apple.com"])
        XCTAssertEqual(rules[3]["outbound"] as? String, "proxy")
        XCTAssertEqual(rules[4]["action"] as? String, "reject")
        XCTAssertThrowsError(try HubTunnelConfiguration.make(mode: .rules, node: node, customRules: "IP-CIDR, 1.2.3.4/64, DIRECT"))
    }

    func testCriticalDNSUsesConfiguredDirectResolverAndOtherDNSUsesProxy() throws {
        let node = try XCTUnwrap(HubSubscriptionParser.parse(Data("trojan://fixture@example.test:443".utf8)).nodes.first)
        let data = try HubTunnelConfiguration.make(
            mode: .rules, node: node, dns: .tls, directResolver: .google, proxyResolver: .quad9
        )
        let root = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let dns = try XCTUnwrap(root["dns"] as? [String: Any])
        let servers = try XCTUnwrap(dns["servers"] as? [[String: Any]])
        XCTAssertEqual(servers[0]["server"] as? String, "1.1.1.1")
        XCTAssertEqual(servers[1]["server"] as? String, "dns.google")
        XCTAssertEqual(servers[1]["server_port"] as? Int, 853)
        XCTAssertNil(servers[1]["detour"])
        XCTAssertEqual(servers[2]["server"] as? String, "dns.quad9.net")
        XCTAssertEqual(servers[2]["detour"] as? String, "proxy")
        XCTAssertEqual(dns["final"] as? String, "proxy-dns")
        let rules = try XCTUnwrap(dns["rules"] as? [[String: Any]])
        XCTAssertEqual(rules.first?["server"] as? String, "direct-dns")
        XCTAssertTrue((rules.first?["domain_suffix"] as? [String])?.contains("apple.com") == true)
    }

    func testFilteringDoesNotBlockCriticalOrAllowListedDomains() throws {
        let filter = HubDNSFilter(enabled: true, allowedDomains: "one.example.test",
                                   blockedDomains: "example.test\none.example.test\napple.com")
        let data = try HubTunnelConfiguration.make(mode: .direct, node: nil, filter: filter)
        let root = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let dns = try XCTUnwrap(root["dns"] as? [String: Any])
        let rules = try XCTUnwrap(dns["rules"] as? [[String: Any]])
        XCTAssertEqual(rules[0]["action"] as? String, "route")
        XCTAssertTrue((rules[0]["domain_suffix"] as? [String])?.contains("apple.com") == true)
        XCTAssertTrue((rules[0]["domain_suffix"] as? [String])?.contains("one.example.test") == true)
        XCTAssertEqual(rules[1]["action"] as? String, "reject")
        XCTAssertFalse((rules[1]["domain_suffix"] as? [String])?.contains("one.example.test") == true)
    }

    func testManualVMessAndShadowsocksValidation() throws {
        var draft = HubManualNode()
        draft.kind = .vmess
        draft.server = "example.test"
        draft.uuid = "a4f0665f-8f72-4f9b-b278-f61a2e85e567"
        draft.transport = "grpc"
        draft.transportPath = "test-service"
        let node = try XCTUnwrap(HubSubscriptionParser.parse(draft.encoded()).nodes.first)
        XCTAssertEqual(node.format, .singBox)
        XCTAssertEqual(node.scheme, "vmess")
        XCTAssertTrue(node.configuration.contains("test-service"))
        draft.kind = .shadowsocks
        draft.cipher = "2022-blake3-aes-128-gcm"
        draft.password = "wrong-length"
        XCTAssertThrowsError(try draft.encoded())
        draft.password = Data(repeating: 17, count: 16).base64EncodedString()
        XCTAssertEqual(try HubSubscriptionParser.parse(draft.encoded()).nodes.first?.scheme, "shadowsocks")
    }

    func testFinalAndKeywordRulesRequireValidOrder() throws {
        let rules = try HubTunnelCustomRule.parse("DOMAIN-KEYWORD, telemetry, REJECT\nFINAL, PROXY")
        XCTAssertEqual(rules[0].route["domain_keyword"] as? [String], ["telemetry"])
        XCTAssertEqual(rules[0].route["action"] as? String, "reject")
        XCTAssertEqual(rules[1].route["outbound"] as? String, "proxy")
        XCTAssertThrowsError(try HubTunnelCustomRule.parse("FINAL, PROXY\nDOMAIN, example.net, DIRECT"))

        let node = try XCTUnwrap(HubSubscriptionParser.parse(Data("trojan://fixture@example.test:443".utf8)).nodes.first)
        let direct = try HubTunnelConfiguration.make(mode: .rules, node: node, customRules: "FINAL, DIRECT")
        let directConfig = try XCTUnwrap(JSONSerialization.jsonObject(with: direct) as? [String: Any])
        let directRoute = try XCTUnwrap(directConfig["route"] as? [String: Any])
        XCTAssertEqual(directRoute["final"] as? String, "direct")
        let reject = try HubTunnelConfiguration.make(mode: .rules, node: node, customRules: "FINAL, REJECT")
        let rejectConfig = try XCTUnwrap(JSONSerialization.jsonObject(with: reject) as? [String: Any])
        let rejectRoute = try XCTUnwrap(rejectConfig["route"] as? [String: Any])
        let rejectRules = try XCTUnwrap(rejectRoute["rules"] as? [[String: Any]])
        XCTAssertEqual(rejectRules.last?["action"] as? String, "reject")
        XCTAssertEqual(rejectRules.last?["inbound"] as? [String], ["packet-flow"])
        XCTAssertTrue(rejectRules.dropLast().contains { ($0["domain_suffix"] as? [String])?.contains("apple.com") == true })
    }

    func testVMessBase64PreservesTLSAndWebSocketFields() throws {
        let json = """
        {
          "v": "2", "ps": "VMess fixture", "add": "example.test", "port": "443",
          "id": "a4f0665f-8f72-4f9b-b278-f61a2e85e567", "aid": 0,
          "net": "ws", "type": "none", "host": "edge.example.test", "path": "/feed",
          "tls": "tls", "sni": "tls.example.test", "alpn": "http/1.1", "scy": "auto"
        }
        """
        let uri = "vmess://" + Data(json.utf8).base64EncodedString()
        let out = try proxy(in: configuration(uri, mode: .proxy))
        XCTAssertEqual(out["type"] as? String, "vmess")
        XCTAssertEqual(out["alter_id"] as? Int, 0)
        let transport = try XCTUnwrap(out["transport"] as? [String: Any])
        XCTAssertEqual(transport["path"] as? String, "/feed")
        XCTAssertEqual((transport["headers"] as? [String: String])?["Host"], "edge.example.test")
        XCTAssertEqual((out["tls"] as? [String: Any])?["server_name"] as? String, "tls.example.test")
        let invalid = json.replacingOccurrences(of: #""v": "2""#, with: #""allowInsecure": true, "v": "2""#)
        XCTAssertThrowsError(try configuration("vmess://" + Data(invalid.utf8).base64EncodedString(), mode: .proxy))
    }

    func testMihomoRealityVisionPreservesConnectionFields() throws {
        let publicKey = Data(repeating: 17, count: 32).base64EncodedString()
        let yaml = """
        proxies:
          - name: Reality YAML
            type: vless
            server: example.test
            port: 443
            uuid: a4f0665f-8f72-4f9b-b278-f61a2e85e567
            network: tcp
            flow: xtls-rprx-vision
            udp: true
            tls: true
            servername: tls.example.test
            client-fingerprint: chrome
            reality-opts: {public-key: \(publicKey), short-id: aa}
        """
        let out = try proxy(in: configuration(yaml, mode: .proxy))
        XCTAssertEqual(out["flow"] as? String, "xtls-rprx-vision")
        let tls = try XCTUnwrap(out["tls"] as? [String: Any])
        XCTAssertEqual(tls["server_name"] as? String, "tls.example.test")
        XCTAssertEqual((tls["reality"] as? [String: Any])?["short_id"] as? String, "aa")
        XCTAssertEqual((tls["utls"] as? [String: Any])?["fingerprint"] as? String, "chrome")
        XCTAssertEqual(try proxy(in: configuration(yaml.replacingOccurrences(of: "udp: true", with: "udp: false"), mode: .proxy))["network"] as? String, "tcp")
        XCTAssertThrowsError(try configuration(yaml.replacingOccurrences(of: "udp: true", with: "unsupported: true"), mode: .proxy))
    }

    func testClashShadowsocksPreservesCipherAndPlugins() throws {
        let yaml = """
        - {name: SS fixture, type: ss, server: example.test, port: 8388, cipher: aes-128-gcm, password: fixture}
        """
        let out = try proxy(in: configuration(yaml, mode: .proxy))
        XCTAssertEqual(out["type"] as? String, "shadowsocks")
        XCTAssertEqual(out["method"] as? String, "aes-128-gcm")
        XCTAssertEqual(out["password"] as? String, "fixture")
        let plugin = yaml.replacingOccurrences(of: "password: fixture",
                                               with: "password: fixture, plugin: obfs, plugin-opts: {mode: http, host: example.org}")
        let withPlugin = try proxy(in: configuration(plugin, mode: .proxy))
        XCTAssertEqual(withPlugin["plugin"] as? String, "obfs-local")
        XCTAssertTrue((withPlugin["plugin_opts"] as? String)?.contains("mode=http") == true)
    }

    func testHTTPSRuleFeedReferencesEnforceDomainAndCIDRTypes() throws {
        let fixture = #"{"version":5,"rules":[{"domain_suffix":["example.net"]},{"domain":"www.example.org"}]}"#
        let feed = try HubTunnelRuleFeed(name: "site-feed", data: Data(fixture.utf8))
        let input = Data("trojan://fixture@example.test:443".utf8)
        let node = try XCTUnwrap(HubSubscriptionParser.parse(input).nodes.first)
        let data = try HubTunnelConfiguration.make(
            mode: .rules, node: node, customRules: "GEOSITE, site-feed, DIRECT", ruleFeeds: [feed]
        )
        let root = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let route = try XCTUnwrap(root["route"] as? [String: Any])
        let rules = try XCTUnwrap(route["rules"] as? [[String: Any]])
        let sets = try XCTUnwrap(route["rule_set"] as? [[String: Any]])
        XCTAssertEqual(rules[3]["rule_set"] as? [String], ["site-feed"])
        XCTAssertEqual(sets.first?["type"] as? String, "inline")
        XCTAssertThrowsError(try HubTunnelConfiguration.make(
            mode: .rules, node: node, customRules: "GEOIP, site-feed, DIRECT", ruleFeeds: [feed]
        ))
        XCTAssertThrowsError(try HubTunnelConfiguration.make(
            mode: .rules, node: node, customRules: "RULE-SET, missing, DIRECT", ruleFeeds: [feed]
        ))
        let sources = try HubTunnelRuleFeed.sources("site-feed=https://rules.example.net/geo.json?rev=2")
        XCTAssertEqual(sources.first?.name, "site-feed")
        XCTAssertThrowsError(try HubTunnelRuleFeed.sources("site-feed=http://example.net/feed"))
    }

    func testRuleFeedRejectsUnknownFieldsAndDuplicateKeys() {
        for fixture in [
            #"{"version":5,"rules":[{"domain_suffix":["example.net"],"action":"direct"}]}"#,
            #"{"version":5,"rules":[{"domain":"safe.net","domain":"example.net"}]}"#,
            #"{"version":5,"rules":[{"ip_cidr":"fd00::/233"}]}"#
        ] {
            XCTAssertThrowsError(try HubTunnelRuleFeed(name: "feed", data: Data(fixture.utf8)))
        }
    }

    func testVMessTCPHTTPHeaderAndClashHTTPOptsConvert() throws {
        let json = #"{"v":"2","ps":"VMess HTTP","add":"example.test","port":"32001","id":"a4f0665f-8f72-4f9b-b278-f61a2e85e567","aid":"0","net":"tcp","type":"http","host":"10086.cn","path":"/","tls":"","fp":"chrome"}"#
        let uri = "vmess://" + Data(json.utf8).base64EncodedString()
        let out = try proxy(in: configuration(uri, mode: .proxy))
        let transport = try XCTUnwrap(out["transport"] as? [String: Any])
        XCTAssertEqual(transport["type"] as? String, "http")
        XCTAssertEqual(transport["host"] as? [String], ["10086.cn"])
        let yaml = """
        proxies:
          - name: VMess HTTP
            type: vmess
            server: example.test
            port: 32001
            uuid: a4f0665f-8f72-4f9b-b278-f61a2e85e567
            alterId: 0
            cipher: auto
            udp: true
            network: http
            http-opts: {method: GET, path: [/], headers: {Host: [10086.cn]}}
        """
        let clashOut = try proxy(in: configuration(yaml, mode: .proxy))
        let clashTransport = try XCTUnwrap(clashOut["transport"] as? [String: Any])
        XCTAssertEqual(clashTransport["type"] as? String, "http")
        XCTAssertEqual(clashTransport["host"] as? [String], ["10086.cn"])
    }

    func testAnyTLSHysteria2AndTUICParamsConvert() throws {
        let anytls = try proxy(in: configuration("anytls://fixture@example.test:443?sni=example.org#AnyTLS", mode: .proxy))
        XCTAssertEqual(anytls["type"] as? String, "anytls")
        let hy2 = try proxy(in: configuration(
            "hysteria2://fixture@example.test:443?sni=example.org&obfs=salamander&obfs-password=fixture&up=50&down=100&mport=443-8443#HY2",
            mode: .proxy))
        XCTAssertEqual(hy2["up_mbps"] as? Int, 50)
        XCTAssertEqual(hy2["server_ports"] as? [String], ["443:8443"])
        let tuic = try proxy(in: configuration(
            "tuic://a4f0665f-8f72-4f9b-b278-f61a2e85e567:fixture@example.test:443?congestion_control=bbr&alpn=h3&udp_relay_mode=native#TUIC",
            mode: .proxy))
        XCTAssertEqual(tuic["congestion_control"] as? String, "bbr")
    }

    func testVMessFragmentAndURIFormTCPHTTPConvert() throws {
        let json = #"{"v":"2","ps":"VMess HTTP","add":"example.test","port":"32001","id":"a4f0665f-8f72-4f9b-b278-f61a2e85e567","aid":"0","net":"tcp","type":"http","host":"10086.cn","path":"/","tls":""}"#
        // A #remark fragment must not break base64-JSON conversion.
        let uri = "vmess://" + Data(json.utf8).base64EncodedString() + "#Remark"
        let transport = try XCTUnwrap(proxy(in: configuration(uri, mode: .proxy))["transport"] as? [String: Any])
        XCTAssertEqual(transport["type"] as? String, "http")
        XCTAssertEqual(transport["host"] as? [String], ["10086.cn"])
        // URI form with headerType=http (and a method hint) converts too.
        let uriForm = "vmess://a4f0665f-8f72-4f9b-b278-f61a2e85e567@example.test:32001?security=none&type=tcp&headerType=http&host=10086.cn&path=%2F&method=GET#VMess"
        let uriTransport = try XCTUnwrap(proxy(in: configuration(uriForm, mode: .proxy))["transport"] as? [String: Any])
        XCTAssertEqual(uriTransport["type"] as? String, "http")
        XCTAssertEqual(uriTransport["host"] as? [String], ["10086.cn"])
    }

    func testHysteria2ObfsNeverSilentlyDropped() throws {
        let gecko = try proxy(in: configuration(
            "hysteria2://fixture@example.test:443?sni=example.org&obfs=gecko&obfs-password=fixture#HY2", mode: .proxy))
        XCTAssertEqual((gecko["obfs"] as? [String: Any])?["type"] as? String, "gecko")
        for uri in [
            "hysteria2://fixture@example.test:443?sni=example.org&obfs=unknown&obfs-password=fixture#HY2",
            "hysteria2://fixture@example.test:443?sni=example.org&obfs=salamander#HY2"
        ] {
            XCTAssertThrowsError(try configuration(uri, mode: .proxy))
        }
    }

    func testClashEmptyStringsAndMergeConvert() throws {
        let yaml = """
        common: &common {type: trojan, port: 443, password: fixture, sni: '', flow: ''}
        proxies:
          - {<<: *common, name: Merged, server: example.test}
        """
        let out = try proxy(in: configuration(yaml, mode: .proxy))
        XCTAssertEqual(out["type"] as? String, "trojan")
        XCTAssertEqual(out["password"] as? String, "fixture")
        XCTAssertNil((out["tls"] as? [String: Any])?["server_name"])
        // Empty required credential still fails conversion.
        let emptyPassword = yaml.replacingOccurrences(of: "password: fixture", with: "password: ''")
        XCTAssertThrowsError(try configuration(emptyPassword, mode: .proxy))
    }

    private func configuration(_ raw: String, mode: HubTunnelMode) throws -> [String: Any] {
        let node = try XCTUnwrap(HubSubscriptionParser.parse(Data(raw.utf8)).nodes.first)
        let data = try HubTunnelConfiguration.make(mode: mode, node: node)
        return try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    private func proxy(in config: [String: Any]) throws -> [String: Any] {
        let outbounds = try XCTUnwrap(config["outbounds"] as? [[String: Any]])
        return try XCTUnwrap(outbounds.first(where: { $0["tag"] as? String == "proxy" }))
    }
}
