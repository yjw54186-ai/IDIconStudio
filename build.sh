#!/bin/bash
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
CLANG=${CLANG:-/usr/lib/llvm-23/bin/clang}
# legacy.min:最低系统参数化,默认26.0正式版行为不变;兼容版 MIN_IOS=16.0
MIN_IOS=${MIN_IOS:-26.0}
case "$MIN_IOS" in
  16.0|17.0|18.0|26.0) ;;
  *) echo "ERROR: MIN_IOS 只支持 16.0/17.0/18.0/26.0,收到 $MIN_IOS"; exit 1 ;;
esac
echo "== MIN_IOS=$MIN_IOS"
OUT="$HERE/build"
APP="$OUT/Payload/ContainerExporter.app"
rm -rf "$OUT"; mkdir -p "$APP"

echo "== 1. 编译"
"$CLANG" -target arm64-apple-ios${MIN_IOS} -isysroot "$HERE/sdk" \
  -fobjc-runtime=ios-15.0 -fno-objc-arc -fno-exceptions -fno-rtti \
  -Os -Wall -Wno-unused-function -c "$HERE/src/main.m" -o "$OUT/main.o"
"$CLANG" -target arm64-apple-ios${MIN_IOS} -isysroot "$HERE/sdk" \
  -fno-exceptions -fno-rtti -Os -Wall \
  -c "$HERE/src/data/ids_store.c" -o "$OUT/ids_store.o"
# framework.big CEKit静态大框架 libCEKit.a(评审:动态框架NO-GO签名风险)
"$CLANG" -target arm64-apple-ios${MIN_IOS} -isysroot "$HERE/sdk" \
  -fno-exceptions -fno-rtti -Os -Wall \
  -c "$HERE/src/core/ce_kit.c" -o "$OUT/ce_kit.o"
ar rcs "$OUT/libCEKit.a" "$OUT/ce_kit.o"
# DualAIChat 消息核心:独立编译单元(DA 前缀类,宿主经 C API 挂载)
DA_OBJS=""
for f in "$HERE"/src/dualchat/DA*.m; do
  o="$OUT/$(basename "$f" .m).o"
  "$CLANG" -target arm64-apple-ios${MIN_IOS} -isysroot "$HERE/sdk" \
    -I "$HERE/src/dualchat/headers" -I "$HERE/src/dualchat" \
    -fobjc-runtime=ios-15.0 -fno-objc-arc -fno-exceptions \
    -Os -Wall -Wno-unused-function -c "$f" -o "$o"
  DA_OBJS="$DA_OBJS $o"
done

# ai.db92 主App真链接NetworkExtension(此前只dlopen,类注册靠运行时碰运气):
# SDK无NE桩,链接前先生成最小tbd,主App与扩展共用
mkdir -p "$OUT/NetworkExtension.framework"
cat > "$OUT/NetworkExtension.framework/NetworkExtension.tbd" <<'TBDEOF'
--- !tapi-tbd
tbd-version: 4
targets: [ arm64-ios ]
install-name: '/System/Library/Frameworks/NetworkExtension.framework/NetworkExtension'
current-version: 1
compatibility-version: 1
exports:
  - targets: [ arm64-ios ]
    symbols: [ _OBJC_CLASS_$_NEPacketTunnelProvider, _OBJC_METACLASS_$_NEPacketTunnelProvider ]
...
TBDEOF
mkdir -p "$OUT/WebKit.framework"
cat > "$OUT/WebKit.framework/WebKit.tbd" <<'TBDEOF'
--- !tapi-tbd
tbd-version: 4
targets: [ arm64-ios ]
install-name: '/System/Library/Frameworks/WebKit.framework/WebKit'
current-version: 1
compatibility-version: 1
exports:
  - targets: [ arm64-ios ]
    symbols: [ _OBJC_CLASS_$_WKWebView, _OBJC_METACLASS_$_WKWebView, _OBJC_CLASS_$_WKWebViewConfiguration, _OBJC_METACLASS_$_WKWebViewConfiguration, _OBJC_CLASS_$_WKUserContentController, _OBJC_METACLASS_$_WKUserContentController, _OBJC_CLASS_$_WKUserScript, _OBJC_METACLASS_$_WKUserScript, _OBJC_CLASS_$_WKWebsiteDataStore, _OBJC_METACLASS_$_WKWebsiteDataStore ]
