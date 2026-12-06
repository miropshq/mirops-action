# Contributing to mirops-action

Thanks for your interest in mirops-action — the GitHub Action that installs the mirops CLI and runs `mirops scan`, so a deploy that would break something running is blocked before it ships. Contributions of all kinds are welcome: bug reports, features, and docs.

By participating you agree to abide by our [Code of Conduct](CODE_OF_CONDUCT.md).

## The ecosystem

Mirops keeps a live mirror of your Kubernetes cluster — every workload, Service, volume and add-on, what
depends on what, and what is broken right now — so you know what a failure or a change would break
before it happens. It's a few repositories that work together:

| Repo | What it is |
| --- | --- |
| **mirops** | The operator. Keeps the live **ClusterMirror** — the cluster's dependency graph and what's at risk right now — and publishes it as a report; runs upgrade analysis when it's turned on. |
| **mirops-cli** | `mirops scan` — checks a change, a namespace's state or a Kubernetes upgrade against those reports, in CI. |
| **mirops-action** (this repo) | The GitHub Action that installs the CLI and runs `mirops scan` in a workflow. |
| **mirops-headlamp-plugin** | The Headlamp plugin that shows the mirror and the upgrade analyses. |
| **helm-charts** | The Helm chart that installs the operator. |
| **mirops-compat** | The community add-on ↔ Kubernetes compatibility matrix that upgrade analysis checks add-ons against. |

All the checking logic lives in the **CLI**; this action only installs it, maps the inputs to its `MIROPS_*` variables, and reports the result. A change to what blocks belongs in **mirops-cli**.

## Getting started

A composite action — no container, no build step:

| File | What it does |
| --- | --- |
| `action.yml` | Inputs, outputs and the three steps: install, scan, and the result. |
| `scripts/install.sh` | Downloads the CLI for the runner, checks it against `checksums.txt`, adds it to the `PATH`. |
| `scripts/scan.sh` | Runs `mirops scan`, writes the job summary and one annotation per `✗ BLOCK` (or the reason it couldn't evaluate), records the exit code. |
| `scripts/result.sh` | Ends the action with the scan's exit code and a one-line reason. |
| `test/fixtures/` | A real ClusterMirror report from minikube and two changes: one that breaks something, one that doesn't. |

```bash
shellcheck scripts/*.sh
```

## Making a change

1. **Fork** and branch from **`main`** (`feat/…`, `fix/…`, `docs/…`).
2. Keep the change focused, and keep inputs flowing to the scripts through `env:` — never interpolate
   `${{ inputs.* }}` into a `run:` script.
3. Run `shellcheck scripts/*.sh` before pushing.
4. Try it in a real workflow before it's released: any repository can use the branch directly,
   `uses: <you>/mirops-action@<branch>`.
5. Open a PR **against `main`** with a Conventional Commits title.

Every PR runs ShellCheck, installs the CLI on Linux (x64, ARM64), macOS and Windows, and scans the
fixtures — expecting exit `1` for a blocked change under `enforce`, `0` without it, `0` for a safe
change and `2` for a stale report.

### Commit & PR conventions

PR titles follow **[Conventional Commits](https://www.conventionalcommits.org/)**. Pull requests are
squash-merged, so the title becomes the commit on `main`:

```
feat: …      # a new feature
fix: …       # a bug fix
docs: …      # documentation only
ci: …        # CI and release workflows
refactor: …  # no behavior change
test: …      # tests only
chore: …     # tooling, dependencies
```

`feat` cuts a minor release, `fix` (and `perf`) a patch; `docs`, `ci`, `refactor`, `test` and `chore`
cut none. A breaking change — renaming or removing an input, changing a default — adds a `!` (`feat!: …`) or a `BREAKING CHANGE:` footer, and goes out as a new major tag so `@v0` users aren't broken.

## How releases work

Every change goes **branch → `main`**, squash-merged. There's no beta branch: try a change from its
branch (`@<branch>`) before merging.

```text
your branch ──PR (squash)──▶ main ──▶ vX.Y.Z tag + GitHub Release ──▶ major tag (v0) moved to it
```

On each merge, the release workflow runs ShellCheck and a scan, then semantic-release publishes the
next version from the PR title, and the major tag (`v0`) is moved to it — so workflows using `@v0` get
the release without changing their `uses:` line.

## Reporting bugs & requesting features

Open an issue with what you expected, what happened, the action and CLI versions, the runner (OS and architecture), and the step's log or job summary (redacted). If the problem is in what `mirops scan` blocks, it likely belongs in [mirops-cli](https://github.com/miropshq/mirops-cli/issues). For security issues, **do not** open a public issue — see [SECURITY.md](SECURITY.md).

## License

By contributing, you agree that your contributions are licensed under the project's
[Apache License 2.0](LICENSE).
