# Cudgel Data Model

## Scope

This document defines the first cloud-side data model and the local worker state model.

The goal is not to finalize database migrations yet. The goal is to make the product architecture implementable without blurring cloud coordination, local execution, approvals, and memory.

## Cloud Tables

### users

Represents the Cudgel user.

Fields:

- `id`
- `email`
- `name`
- `timezone`
- `created_at`
- `updated_at`

### connected_accounts

OAuth or app installation identities for external services.

Fields:

- `id`
- `user_id`
- `provider`: `github`, `linear`, or another source.
- `provider_account_id`
- `display_name`
- `scopes`
- `status`: `active`, `expired`, `revoked`
- `created_at`
- `updated_at`

Secrets should use the platform secret store, not plain database columns.

### machines

Registered local worker machines.

Fields:

- `id`
- `user_id`
- `machine_name`
- `fingerprint`
- `worker_version`
- `status`: `online`, `offline`, `disabled`
- `last_seen_at`
- `created_at`
- `updated_at`

### worker_capabilities

Capabilities advertised by a machine.

Fields:

- `id`
- `machine_id`
- `capability_type`: `workflow`, `agent`, `tool`
- `capability_name`: for example `github_pr_review`, `codex`, `claude_code`
- `metadata`
- `created_at`
- `updated_at`

### repositories

Cloud identity for repositories known to Cudgel.

Fields:

- `id`
- `provider`: `github`
- `owner`
- `name`
- `external_id`
- `default_machine_id`
- `created_at`
- `updated_at`

### repository_checkouts

Machine-specific repository path mappings.

Fields:

- `id`
- `repository_id`
- `machine_id`
- `local_path`
- `status`: `available`, `missing`, `disabled`
- `last_verified_at`
- `created_at`
- `updated_at`

The cloud may store the path as routing metadata, but the local worker must verify it before execution.

### events

Normalized external events.

Fields:

- `id`
- `user_id`
- `source`: `github`, `linear`, `manual`
- `event_type`
- `actor`
- `subject_type`
- `subject_id`
- `subject_url`
- `repository_id`
- `project_key`
- `delivery_id`: Provider-supplied delivery identifier. Unique when present; used to make webhook ingestion idempotent across provider retries.
- `raw_payload`
- `received_at`
- `created_at`

### decisions

Auditable triage decisions for events.

Fields:

- `id`
- `event_id`
- `action`: `ignore`, `record`, `create_task`, `merge_task`, `run_workflow`, `ask_user`
- `confidence`
- `reason`
- `policy_used`
- `created_task_id`
- `created_workflow_request_id`
- `created_at`

### tasks

Agent-executable units of work.

Fields:

- `id`
- `user_id`
- `title`
- `status`: `inbox`, `planned`, `queued_for_worker`, `worker_offline`, `running`, `needs_approval`, `blocked`, `done`, `archived`
- `task_type`: `human`, `agent`
- `repository_id`
- `desired_outcome`
- `acceptance_criteria`
- `agent_plan`
- `blocked_reason`
- `priority`
- `created_at`
- `updated_at`

### task_events

Join table between tasks and source events.

Fields:

- `id`
- `task_id`
- `event_id`
- `relationship`: `created_from`, `related`, `merged_from`
- `created_at`

### workflow_requests

Typed work items queued for local workers.

Fields:

- `id`
- `task_id`
- `repository_id`
- `machine_id`
- `workflow`: `github_pr_review`, `github_ci_fix`, `linear_issue_codegen`
- `status`: `queued`, `claimed`, `running`, `completed`, `failed`, `cancelled`
- `input`
- `workflow_version`
- `prompt_version`
- `claimed_at`
- `created_at`
- `updated_at`

The `input` field must be schema-validated per workflow. It must not contain shell commands.

### workflow_runs

Execution records produced by local workers.

Fields:

- `id`
- `workflow_request_id`
- `task_id`
- `machine_id`
- `agent_provider`: `codex`, `claude_code`, or another adapter.
- `agent_version`
- `workflow_version`
- `prompt_version`
- `status`: `completed`, `failed`, `cancelled`
- `failure_code`
- `failure_message`
- `started_at`
- `finished_at`
- `command_summaries`
- `files_changed`
- `external_actions`
- `final_summary`
- `created_at`

### artifacts

User-facing output from workflow runs.

Fields:

