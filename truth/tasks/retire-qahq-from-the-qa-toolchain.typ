#import "@local/mindtape:0.2.0": *
#import "../lib.typ": *

#show: task.with(
  title: "Retire qahq from the QA toolchain",
  kind: "dev",
  priority: ice(
    impact: 5,
    confidence: 0.9,
    ease: 8,
  ),
  difficulty: 2,
  tags: ("tooling", "nix"),
  estimate: (src-files: 4),
  x-goals: (
    product: (
      instant-search: neutral,
      any-fb2: neutral,
      safe-index: neutral,
      one-core: neutral,
      usable-files: neutral,
    ),
    process: (
      sound-codebase: helps[a flake that takes flibrarian as an input no longer locks qahq and its QA tool tree],
      docs-match-code: neutral,
    ),
  ),
  assignee: "agent",
  status: done(2026, 12, 18),
)

== Problem

+ Read `flake.nix` at the current main branch. The root flake takes `qahq` for `ejectest` and `linecop` in its dev shell, so every flake that takes flibrarian as an input locks `qahq` and its whole tool tree, and the dev pins cannot move separately from the build inputs.
+ 🔴 The root lock carries the `qahq` subtree instead of only `nixpkgs`, and the DuckDB extension helper lives inline in `flake.nix` so the dev shell cannot share it once the shell moves.

== TO-BE

- 🟢 The root flake takes only `flake-parts` and `nixpkgs`; a consumer locks those and no QA tools.
- 🟢 `nix/dev/flake.nix` takes `ejectest` and `linecop` directly from `github:mlavrinenko/<tool>` with its own lock pinned to the revisions `qahq` had locked. `ejectest` cuts the `qahq` input its own dev shell carries via `inputs.qahq.follows = ""`.
- 🟢 `nix develop` loads the dev partition through `flake-parts` and keeps every tool and export, with `nix/duckdb.nix` shared by the packages and the shell.
- 🟢 The binary cache stays `mlavrinenko` (`nixConfig` and the existing Cachix CI step); no new cache caller is added.

== Changes

- `flake.nix`: move to `flake-parts` with build inputs only (`flake-parts` and `nixpkgs`), keep `nixConfig`, `packages.default` and `packages.web`, and load `./nix/dev/shell.nix` through `partitions.dev`.
- `nix/duckdb.nix`: extract the DuckDB extension helper shared by the root packages and the dev shell.
- `nix/dev/flake.nix`, `nix/dev/shell.nix`, `nix/dev/flake.lock`: direct tool inputs and the dev shell.
- `flake.lock`: relock with only `flake-parts` and `nixpkgs`, keeping the pinned nixpkgs revision.

== Rollback

- Restore the previous `flake.nix` and `flake.lock`, remove `nix/dev` and `nix/duckdb.nix`, and inline the DuckDB helper again. The `qahq` input and its pinned lock return with them.

== Out of scope

- Bumping `ejectest` or `linecop` past the revisions `qahq` already locked. Each input tracks `main` and bumps on its own.
- Changing the Cachix CI setup. It already points at `mlavrinenko`.

== Dogfood

`nix develop` uses the direct `ejectest` and `linecop` with the same DuckDB exports, and a flake that takes flibrarian as an input locks no QA tools.
