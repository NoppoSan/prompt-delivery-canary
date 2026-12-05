---
name: canary-doctor
description: prompt-delivery-canary の導入を手伝い、カナリアの照合が失敗した時の原因を切り分ける。仕様アンカー(spec_anchor.md)の書き方、期待値ファイルの場所、SPEC_ANCHOR などの環境変数の設定、check_canary.sh の終了コード(0〜4)の読み方、ANCHOR NONE・バージョン違い・ANCHOR の行が無い時の調べ方を聞かれた時に使う。
---

# canary-doctor

このスキルは検証をしません。届いたかどうかの判定は、プラグインの hook(SessionStart・PreCompact・PostCompact)と `scripts/check_canary.sh` が行います。このスキルが受け持つのは、導入時の設定の手伝いと、照合が失敗した時の切り分けだけです。判定の結果をこのスキルで言い換えたり、上書きしたりしないでください。

プラグインの場所は `${CLAUDE_PLUGIN_ROOT}` です。hook のスクリプトは `hooks/`、照合の例は `scripts/check_canary.sh`、雛形は `templates/` にあります。

## 導入の手伝い

### 仕様アンカーを書く

`templates/spec_anchor.md` を元に、先頭近くに 2 行を書きます。

```
anchor-version: 2026-12-05.1
canary: kingfisher-0417
```

- `anchor-version` は日付と通し番号にすると、どれが新しいか分かります
- `canary` は推測できない単語を 1 つ。本文のほかの所には書きません
- 上の値は例です。そのまま使わず、利用者が自分で決めた値にしてもらいます
- 中身を変えたら、バージョンを上げてカナリア文字列も替えます
- 書くのは変えないもの(ゴール・受け入れ条件・制約)だけです。進捗は `templates/progress_log.md` の形で別に書きます

カナリア文字列の値をユーザーに提案する時は、会話にそのまま出すとコンテキストに残ります。値はユーザーが自分で決めてファイルに書くよう勧めてください。

### どこに置くか

- `--system-prompt-file` で渡す方式: ファイルはプロジェクトの外に置きます(中にあるとモデルがファイルを読んで答えられてしまう)。場所は環境変数 `SPEC_ANCHOR` で hook に教えます
- CLAUDE.md に書く方式: CLAUDE.md に 2 行を入れ、`SPEC_ANCHOR=<プロジェクト>/CLAUDE.md` にします

### 環境変数

| 環境変数 | 既定 | 意味 |
| :- | :- | :- |
| `SPEC_ANCHOR` | `$CLAUDE_PROJECT_DIR/spec_anchor.md` | バージョンとカナリア文字列を読むファイル |
| `SPEC_ANCHOR_CANARY_DIR` | `$HOME/.cache/spec-anchor-canary` | 期待値(`<名前>.tsv`)と圧縮のログ(`<名前>.compact.log`)を書くフォルダ |
| `SPEC_ANCHOR_PROJECT` | プロジェクトのフォルダ名 | 上の `<名前>`。hook とラッパーの `check_canary.sh` で同じ値にする |
| `SPEC_ANCHOR_MIN_SUMMARY` | `2000` | 圧縮の要約の字数の閾値 |

期待値のフォルダはプロジェクトの外にします。モデルが読める場所に置くと、読んで答えられてしまいます。ラッパーがプロジェクトの外で `check_canary.sh` を呼ぶなら、`SPEC_ANCHOR_PROJECT` を hook の側と同じ名前にします。

`settings.json` に手で hook を書いて使っていた人がプラグインも入れると、同じ hook が 2 回動きます。どちらか一方にするよう伝えてください。

## 終了コードの読み方

`scripts/check_canary.sh <返事のファイル> [session_id]` は、返事の 1 行目と期待値ファイルの最後の行(session_id を渡せばその行)を比べます。

| 終了コード | 意味 |
| :- | :- |
| 0 | 一致。その時点で仕様アンカーは届いている |
| 1 | `ANCHOR NONE`。指示(hook の出力)は届いたが、仕様アンカーが見えていない |
| 2 | バージョンが違う。セッションに記録された古いプロンプトが使われている |
| 3 | その他の不一致。1 行目に ANCHOR の行が無い、またはカナリア文字列が違う |
| 4 | 期待値が無い。SessionStart の hook が動いていないか、名前が食い違っている |

## 切り分け

### 1: ANCHOR NONE

system prompt 方式で、resume の時に `--system-prompt-file` を渡していないなら、最初の圧縮の後に system prompt は消えます(Claude Code 2.1.332 で確認)。圧縮の後にフラグを付けて resume し直しても、次の圧縮までは戻りません。確かめること:

1. 新規セッションでは 0 になるか。新規でも 1 なら、ファイルが渡っていない(パス、フラグの綴り)
2. 1 になった直前に圧縮があったか(`<名前>.compact.log` に行が増えているか)
3. ラッパーが resume の時にフラグを渡しているか。毎回作り直したいなら `--system-prompt-snapshot off`(v2.1.257 以降)

CLAUDE.md 方式は圧縮の後に読み直されるので、1 になるなら CLAUDE.md が読まれていない可能性を疑います。Claude Code 自身の一時フォルダ(`/tmp/claude-<uid>/` の下)では CLAUDE.md が読まれなかった例があります。

### 2: バージョンが違う

セッションに記録された古いプロンプトがまだ使われています。圧縮までは記録が使われるので、圧縮の前にファイルを更新すると起こりえます(文書からの推測で、試していません)。次の圧縮か、新しいセッションで直るかを見ます。

### 3: ANCHOR の行が無い

指示そのものがコンテキストに入っていない可能性があります。

- 同じ文面の SessionStart の出力は、2 回目以降コンテキストに入らないことがあります(Issue #96698)。このプラグインの hook は出力に時刻を入れて避けています。hook を書き換えた時は、時刻が残っているかを見ます
- 圧縮の直後の 1 回目は、モデルが前の返事の ANCHOR の行に触れて 1 行目の形が崩れた例があります。次の返事でもう一度見ます
- プラグインが有効か(`claude plugin list`)、ラッパーの `claude -p` の経路で hook が発火しているかを確かめます。期待値ファイルに今回の session_id の行が増えていれば発火しています

### 4: 期待値が無い

- `SPEC_ANCHOR_CANARY_DIR` と `SPEC_ANCHOR_PROJECT` が hook と `check_canary.sh` で同じか
- 仕様アンカーが読めるか、`anchor-version:` と `canary:` の行があるか。読めない時、hook は stderr にだけ書いてセッションを止めません
- hook の実行に `bash` が要ります。Windows のネイティブ環境では試していません

## 限界

分かるのは、確かめたその時点でカナリアの行が載ったコンテキストがモデルに見えていたかどうかです。仕様アンカーのほかの部分が守られているかは分かりません。受け入れ条件の復唱は `docs/recite_after_compact.md` の手順で別に行います。
