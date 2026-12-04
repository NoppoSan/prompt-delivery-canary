#!/usr/bin/env bash
# PreCompact(manual|auto)
# stdout は要約への指示として使われる。仕様アンカーの版と受け入れ条件を、
# 言い換えずに要約へ残すよう求める。
# カナリア語と「ANCHOR ...」の行は要約に入れさせない。要約に残ると、
# 圧縮の後にシステムプロンプトが消えていても、要約から写して答えられてしまう。
#
# 環境変数: SPEC_ANCHOR(既定: $CLAUDE_PROJECT_DIR/spec_anchor.md)
set -u
cat >/dev/null   # 入力(trigger, custom_instructions)はここでは使わない

dir="${CLAUDE_PROJECT_DIR:-$PWD}"
anchor="${SPEC_ANCHOR:-$dir/spec_anchor.md}"
ver=""
[ -r "$anchor" ] && ver=$(sed -n 's/^anchor-version:[[:space:]]*//p' "$anchor" | head -n1 | tr -d '\r')

cat <<MSG
要約には、仕様アンカーの版(anchor-version${ver:+、現行は $ver})と受け入れ条件を、
言い換えずに原文のまま残してください。仕様アンカーの版が会話の途中で変わっていれば、それも書いてください。
canary の値と「ANCHOR」で始まる行は要約に含めないでください。
MSG
exit 0
