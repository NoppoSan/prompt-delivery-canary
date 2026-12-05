# prompt-delivery-canary

> A small set of Claude Code hooks and templates for checking that your system prompt actually reaches the model in long-running, resumed sessions.
> It plants a version string and a canary word in the prompt file, and asks the model to repeat them after every start, resume and compaction.
> Written after a wrapper passed its system-prompt file only to new sessions, and nobody noticed for 96 days.

エージェントの実行環境には、どれにも、指示がモデルに届くまでの経路があります。その経路はエラーを出さずに止まることがあります。この原則は実行環境を選びません。ただ、このリポジトリの実装は Claude Code の hooks(SessionStart / PreCompact / PostCompact)用です。ほかの実行環境では試していないので、言えるのは「考え方は移せる」までです。

動作確認環境: Claude Code 2.1.337 で確認(2.1.332 でも確認済み)。PostCompact などの hook は古いバージョンには無い場合がある。

原則はエージェントに依存しないが、この検証器は Claude Code 用。ほかのエージェント向けのアダプタは Issue で相談歓迎。

## 導入(プラグイン)

```bash
claude plugin marketplace add NoppoSan/prompt-delivery-canary
claude plugin install prompt-delivery-canary@prompt-delivery-canary
```

3 つの hook(SessionStart・PreCompact・PostCompact)が有効になり、導入と故障の切り分けを手伝うスキル `/prompt-delivery-canary:canary-doctor` が入ります。照合をするのは hook と `bin/check_canary.sh` で、スキルは判定をしません。既定ではユーザー全体(user scope)に入ります。一つのプロジェクトだけで使うなら `--scope project` を付けます。

入れた後に、仕様アンカーを書いて環境変数 `SPEC_ANCHOR` で場所を教えます(下の「使い方」の 2・3 と、環境変数の表)。`examples/settings.json` で手で hook を登録している場合は、プラグインと重ねると hook が 2 回動くので、どちらか一方にしてください。

試すだけなら、入れずに 1 回だけ読み込むこともできます。

```bash
git clone https://github.com/NoppoSan/prompt-delivery-canary
claude --plugin-dir ./prompt-delivery-canary
```

バージョンの履歴は [CHANGELOG.md](CHANGELOG.md) にあります(0.1.0 = 手で入れる版、0.2.0 = プラグイン化)。

## 先に: resume でフラグを渡さないと、最初の圧縮で system prompt が消える

自作ラッパー(Claude Code を `claude -p` で呼ぶ常駐のバックエンド)で、2 回目からは `--resume <session-id>` で続ける構成で、resume の時に `--system-prompt-file` を渡していないなら、現行の Claude Code(2.1.332・2.1.337 で確認)でも最初の圧縮で system prompt が消えます。圧縮の後にフラグを付けて resume し直しても、次の圧縮までは戻りませんでした。

公式の説明(cli-reference の「System prompt flags in resumed conversations」)では、system prompt は会話の最初のリクエストで作られてセッションに記録され、resume しても圧縮までは記録が使われます。別のフラグを渡した時や渡さなかった時に、それが反映されるのは次の圧縮か新しい会話からです。毎回作り直したい時は `--system-prompt-snapshot off`(v2.1.257 以降)を渡します。古いバージョン(2.1.117・2.1.179)では、フラグなしの resume の最初のターンから消えていました(どちらも手順と結果は [TESTING.md](TESTING.md) の「リポジトリより前に行ったテスト」)。

このリポジトリのテストでも、圧縮の後の返事は `ANCHOR NONE` になりました([TESTING.md](TESTING.md))。

## 何のためのものか

ラッパーから `claude -p` を呼び、2 回目以降は `--resume` で同じセッションを続ける。そういう長く続くエージェントのセッションで、仕様アンカー(毎回作り直す system-prompt ファイル。仕様・制約・記憶のまとめを入れる)が本当にモデルに届いているかを確かめるための hook とテンプレートです。

作者の環境では、このファイルを 5 分ごとに作り直していたのに、ラッパーが渡すのは新規セッションの時だけでした。再開したセッションにはおそらく届いておらず、96 日間それに気づきませんでした。監視は「ファイルが新しいか」を見ていて、「届いたか」を見るものが無かったからです。健康チェックの警告も、最初の 60 回で 19 回、作り直した後の 43 回で 0 回(計 103 回)。19 回とも、その間リクエストが無かっただけでした。RAG でもメモリの仕組みでもサブエージェントでも、内容がモデルに着くまでには必ず何かの経路を通ります。その経路は、エラーを出さずに止まることがあります。このリポジトリは、届いたかどうかを毎回モデル自身に言わせて照合する、小さな仕掛けです。

ここにある hook とテンプレートは、その障害の後に作ったものです。障害の当時には無かったので、当時これで防げたかは確かめていません。

## 4 原則

1. **配達確認**: 仕組みが動いたかではなく、内容がモデルに届いたかを確かめる(カナリア)。
2. **凍結と可変の分離**: 変えない仕様(ゴール・受け入れ条件・制約)と、動く状態(進捗・メモ)を別の経路で渡す。
3. **圧縮後の復唱**: 圧縮のたびに、仕様の要点をモデル自身に言わせて照合する。
4. **コア変更の履歴化**: システムプロンプトのファイルを変えたら、バージョンと日付と理由を残す。

