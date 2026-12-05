# Contributing to mirops-action

Thanks for your interest in mirops-action — the GitHub Action that installs the mirops CLI and runs
`mirops scan` in a pipeline, so a deploy that would break something running is blocked before it
ships. Contributions of all kinds are welcome: bug reports, features, and docs.

By participating you agree to abide by our [Code of Conduct](CODE_OF_CONDUCT.md).

## The ecosystem

mirops is a few repositories that work together:

| Repo | What it is |
| --- | --- |
| **mirops** | The operator — keeps the live ClusterMirror and publishes its report; runs upgrade analysis when it's on. |
| **mirops-cli** | `mirops scan` — checks a change, a namespace or an upgrade against the reports. |
| **mirops-action** (this repo) | Installs the CLI and runs `mirops scan` in GitHub Actions. |
| **mirops-headlamp-plugin** | The Headlamp plugin that shows the mirror. |
| **helm-charts** | The Helm chart that installs the operator. |
| **mirops-compat** | The community add-on ↔ Kubernetes compatibility matrix. |

All the checking logic lives in the **CLI**; this action only installs it, maps the inputs to its
`MIROPS_*` variables, and reports the result. A change to what blocks belongs in mirops-cli.

## How it's built

A composite action — no container, no build step:

| File | What it does |
| --- | --- |
| `action.yml` | Inputs, outputs and the three steps: install, scan, fail on a non-zero exit code. |
| `scripts/install.sh` | Downloads the CLI for the runner, checks it against `checksums.txt`, adds it to the `PATH`. |
| `scripts/scan.sh` | Runs `mirops scan`, writes the job summary and one annotation per `✗ BLOCK`, records the exit code. |
| `test/fixtures/` | A real ClusterMirror report from minikube and two changes: one that breaks something, one that doesn't. |

## Making a change

1. **Fork** and branch from **`main`** (`feat/…`, `fix/…`, `docs/…`).
2. Keep the change focused, and keep inputs flowing to the scripts through `env:` — never interpolate
   `${{ inputs.* }}` into a `run:` script.
3. Run `shellcheck scripts/*.sh` before pushing.
4. Try it in a real workflow before it's released: any repository can use the branch directly,
   `uses: <you>/mirops-action@<branch>`.
5. Open a PR **against `main`** with a [Conventional Commits](#commit--pr-conventions) title: the PR is
   squash-merged, so its title becomes the commit that decides the next version.

Every PR runs ShellCheck, installs the CLI on Linux (x64, ARM64), macOS and Windows, and scans the
fixtures — expecting exit `1` for a blocked change under `enforce`, `0` without it, `0` for a safe
change and `2` for a stale report.

### Commit & PR conventions

This project uses **[Conventional Commits](https://www.conventionalcommits.org/)** for PR titles:

```
feat: …      # a new feature (a new input, output, …)   → minor release
fix: …       # a bug fix                                → patch release
docs: …      # documentation only                       → no release
ci: …        # the release/CI workflows                 → no release
refactor: …  # no behavior change                       → no release
test: …      # tests only                               → no release
chore: …     # tooling                                  → no release
```

A breaking change — renaming or removing an input, changing a default — adds a `!` (`feat!: …`) or a
`BREAKING CHANGE:` footer, and goes out as a new major tag so `@v0` users aren't broken.

## How releases work

Every change goes **branch → `main`**, squash-merged. There's no beta branch: try a change from its
branch (`@<branch>`) before merging.

```text
your branch ──PR (squash)──▶ main ──▶ vX.Y.Z tag + GitHub Release ──▶ major tag (v0) moved to it
```

On each merge, the release workflow runs ShellCheck and a scan, then semantic-release publishes the
next version from the PR title, and the major tag (`v0`) is moved to it — so workflows using
`@v0` get the release without changing their `uses:` line.

## Reporting bugs & requesting features

Open an issue with what you expected, what happened, the action and CLI versions, the runner (OS and
architecture), and the step's log or job summary — redact cluster names you don't want public. If the
problem is in what `mirops scan` blocks, it likely belongs in
[mirops-cli](https://github.com/miropshq/mirops-cli/issues). For security issues, **do not** open a
public issue — see [SECURITY.md](SECURITY.md).

## License

By contributing, you agree that your contributions are licensed under the project's
[Apache License 2.0](LICENSE).
