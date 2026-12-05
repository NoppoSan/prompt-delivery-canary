#!/usr/bin/env bash
# ラッパー側で、返事の 1 行目と期待値を照合する例。
#
#   claude -p --resume "$SID" "$PROMPT" > reply.txt
#   scripts/check_canary.sh reply.txt [session_id]
#
# 期待値は hooks/session_start_canary.sh が書いた最後の行(session_id を渡せばその行)。
# hook は呼び出しの中で期待値を書くので、照合は返事を受け取った後にする。
#
# 終了コード: 0 一致 / 1 ANCHOR NONE(届いていない) / 2 版が違う(古い prompt が使われている)
#             3 その他の不一致(1 行目に ANCHOR が無い、カナリア語が違う) / 4 期待値が無い
set -u
reply="${1:--}"
sid="${2:-}"
dir="${CLAUDE_PROJECT_DIR:-$PWD}"
outdir="${SPEC_ANCHOR_CANARY_DIR:-$HOME/.cache/spec-anchor-canary}"
project="${SPEC_ANCHOR_PROJECT:-$(basename "$dir")}"
tsv="$outdir/$project.tsv"

first=$(head -n1 "$reply" | tr -d '\r' | sed 's/^[[:space:]]*//; s/[[:space:]]*$//; s/^`*//; s/`*$//')
if [ -n "$sid" ]; then
  want=$(awk -F'\t' -v s="$sid" '$2 == s' "$tsv" 2>/dev/null | tail -n1 | cut -f5)
else
  want=$(tail -n1 "$tsv" 2>/dev/null | cut -f5)
fi

if [ -z "$want" ]; then
  echo "check_canary: 期待値が無い($tsv)。SessionStart の hook は動いたか" >&2; exit 4
fi
if [ "$first" = "$want" ]; then
  echo "OK: $first"; exit 0
fi
if [ "$first" = "ANCHOR NONE" ]; then
  echo "NG(未着): got '$first' want '$want'" >&2; exit 1
fi
want_ver=$(printf '%s' "$want" | cut -d' ' -f2)
got_ver=$(printf '%s' "$first" | awk '$1 == "ANCHOR" {print $2}')
if [ -n "$got_ver" ] && [ "$got_ver" != "$want_ver" ]; then
  echo "NG(版が違う): got '$first' want '$want'" >&2; exit 2
fi
echo "NG: got '$first' want '$want'" >&2; exit 3