論文(v4 §8.6)では同じ四つを「配達を確かめる/凍結したものと変わるものを分ける/圧縮の後に復唱させる/コアに版を付ける」(英語版 Verify delivery / Separate the frozen from the mutable / Recite after compaction / Version the core)と書いています。

## 中身

| ファイル | 役目 |
| :- | :- |
| `hooks/session_start_canary.sh` | SessionStart(startup・resume・compact)。仕様アンカーからバージョンを読んでコンテキストに渡し、次の返事の 1 行目を `ANCHOR <版> <カナリア語>` にするよう求める。期待値はプロジェクトの外に書く |
| `hooks/pre_compact_recite.sh` | PreCompact。要約に仕様アンカーのバージョンと受け入れ条件を原文のまま残し、カナリア語は残さないよう、要約への指示を出す |
| `hooks/post_compact_check.sh` | PostCompact。`compact_summary` の字数を記録し、閾値(既定 2,000 字)未満なら警告を stderr とログに出す |
| `bin/check_canary.sh` | ラッパー側で、返事の 1 行目と期待値を照合する例 |
| `.claude-plugin/plugin.json` | プラグインのマニフェスト(0.2.0) |
| `.claude-plugin/marketplace.json` | このリポジトリをマーケットプレイスとして追加するための一覧 |
| `hooks/hooks.json` | プラグインの hook の定義。上の 3 つのスクリプトを `${CLAUDE_PLUGIN_ROOT}` から呼ぶ |
| `skills/canary-doctor/SKILL.md` | 導入の手伝いと、照合が失敗した時の切り分け。判定はしない |
| `examples/settings.json` | プラグインを使わない場合の、3 つの hook の設定 |
| `templates/spec_anchor.md` | 仕様アンカーの雛形。`anchor-version:` と `canary:` の行と、ゴール・受け入れ条件・制約だけ |
| `templates/progress_log.md` | 動く状態を書く、日付つきの進捗ログの規約 |
| `docs/recite_after_compact.md` | 圧縮の後に仕様の要点を言わせて原文と比べる手順 |
| `TESTING.md` | 手元で動かした結果 |

プラグインの `hooks/hooks.json` は、スクリプトを `bash "${CLAUDE_PLUGIN_ROOT}/hooks/<名前>.sh"` の形で呼びます。0.1.0 ではスクリプトが実行権限なし(100644)で入っていたため、実行権限に頼らない形として `bash` を前に付けています。0.2.0 で 100755 に直しましたが、clone の経路や環境によって権限が落ちることがあるので、前置はそのまま残しています。手で入れる場合のパスとスクリプトの中身は 0.1.0 から変えていません。

hook は bash と sed で動きます。`jq` があれば stdin の JSON を `jq` で読みます。`post_compact_check.sh` は字数を数えるのに `jq` か `python3` を使います。テストは `jq` の無い環境で行ったので、`jq` の経路は未検証です。

## 使い方

1. プラグインで入れる(上の「導入」)。プラグインを使わない場合は、`hooks/` をプロジェクトに置き、`examples/settings.json` の中身をプロジェクトの `.claude/settings.json` に足す
2. `templates/spec_anchor.md` を元に仕様アンカーを書く。`--system-prompt-file` で渡すなら、ファイルはプロジェクトの外に置く(中にあるとモデルが読んで答えられる)。置き場所は環境変数 `SPEC_ANCHOR` で hook に教える。CLAUDE.md に書く方式なら `SPEC_ANCHOR=<プロジェクト>/CLAUDE.md`
3. ラッパーで、返事を受け取った後に照合する

```bash
claude -p --resume "$SID" "$PROMPT" > reply.txt
bin/check_canary.sh reply.txt "$SID"
# 0 一致 / 1 ANCHOR NONE / 2 版が違う / 3 その他の不一致 / 4 期待値が無い
```

hook は呼び出しの中で期待値を書くので、照合は返事を受け取った後にします。

`check_canary.sh` は、hook と同じく期待値のファイル名をプロジェクトのフォルダ名(`CLAUDE_PROJECT_DIR`、無ければ今いるフォルダ)から決めます。ラッパーがプロジェクトの外で動くなら、`SPEC_ANCHOR_PROJECT` に hook の側と同じ名前を設定してから呼んでください。設定しないと別のファイルを探し、終了コード 4(期待値が無い)になります。

| 環境変数 | 既定 | 意味 |
| :- | :- | :- |
| `SPEC_ANCHOR` | `$CLAUDE_PROJECT_DIR/spec_anchor.md` | バージョンとカナリア語を読むファイル |
| `SPEC_ANCHOR_CANARY_DIR` | `$HOME/.cache/spec-anchor-canary` | 期待値(`<名前>.tsv`)と圧縮のログ(`<名前>.compact.log`)を書くフォルダ |
| `SPEC_ANCHOR_PROJECT` | プロジェクトのフォルダ名 | 上の `<名前>`。hook と `check_canary.sh` で同じ値にする |
| `SPEC_ANCHOR_MIN_SUMMARY` | `2000` | 要約の字数の閾値 |

