#!/bin/bash
# 配布物(dmg)を作る。手本は SimpleEqualizer の tools/make-release.sh。
#
# 1. Release でビルドする(生成物は、いつもの DerivedData に出る)。
# 2. できたアプリを build/release/stage/ に写し、自己署名の証明書で署名し直す。
#    開発用の証明書の署名には、個人の情報が入るので、そのまま配らない。
#    Folderlet はサンドボックスを使うので、署名し直すときに権限(Folderlet/Folderlet.entitlements)を付け直す。
#    Xcode がその場かぎりの署名で足す get-task-allow(デバッガをつなぐための権限)は、これで外れる。
# 3. アプリと、アプリケーションのフォルダへのショートカットと、開き方の案内(tools/dmg-guide.txt)を、dmg にまとめる。
# 4. 写したアプリを消し、macOS の登録からも外す。途中で失敗しても必ず行う
#    (同じ識別子のアプリが、macOS に余分に登録されないようにする)。
#
# 証明書の名前は、Config/Signing.xcconfig の RELEASE_SIGN_IDENTITY に書く。
# 使い方: tools/make-release.sh [xcodebuild に渡すビルドの設定 ...]
#   例: tools/make-release.sh CURRENT_PROJECT_VERSION=2
set -euo pipefail

cd "$(dirname "$0")/.."

fail() {
    echo "$1" >&2
    exit 1
}

# xcconfig から値を読む(前後の空白と、行の終わりの // のコメントを除く。最後に書いたものを使う)。
read_setting() {
    local file="$1" key="$2"
    [[ -f "$file" ]] || return 0
    sed -n "s/^[[:space:]]*$key[[:space:]]*=[[:space:]]*//p" "$file" \
        | sed -e 's/\r$//' -e 's://.*$::' -e 's/[[:space:]]*$//' | tail -n 1
}

identity=$(read_setting Config/Signing.xcconfig RELEASE_SIGN_IDENTITY)
[[ -n "$identity" ]] || fail "Config/Signing.xcconfig に RELEASE_SIGN_IDENTITY(配布物の署名に使う証明書の名前)がありません。"

# 署名に使える証明書の一覧(信頼されていて、期限の切れていないものだけ)。
identities=$(security find-identity -v -p codesigning)
matches=$(grep -cF "\"$identity\"" <<<"$identities" || true)
[[ "$matches" -ge 1 ]] || fail "キーチェーンに、署名に使える証明書「$identity」が見つかりません(信頼の設定と、期限を確かめてください)。"
[[ "$matches" -eq 1 ]] || fail "キーチェーンに、証明書「$identity」が $matches 個あります。1 個にしてください。"

# 配ってよい識別子(アプリのターゲットの設定。Config/App.xcconfig)。ビルドの結果と比べる。
public_id=$(read_setting Config/App.xcconfig PRODUCT_BUNDLE_IDENTIFIER)
[[ -n "$public_id" ]] || fail "Config/App.xcconfig に PRODUCT_BUNDLE_IDENTIFIER がありません。"

app_name=Folderlet
project=Folderlet.xcodeproj
scheme=Folderlet
entitlements=Folderlet/Folderlet.entitlements
[[ -f "$entitlements" ]] || fail "権限のファイル $entitlements がありません。"

# 配布物は、Intel と Apple シリコンの両方で動くように、特定の Mac を指定せずにビルドする。
# アプリに、開発している Mac のフォルダのパス(ユーザー名が入る)を残さないため、次の2つを指定する。
# - コードカバレッジ(テストの網羅率を測るしかけ)を外す。スキームの初期値では有効で、ソースのパスが入る。
# - DEPLOYMENT_POSTPROCESSING=YES で、アーカイブのときと同じように、実行ファイルからデバッグ用のシンボルを除く
#   (除かないと、ソースとビルドの途中のファイルのパスが残る)。デバッグ用の情報は、dSYM として別に残る。
build_args=(-project "$project" -scheme "$scheme" -configuration Release -destination "generic/platform=macOS"
    ENABLE_CODE_COVERAGE=NO CLANG_COVERAGE_MAPPING=NO DEPLOYMENT_POSTPROCESSING=YES)

