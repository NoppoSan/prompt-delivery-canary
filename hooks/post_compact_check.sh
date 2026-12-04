#!/usr/bin/env bash
# PostCompact(manual|auto)
# compact_summary の長さを測り、閾値未満なら警告を stderr とログに出す。
# PostCompact は文脈に何も足せないので、ここでは記録と警告だけを受け持つ。
#
# 想定している障害: 要約の依頼をモデルが断り、短い断り文が要約の位置に保存される。
# 作者の環境では断り文が約 1,000 字、言い回しを変えて圧縮し直した時の要約は 6,608 字だった。
# また、pre_compact_recite.sh で要約に指示を足すと、断りが増えるおそれもある(未検証)。
# その場合の受け皿も兼ねる。
# 短い会話の要約は正常でも短い(試験では haiku で 3,479〜3,595 字)。閾値は自分の環境の
# 正常な要約の長さを見て決める。-p で呼ぶ時、ここの stderr は返事には出ないのでログを見る。
#
# 環境変数
#   SPEC_ANCHOR_MIN_SUMMARY  閾値の字数(既定: 2000)
#   SPEC_ANCHOR_CANARY_DIR   ログを書くフォルダ(既定: $HOME/.cache/spec-anchor-canary)
#   SPEC_ANCHOR_PROJECT      ログの名前(既定: プロジェクトのフォルダ名)
set -u

input=$(cat)
dir="${CLAUDE_PROJECT_DIR:-$PWD}"
outdir="${SPEC_ANCHOR_CANARY_DIR:-$HOME/.cache/spec-anchor-canary}"
project="${SPEC_ANCHOR_PROJECT:-$(basename "$dir")}"
min="${SPEC_ANCHOR_MIN_SUMMARY:-2000}"
log="$outdir/$project.compact.log"
mkdir -p "$outdir"

# 字数(コードポイント数)を数える。JSON の文字列なので sed では正しく数えられない
if command -v jq >/dev/null 2>&1; then
  read -r len trig sid < <(printf '%s' "$input" |
    jq -r '[(.compact_summary // "" | length), (.trigger // "unknown"), (.session_id // "unknown")] | @tsv')
elif command -v python3 >/dev/null 2>&1; then
  read -r len trig sid < <(printf '%s' "$input" | python3 -c '
import json, sys
d = json.load(sys.stdin)
print(len(d.get("compact_summary") or ""), d.get("trigger") or "unknown", d.get("session_id") or "unknown", sep="\t")')
else
  echo "post_compact_check: jq も python3 も無いので要約の長さを測れない" >&2
  printf '%s\tunknown\tunknown\t-\tNOMEASURE\n' "$(date -Iseconds)" >> "$log"
  exit 0
fi

if [ "$len" -lt "$min" ]; then
  status=SHORT
  echo "post_compact_check: 要約が ${len} 字しかない(閾値 ${min})。断り文が要約に入った可能性がある。session=$sid" >&2
else
  status=OK
fi
# 列: 時刻 / session_id / trigger / 字数 / 判定
printf '%s\t%s\t%s\t%s\t%s\n' "$(date -Iseconds)" "$sid" "$trig" "$len" "$status" >> "$log"
exit 0
