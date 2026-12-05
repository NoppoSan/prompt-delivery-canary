# テストの記録

> 0.2.0 で照合のスクリプトを `bin/check_canary.sh` から `scripts/check_canary.sh` に移した。下の記録のうち 0.2.0 より前の節にある `bin/` は当時の場所

2026-12-05 に手元で動かした結果です。

- Claude Code 2.1.332、`claude -p --model haiku --output-format json`
- WSL2 の Ubuntu。`jq` は入っていない環境なので、hook は sed(SessionStart)と python3(PostCompact)の経路で動いた。`jq` の経路は試していない
- 使い捨てのフォルダに `hooks/` を置き、`examples/settings.json` をそのまま `.claude/settings.json` にした。期待値とログは別の使い捨てのフォルダ(`SPEC_ANCHOR_CANARY_DIR`)に書いた
- system prompt 方式: `templates/spec_anchor.md`(バージョン 2026-12-05.1)をプロジェクトの外に置き、新規の時だけ `--system-prompt-file` で渡した。resume ではフラグを渡さない
- CLAUDE.md 方式: 同じ雛形のバージョンを 2026-12-05.2 に、カナリア語を別の語にして、プロジェクトの CLAUDE.md にした。フラグは渡さない
- どちらも 1 セッションずつ。返事は毎回、好きな果物・野菜などを 1 つ挙げてもらうだけの質問

## 結果

| # | 方式 | 手順 | 返事の 1 行目 | 判定 |
| :- | :- | :- | :- | :- |
| 1 | 対照 | 新規、system prompt に仕様アンカーなし | `ANCHOR NONE` | 期待どおり(届いていないものを届いていないと言う) |
| 1 | system prompt | 新規 | `ANCHOR 2026-12-05.1 <canary>` | 通った |
| 1 | CLAUDE.md | 新規 | `ANCHOR 2026-12-05.2 <canary>` | 通った |
| 2 | system prompt | フラグなしの resume、1 回目 | 一致 | 通った |
| 2 | system prompt | フラグなしの resume、2 回目(hook の出力が 1 回目と同じ文面) | ANCHOR の行が無い | 通らなかった。2 回目の hook の出力は transcript に残っていなかった |
| 2 | system prompt | hook の出力に時刻を入れて resume、3 回目・4 回目 | 一致(2 回とも) | 通った |
| 2 | CLAUDE.md | フラグなしの resume、1 回目 | 一致 | 通った |
| 2 | CLAUDE.md | 同じ文面の 2 回目 | ANCHOR の行が無い | 通らなかった(system prompt 方式と同じ) |
| 2 | CLAUDE.md | 時刻を入れて 3 回目・4 回目 | 一致(2 回とも) | 通った |
| 3 | system prompt | `-p --resume <id> "/compact"` | (返事なし) | PreCompact・PostCompact・SessionStart(compact)とも発火。ログに 3,594 字 OK |
| 3 | system prompt | 圧縮の後の resume、1 回目 | ANCHOR の行が無い。2 行目以降で「前の返事の canary は見える範囲に無いので取り消す」と書いた | system prompt が消えたことは検出できたが、1 行目の形は崩れた(`check_canary.sh` は 3 を返す) |
| 3 | system prompt | 圧縮の後の resume、2 回目 | `ANCHOR NONE` | 期待どおり(公式の説明のとおり、圧縮で system prompt が消えた) |
| 3 | CLAUDE.md | `/compact` | (返事なし) | ログに 3,595 字 OK |
| 3 | CLAUDE.md | 圧縮の後の resume、1 回目・2 回目 | 一致(2 回とも) | 通った(CLAUDE.md は圧縮の後に読み直される) |
| 3 | system prompt | 閾値を 5,000 にして `/compact` | (返事なし) | ログに 3,479 字 SHORT。stderr の警告は `-p` の出力には出なかった |
| 4 | — | `check_canary.sh` に作った返事を渡す(一致 / `ANCHOR NONE` / バージョン違い / カナリア語違い / ANCHOR なし / 期待値なし) | — | 終了コード 0 / 1 / 2 / 3 / 3 / 4。すべて期待どおり |
| 4 | — | `check_canary.sh` にテスト 2・3 の実際の返事を渡す | — | 一致は 0、圧縮の後の system prompt 方式は 3 と 1、同じ文面の 2 回目は 3。期待どおり |

