# Cudgel Architecture

## Summary

Cudgel is split into two parts:

- Cloud control plane: receives external notifications, normalizes events, triages work, stores tasks, coordinates workers, presents artifacts, and performs user-approved external side effects.
- Local execution worker: runs on the user's machine, has access to local repositories and developer tools, executes bounded workflows through Codex, Claude Code, or other adapters, and reports structured results back to the cloud.

The cloud should stay always-on. The local worker should hold the sensitive execution context.

See [Data Model](data-model.md) for the first cloud tables and local worker state files implied by this architecture.

## High-Level Flow

```txt
GitHub / Linear / other sources
        |
        v
Cloud Cudgel
- webhook receiver
- event normalization
- triage and policies
- task queue
- approval UI
- run history
        |
        | pull, websocket, or long polling
        v
Local Cudgel Worker
- repository access
- local secrets
- Codex / Claude Code adapters
- command execution
- test execution
- diff and artifact generation
        |
        v
Cloud Cudgel
- artifact display
- user approval
- GitHub / Linear updates
```

## Responsibility Boundary

### Cloud

The cloud owns coordination and external integration.

Responsibilities:

- Receive webhooks from GitHub, Linear, and future sources.
- Verify webhook signatures.
- Normalize raw payloads into source-agnostic events.
- Run triage policies.
- Create, merge, and update tasks.
- Queue workflow requests for local workers.
- Store decision logs, task state, run summaries, and artifacts.
- Present approval UI.
- Perform approved external actions, such as posting a GitHub review comment or updating a Linear issue.

The cloud should not:

- Clone private repositories for codegen workflows in the first version.
- Store local developer secrets.
- SSH into the user's machine.
- Send arbitrary shell commands to local workers.
- Perform external side effects without user approval.

### Local Worker

The local worker owns execution.

Responsibilities:

- Register the local machine and its capabilities.
- Pull eligible workflow requests from the cloud.
- Resolve repository paths and local project context.
- Invoke Codex, Claude Code, or another execution adapter.
- Run local commands needed by the workflow, such as tests or linters.
- Generate structured artifacts, logs, and diffs.
- Upload run results to the cloud.

The local worker should not:

- Accept inbound connections from the cloud.
- Execute arbitrary cloud-provided shell.
- Post to GitHub or Linear directly unless the user has explicitly allowed that mode.
- Hide commands, diffs, or external actions from the run record.

## GitHub Integration

Cudgel integrates with GitHub as a **GitHub App** (not OAuth, not a personal access token).

- **Webhooks.** The app has a single webhook with one secret. The cloud verifies each delivery's `X-Hub-Signature-256` (HMAC-SHA256 over the raw body) against that secret, then normalizes and stores the payload as an event. Deliveries are deduplicated on `X-GitHub-Delivery` for idempotent ingestion.
- **Identity and installations.** Users install the app on their account, org, or repositories. Deliveries carry `installation.id`, which the cloud resolves to a `connected_accounts` row (`provider_account_id` = installation id) and, through it, to the user and repositories. The install flow can start config-driven for the solo user before any OAuth install UI exists.
- **Acting on GitHub.** The cloud holds the app private key and mints short-lived installation access tokens to perform approved external actions (PR comments, reviews). Actions appear under the app's bot identity, use fine-grained permissions, and are revocable per installation.
- **Credential boundary.** The GitHub App private key and webhook secret are **cloud** secrets. Post-back is cloud-only; the local worker never posts to GitHub directly. This does not contradict "secrets stay local," which governs local dev/execution secrets, not the cloud's own integration credential.

For local development, GitHub cannot reach `localhost`; route deliveries through a tunnel (for example `smee.io`, `cloudflared`, or `ngrok`) to `/webhooks/github`.

## Connection Model

The local worker should initiate the connection to the cloud.

Allowed transport options:

- Long polling for the first implementation.
- Websocket once live progress matters.
- Background job polling for simple scheduled runs.

Avoid cloud-to-local SSH, reverse tunnels, or remote shell in the first version. They expand the security surface before the product has proven the workflow value.

## Worker Registration

When a worker starts, it registers:

- `machine_id`
- `machine_name`
- `user_id`
- `worker_version`
- `capabilities`
- `available_repositories`
- `agent_adapters`
- `last_seen_at`

Example capabilities:

```json
{
  "workflows": ["github_pr_review"],
  "agents": ["codex", "claude_code"],
  "repositories": [
    {
      "provider": "github",
      "owner": "iuhoay",
      "name": "cudgel",
      "local_path": "/Users/iuhoay/Code/self_works/cudgel"
    }
  ]
}
```

The cloud uses registration to route tasks, but the local worker remains responsible for validating that a requested repository exists locally.

## Workflow Request Contract

Cloud-to-worker requests must be typed. The first version should only allow known workflow names with strict schemas.

Example:

