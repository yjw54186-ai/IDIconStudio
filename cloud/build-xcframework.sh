#!/usr/bin/env bash
# 用 SagerNet gomobile 把 NetworkHubTunnelCore(Go/sing-box)编成
# HubPacketFlow.xcframework,放到扩展 target 期望的位置。
# 版本钉法与上游 LilaShift 一致:Go 1.26.11、gomobile v0.1.13(go.mod 亦钉此版)。
# 仅在 macOS runner 上运行;本地 Linux 不执行。
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
core="$root/NetworkHub/NetworkHubTunnelCore"
out="$root/NetworkHub/NetworkHubPacketTunnel/HubPacketFlow.xcframework"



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