...
TBDEOF
echo "== 2. 链接"
"$CLANG" -target arm64-apple-ios${MIN_IOS} -isysroot "$HERE/sdk" \
  -fuse-ld=lld "$OUT/main.o" "$OUT/ids_store.o" "$OUT/libCEKit.a" $DA_OBJS \
  -F "$OUT" -F "$HERE/sdk/System/Library/Frameworks" \
  -framework UIKit -framework Foundation -Wl,-needed_framework,NetworkExtension -Wl,-needed_framework,WebKit -lobjc -lsqlite3 \
  -Wl,-platform_version,ios,${MIN_IOS},27.0 \
  -Wl,-u,_ce_kit_version -Wl,-u,_ce_kit_motion_duration -Wl,-u,_ce_kit_particle_budget -Wl,-u,_ce_kit_layout_columns -Wl,-u,_ce_kit_spring -Wl,-u,_ids_store_open -Wl,-u,_ids_store_close -Wl,-u,_ids_store_last_error -Wl,-u,_ids_store_schema_version -Wl,-u,_ids_store_checkpoint -Wl,-u,_ids_store_begin -Wl,-u,_ids_store_commit -Wl,-u,_ids_store_rollback -Wl,-u,_ids_kv_set -Wl,-u,_ids_kv_get -Wl,-u,_ids_kv_delete -Wl,-u,_ids_id_upsert -Wl,-u,_ids_id_delete -Wl,-u,_ids_id_count -Wl,-u,_ids_id_list -Wl,-u,_ids_selection_save -Wl,-u,_ids_selection_list -Wl,-u,_ids_selection_load -Wl,-u,_ids_selection_delete -Wl,-u,_ids_binding_set -Wl,-u,_ids_binding_list -Wl,-u,_ids_binding_clear_pack -Wl,-u,_ids_chat_cache_set -Wl,-u,_ids_chat_cache_get -Wl,-u,_ids_chat_cache_clear -Wl,-u,_ids_conv_name_set -Wl,-u,_ids_conv_name_get -Wl,-u,_ids_hidden_add -Wl,-u,_ids_hidden_contains -Wl,-u,_ids_hidden_clear -Wl,-u,_ids_migration_done -Wl,-u,_ids_migration_mark -Wl,-u,_ids_id_delete_bid -Wl,-u,_ids_id_exists -Wl,-u,_ids_id_exists_bid -Wl,-u,_ids_id_clear -Wl,-u,_ids_selection_clear_all -Wl,-u,_ids_binding_delete -Wl,-u,_ids_binding_delete_icon -Wl,-u,_ids_chat_cache_list -Wl,-u,_ids_conv_name_delete -Wl,-u,_ids_conv_name_clear_all -Wl,-u,_ids_conv_name_list -Wl,-u,_ids_hidden_clear_hash -Wl,-u,_ids_hidden_list \
  -Wl,-undefined,dynamic_lookup \
  -Wl,-no_fixup_chains \
  -Wl,-dead_strip \
  -o "$APP/ContainerExporter"

echo "== 3. 组装 app"
cp "$HERE/src/Info.plist" "$APP/Info.plist"
# build431: Info.plist 版本变量展开(与 cloud/project.yml 同源,本地包不带字面量)
python3 - "$APP/Info.plist" "$HERE/cloud/project.yml" <<'PYEOF'
import re,sys
p,y=sys.argv[1],sys.argv[2]; s=open(p).read(); t=open(y).read()
mv=re.search(r'MARKETING_VERSION:\s*"?([\d.]+)"?',t).group(1)
cv=re.search(r'CURRENT_PROJECT_VERSION:\s*"?(\d+)"?',t).group(1)
s=s.replace('$(MARKETING_VERSION)',mv).replace('$(CURRENT_PROJECT_VERSION)',cv)
assert '$(' not in s, 'unexpanded plist variable'
open(p,'w').write(s)
PYEOF
# legacy.min:MinimumOSVersion 只写 app 副本,源 Info.plist 默认26.0不动
if [ "$MIN_IOS" != "26.0" ]; then
  python3 - "$APP/Info.plist" "$MIN_IOS" <<'PYEOF'
import re,sys
p,v=sys.argv[1],sys.argv[2]; s=open(p).read()
s2=re.sub(r'(<key>MinimumOSVersion</key>\s*<string>)[^<]+(</string>)', r'\g<1>'+v+r'\g<2>', s, count=1)
assert s2!=s and ('<string>'+v+'</string>') in s2
open(p,'w').write(s2)
PYEOF
fi
grep -A1 MinimumOSVersion "$APP/Info.plist" | grep -q "<string>$MIN_IOS</string>" \
  || { echo "ERROR: MinimumOSVersion 与 MIN_IOS=$MIN_IOS 不一致"; exit 1; }
printf 'APPL????' > "$APP/PkgInfo"
if [ -f "$HERE/src/AppIcon60x60@2x.png" ]; then
  cp "$HERE/src/AppIcon60x60@2x.png" "$APP/AppIcon60x60@2x.png"
  cp "$HERE/src/AppIcon60x60@3x.png" "$APP/AppIcon60x60@3x.png"
fi
# build422 主题色 alternate icons(Info.plist CFBundleAlternateIcons 声明的 loose 文件)
for f in "$HERE"/src/IDStudioIcon*60x60@*x.png; do
  [ -f "$f" ] && cp "$f" "$APP/$(basename "$f")"
