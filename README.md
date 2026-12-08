<p align="center">
  <img src="https://raw.githubusercontent.com/miropshq/mirops-action/main/docs/images/mirops-logo.png" alt="Mirops" width="160" />
</p>

# Mirops GitHub Action

[![Release](https://img.shields.io/github/v/release/miropshq/mirops-action)](https://github.com/miropshq/mirops-action/releases/latest)
[![License: Apache 2.0](https://img.shields.io/badge/License-Apache_2.0-blue.svg)](LICENSE)

> **Block the deploy that would break something running.**

Check a deploy against the live mirror of your Kubernetes cluster, in GitHub Actions — and block it when it would break something running.

The action installs the [mirops CLI](https://github.com/miropshq/mirops-cli) (checksum verified) and runs `mirops scan` with the inputs you give it. All the logic is the CLI's: it reads the [ClusterMirror](https://github.com/miropshq/mirops) report the operator publishes, lays your change over it, and fails the step only when the change would break something. It never talks to the cluster.

## Usage

The current version is **v0.1.2**. The examples pin it, `@v0.1.2`. To get every new v0 release without
touching your workflow, use `@v0` instead — it moves to each one. For the strictest policies, pin a full
commit SHA.

The report can live in Amazon S3 or Azure Blob Storage; the job reads it with its own credentials,
through OIDC — no stored keys.

**Amazon S3**

```yaml
permissions:
  contents: read
  id-token: write                                  # OIDC
steps:
  - uses: actions/checkout@v4
  - uses: aws-actions/configure-aws-credentials@v4
    with:
      role-to-assume: ${{ vars.MIROPS_ROLE_ARN }}  # s3:GetObject on the report
      aws-region: us-east-1
  - uses: miropshq/mirops-action@v0.1.2
    with:
      source: s3://my-reports/prod/default.mirops
      file: deploy/
      namespace: payments
      enforce: true
```

**Azure Blob Storage**

```yaml
permissions:
  contents: read
  id-token: write                                  # OIDC
steps:
  - uses: actions/checkout@v4
  - uses: azure/login@v2
    with:
      client-id: ${{ vars.AZURE_CLIENT_ID }}       # Storage Blob Data Reader on the report
      tenant-id: ${{ vars.AZURE_TENANT_ID }}
      subscription-id: ${{ vars.AZURE_SUBSCRIPTION_ID }}
  - uses: miropshq/mirops-action@v0.1.2
    with:
      source: azure://myaccount/reports/default.mirops
      file: deploy/
      namespace: payments
      enforce: true
```

## What you see in a run

| The scan | The step | Annotations (on the run and the pull request) | Job summary |
| --- | --- | --- | --- |
| passes (exit `0`) | ✅ passes | — | ✅ passed, with the scan output |
| blocks a change, with `enforce` (exit `1`) | ❌ fails | one **error** per `✗ BLOCK` | ❌ blocked, with the scan output |
| finds a `✗ BLOCK` without `enforce` (exit `0`) | ✅ passes | one **warning** per `✗ BLOCK` | ✅ passed, with the scan output |
| can't evaluate (exit `2`) — a stale or unreachable report, an unknown namespace, a chart that wasn't rendered | ❌ fails | one **error** with the reason | ⚠️ couldn't evaluate, with the scan output |

When the step fails, its last line says why — for example *mirops scan exited 2: it couldn't evaluate the change* —
and the annotation carries the CLI's reason, such as *the mirror report is 766h35m0s old (--max-mirror-age 1h0m0s)*.

## The impact stage

Put the check between build and deploy. `deploy` needs `impact`, so when the check blocks, the deploy doesn't run:

```yaml
jobs:
  impact:
    runs-on: ubuntu-latest
    permissions:
      contents: read
      id-token: write                 # OIDC: assume the AWS role, no stored keys
    steps:
      - uses: actions/checkout@v4
      - uses: aws-actions/configure-aws-credentials@v4
        with:
          role-to-assume: ${{ vars.MIROPS_ROLE_ARN }}   # s3:GetObject on the report
          aws-region: us-east-1
      - uses: miropshq/mirops-action@v0.1.2
        with:
          source: s3://my-reports/prod/default.mirops
          file: deploy/
          namespace: payments
          enforce: true

  deploy:
    needs: impact                     # skipped when the impact check blocks
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - run: kubectl apply -n payments -f deploy/
```

Without `enforce`, the same step reports what it finds and never fails — a good way to start.

## Where the report comes from

`source` is the ClusterMirror report, `<name>.mirops`. Its prefix picks where it's read from and which credentials are used — the action has no credential inputs; it uses whatever the job already has:

| `source` | Example | Credentials |
| --- | --- | --- |
| `s3://<bucket>/<key>` | `s3://my-reports/prod/default.mirops` | The AWS SDK chain: a role from `aws-actions/configure-aws-credentials`, the machine's role or IRSA on a self-hosted runner, or `AWS_*` variables. Needs `s3:GetObject`. |
| `azure://<account>/<container>/<blob>` | `azure://myaccount/reports/default.mirops` | `DefaultAzureCredential`: `azure/login`, a managed or workload identity on a self-hosted runner, or `AZURE_*` variables. Needs read on the blob (Storage Blob Data Reader). |
| `http(s)://…` | `http://mirops-reports.mirops:8084/reports/default.mirops?kind=ClusterMirror` | None — the operator's report service, reachable only from a runner inside the cluster. |
| a path | `./default.mirops` | None — a report an earlier step downloaded. |

### Stored keys, when OIDC isn't an option

OIDC is the safer choice — nothing long-lived to store or rotate. When it isn't available, the same SDK chains read keys from environment variables: set them on the step, from GitHub secrets.

**AWS access keys** — an IAM user (or keys) with `s3:GetObject` on the report:

```yaml
- uses: miropshq/mirops-action@v0.1.2
  env:
    AWS_ACCESS_KEY_ID: ${{ secrets.AWS_ACCESS_KEY_ID }}
    AWS_SECRET_ACCESS_KEY: ${{ secrets.AWS_SECRET_ACCESS_KEY }}
    AWS_REGION: us-east-1
  with:
    source: s3://my-reports/prod/default.mirops
    file: deploy/
    enforce: true
```

Temporary keys also need `AWS_SESSION_TOKEN`.

**Azure service principal with a client secret** — with *Storage Blob Data Reader* on the report:

```yaml
- uses: miropshq/mirops-action@v0.1.2
  env:
    AZURE_CLIENT_ID: ${{ vars.AZURE_CLIENT_ID }}
    AZURE_TENANT_ID: ${{ vars.AZURE_TENANT_ID }}
    AZURE_CLIENT_SECRET: ${{ secrets.AZURE_CLIENT_SECRET }}
  with:
    source: azure://myaccount/reports/default.mirops
    file: deploy/
    enforce: true
```

A certificate works too: `AZURE_CLIENT_CERTIFICATE_PATH` instead of `AZURE_CLIENT_SECRET`. A storage account key or a SAS token does **not** — the CLI authenticates with Microsoft Entra ID only.

### Self-hosted runner in the cloud

On a runner that runs in AWS (EC2, or EKS with IRSA or Pod Identity) or in Azure (a VM with a managed identity, or AKS with workload identity), no login step is needed — the SDK picks up the machine's or the pod's identity. With more than one user-assigned identity on an Azure VM, set `AZURE_CLIENT_ID` to the one to use.

## Helm, Kustomize and Terraform

`file` reads rendered YAML or JSON, a directory of them, or a Terraform plan in JSON. Render the source first:

```yaml
- run: helm template payments ./chart > rendered.yaml
# or: kustomize build overlays/prod > rendered.yaml
# or: terraform show -json plan.out > rendered.json
- uses: miropshq/mirops-action@v0.1.2
  with:
    source: s3://my-reports/prod/default.mirops
    file: rendered.yaml
    namespace: payments
    enforce: true
```

Or install only and pipe it yourself:

```yaml
- uses: miropshq/mirops-action@v0.1.2
  with:
    install-only: true
- run: helm template payments ./chart | mirops scan -f - -n payments --enforce
  env:
    MIROPS_SOURCE: s3://my-reports/prod/default.mirops
```

## Upgrade gate

With upgrade analysis on in the operator, gate a Kubernetes upgrade on its verdict:

```yaml
- uses: miropshq/mirops-action@v0.1.2
  with:
    source: s3://my-reports/prod/default.mirops
    upgrade: true
    upgrade-source: s3://my-reports/prod/to-1-35.mirops
    enforce: true
    enforce-level: critical         # or warning, to also fail on WARNING
```

## Inputs

Every scan input maps to the CLI's `MIROPS_*` variable. An input you leave empty isn't set, so `MIROPS_*` variables on the job or workflow still apply.

| Input | CLI | Default | Description |
| --- | --- | --- | --- |
| `version` | — | `latest` | CLI version to install, such as `0.3.0` |
| `install-only` | — | `false` | Install the CLI and add it to the `PATH`, without running a scan |
| `source` | `MIROPS_SOURCE` | — | The ClusterMirror report |
| `file` | `MIROPS_FILE` | — | The change to check: a manifest, a directory, or a Terraform plan in JSON |
| `namespace` | `MIROPS_NAMESPACE` | — | Namespaces to show and, with `file`, to judge the change in: one, a comma-separated list, or `all` |
| `upgrade` | `MIROPS_UPGRADE` | `false` | Run the upgrade check |
| `upgrade-source` | `MIROPS_UPGRADE_SOURCE` | — | The UpgradeAnalysis report to gate on |
| `enforce` | `MIROPS_ENFORCE` | `false` | Fail the step when a check blocks |
| `enforce-level` | `MIROPS_ENFORCE_LEVEL` | `critical` | Minimum upgrade decision that blocks: `critical` or `warning` |
| `max-mirror-age` | `MIROPS_MAX_MIRROR_AGE` | `1h` | Oldest mirror report the impact check accepts |
| `output` | `MIROPS_OUTPUT` | `table` | `table` or `json` |
| `working-directory` | — | `.` | Where to run the scan; relative `source` and `file` paths are read from here |
| `summary` | — | `true` | Write the scan output to the job summary |

## Outputs

| Output | Description |
| --- | --- |
| `exit-code` | `0` passed · `1` a check blocked (with `enforce`) · `2` couldn't evaluate |
| `version` | The installed CLI version, such as `v0.3.0` |

Exit `2` — an unreachable or stale report, an unknown namespace, a chart that wasn't rendered — always fails the step: it's never a silent pass.

## Runners

Linux (x64, ARM64), macOS (x64, ARM64) and Windows (x64). The scan steps use `bash`, which every GitHub-hosted runner has.

## Privacy

The action collects no data and sends nothing to Mirops or anyone else. On the runner it:

- downloads the mirops CLI from the [mirops-cli releases](https://github.com/miropshq/mirops-cli/releases) on GitHub and checks it against the release's `checksums.txt`;
- reads your ClusterMirror report — and the UpgradeAnalysis report, with `upgrade` — from the `source` you give it, with the job's own credentials;
- writes only to the job: its log, its summary, the annotations and the step's outputs.

The scan output names workloads, namespaces and volumes from your cluster; on a public repository, run logs are public. See [SECURITY.md](SECURITY.md) for credentials and pinning.

## More

- [Check a deploy against the mirror](https://docs.mirops.com/guides/getting-started/check-a-deploy) — a full pipeline, with and without `--enforce`
- [Impact of a change](https://docs.mirops.com/cli/impact) — what blocks and what doesn't
- [CLI reference](https://docs.mirops.com/cli/reference) — every flag, source and exit code

## License

[Apache 2.0](LICENSE)
