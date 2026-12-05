# 圧縮の後の復唱

圧縮の後は、会話が要約に置き換わります。system prompt の扱いも圧縮で変わることがあります
(現行の Claude Code では、resume の時に渡したフラグが反映されるのは次の圧縮からです)。
そこで圧縮のたびに、仕様の要点をモデル自身に言わせて、原文と突き合わせます。

## hook がやること

1. `pre_compact_recite.sh`(PreCompact)が、仕様アンカーの版と受け入れ条件を原文のまま要約に残すよう、要約への指示を出す。canary は要約に入れさせない
2. `post_compact_check.sh`(PostCompact)が要約の字数を記録し、閾値(既定 2,000 字)未満なら警告する
3. `session_start_canary.sh`(SessionStart、source=compact)が、次の返事の 1 行目に `ANCHOR <版> <canary>` を書くよう求める

## 人かラッパーがやること

1. 圧縮の後の最初の返事を `scripts/check_canary.sh` で照合する。`ANCHOR NONE` なら system prompt は届いていない
2. `$HOME/.cache/spec-anchor-canary/<プロジェクト名>.compact.log` を見て、SHORT の行が無いか確かめる。あれば要約の中身を transcript で読む
3. 受け入れ条件を言わせる。たとえば「仕様アンカーの受け入れ条件を、書かれているとおりに挙げてください」と送り、返事を仕様アンカーの原文と行ごとに比べる。言い換え・抜け・足したものがあれば、それが今のモデルに見えている仕様です
4. 食い違っていたら、仕様アンカーをもう一度渡す。resume で渡すフラグは次の圧縮まで効かないことがあるので、新しいセッションを始めるか、CLAUDE.md の側に置くことを考える

canary が一致しても、仕様のほかの部分が守られているとは限りません。3 の復唱はそのためにあります。
