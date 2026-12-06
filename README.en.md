# prompt-delivery-canary

This is a small set of Claude Code hooks and templates. They check that the content of your system prompt or spec file actually reaches the model after a session is started, resumed or compacted. A version string and a canary word sit in the spec file, and the model is asked to repeat them on the first line of its next reply. A wrapper then compares that line with the expected value. That a mechanism ran (a file regenerated on schedule, a flag passed at startup) does not prove its content arrived. The canary checks the arrival.

The Japanese [README.md](README.md) is the canonical, more detailed version.

## Background

In Claude Code, if a wrapper resumes a session with `--resume` and does not pass `--system-prompt-file` again, the system prompt is lost at the first compaction (verified on Claude Code 2.1.337; on 2.1.117 and 2.1.179 it was lost from the first resumed turn). See "System prompt flags in resumed conversations" in the [CLI reference](https://code.claude.com/docs/en/cli-reference). Re-passing the flag after a compaction does not restore it until the next compaction. Test records are in [TESTING.md](TESTING.md) (Japanese).

## Install as a plugin

```bash
claude plugin marketplace add NoppoSan/prompt-delivery-canary
claude plugin install prompt-delivery-canary@prompt-delivery-canary
```

This enables three hooks (SessionStart, PreCompact, PostCompact) and a skill, `/prompt-delivery-canary:canary-doctor`, that helps with setup and with diagnosing a failed check. The hooks and `scripts/check_canary.sh` do the checking; the skill does not judge results. The plugin installs at user scope by default. Add `--scope project` to use it in one project only.

To try it without installing, load it for a single run:

```bash
git clone https://github.com/NoppoSan/prompt-delivery-canary
claude --plugin-dir ./prompt-delivery-canary
```

## Manual install (without the plugin)

Put `hooks/` in your project and merge the contents of `examples/settings.json` into the project's `.claude/settings.json`. Do not use both the plugin and the manual hooks, or each hook runs twice.

In 0.2.0 the check script moved from `bin/check_canary.sh` to `scripts/check_canary.sh`. The hook scripts in `hooks/` did not move. See [CHANGELOG.md](CHANGELOG.md).

## How to check

1. Write a spec anchor from `templates/spec_anchor.md`. Near the top it has two lines. The values below are examples; choose your own, and change the canary each time you bump the version.

   ```
   anchor-version: 2026-12-05.1
   canary: kingfisher-0417
   ```

   If you pass it with `--system-prompt-file`, keep the file outside the project, so the model cannot read the file and answer from it. Tell the hooks where it is with `SPEC_ANCHOR`. If you put the two lines in CLAUDE.md instead, set `SPEC_ANCHOR=<project>/CLAUDE.md`.

2. On start, resume and compaction, the SessionStart hook passes only the version into the context and asks for the first line of the next reply to be:

   ```
   ANCHOR <version> <canary>
   ```

   The canary itself is not passed by the hook, so the model can only write it if the spec anchor is in its context. If the anchor is missing, the model writes `ANCHOR NONE`. The hook writes the expected value outside the project.

3. In the wrapper, check the reply after you receive it:

   ```bash
   claude -p --resume "$SID" "$PROMPT" > reply.txt
   scripts/check_canary.sh reply.txt "$SID"
   ```

   The session id is optional. Without it, the script compares against the last expected value written.

| Environment variable | Default | Meaning |
| :- | :- | :- |
| `SPEC_ANCHOR` | `$CLAUDE_PROJECT_DIR/spec_anchor.md` | File the version and canary are read from |
| `SPEC_ANCHOR_CANARY_DIR` | `$HOME/.cache/spec-anchor-canary` | Folder for the expected values (`<name>.tsv`) and the compaction log (`<name>.compact.log`) |
| `SPEC_ANCHOR_PROJECT` | Project folder name | The `<name>` above. Must be the same for the hooks and `check_canary.sh` |
| `SPEC_ANCHOR_MIN_SUMMARY` | `2000` | PostCompact warns when the summary is shorter than this many characters |

The project folder name comes from `CLAUDE_PROJECT_DIR`, or the current directory if that is unset. If the wrapper runs outside the project, set `SPEC_ANCHOR_PROJECT` to the same name the hooks use; otherwise the script looks for the wrong file and exits with 4.

Exit codes of `scripts/check_canary.sh`:

| Code | Meaning |
| :- | :- |
| 0 | Match. The spec anchor reached the model at this point |
| 1 | `ANCHOR NONE`. The hook's instruction arrived, but the spec anchor is not visible to the model |
| 2 | Version differs. An older recorded prompt is still in use |
| 3 | Other mismatch: no ANCHOR line on the first line, or a wrong canary |
| 4 | No expected value. Check that the SessionStart hook ran and the names match |

## Limits

- The canary shows that the context holding the canary line was visible to the model at the moment of the check. It shows delivery, not compliance. Whether the rest of the spec is followed has to be checked separately; `docs/recite_after_compact.md` describes one way.
- Identical SessionStart output is not added to the context again on resume. This is a known issue ([#96698](https://github.com/anthropics/claude-code/issues/96698), reproduced on 2.1.337), so the hook puts a timestamp in its output to make each one different.
- Tested only with Haiku, on Claude Code 2.1.332 and 2.1.337, in WSL2 Ubuntu without `jq`. Automatic compaction, other models, the `jq` path and native Windows are untested.

## Four principles

1. *Verify delivery.* Check that the content reached the model, not only that the mechanism ran (a canary).
2. *Separate the frozen from the mutable.* Pass the unchanging specification and the moving state by different paths.
3. *Recite after compaction.* After every compaction, have the model restate the key points and compare.
4. *Version the core.* When the specification anchor changes, record version, date and reason.

## Background links

- Write-up (Japanese): https://zenn.dev/nopposan/articles/2ec989036e714f
- Paper: https://doi.org/10.5281/zenodo.24841126
- License: MIT, copyright NoppoSan ([LICENSE](LICENSE))
