# Security Policy

mirops-action runs in your CI pipeline: it downloads the mirops CLI and runs `mirops scan` against
your ClusterMirror report. We take its security seriously and appreciate responsible disclosure.

## Supported versions

Security fixes land on the latest release, and the major tag (`v0`) moves to it. Pin `@v0` to get
fixes automatically, or pin a release (`@v0.1.0`) or a commit SHA and update it yourself.

| Version | Supported |
| --- | --- |
| latest release (and `@v0`) | ✅ |
| older releases | ❌ (please upgrade) |

## Reporting a vulnerability

**Please do not open a public issue for security vulnerabilities.**

Report privately through either channel:

- **GitHub private vulnerability reporting** — *Security → Report a vulnerability* on the repository.
  This opens a private advisory visible only to the maintainers.
- **Email** — [security@mirops.com](mailto:security@mirops.com).

Please include a description of the issue and its impact, steps to reproduce, and the affected
version(s) and runner (OS and architecture).

### What to expect

- **Acknowledgement** within a few business days.
- An assessment and, if confirmed, a fix timeline shared with you.
- Credit in the advisory once a fix is released, unless you prefer to remain anonymous.

## Scope notes

- **What it downloads.** The action downloads the mirops CLI only from the
  [mirops-cli releases](https://github.com/miropshq/mirops-cli/releases) and installs it only if its
  SHA-256 matches the release's `checksums.txt`.
- **Credentials.** The action has no credential inputs and never handles secrets: the CLI reads the
  report with the credentials the job already has. Give the job **read-only** access to the report —
  `s3:GetObject` on the object, or *Storage Blob Data Reader* on the blob — preferably through OIDC
  (`aws-actions/configure-aws-credentials`, `azure/login`) rather than long-lived keys.
- **Inputs.** Inputs reach the scripts as environment variables, never interpolated into shell code.
- **Output.** The scan output (in the log, the job summary and the annotations) names workloads,
  namespaces and volumes from your cluster. Keep that in mind for workflows on public repositories,
  where run logs are public.
- **Pinning.** For the strictest supply-chain policies, pin the action to a full commit SHA.

Thank you for helping keep mirops and its users safe.