```json
{
  "request_id": "wfr_123",
  "task_id": "task_123",
  "workflow": "github_pr_review",
  "repo": {
    "provider": "github",
    "owner": "iuhoay",
    "name": "cudgel"
  },
  "subject": {
    "type": "pull_request",
    "number": 12,
    "url": "https://github.com/iuhoay/cudgel/pull/12"
  },
  "inputs": {
    "review_depth": "normal",
    "post_back": false
  },
  "created_at": "2026-06-08T00:00:00Z"
}
```

The request does not contain shell commands. The worker maps the workflow name to local code.

## Run Result Contract

Worker-to-cloud results should be structured and auditable.

Example:

```json
{
  "request_id": "wfr_123",
  "task_id": "task_123",
  "status": "completed",
  "agent": {
    "provider": "codex",
    "version": "unknown"
  },
  "started_at": "2026-06-08T00:00:10Z",
  "finished_at": "2026-06-08T00:02:30Z",
  "commands": [
    {
      "summary": "Inspect pull request diff",
      "exit_status": 0
    }
  ],
  "artifacts": [
    {
      "type": "review",
      "title": "PR Review",
      "body": "No blocking findings."
    }
  ],
  "files_changed": [],
  "external_actions": [],
  "final_summary": "Reviewed PR 12 and found no blocking issues."
}
```

For failed runs, include a stable failure reason:

```json
{
  "status": "failed",
  "failure": {
    "code": "repository_not_found",
    "message": "Repository is not available on this machine."
  }
}
```

## Approval Model

External side effects require user approval by default.

Examples of external side effects:

- Posting a GitHub review comment.
- Requesting changes on a pull request.
- Pushing a branch.
- Opening a pull request.
- Updating a Linear issue status.
- Commenting on a Linear issue.

The cloud can store proposed actions as pending approvals:

```json
{
  "type": "github_pr_comment",
  "target_url": "https://github.com/iuhoay/cudgel/pull/12",
  "body": "Review body...",
  "source_run_id": "run_123"
}
```

After approval, the cloud performs the external action using its integration credentials and records the result.

## Memory Boundary

Memory is split between the cloud and the local worker.

The cloud stores durable, searchable, cross-device memory. The local worker stores machine-specific execution memory and sensitive raw context.

### Cloud Memory

Cloud memory answers:

- What happened?
- What did Cudgel decide?
- What did the user approve or reject?
- What should Cudgel remember next time?

Cloud memory includes:

- Task history.
- Decision logs.
- Run summaries.
- Approved artifacts.
- User preferences and automation policies.
- Repository runbook summaries, such as test commands and PR workflow.
- Searchable memory atoms extracted from completed tasks.

Cloud memory should not include:

- Local secrets.
- SSH keys or tokens.
- Full raw command output by default.
- Full repository contents.
- Unreviewed sensitive workspace context.

### Local Memory

Local memory answers:

- How does this machine execute work?
- Where are repositories checked out?
- Which agent adapters and local tools are available?
- What raw context did the agent need during execution?

Local memory includes:

- Machine registration metadata.
- Repository path mappings.
- Agent adapter configuration.
- Local execution caches.
- Local environment notes.
- Full logs and raw workspace context when needed for debugging.

Local memory should only upload summaries, artifacts, changed file lists, proposed actions, and selected debug logs to the cloud.

### Memory Sync

The local worker may upload extracted memory after a run, but it should be deliberate and structured.

Recommended upload types:

- `run_summary`
- `repo_runbook_update`
- `known_failure`
- `user_preference_candidate`
- `workflow_observation`

Example:

```json
{
  "type": "repo_runbook_update",
  "repo": {
    "provider": "github",
    "owner": "iuhoay",
    "name": "cudgel"
  },
  "body": "Use the local worker for code review. External GitHub comments require approval.",
  "source_run_id": "run_123"
}
```

User preferences should be confirmed before becoming durable policy.

## Security Principles

- Local worker pulls work; cloud does not call into the machine.
- No arbitrary shell command requests from the cloud.
- Workflow schemas are allowlisted.
- External side effects are proposed first and executed after approval.
- Local secrets stay local.
- Memory is split between durable cloud summaries and sensitive local execution context.
- Full logs and raw workspace context are opt-in uploads.
- Raw webhook payloads are retained for audit, but execution inputs should be minimized.
- Run logs should be useful but avoid leaking secrets.
- Worker tokens should be revocable per machine.

## MVP Architecture

The first implementation should contain:

- Cloud GitHub webhook receiver.
- Event normalization for pull request, issue, mention, and CI events.
- Task queue.
- Worker registration.
- Worker polling.
- Cloud memory tables for task history, decisions, run summaries, artifacts, and preferences.
- Local worker memory for machine metadata, repository mappings, and agent adapter config.
- One workflow request type: `github_pr_review`.
- Local worker CLI.
- One agent adapter, even if the adapter is initially a thin shell around the current Codex workflow.
- Structured review artifact upload.
- Cloud approval step before posting to GitHub.

## Later Extensions

- Websocket progress streaming.
- Multiple local workers.
- Worker routing by repository and capability.
- Claude Code adapter.
- CI fix workflow.
- Linear issue codegen workflow.
- Project runbooks and memory retrieval.
- Configurable policies for trusted repositories.
- Optional auto-post mode for low-risk workflows.