done
# 背景波点 + 内置图标素材包（首次启动自动释放到 Documents/图标包/）
# 包内文件名一律纯英文：中文名无 UTF-8 标记时签名工具解包乱码、判定包损坏
cp "$HERE/src/builtin-icons.zip" "$APP/builtin-icons.zip"
# 作者联系方式小图标
[ -f "$HERE/src/ic_qq.png" ] && cp "$HERE/src/ic_qq.png" "$APP/ic_qq.png"
# 开屏推倒重来:旧版12张App散开图标素材不再进包(高级液态玻璃铭牌零图片素材)
[ -f "$HERE/src/ic_coolapk.png" ] && cp "$HERE/src/ic_coolapk.png" "$APP/ic_coolapk.png"
[ -f "$HERE/src/ic_qq_group.png" ] && cp "$HERE/src/ic_qq_group.png" "$APP/ic_qq_group.png"
# P4:内置种子已编译期转 C 数组(20b-seed-data.inc.m),包内不再带种子 json。
# src/*.json 只作生成源;打包前核对生成物与源逐字段一致。
python3 "$HERE/tools/gen-seed-data.py" --check > /dev/null || { echo "ERROR: 种子生成物与 JSON 不一致,先跑 tools/gen-seed-data.py"; exit 1; }
cp "$HERE/src/muse-avatar.png" "$APP/muse-avatar.png" # Muse官方头像(非主题装饰)
# build375 最开始设计图壁纸背景进包
cp "$HERE"/src/dualchat/bridge-*.js "$APP/"
cp "$HERE/src/dualchat/pyrun.js" "$APP/" # build348 Python本地解释器
# 非 Muse 助手官方图标(商店官方 artwork,除 Muse 外统一头像)
if [ -d "$HERE/src/aiicons" ]; then mkdir -p "$APP/aiicons"; cp "$HERE"/src/aiicons/*.png "$APP/aiicons/"; fi
# 系统应用真实图标（61张，随包）
if [ -d "$HERE/src/sysicons" ]; then mkdir -p "$APP/sysicons"; cp "$HERE"/src/sysicons/*.png "$APP/sysicons/"; fi
if ls "$HERE"/src/sysicons-dark/*.png >/dev/null 2>&1; then mkdir -p "$APP/sysicons-dark"; cp "$HERE"/src/sysicons-dark/*.png "$APP/sysicons-dark/"; fi
# 2.5:发现页已删,disc 方案资源不再进包

# 2.7 WebUI:src/webui 整目录进包 .app/webui(38 壳 loadFileURL 加载;
# 目录不存在不报错,壳自动停用走原生界面)。包内文件名须纯 ASCII,
# 下方非 ASCII 校验会拦;category-apps.json 放 webui/ 内不触发包根种子校验。
if [ -d "$HERE/src/webui" ]; then
  rm -rf "$APP/webui"; mkdir -p "$APP/webui"
  cp -R "$HERE/src/webui/." "$APP/webui/"
  echo "== webui 已进包: $(find "$APP/webui" -type f | wc -l) 个文件"
else
  echo "== 无 src/webui,跳过 WebUI 进包(原生界面照常)"
fi

echo "== 3b. 2.7 本地包不含隧道扩展(Network Hub 云编译接入)"
echo "== 4. 打包前校验（防呆：签名工具不弹安装的根源）"
grep -A1 CFBundleInfoDictionaryVersion "$APP/Info.plist" | grep -q '<string>6.0</string>' \
  || { echo "ERROR: CFBundleInfoDictionaryVersion 必须是 6.0"; exit 1; }
if find "$APP" -print | LC_ALL=C grep -q '[^ -~]'; then
  echo "ERROR: 包内出现非 ASCII 文件名:"; find "$APP" -print | LC_ALL=C grep '[^ -~]'; exit 1
fi
[ "$(ls "$APP/sysicons" | wc -l)" -eq 61 ] || { echo "ERROR: sysicons 不是 61 张"; exit 1; }
[ ! -e "$APP/category-apps.json" ] && [ ! -e "$APP/company-apps.json" ] || { echo "ERROR: 种子 json 不应进包(P4 编译期种子)"; exit 1; }
[ -s "$APP/muse-avatar.png" ] || { echo "ERROR: muse-avatar.png 缺失"; exit 1; }
[ "$(ls "$APP/aiicons" | wc -l)" -eq 5 ] || { echo "ERROR: aiicons 不是 5 张官方图标"; exit 1; }
# ai.db92 线路修:NEProxySettings/MTU 选择子全大写段,写错扩展崩溃自动关
python3 - "$APP/ContainerExporter" <<'PYEOF' || { echo "ERROR: 主App没真链接NetworkExtension ai.db92"; exit 1; }
import struct,sys
d=open(sys.argv[1],'rb').read(); ncmds=struct.unpack_from('<I',d,16)[0]; off=32; libs=[]
for _ in range(ncmds):
    cmd,size=struct.unpack_from('<II',d,off)
    if cmd in (0xc,0x80000018,0x8000001f):
        nameoff=struct.unpack_from('<I',d,off+8)[0]
        libs.append(d[off+nameoff:off+size].split(b'\0')[0].decode())
    off+=size
assert any('NetworkExtension.framework/NetworkExtension' in x for x in libs), libs
PYEOF
cd "$OUT"
zip -qry "$OUT/ContainerExporter-unsigned.ipa" Payload
echo "== 完成: $OUT/ContainerExporter-unsigned.ipa"
ls -lh "$OUT/ContainerExporter-unsigned.ipa"
