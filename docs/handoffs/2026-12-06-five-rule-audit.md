# Handoff: five-rule audit remediation (2026-12-06)

Repo: gaia-research/skill-scout-fleet. Audit issue: https://github.com/gaia-research/skill-scout-fleet/issues/2. Umbrella: gaia-research/gaia-skill-tree#2668. Also refs issue #1 (scout fabrication).

## Findings addressed

| ID | Finding | Resolution |
|---|---|---|
| F1 | Installer wrote `./scout-fleet.json`, skill reads `.scout-fleet.json`; hint pointed at an `install.sh` that is never installed | `install.sh` writes `./.scout-fleet.json` for project-local installs (harness-home installs keep `~/.<harness>/scout-fleet.json`, which SKILL.md lists second). The "reconfigure" hint is now the curl one-liner. |
| F2 | Path sanitization unordered; scout `signal` unsanitized; "immune" overclaim | SKILL.md has a `filterCandidates` function next to the RRF code and states per-scout parse, drop-malformed, path-validate before RRF. `signal` and `why_ranked` never enter RRF and are treated as untrusted data by the orchestrator. "Immune" wording narrowed in SKILL.md and README. |
| F3 | Output contract invited fabricated consequences (issue #1) | Prompt prefix: `signal` is verbatim matched text, new rule 5 forbids inferring consequences, removal/deprecation, behavior, error text, line numbers; new Invariant 9 (hypothesis, not finding); README recall-vs-precision line; funnel Tier 2 reworded to confirm or discard claims. Output contract gained `why_ranked`. |
| F4 | Benchmark claims not reproducible/pinned; no smoke check | README and SKILL.md link the pinned ledger (gaia-research commit b2a7cb8, file sha256 recorded) and state the numbers were measured with the ledger's scout models. Unmeasured or soft claims hedged ("~80% cache hit" now "observed ~80% cache-read ratio at K=4"; "locking recall to 100%" now a measured result on 9 tasks; "<15ms" replaced by "negligible time"). New `test/smoke.sh`. |
| F5 | Installer silently aborts with several skills dirs and no TTY | Exits 1 with a message listing the candidates. Same treatment for the existing overwrite prompt (previously exited 1 silently via `set -e` on EOF); the TTY behavior is unchanged. |

## Implementation

- `install.sh`: config filename branch, non-TTY guards (ambiguity and overwrite), corrected reconfigure hint (uses `${RAW}`).
- `SKILL.md`: items above. No version bump (see owner decisions).
- `README.md`: source/pinning paragraph, recall-vs-precision paragraph, filter-then-merge security bullets, hedged recall sentence.
- `test/smoke.sh` (new, about 70 lines of bash, no framework): frontmatter parses; install.sh run against this checkout (RAW rewritten to `file://` via sed in a temp copy, so install.sh gained no override variable) in an empty temp HOME writes the repo-root config name that SKILL.md's lookup order lists first; the post-install hint does not reference an uninstalled file; ambiguity without a TTY exits non-zero with a message; the `filterCandidates` code block is extracted from SKILL.md and run (node >= 22.6, `--experimental-strip-types`) against traversal, absolute, symlink-escape, missing, non-string, null and duplicate entries.

## Validation evidence

- `bash test/smoke.sh` after the fix: exit 0, four "ok" lines plus "all smoke checks passed".
- Same script with `git stash` of the fixes (pre-fix tree): exit 1 at `FAIL: install.sh did not write .scout-fleet.json` (directory listing showed `scout-fleet.json`). Steps 3 and 4 are not reached in that run, so they were checked pre-fix separately:
  - F5 pre-fix: `HOME=<two skills dirs> bash <pre-fix install.sh> </dev/null` printed `Select [1-2]:`, rc=1, and 0 occurrences of "not a terminal".
  - F2 pre-fix: the original `mergeAndBound` with lists containing `../../etc/passwd`, `/etc/shadow`, `src/missing.ts` returned `['src/a.ts', '../../etc/passwd', '/etc/shadow']`. Post-fix, the smoke check's `filterCandidates` returns only `['src/a.ts','src/b.ts']` for the hostile list.
- F4 numbers: a Python recompute over the 360-row ledger at b2a7cb8 gave A/K=1 recall 0.989, F2 0.969, sigma 0.0407, scout cost 0.00252, cache-read 0.35; C/K=4 recall 1.0, F2 0.978, sigma 0.0308, cost 0.00584, cache-read 0.80; D/K=4 recall 1.0, F2 0.989, sigma 0.0244, cost 0.00584. These match the README table (sigma is the sample standard deviation of per-run F2). Ledger blob sha 8a9e0e53 and sha256 5b77f193...5cda were checked locally and the commit exists on the remote via `gh api`.

## Real-usage exercise

Ran the installer (with RAW rewritten to this checkout) in fresh temp dirs with an empty HOME: (a) no dirs, non-TTY: installs to `.agents/skills`, writes `.scout-fleet.json`, prints the curl hint; (b) two harness dirs, non-TTY: exit 1 with the candidate list; (c) install twice, non-TTY: second run exits 1 with an overwrite message, config intact; (d) `~/.claude/skills` only: config at `~/.claude/scout-fleet.json`; (e) interactive via a pty (`script`) with answers `1`,`2`: completes and writes `.scout-fleet.json` (answers fed to the model and mode prompts). The F2 snippet was run through node 22 (see above). Not exercised: a live scout fleet or any harness; F3 changes are prompt text and were not tested against live cheap models.

## Findings not addressed / observations

- None of F1-F5 skipped; all five reproduced on the base commit.
- Observed, out of scope, not changed: README says Apache-2.0 while `LICENSE` is MIT (CITATION.cff says MIT). CITATION.cff still states "cut orchestrator reading costs by 72.4%" and "4.4x" variance claims; these come from the gaia-research post and were not re-derived here.

## Limitations

- The ledger arithmetic was reproduced; whether the ledger rows came from live runs was not checked.
- Reconfigure still requires re-running the installer, which refuses to overwrite non-interactively.
- The harness-home config location (`~/.<harness>/scout-fleet.json`) is unchanged and is the plain name, by design; only the project-local case used the wrong name.
- `filterCandidates` only runs if the orchestrator follows SKILL.md; it is documentation plus a reference snippet, not enforced code.
- Smoke script needs node >= 22.6 for check 4 and skips it with a message otherwise.
- Installers that copy the whole repo into a skills dir (`npx skills install`) will also copy `docs/` and `test/`; harmless, `install.sh` itself fetches only SKILL.md.

## Owner decisions

- Whether to bump SKILL.md `version` (1.1.0) for the output-contract change (`why_ranked`, quoted `signal`).
- Whether to reconcile the README license line (Apache-2.0) with LICENSE/CITATION (MIT).
- Whether issue #1 should be closed on merge (this PR only references it).

Independent review: pending (separate reviewer, recorded by campaign lead).