### matcher の書き方

`startup|resume|compact` と `manual|auto` は、正規表現ではなく完全一致の並びとして扱われます。hooks の公式ドキュメント(Matcher patterns)の表に、こう書かれています。

| Matcher value | Evaluated as |
| :- | :- |
| Only letters, digits, `_`, `-`, spaces, `,`, and `\|` | Exact string, or list of exact strings separated by `\|` or `,` with optional surrounding whitespace |
| Contains any other character | JavaScript regular expression, unanchored |

`.` や `*` などが 1 文字でも入ると、部分一致の正規表現になります。

### 毎ターン 1 行目を使う

ラッパーが毎回 `claude -p --resume` で呼ぶなら、呼び出しのたびに SessionStart(source=resume)が発火します。つまり指示が毎ターンコンテキストに積まれ、返事の 1 行目も毎ターン ANCHOR の行になります。気になるなら、hook の中で数を数えて N 回に 1 回だけ指示を出すようにしてください。照合もその回だけにします。

hook の出力には時刻を入れてあります。テストでは、同じ文面の出力を 2 回続けると、2 回目は transcript に残らず、モデルは ANCHOR の行を書きませんでした。時刻を入れて毎回文面を変えると、毎回入りました(TESTING.md の 2)。同じ挙動は Claude Code の Issue [#96698](https://github.com/anthropics/claude-code/issues/96698) で報告されています(2.1.337 でも再現)。

## カナリアの考え方

仕様アンカーの先頭近くに、バージョン文字列と、推測できない単語を 1 つずつ書いておきます。

```
anchor-version: 2026-12-05.1
canary: kingfisher-0417
```

値は例です。そのまま使わず、自分で決めた値にしてください。

SessionStart の hook はバージョンだけをコンテキストに渡し、カナリア語は渡しません。期待値はプロジェクトの外に書きます。モデルが次の返事の 1 行目に `ANCHOR 2026-12-05.1 kingfisher-0417` と書ければ、その時点で仕様アンカーは届いています。`ANCHOR NONE` なら届いていません。バージョンが古ければ、セッションに記録された古いプロンプトがまだ使われています。圧縮までは記録が使われるので、圧縮の前にファイルを更新するとこの 3 つ目が起こりえます(文書からの推測で、試していません)。カナリア語はバージョンを上げるたびに替えてください。

hook の文面は、指示ではなく「このプロジェクトの決まり」として書いています。hooks の公式ドキュメント(https://code.claude.com/docs/en/hooks.md の「Add context for Claude」)に、コンテキストに積む文は命令ではなく事実として書くように、外から割り込むシステムの命令の形にすると Claude のプロンプトインジェクション対策が働くことがある、という注意があるためです。

## 限界

分かるのは、確かめたその時点で、カナリアの行が載ったコンテキストがモデルに見えていたかどうかです。仕様アンカーのほかの部分が守られているか、出力の方向がずれていないかは分かりません。カナリアは目印で、品質の検査ではありません。受け入れ条件の復唱は `docs/recite_after_compact.md` の手順で別に行います。

カナリア語が漏れる経路が 2 つあります。一つは要約で、`pre_compact_recite.sh` が要約に入れないよう頼みますが、守られる保証はありません(テストの 2 回は入りませんでした)。もう一つは、圧縮の後も一部そのまま残る直前のやり取りです。前の返事の ANCHOR の行がそこに残ります。テストでは、モデルは「会話の記録から写さない」という決まりに従い、写しませんでした。haiku で 1 セッションずつの結果です。

hook 自体も内容をモデルに渡す経路の一つなので、同じように止まりえます。`-p` で呼ぶラッパーの経路で hook が発火するかは、自分の環境で一度確かめてください(作者の手元の 2.1.332・2.1.337 では発火しました)。`post_compact_check.sh` の stderr は `-p` の返事には出ないので、ログを見ます。短い会話の要約は正常でも短いので、閾値は自分の環境の正常な要約を見て決めてください。要約に指示を足す PreCompact が、要約時の拒否応答(refusal)を増やすか減らすかは試していません。

プラグインの `bin/` は、プラグインが有効な間 Bash の PATH に入ります(2.1.337 で確認)。Bash を使えるセッションのモデルは `check_canary.sh` の場所と、その既定から期待値ファイルの場所を知りえます。期待値ファイル自体はプロジェクトの外にあります。また、`bin/` にファイルがあるため、2.1.336 以降の `claude plugin validate --strict` は失敗します(警告の内容は「claude.ai は `bin/` にファイルのあるプラグインを受け付けない。Claude Code では読み込まれる」)。

## 経緯

- 記事: [Claude Code の --resume で、システムプロンプトが 96 日届いていなかった話](https://zenn.dev/nopposan/articles/2ec989036e714f)(Zenn)
- 論文: https://doi.org/10.5281/zenodo.24841126

## ライセンス

MIT。著作権者は NoppoSan です([LICENSE](LICENSE))。