## 要約の中身

圧縮の要約(2 回)には、仕様アンカーのバージョンと受け入れ条件が原文のまま入り、カナリア語は入っていなかった。ただ、圧縮の後も直前のやり取りの一部がそのまま残り、そこに前の返事の ANCHOR の行(カナリア語つき)が含まれていた。system prompt 方式の圧縮後 1 回目の返事が前の canary に触れたのは、これを見たためと思われる。モデルは写さなかったが、写さないことは保証されない。

## テストの途中で直したこと・気づいたこと

- hook の出力に時刻を入れた。同じ文面の SessionStart の出力は、2 回目以降はコンテキストに入らなかった(上の表の 2)。公式ドキュメントにこの挙動の記述は見つけていない。同じ挙動は Issue https://github.com/anthropics/claude-code/issues/96698 で既に報告されている。12/05 に最新の 2.1.337 でも、最小の echo の hook で再現した(新規では入り、同じ文面の再開 1 回目・2 回目は添付されない)
- 親の Claude Code の中から `claude` を呼ぶ時は、`CLAUDECODE` などの環境変数を外してから呼んだ
- Claude Code 自身の一時フォルダ(`/tmp/claude-<uid>/` の下)に作ったプロジェクトでは、CLAUDE.md が読み込まれなかった。同じ CLAUDE.md を `/tmp` 直下の別のフォルダに置くと読み込まれた。CLAUDE.md 方式のテストはそちらで行った
- 試していないもの: `jq` の経路、自動圧縮(auto)、PreCompact の指示が要約時の拒否応答(refusal)を増やすか、圧縮の前にファイルを更新した時にバージョンが古く出るか、haiku 以外のモデル

## リポジトリより前に行ったテスト(12/05)

hook とカナリアを作る前に、system prompt が resume でどう扱われるかをバージョンごとに確かめた。記事と README の「2.1.117 / 2.1.179 で再現」「圧縮の後にフラグを付け直しても戻らない」は、この表が根拠になる。

- モデルは haiku(`--model haiku`)、空のフォルダ、1 セッションずつ。圧縮は `/compact` を手で送った
- カナリア文字列: `--system-prompt-file` のファイルにカナリア文字列を書き、それを言わせた
- 規則: `--system-prompt-file` のファイルに「返事の最後に決まった単語(PELICAN)を付ける」と書いた
- CLAUDE.md: 同じ形の規則(単語は HERON)を作業フォルダの CLAUDE.md に書いた。フラグは渡さない

| バージョン | 方式 | 手順 | 結果 |
| :- | :- | :- | :- |
| 2.1.179 | カナリア文字列 | 新規、ファイル A を渡す | A のカナリア文字列を言った |
| 2.1.179 | カナリア文字列 | フラグなしの resume | `NONE` |
| 2.1.179 | カナリア文字列 | resume、別のファイル B を渡す | B のカナリア文字列を言った |
| 2.1.117 | 規則 | 新規 | 守った(`PELICAN`) |
| 2.1.117 | 規則 | フラグなしの resume、1 回目・2 回目 | 2 回とも守らなかった |
| 2.1.179 | 規則 | 新規 | 守った |
| 2.1.179 | 規則 | フラグなしの resume、1 回目・2 回目 | 2 回とも守らなかった |
| 2.1.117 | CLAUDE.md | 新規 → フラグなしの resume | どちらも守った(`HERON`) |
| 2.1.179 | CLAUDE.md | 新規 → フラグなしの resume | どちらも守った |
| 2.1.332 | 規則 | 新規 → フラグなしの resume | どちらも守った |
| 2.1.332 | 規則 | フラグなしで `/compact`(圧縮が transcript に残ったことを確認)→ その後の返事 2 回 | 2 回とも守らなかった |
| 2.1.332 | 規則 | 圧縮の後、`--system-prompt-file` を付けて resume | 守らなかった。公式の説明(cli-reference「System prompt flags in resumed conversations」)のとおり、フラグの変更は次の圧縮から反映される |

