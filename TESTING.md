# テストの記録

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
