# skill-scout-fleet

Parallel cheap-scout fan-out skill for AI coding agents. Dispatches K lightweight model instances across distinct search subspaces and fuses results via zero-token Reciprocal Rank Fusion (RRF).

> **Rule of Thumb:** *4 cheap scouts are much more reliable than one smart one.*

## Why

A single scout model suffers from **perspective blindness** -- it commits to one search path and misses files outside that trajectory. Parallel fan-out across diverse search perspectives achieves **100% recall** at lower cost due to prompt-cache amplification.

## Benchmarked results (360 runs, 9 tasks)

| Setup | K | Recall | F2 | Flake σ | Scout Cost |
|---|---|---|---|---|---|
| Single mid-tier scout | 1 | 98.9% | 0.969 | 0.041 | $0.00252 |
| **4x cheap scouts + RRF** | **4** | **100.0%** | **0.978** | **0.031** | **$0.00584** |
| 4x cheap + 1 verifier | 4+1 | 100.0% | 0.989 | 0.024 | $0.00584 |

Full methodology, data, and analysis: **[research.gaiaskilltree.com/research/parallel-scouting](https://research.gaiaskilltree.com/research/parallel-scouting)**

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

The skill gracefully degrades to sequential execution when parallel dispatch is unavailable. Multi-perspective search still improves recall and reduces variance even without concurrency.

## Modes

| Mode | Scouts | Use case |
|---|---|---|
| `quick` | 2x | Small repos, fast symbol checks |
| `pareto` | 4x (default) | General exploration, 100% recall |
| `funnel` | 4x + 1 verifier | High-stakes edits, peak precision |

## How it works

1. **Partition** search space across K diverse perspectives (structure, imports, aliases, infra).
2. **Fan-out** K concurrent lightweight model sweeps with a shared prompt prefix (80% cache hit rate).
3. **Fuse** results via deterministic Reciprocal Rank Fusion (k=60) -- zero LLM tokens, < 15ms.
4. **Bound** output to Top-M (M ≤ 3) candidates for the orchestrator.

## Configuration

On first run, the skill creates `.scout-fleet.json` in the repository:

```json
{
  "model": "gemini-flash-lite",
  "mode": "pareto",
  "topM": 3,
  "rrfK": 60,
  "timeoutMs": 30000,
  "fallbackToSequential": true
}
```

## Research

This skill is backed by empirical research from [Gaia Research](https://research.gaiaskilltree.com):

- **[Full research receipt](https://research.gaiaskilltree.com/research/parallel-scouting)** -- methodology, Pareto frontier analysis, orchestrator ingestion cost modeling
- **[Blog post](https://research.gaiaskilltree.com/blog/parallel-cheap-scouting-frontier)** -- accessible write-up of the 360-run benchmark
- **[Benchmark ledger](https://github.com/gaia-research/gaia-research/blob/main/scripts/scout-bench/data/ledger.jsonl)** -- raw JSONL data for all runs
- **[Benchmark scripts & fixtures](https://github.com/gaia-research/gaia-research/tree/main/scripts/scout-bench)** -- reproducible task prompts, ground truth, analysis

## License

Apache-2.0. See [LICENSE](LICENSE).

---

<p align="center">
  <a href="https://research.gaiaskilltree.com">
    <img src="powered-by-gaia.svg" alt="Powered by Gaia Research" width="200" />
  </a>
</p>