settings=$(xcodebuild "${build_args[@]}" -showBuildSettings "$@")
setting() { sed -n "s/^ *$1 = //p" <<<"$settings" | head -n 1; }
products_dir=$(setting BUILT_PRODUCTS_DIR)
version=$(setting MARKETING_VERSION)
bundle_id=$(setting PRODUCT_BUNDLE_IDENTIFIER)
[[ -n "$products_dir" && -n "$version" ]] || fail "ビルドの設定(BUILT_PRODUCTS_DIR、MARKETING_VERSION)を読めませんでした。"
[[ "$bundle_id" == "$public_id" ]] || fail "アプリの識別子($bundle_id)が、Config/App.xcconfig の値($public_id)と違います。"

out_dir="build/release"
stage="$out_dir/stage"
app="$stage/$app_name.app"
dmg="$out_dir/$app_name-$version.dmg"
lsregister=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister

# 写したアプリを消し、macOS の登録からも外す。途中で失敗したときも行う。
cleanup() {
    if [[ -d "$app" ]]; then
        "$lsregister" -u "$app" 2>/dev/null || true
    fi
    rm -rf "$stage"
}
trap cleanup EXIT

echo "== Release でビルドする"
xcodebuild "${build_args[@]}" build -quiet "$@"

rm -rf "$stage" "$dmg"
mkdir -p "$stage"

echo "== 写して、自己署名の証明書で署名し直す"
ditto "$products_dir/$app_name.app" "$app"
# ファイルについた拡張属性を外してから署名する。
# macOS が管理する出どころの印(com.apple.provenance)は、dmg にまとめるときに付け直される。中身は番号だけで、個人の情報は入らない。
xattr -cr "$app"
codesign --force --sign "$identity" --entitlements "$entitlements" --timestamp=none "$app"
codesign --verify --strict "$app"

signed_id=$(codesign -dv "$app" 2>&1 | sed -n 's/^Identifier=//p')
[[ "$signed_id" == "$public_id" ]] || fail "署名したアプリの識別子($signed_id)が、配ってよい値($public_id)と違います。"

# 権限が、権限のファイルと同じかを確かめる(get-task-allow が残っていない、サンドボックスが付いている)。
# plist を、キーの順に並べた JSON にして比べる。
canonical() { plutil -convert json -o - - | python3 -I -c 'import json,sys; print(json.dumps(json.load(sys.stdin), sort_keys=True))'; }
signed_ent=$(codesign -d --entitlements - --xml "$app" 2>/dev/null | canonical || true)
expected_ent=$(canonical <"$entitlements")
[[ -n "$signed_ent" ]] || fail "署名したアプリの権限を読めませんでした。"
[[ "$signed_ent" == "$expected_ent" ]] || fail "署名したアプリの権限が、$entitlements と違います。"

# Intel と Apple シリコンの両方が入っているか。
archs=$(lipo -archs "$app/Contents/MacOS/$app_name")
[[ " $archs " == *" arm64 "* && " $archs " == *" x86_64 "* ]] || fail "アプリに、arm64 と x86_64 の両方が入っていません($archs)。"

# 開発している Mac のフォルダのパス(ユーザー名が入る)が、アプリに入っていないか。
for leak in "$HOME" "$(pwd -P)"; do
    if grep -rqaF "$leak" "$app"; then
        fail "アプリの中に、開発している Mac のフォルダのパスが入っています。配る前に、どのファイルに入っているかを調べてください。"
    fi
done

echo "== 署名の中身(個人の情報が入っていないかを確かめる)"
codesign -dvv "$app" 2>&1 | grep -E "^(Identifier|Authority|TeamIdentifier)="
codesign -d -r- "$app" 2>&1 | grep "designated"
echo "権限: $signed_ent"
echo "アーキテクチャ: $archs"

echo "== dmg にまとめる"
ln -s /Applications "$stage/Applications"
# 公証を受けていないので、開くときに macOS に止められる。開き方を、dmg を開いた人の目に入る場所に置く。
cp tools/dmg-guide.txt "$stage/はじめにお読みください - Read me first.txt"
hdiutil create -volname "$app_name $version" -srcfolder "$stage" -ov -format UDZO "$dmg" -quiet

echo "== できた: $dmg"
shasum -a 256 "$dmg"