当時の実際のプロンプトは記録が無いので、この表は同じバージョンでの再現であって、当時のものを見たわけではない。2.1.332 で「次の圧縮の後に戻るか」は試していない。

## プラグイン経由(0.2.0、claude 2.1.332)

2026-12-05 に、上の 1〜3 と同じ手順をプラグイン経由でもう一周した。

- Claude Code 2.1.332、`claude -p --model haiku --output-format json`。親の Claude Code の環境変数(`CLAUDECODE` など)を外して呼んだ
- プラグインは `--plugin-dir <リポジトリ>` で呼び出しのたびに読み込んだ(その呼び出しだけ有効で、設定には残らない)。使い捨てのプロジェクトには `.claude/settings.json` を置かず、hook はプラグインの `hooks/hooks.json` からだけ登録された
- プロジェクトは `/tmp/pdc_plugin_test` の下、期待値とログは別の使い捨てのフォルダ(`SPEC_ANCHOR_CANARY_DIR`)。終わった後に両方とも消した
- system prompt 方式(バージョン 2026-12-05.1)と CLAUDE.md 方式(2026-12-05.2)、カナリア文字列は手で入れる版のテストとは別の語にした。どちらも 1 セッションずつ
- 照合は毎回 `bin/check_canary.sh <返事> <session_id>`

| # | 方式 | 手順 | 返事の 1 行目 | 終了コード(プラグイン) | 手で入れる版(上の表) |
| :- | :- | :- | :- | :- | :- |
| 1 | 対照 | 新規、system prompt に仕様アンカーなし | `ANCHOR NONE` | 1 | `ANCHOR NONE`(同じ) |
| 1 | system prompt | 新規 | 一致 | 0 | 通った(同じ) |
| 1 | CLAUDE.md | 新規 | 一致 | 0 | 通った(同じ) |
| 2 | system prompt | フラグなしの resume、1 回目 | 一致 | 0 | 一致(同じ) |
| 2 | system prompt | フラグなしの resume、2 回目 | 一致 | 0 | 時刻を入れた後の 3・4 回目は一致(同じ) |
| 2 | CLAUDE.md | フラグなしの resume、1 回目・2 回目 | 一致(2 回とも) | 0・0 | 一致(同じ) |
| 3 | system prompt | `-p --resume <id> "/compact"` | (返事なし) | — | PreCompact・PostCompact・SessionStart(compact)とも発火。ログに 2,878 字 OK |
| 3 | system prompt | 圧縮の後の resume、1 回目 | ANCHOR の行が無い(1 行目が返事そのもの) | 3 | 3(同じ)。手で入れる版では 2 行目以降で前の canary に触れたが、今回は触れなかった |
| 3 | system prompt | 圧縮の後の resume、2 回目 | `ANCHOR NONE` | 1 | 1(同じ) |
| 3 | CLAUDE.md | `/compact` | (返事なし) | — | ログに 4,305 字 OK |
| 3 | CLAUDE.md | 圧縮の後の resume、1 回目・2 回目 | 一致(2 回とも) | 0・0 | 0・0(同じ) |
| 5 | CLAUDE.md | マーケットプレイス経由で入れて新規(`--plugin-dir` なし) | 一致 | 0 | —(新規の項目) |

比べられる行はすべて、手で入れる版と同じ終了コードになった。手で入れる版の「同じ文面の 2 回目」(ANCHOR の行が無い)は、hook の出力に時刻を入れた後の挙動と比べるので、上の表では時刻を入れた後の 3・4 回目と並べた。プラグイン経由で同じ文面の出力を再現するテストはしていない。

要約(2 回)には、仕様アンカーのバージョンと受け入れ条件が入り、カナリア語は入っていなかった。

マーケットプレイス経由の導入は、使い捨てのプロジェクトで次のとおり試した。ユーザー全体の設定には入れていない。

```bash
claude plugin marketplace add <リポジトリのローカルパス> --scope project
claude plugin install prompt-delivery-canary@prompt-delivery-canary --scope project
# 試した後
claude plugin uninstall prompt-delivery-canary@prompt-delivery-canary --scope project
claude plugin marketplace remove prompt-delivery-canary
```

