# 変更履歴

## 未リリース(文書のみ・プラグインの挙動は 0.2.0 と同じ)

- `README.en.md`(英語版)を追加。日本語の README を正本とし、冒頭からリンク
- 4 原則の英文は、論文 v4.0.1 の PDF(§8.6)と照合して一致(2026-12-06。PDF の文字の取り出しで fi・ff の合字が崩れる以外の差なし)

## 0.2.0(2026-12-05)

プラグイン化した。このリポジトリの初めてのリリース。

- `.claude-plugin/plugin.json` と `.claude-plugin/marketplace.json` を追加。`claude plugin marketplace add NoppoSan/prompt-delivery-canary` の後、`claude plugin install prompt-delivery-canary@prompt-delivery-canary` で入る
- `hooks/hooks.json` を追加。0.1.0 と同じ 3 つのスクリプトを `${CLAUDE_PLUGIN_ROOT}` から呼ぶ。スクリプトの場所と中身は変えていない
- スキル `canary-doctor` を追加。導入の手伝いと、照合が失敗した時の切り分けだけを受け持つ。判定は hook と `scripts/check_canary.sh` が行う
- プラグイン経由で一周したテストの結果を TESTING.md に追記(Claude Code 2.1.332)
- 修正: `hooks/*.sh` と照合のスクリプトに実行権限を付けた(0.1.0 は git に 100644 で入っていたため、`examples/settings.json` どおりに直接呼ぶと Linux / macOS で Permission denied になりえた)
- **変更(手で入れている人は注意)**: 照合のスクリプトを `bin/check_canary.sh` から `scripts/check_canary.sh` に移した。2.1.336 以降の `claude plugin validate --strict` と claude.ai が `bin/` のあるプラグインを受け付けないため。hook のスクリプト(`hooks/*.sh`)の場所は変わらない

## 0.1.0

手で入れる版。`hooks/` をプロジェクトに置き、`examples/settings.json` の中身を `.claude/settings.json` に足して使う。この版にはタグもマニフェストも無く、0.1.0 は後から付けた呼び名。手で入れる手順は 0.2.0 でもそのまま使える。
