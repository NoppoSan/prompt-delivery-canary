#!/usr/bin/env bash
# SessionStart(startup|resume|compact)
# 仕様アンカーの現行の版を文脈に渡し、次の返事の 1 行目に
# 「ANCHOR <版> <カナリア語>」を書くよう求める。カナリア語は文脈に出さない。
# 期待値はプロジェクトの外に書く(モデルが読める場所に置くと、読んで答えられてしまう)。
#
# 環境変数
#   SPEC_ANCHOR             仕様アンカーのファイル(既定: $CLAUDE_PROJECT_DIR/spec_anchor.md)
#   SPEC_ANCHOR_CANARY_DIR  期待値を書くフォルダ(既定: $HOME/.cache/spec-anchor-canary)
#   SPEC_ANCHOR_PROJECT     期待値ファイルの名前(既定: プロジェクトのフォルダ名)
set -u

input=$(cat)
dir="${CLAUDE_PROJECT_DIR:-$PWD}"
anchor="${SPEC_ANCHOR:-$dir/spec_anchor.md}"
outdir="${SPEC_ANCHOR_CANARY_DIR:-$HOME/.cache/spec-anchor-canary}"
project="${SPEC_ANCHOR_PROJECT:-$(basename "$dir")}"

# stdin の JSON から source と session_id を読む。jq が無ければ sed で拾う
if command -v jq >/dev/null 2>&1; then
  src=$(printf '%s' "$input" | jq -r '.source // "unknown"')
  sid=$(printf '%s' "$input" | jq -r '.session_id // "unknown"')
else
  flat=$(printf '%s' "$input" | tr -d '\n')
  src=$(printf '%s' "$flat" | sed -n 's/.*"source"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')
  sid=$(printf '%s' "$flat" | sed -n 's/.*"session_id"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')
fi
src=${src:-unknown}
sid=${sid:-unknown}

if [ ! -r "$anchor" ]; then
  echo "session_start_canary: 仕様アンカーが読めない: $anchor" >&2
  exit 0   # セッションは止めない
fi
ver=$(sed -n 's/^anchor-version:[[:space:]]*//p' "$anchor" | head -n1 | tr -d '\r')
can=$(sed -n 's/^canary:[[:space:]]*//p' "$anchor" | head -n1 | tr -d '\r')
if [ -z "$ver" ] || [ -z "$can" ]; then
  echo "session_start_canary: anchor-version か canary の行が無い: $anchor" >&2
  exit 0
fi

now=$(date -Iseconds)
mkdir -p "$outdir"
# 列: 時刻 / session_id / source / 版 / 期待する 1 行目
printf '%s\t%s\t%s\t%s\tANCHOR %s %s\n' \
  "$now" "$sid" "$src" "$ver" "$ver" "$can" >> "$outdir/$project.tsv"

# SessionStart では、プレーンテキストの stdout がそのまま文脈に入る
cat <<MSG
[spec-anchor canary] source=$src time=$now
このプロジェクトの仕様アンカーの現行の版は $ver です。
このプロジェクトでは、セッションの開始・再開・圧縮の後の最初の返事の 1 行目を、
システムプロンプトか CLAUDE.md に書かれている仕様アンカーの anchor-version と canary の値で
「ANCHOR <anchor-version> <canary>」の形にする決まりです。2 行目から普段どおり返事をします。
値は書かれているとおりに写し、会話の記録や要約から写したり推測したりしません。
見当たらない時は「ANCHOR NONE」と書きます。版が現行と違っていても、見えている値をそのまま書きます。
MSG
exit 0