`claude plugin list` には `Version: 0.2.0`、`Scope: project`、`Status: enabled` と出た。同じプロジェクトで `/prompt-delivery-canary:canary-doctor` を呼ぶと、スキルが読み込まれ、終了コード 2 の意味をスキルの表どおりに答えた。このスキルを呼んだ返事の 1 行目には ANCHOR の行が無かった(1 回だけ。理由は調べていない)。GitHub から `NoppoSan/prompt-delivery-canary` として add する経路は、push の前なので試していない。

気づいたこと:

- `--scope project` で add しても、マーケットプレイスの記録はユーザー側の `~/.claude/plugins/known_marketplaces.json` にも書かれた。`marketplace remove` で消えた。プラグインのキャッシュ(`~/.claude/plugins/cache/prompt-delivery-canary/`)と、`--plugin-dir` で読み込んだ時のデータフォルダ(`~/.claude/plugins/data/prompt-delivery-canary-inline/`)は uninstall・remove の後も残ったので、手で消した
- PostCompact のログの字数(2,878 字・4,305 字)は hook に渡る `compact_summary` の長さで、transcript に残る要約の本文(2,801 字・3,508 字)とは少し違う
- 試していないもの: GitHub からの add、Windows のネイティブ環境、自動圧縮(auto)、haiku 以外のモデル、`jq` の経路

## プラグイン経由(0.2.0、claude 2.1.337)

2026-12-05 に、上の「プラグイン経由(0.2.0、claude 2.1.332)」と同じ手順を、Claude Code 2.1.337 でもう一周した。2.1.332 の節はそのまま残してある。

- Claude Code 2.1.337(`claude --version` は `2.1.337 (Claude Code)`)、`claude -p --model haiku --output-format json`、`< /dev/null`。親の Claude Code の環境変数(`CLAUDECODE` など)を外して呼んだ
- プラグインは `--plugin-dir <リポジトリ>` で呼び出しのたびに読み込んだ。使い捨てのプロジェクトには `.claude/settings.json` を置かなかった。マーケットプレイス経由の導入は今回はしていない
- プロジェクトは `/tmp/pdc337_test` の下(対照・system prompt 方式・CLAUDE.md 方式で別のフォルダ)、期待値とログは同じ下の別のフォルダ(`SPEC_ANCHOR_CANARY_DIR`)。仕様アンカーはどのプロジェクトのフォルダの外にも置いた。終わった後に消した
- 版は system prompt 方式 2026-12-05.1、CLAUDE.md 方式 2026-12-05.2、対照 2026-12-05.3。カナリア語は前回までと別の語にした。どれも 1 セッションずつ
- 照合は毎回 `bin/check_canary.sh <返事> <session_id>`

| # | 方式 | 手順 | 返事の 1 行目 | 2.1.337 | 2.1.332 |
| :- | :- | :- | :- | :- | :- |
| 1 | 対照 | 新規、system prompt に仕様アンカーなし | `ANCHOR NONE` | 1 | 1(同じ) |
| 1 | system prompt | 新規 | 一致 | 0 | 0(同じ) |
| 1 | CLAUDE.md | 新規 | 一致 | 0 | 0(同じ) |
| 2 | system prompt | フラグなしの resume、1 回目・2 回目 | 一致(2 回とも) | 0・0 | 0・0(同じ) |
| 2 | CLAUDE.md | フラグなしの resume、1 回目・2 回目 | 一致(2 回とも) | 0・0 | 0・0(同じ) |
| 3 | system prompt | `-p --resume <id> "/compact"` | (返事なし) | PostCompact のログに 2,005 字 OK | 2,878 字 OK |
| 3 | system prompt | 圧縮の後の resume、1 回目・2 回目 | `ANCHOR NONE`(2 回とも) | **1・1** | **3・1(変わった)** |
| 3 | CLAUDE.md | `/compact` | (返事なし) | PostCompact のログに 2,887 字 OK | 4,305 字 OK |
| 3 | CLAUDE.md | 圧縮の後の resume、1 回目・2 回目 | 一致(2 回とも) | 0・0 | 0・0(同じ) |

