# lean-mathlib-cache

A reusable GitHub Action that sets up [elan] + Lean for a [Lake] project,
caches the Lake build state + elan toolchain + Mathlib oleans, and
optionally hydrates prebuilt Mathlib `.olean` artifacts from the official
cache.

[elan]: https://github.com/leanprover/elan
[Lake]: https://github.com/leanprover/lean4/tree/master/src/lake

## The pattern

Every Lean 4 project's CI currently reproduces the same ~50-line dance:

1. Install elan
2. Resolve the toolchain from `lean-toolchain`
3. Cache `~/.elan` + `<project>/.lake` + `~/.cache/mathlib` with a key
   hashing `lean-toolchain` + `lakefile.{lean,toml}` + `lake-manifest.json`
4. Run `lake exe cache get` to hydrate Mathlib oleans (turning a ~1h cold
   build into ~5 minutes)
5. `lake build`

The community has no standard action for this. Everyone hand-rolls it,
and the per-project drift is real (one repo's restore-keys don't match
another's; one forgets the `mathlib` cache path; one forgets the
`lake-manifest.json` hash component and silently rebuilds on every dep
bump).

This action packages the canonical idiom.

## Usage

```yaml
# .github/workflows/lean.yml
name: Lean

on:
  pull_request:
    paths: ['lean/**']
  push:
    branches: [main]
    paths: ['lean/**']

jobs:
  lake-build:
    runs-on: ubuntu-latest
    timeout-minutes: 60
    steps:
      - uses: actions/checkout@v6
      - uses: coproduct-opensource/lean-mathlib-cache@v1.0.0
        with:
          lean-project-dir: lean
          build-target: MyProject
```

Pin the patch (`@v1.0.0`) by default — the same anti-drift philosophy
this action's siblings ([aeneas-ci]) enforce. The floating major (`@v1`)
is available if you want auto-uptake of bugfixes within the v1 line.

[aeneas-ci]: https://github.com/coproduct-opensource/aeneas-ci

## Inputs

| Input | Required | Default | Notes |
|---|---|---|---|
| `lean-project-dir` | yes | — | Path to the Lake project (containing `lean-toolchain` and `lakefile.lean`/`lakefile.toml`). |
| `build-target` | no | `''` | Optional Lake target. If empty, the action just sets up the environment. |
| `fetch-mathlib-cache` | no | `'true'` | Run `lake exe cache get`. Set `'false'` for projects without a Mathlib dep. |
| `cache-key-prefix` | no | `'lean'` | Cache-key namespace. Use different prefixes for multiple Lean projects in one repo. |
| `fail-on-mathlib-cache-miss` | no | `'false'` | Fail the build if `lake exe cache get` doesn't hydrate. Usually you want cold builds to proceed. |

## Outputs

| Output | Value |
|---|---|
| `cache-hit` | `'true'` if the Lake/Mathlib cache key hit exactly; `'false'` otherwise. |
| `lean-version` | Resolved Lean version (first line of `lean --version`). |

## Cache key strategy

The action keys on `<prefix>-<runner.os>-<hashFiles(...)>`, where
`hashFiles` covers:

- `lean-toolchain` — bumping the Lean version invalidates everything
- `lakefile.lean` and `lakefile.toml` — bumping deps in either spelling invalidates
- `lake-manifest.json` — bumping the resolved commit of any dep invalidates

`restore-keys` falls back to `<prefix>-<runner.os>-` so a partial hit
still hydrates `~/.elan` and a previous `.lake` snapshot, dramatically
shortening incremental builds even on cache-key churn.

## Multiple Lean projects in one repo

Use distinct `cache-key-prefix` values so the projects don't fight over
the same key:

```yaml
- uses: coproduct-opensource/lean-mathlib-cache@v1.0.0
  with:
    lean-project-dir: crates/core/lean
    cache-key-prefix: core-lean
    build-target: Core

- uses: coproduct-opensource/lean-mathlib-cache@v1.0.0
  with:
    lean-project-dir: crates/verifier/lean
    cache-key-prefix: verifier-lean
    build-target: Verifier
```

## Related anti-patterns

- **Don't commit `.lake/`** — it's reproducible from the manifest. Cache
  it, `.gitignore` it.
- **Don't enable `precompileModules`** on libraries that import Mathlib
  ([leanprover/lean4#9420](https://github.com/leanprover/lean4/issues/9420)).
  Symptom is the Mathlib build dominating wall time even with the cache.
- **Don't omit `lake-manifest.json` from the hash** — dep bumps silently
  reuse a stale cache. This is the most common hand-rolled-CI bug.
- **Don't share one cache key across Lean projects** — a downstream
  build invalidates the upstream cache and you lose the
  `lake exe cache get` win.

## Why this exists

The Lean 4 ecosystem has converged on a `lake exe cache get`-shaped
workflow for Mathlib, but nobody has packaged the surrounding cache
hygiene as a reusable Action. Every project either:

- (a) ships a 50-line elan/cache/lake-build boilerplate at the top of
  each workflow (most common), or
- (b) skips the Mathlib cache entirely and burns ~1h on every cold run
  (occasionally seen on small projects), or
- (c) copies the boilerplate from another project and inherits whatever
  bug that project hadn't found yet.

This action picks (d): a one-line `uses:` that codifies the canonical
pattern and gets updated centrally when the ecosystem moves.

## Examples

- `examples/minimal/` — single-file Lean project with no Mathlib dep.
  Exercises the action's elan install + Lake cache path; runs in CI on
  every push.

## Sibling actions

- [`coproduct-opensource/aeneas-ci`](https://github.com/coproduct-opensource/aeneas-ci) —
  Aeneas-generated Lean tree freshness check (the natural pairing for
  Rust-to-Lean verified projects).

## License

MIT. See [LICENSE](LICENSE).
