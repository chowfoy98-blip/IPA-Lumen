#!/usr/bin/env bash
# 把 .p12 和 .mobileprovision 转成 base64，贴到 GitHub Secrets
# 用法: bash scripts/make_cert_base64.sh cert.p12 profile.mobileprovision
set -euo pipefail

CERT="${1:-}"
PROFILE="${2:-}"

if [[ -z "$CERT" || -z "$PROFILE" ]]; then
  echo "用法: bash scripts/make_cert_base64.sh <cert.p12> <profile.mobileprovision>"
  exit 1
fi

echo "===== BUILD_CERTIFICATE_BASE64 ====="
base64 -i "$CERT" | tr -d '\n'
echo
echo
echo "===== BUILD_PROVISION_PROFILE_BASE64 ====="
base64 -i "$PROFILE" | tr -d '\n'
echo
echo
echo "===== 还需手动提供 ====="
echo "P12_PASSWORD      : 你导出 .p12 时设的密码"
echo "KEYCHAIN_PASSWORD : 随便一串（如 MyKeychainPass123）"
echo "APPLE_TEAM_ID     : developer.apple.com 右上角 Membership 里的 10 位 Team ID"
