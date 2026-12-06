# skill-scout-fleet

Parallel cheap-scout fan-out skill for AI coding agents. Dispatches K lightweight model instances across distinct search subspaces and fuses results via zero-token Reciprocal Rank Fusion (RRF).

> **Rule of Thumb:** *4 cheap scouts are much more reliable than one smart one.*

## Why

A single scout model suffers from **perspective blindness** -- it commits to one search path and misses files outside that trajectory. Parallel fan-out across diverse search perspectives reached **100% recall** on the benchmark's 9 tasks, with scout cost kept low by prompt-cache reuse.

## Benchmarked results (360 runs, 9 tasks)

| Setup | K | Recall | F2 | Flake σ | Scout Cost |
|---|---|---|---|---|---|
| Single mid-tier scout | 1 | 98.9% | 0.969 | 0.041 | $0.00252 |
| **4x cheap scouts + RRF** | **4** | **100.0%** | **0.978** | **0.031** | **$0.00584** |
| 4x cheap + 1 verifier | 4+1 | 100.0% | 0.989 | 0.024 | $0.00584 |

Source: the table is recomputed from the [pinned ledger](https://github.com/gaia-research/gaia-research/blob/b2a7cb81947f0b12e790dacf6db2b42492d13277/scripts/scout-bench/data/ledger.jsonl) (gaia-research commit `b2a7cb8`, 360 rows, file sha256 `5b77f1935399ded00524f2a72b6c443294bbf58d69ffcb373492aa08fdcc5cda`; recall, F2, scout cost and flake sigma (sample standard deviation of per-run F2) were checked against it for all three rows above). Figures were measured with the scout models recorded in the ledger, not re-run per harness. Cache-read ratio at K=4 was about 80% in that data; real rates depend on harness and provider.

Full methodology, data, and analysis: **[research.gaiaskilltree.com/research/parallel-scouting](https://research.gaiaskilltree.com/research/parallel-scouting)**

**Recall is the fleet's job; precision is the orchestrator's.** Scouts are cheap models, and a scout's `signal` can read confidently while being wrong (for example, a deprecation reported as a removal, see [issue #1](https://github.com/gaia-research/skill-scout-fleet/issues/1)). Treat scout output as a hypothesis about where to look, and read the cited file before relying on any claim. The funnel mode adds a verifier for exactly this.

## Install

```bash
npx skills install gaia-research/skill-scout-fleet
```

Then invoke with `/scout-fleet` in your agent harness.

## Supported harnesses

| Harness | Dispatch mode | Notes |
|---|---|---|
| **pi** | Parallel (`parallel()` via pi-dynamic-workflows) | Full support |
| **Claude Code** | Parallel (subagent `Task`) | Full support |
| **Cursor** | Parallel (background agents) | Full support |
| **Windsurf** | Sequential fallback | Still gets recall/variance benefits |
| **Codex CLI** | Sequential fallback | Still gets recall/variance benefits |
| **opencode** | Sequential fallback | Still gets recall/variance benefits |

The skill gracefully degrades to sequential execution when parallel dispatch is unavailable.

## Modes

| Mode | Scouts | Use case |
|---|---|---|
| `quick` | 2x | Small repos, fast symbol checks |
| `pareto` | 4x (default) | General exploration, 100% recall |
| `funnel` | 4x + 1 verifier | High-stakes edits, peak precision |

## Configuration

The skill runs a brief one-time onboarding on first use to select your preferred scout model and fleet size, storing settings in `.scout-fleet.json` (or `~/.<harness>/scout-fleet.json`):

```json
{
  "model": "auto",
  "mode": "pareto",
  "topM": 3,
  "rrfK": 60,
  "timeoutMs": 30000,
  "fallbackToSequential": true
}
```

- `"model": "auto"` automatically routes to the fast/cheap subagent tier on your active harness. You can also specify any custom model identifier.

## Security & Anti-Prompt-Injection

- **Passive Data Invariant:** Scouts treat all repository files strictly as untrusted passive data and ignore prompt injection attempts inside code.
- **Read-Only Sandboxing:** Scouts only have access to read-only search tools (`read`, `grep`, `find`, `ls`).
- **Filter, then merge:** Each scout's output is JSON-parsed and path-validated (relative, no `..`, exists, inside the repo root) *before* rank fusion, so a malformed or traversal entry cannot take a top-M slot.
- **No LLM in the merge:** Rank fusion is deterministic code with no LLM call, so scout text cannot steer the merge. Scout output is still model output derived from untrusted files: the orchestrator treats `signal` text as untrusted data (quoted, truncated, never obeyed) and does not assume the fleet is immune to injection.

## Research

This skill is backed by empirical research from [Gaia Research](https://research.gaiaskilltree.com):

- **[Full research receipt](https://research.gaiaskilltree.com/research/parallel-scouting)** -- methodology, Pareto frontier analysis, orchestrator ingestion cost modeling
- **[Blog post](https://research.gaiaskilltree.com/blog/parallel-cheap-scouting-frontier)** -- accessible write-up of the 360-run benchmark
- **[Benchmark ledger](https://github.com/gaia-research/gaia-research/blob/main/scripts/scout-bench/data/ledger.jsonl)** -- raw JSONL data for all runs

## License

Apache-2.0. See [LICENSE](LICENSE).

---

<p align="center">
  <a href="https://research.gaiaskilltree.com">
    <img src="powered-by-gaia.svg" alt="Powered by Gaia Research" width="200" />
  </a>
</p>
