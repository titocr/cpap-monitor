# Project working agreement

## Execution agreement

- Read the relevant README/runbook and scoped instructions; inspect Git status,
  branch/base and the implementation before editing. Preserve unrelated work.
- An authorized task includes routine implementation decisions, scoped edits,
  self-review, repair and proportionate verification. Proceed independently with
  the smallest coherent solution; record material assumptions.
- Verified code/runtime evidence establishes behavior, not permission to bypass
  policy. Investigate material contradictions; label historical guidance clearly.
- Existing authorization remains valid within its scope. Escalate only for missing
  authority, material policy conflicts, irreversible impact, or a blocker remaining
  after bounded safe alternatives. Finish independent work first; ask once for the
  smallest concrete decision, naming the governing rule. Silence is not approval.
- Review the complete task diff, repair task-caused failures and rerun affected
  checks. Do not weaken checks or silently expand scope. Keep secrets and personal
  content out of Git, routine logs and synthetic fixtures.
- Update handoffs only on material state changes. Finish with a concise receipt:
  outcome, checks actually run/results, unresolved exceptions and accurate local,
  commit, integration, publication and deployment state. Do not stop at an offer
  to continue authorized work.

## Project boundaries and verification

Start with README.md, docs/standard-runtime.md and infrastructure's current
cpap-monitor runtime runbook. docs/infrastructure-handoff.md describes retired
experiments, not pending execution authority. The standard config/card paths
contain real health data: never reset them as disposable candidates. Only explicitly
identified synthetic profiles are disposable. Preserve card originals and backups.
Use synthetic inputs for code/tests; inspect the relevant build/tool contracts.
Infrastructure owns host deployment, exposure, mounts and recovery. Device access,
real-data import, live configuration and network changes require scoped authority.
Do not alter therapy settings or infer clinical conclusions from engineering checks.
Report synthetic, image and actual device/UI evidence separately.
