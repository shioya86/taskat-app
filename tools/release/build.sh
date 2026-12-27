#!/bin/bash
#
# Taskat を Release の構成でビルドし、GitHub の Release に添える zip を作る。
#
# 使い方：tools/release/build.sh 1.0.0
#
# 作るもの（build/release/ の下）：
#   Taskat-<版番号>.zip         Taskat.app をまとめたもの
#   Taskat-<版番号>.zip.sha256  zip のチェックサム
#
# 署名は、その場限りの署名（ad-hoc）にする。公証はしない。
# 配るアプリに手元の絶対パスが残らないよう、シンボルを取り除き、ソースのパスを相対にする。

set -euo pipefail

fail() {
    echo "エラー：$*" >&2
    exit 1
}

version="${1:-}"
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || fail "版番号を X.Y.Z の形で指定してください（例：tools/release/build.sh 1.0.0）。"

root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$root"

# main の最新から、手を加えていない状態でビルドする。
[[ "$(git branch --show-current)" == "main" ]] || fail "main に切り替えてから実行してください。"
[[ -z "$(git status --porcelain)" ]] || fail "コミットしていない変更があります。"
git fetch --quiet origin main
[[ "$(git rev-parse HEAD)" == "$(git rev-parse origin/main)" ]] || fail "main が origin/main と一致していません。git pull で最新にしてください。"
if git rev-parse --quiet --verify "refs/tags/v$version" > /dev/null; then
    fail "タグ v$version はすでにあります。"
fi

# アプリの版番号（MARKETING_VERSION）が、指定した版番号と一致するかを確かめる。
project_version="$(xcodebuild -project Taskat.xcodeproj -scheme Taskat -configuration Release -showBuildSettings 2> /dev/null \
    | awk '$1 == "MARKETING_VERSION" { print $3; exit }')"
[[ "$project_version" == "$version" ]] || fail "アプリの版番号（$project_version）が、指定した版番号（$version）と一致しません。"

out="$root/build/release"
rm -rf "$out"
mkdir -p "$out"

echo "ビルドしています（Release）…"
xcodebuild -project Taskat.xcodeproj -scheme Taskat -configuration Release -destination 'generic/platform=macOS' \
    -derivedDataPath "$out/DerivedData" \
    CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= \
    DEPLOYMENT_POSTPROCESSING=YES STRIP_INSTALLED_PRODUCT=YES STRIP_STYLE=non-global \
    OTHER_SWIFT_FLAGS="\$(inherited) -file-prefix-map $root=." \
    build > "$out/build.log" 2>&1 || fail "ビルドに失敗しました。$out/build.log を見てください。"

app="$out/DerivedData/Build/Products/Release/Taskat.app"
built_version="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$app/Contents/Info.plist")"
[[ "$built_version" == "$version" ]] || fail "ビルドしたアプリの版番号（$built_version）が、$version ではありません。"
codesign --verify --deep --strict "$app" || fail "アプリの署名を確かめられませんでした。"
# 手元の絶対パスが、配るアプリに残っていないことを確かめる。
if LC_ALL=C grep -a -q -F "$root" -r "$app"; then
    fail "アプリに手元のパス（$root）が残っています。"
fi

zip="Taskat-$version.zip"
ditto -c -k --sequesterRsrc --keepParent "$app" "$out/$zip"
(cd "$out" && shasum -a 256 "$zip" > "$zip.sha256")

echo "できました。"
echo "  $out/$zip"
echo "  $out/$zip.sha256"
