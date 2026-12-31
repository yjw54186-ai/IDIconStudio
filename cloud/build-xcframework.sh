#!/usr/bin/env bash
# 用 SagerNet gomobile 把 NetworkHubTunnelCore(Go/sing-box)编成
# HubPacketFlow.xcframework,放到扩展 target 期望的位置。
# 版本钉法与上游 LilaShift 一致:Go 1.26.11、gomobile v0.1.13(go.mod 亦钉此版)。
# 仅在 macOS runner 上运行;本地 Linux 不执行。
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
core="$root/NetworkHub/NetworkHubTunnelCore"
out="$root/NetworkHub/NetworkHubPacketTunnel/HubPacketFlow.xcframework"


# build419:DawnUI 播放器内页注入 CodaCore 模块(用 Coda 内部播放/登录 API)。
# 本脚本在 workflow 克隆 CodaPkg 之后运行。CodaPkg 已克隆却缺注入目标/
# 补丁目标时必须报错:静默跳过会让 IDCodaBridge 编译报未定义符号,
# 或前台灵动岛抑制悄悄失效,都比在这里明确失败难查。
if [[ -d "$root/CodaPkg" ]]; then
  if [[ ! -f "$root/cloud/IDDawnPlayer.swift" || ! -d "$root/CodaPkg/Sources/Coda/Features" ]]; then
    echo "ERROR: IDDawnPlayer.swift 或 CodaPkg/Sources/Coda/Features 缺失,无法注入播放器内页" >&2
    exit 1
  fi
  cp "$root/cloud/IDDawnPlayer.swift" "$root/CodaPkg/Sources/Coda/Features/IDDawnPlayer.swift"
  echo "== IDDawnPlayer.swift 已注入 CodaCore"
fi

# build421 起:进软件不显示灵动岛播放——给 Coda NowPlaying 打前台抑制补丁
# (前台不发布 Now Playing,退后台/锁屏才发布;build422 修同步发布/
# 不写 stopped/回前台先撤岛,点灵动岛只回原页面不自动弹播放器)。
nowplaying="$root/CodaPkg/Sources/Coda/Core/Player/NowPlayingManager.swift"
if [[ -d "$root/CodaPkg" ]]; then
  if [[ ! -f "$nowplaying" || ! -f "$root/cloud/patch-coda-nowplaying.py" ]]; then
    echo "ERROR: NowPlayingManager.swift 或 patch-coda-nowplaying.py 缺失,前台抑制补丁无法应用" >&2
    exit 1
  fi
  python3 "$root/cloud/patch-coda-nowplaying.py" "$nowplaying"
fi

export GOTOOLCHAIN=local
go version
if [[ "$(go env GOVERSION)" != "go1.26.11" ]]; then
  echo "ERROR: 需要 Go 1.26.11(上游钉版),当前 $(go env GOVERSION)" >&2
  exit 1
fi

cd "$core"
go mod download
go mod verify

staging="$(mktemp -d)"
trap 'rm -rf "$staging"' EXIT
export GOBIN="$staging/tools"
mkdir -p "$GOBIN"
export PATH="$GOBIN:$PATH"
go install github.com/sagernet/gomobile/cmd/gomobile@v0.1.13
go install github.com/sagernet/gomobile/cmd/gobind@v0.1.13

# 构建标签与上游隧道脚本一致(gvisor/quic/utls/低内存等 sing-box 能力开关)。
tags='with_gvisor,with_quic,with_utls,with_low_memory,badlinkname,tfogo_checklinkname0'
# 只编真机 slice:产物是给真机重签的未签名 IPA,不需要模拟器 slice,省 CI 时间。
gomobile bind -target=ios -iosversion=26.0 -tags="$tags" \
  -trimpath -ldflags='-s -w -buildid=' \
  -o "$staging/HubPacketFlow.xcframework" .

rm -rf "$out"
mv "$staging/HubPacketFlow.xcframework" "$out"
echo "== HubPacketFlow.xcframework 就绪:"
find "$out" -maxdepth 2 -print