- `id`
- `workflow_run_id`
- `task_id`
- `artifact_type`: `review`, `patch`, `summary`, `log`, `debug`
- `title`
- `body`
- `metadata`
- `visibility`: `normal`, `debug`, `sensitive`
- `created_at`

Full logs should default to `debug` or `sensitive` and require explicit upload.

### approvals

External actions awaiting user approval or already resolved.

Fields:

- `id`
- `task_id`
- `workflow_run_id`
- `action_type`: `github_pr_comment`, `github_review`, `git_push`, `linear_comment`, `linear_status_update`
- `target_url`
- `payload`
- `status`: `pending`, `approved`, `rejected`, `executed`, `failed`
- `requested_at`
- `resolved_at`
- `executed_at`
- `result`

### memories

Durable cloud memory entries.

Fields:

- `id`
- `user_id`
- `repository_id`
- `task_id`
- `workflow_run_id`
- `memory_type`: `user_preference`, `project_runbook`, `known_failure`, `task_outcome`, `workflow_observation`
- `body`
- `source`: `user_confirmed`, `run_extracted`, `manual`
- `status`: `candidate`, `active`, `archived`
- `created_at`
- `updated_at`

User preferences should start as `candidate` unless directly confirmed by the user.

### policies

User-configurable automation rules.

Fields:

- `id`
- `user_id`
- `scope_type`: `global`, `repository`, `workflow`
- `scope_id`
- `permission_level`: `read_only`, `local_write`, `external_write`
- `rule`
- `status`: `active`, `disabled`
- `created_at`
- `updated_at`

## Permission Levels

### read_only

Allowed without approval:

- Read webhook payloads.
- Read PR metadata and diffs.
- Read CI status and logs.
- Read Linear issue metadata.
- Create local review artifacts.

### local_write

Requires approval by default:

- Modify local files.
- Generate a patch.
- Run commands that change local state.
- Create local branches.

### external_write

Requires approval by default:

- Post a GitHub comment or review.
- Push a branch.
- Open a pull request.
- Update a Linear issue.
- Comment on a Linear issue.

## Worker Routing

First-version routing should be simple:

1. Use `repositories.default_machine_id` when present.
2. Otherwise use an available `repository_checkouts` row with required workflow capability.
3. If no worker is online, keep the task in `worker_offline`.
4. If multiple workers match, prefer the machine with the most recent successful run for that repository.

The first product UI can support manual binding of a repository to a machine.

## Local Worker State

The local worker keeps its own state outside the cloud database.

Suggested local files:

```txt
.cudgel/
- machine.json
- repos.json
- agents.json
- runs/
- cache/
```

### machine.json

Stores local machine identity.

Fields:

- `machine_id`
- `machine_name`
- `worker_token_ref`
- `cloud_url`
- `created_at`

### repos.json

Stores local repository mappings.

Fields:

- `provider`
- `owner`
- `name`
- `local_path`
- `default_agent`
- `enabled_workflows`

### agents.json

Stores local agent adapter configuration.

Fields:

- `provider`: `codex`, `claude_code`
- `enabled`
- `command`
- `default_model`
- `metadata`

Local state can contain machine-specific details. It should not be treated as durable cross-device memory.

## MVP Cut

The first implementation only needs:

- `users`
- `connected_accounts`
- `machines`
- `worker_capabilities`
- `repositories`
- `repository_checkouts`
- `events`
- `decisions`
- `tasks`
- `task_events`
- `workflow_requests`
- `workflow_runs`
- `artifacts`
- `approvals`
- `memories`

The first workflow only needs `github_pr_review`.

The first local worker only needs:

- registration
- polling
- repository checkout verification
- Codex or placeholder adapter
- review artifact upload

## Decisions

- **GitHub integration uses a GitHub App** (not OAuth or a personal access token). One app-level webhook with a single secret; users install the app, and deliveries carry `installation.id`. The cloud resolves the installation to a `connected_accounts` row (`provider_account_id` = installation id) and mints short-lived installation tokens from the app private key to perform actions. The install flow can start config-driven for the solo user before any OAuth install UI exists.
- **GitHub post-back is cloud-only.** The cloud holds the GitHub App private key and performs all approved external actions. "Secrets stay local" governs local dev/execution secrets, not the cloud's own integration credential. A local direct-post mode is not planned.

## Open Questions

- Should cloud memory support embeddings in the first version, or start with plain text search?
- Should local worker state be per-repository `.cudgel/` or global app data with repository mappings?
- Should raw webhook payload retention have a TTL?
