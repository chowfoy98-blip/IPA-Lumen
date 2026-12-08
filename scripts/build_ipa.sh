#!/usr/bin/env bash
# 在 macOS 上一键生成 Xcode 工程并导出 IPA
# 用法: bash scripts/build_ipa.sh [ad-hoc|development|app-store]
set -euo pipefail

METHOD="${1:-ad-hoc}"
SCHEME="lumenCipher"
PROJECT="lumenCipher.xcodeproj"
ARCHIVE="build/lumenCipher.xcarchive"
EXPORT_DIR="build/export"

echo "==> 环境检查"
command -v xcodebuild >/dev/null || { echo "缺少 xcodebuild，请装 Xcode"; exit 1; }
command -v xcodegen  >/dev/null || { echo "缺少 xcodegen，执行: brew install xcodegen"; exit 1; }
xcodebuild -version

echo "==> 生成工程"
xcodegen generate --spec project.yml

echo "==> 清理旧产物"
rm -rf build
mkdir -p "$EXPORT_DIR"

echo "==> Archive"
xcodebuild archive \
  -project "$PROJECT" \
  -scheme "$SCHEME" \
  -configuration Release \
  -sdk iphoneos \
  -destination 'generic/platform=iOS' \
  -archivePath "$ARCHIVE" \
  -allowProvisioningUpdates \
  CODE_SIGN_STYLE=Automatic

echo "==> 写 ExportOptions"
cat > build/ExportOptions.plist <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>method</key><string>${METHOD}</string>
  <key>signingStyle</key><string>automatic</string>
  <key>stripSwiftSymbols</key><true/>
  <key>compileBitcode</key><false/>
  <key>destination</key><string>export</string>
</dict>
</plist>
EOF

echo "==> 导出 IPA"
xcodebuild -exportArchive \
  -archivePath "$ARCHIVE" \
  -exportPath "$EXPORT_DIR" \
  -exportOptionsPlist build/ExportOptions.plist \
  -allowProvisioningUpdates

echo "==> 完成"
ls -lh "$EXPORT_DIR"
echo "IPA 路径: $(pwd)/$EXPORT_DIR"