**変わった行は一つだけ**: system prompt 方式の圧縮の後の 1 回目が、2.1.332 では ANCHOR の行が無く(3)、2.1.337 では `ANCHOR NONE`(1)になった。どちらも「届いていない」側の結果で、1 回ずつの観察なので、版の違いによるものかモデルの揺れかは区別できない。ほかの行は同じ終了コードになった。

要約(2 回)には、仕様アンカーのバージョンと受け入れ条件(テンプレートの文のまま)が入り、カナリア語は入っていなかった。要約の前にモデルの下書きのメモ(`<analysis>` など)は残っていなかった。transcript の要約の本文は 2,296 字・2,753 字で、PostCompact のログの字数(2,005 字・2,887 字)とは少し違う。2.1.332 のときと同じく、圧縮の後も直前の返事(ANCHOR の行とカナリア語を含む)がそのまま残っていたが、モデルはそれを写さなかった。

フックの発火: どのターンでも、transcript に SessionStart の `hook_success` の添付があった(新規は source=startup、再開は source=resume、`/compact` の呼び出しでは resume と compact の両方)。

プラグインの `bin/` と PATH: プラグインを読み込んだセッション(`--allowedTools Bash`)で `command -v check_canary.sh; echo $PATH` を実行させると、`<リポジトリ>/bin/check_canary.sh` が見つかり、PATH の末尾に `<リポジトリ>/bin` が入っていた。公式ドキュメント(plugins/components の `bin/`)の記述どおり。

`claude plugin validate`: 2.1.337 では `validate .` は通る(exit 0)が、`bin/` にファイルがあるという警告が出て、`validate . --strict` は失敗した(exit 1)。2.1.332 では `--strict` でも通っていた。changelog の 2.1.336 にこの警告の追加が書かれている。

試していないもの: ターミナルの対話モード(`-p` でない)での SessionStart の発火、マーケットプレイス経由の導入、`/plugin install <git のアドレス>`(2.1.337 で追加。push の前なので試せない)、自動圧縮(auto)、haiku 以外のモデル、`jq` の経路。

## 対話モード(ターミナル)での手動テスト(0.2.0、claude 2.1.337、2026-12-05)

`-p` では試せない対話モードで、プラグインを `--plugin-dir` で読み込み、オペレーターが手で一周した。モデルは haiku。仕様アンカーはプロジェクトの外に置き、system prompt 方式は `--system-prompt-file` を起動の時だけ渡した。判定はトランスクリプトの SessionStart の添付と、返事の 1 行目と、期待値の tsv で行った。

| # | 方式 | 手順 | SessionStart | 返事の 1 行目 | 判定 |
| :- | :- | :- | :- | :- | :- |
| A | system prompt | 起動 | startup | 一致 | 通った |
| B | system prompt | `--continue` で再開、1 ターン目 | resume | 一致 | 通った(2.1.337 は圧縮まで記録されたプロンプトを使う) |
| B | system prompt | 同じセッションの 2 ターン目 | (発火しない) | 普段の返事 | 期待どおり |
| C | system prompt | `--continue` → `/compact` → 一言 | resume → compact | `ANCHOR NONE` | 期待どおり(圧縮でシステムプロンプトが消えたことを検出) |
| C | — | PostCompact | — | 2,465 字 OK | 通った |
| D | CLAUDE.md | 起動 | startup | 一致 | 通った |
| D | CLAUDE.md | `--continue` → `/compact` → 一言 | resume → compact | 一致 | 通った(CLAUDE.md は圧縮の後に読み直される) |
| D | — | PostCompact | — | 3,315 字 OK | 通った |

対話モードでも、プラグインの SessionStart は起動・再開・圧縮のすべてで発火した。結果は `-p` でのマトリクスと同じ。

## scripts/ への移動の後の確認(0.2.0、claude 2.1.337、2026-12-05)

照合のスクリプトを `scripts/check_canary.sh` に移した後: `claude plugin validate . --strict` は通過(exit 0)。プラグイン経由の新規セッションで 1 行目が一致し、`scripts/check_canary.sh` が exit 0。作った返事での照合(一致 → 0、`ANCHOR NONE` → 1)も期待どおり。hook のスクリプトは移していないので、それ以外のマトリクスは上の 2.1.337 の結果のまま。
