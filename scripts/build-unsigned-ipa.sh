#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "请先安装 XcodeGen: brew install xcodegen"
  exit 1
fi

xcodegen generate

BUILD_DIR="$ROOT_DIR/build"
ARCHIVE_PATH="$BUILD_DIR/WuShenMud.xcarchive"
PAYLOAD_DIR="$BUILD_DIR/Payload"
IPA_UNSIGNED="$BUILD_DIR/WuShenMud-unsigned.ipa"

rm -rf "$BUILD_DIR"
mkdir -p "$PAYLOAD_DIR"

xcodebuild archive \
  -project WuShenMud.xcodeproj \
  -scheme WuShenMud \
  -configuration Release \
  -destination "generic/platform=iOS" \
  -archivePath "$ARCHIVE_PATH" \
  CODE_SIGN_IDENTITY="" \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGNING_ALLOWED=NO \
  AD_HOC_CODE_SIGNING_ALLOWED=YES

cp -R "$ARCHIVE_PATH/Products/Applications/WuShenMud.app" "$PAYLOAD_DIR/"
(cd "$BUILD_DIR" && ditto -c -k --sequesterRsrc --keepParent Payload "$IPA_UNSIGNED")
echo "✅ 已生成免签安装包：$IPA_UNSIGNED"
