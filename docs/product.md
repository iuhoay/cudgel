# Cudgel Product Brief

## Positioning

Cudgel is a personal AI work agent that turns developer notifications into actionable tasks, runs focused workflows like review and codegen, and keeps an auditable record of what it decided and did.

In Chinese:

Cudgel 是一个个人 AI 工作代理，把 GitHub、Linear 等通知转成可执行任务，并用可审计的 workflow 自动完成 review、codegen、修 CI、汇总等工作。

## Product Thesis

Developer notifications are usually not the real unit of work. A GitHub mention, a failing CI job, a Linear comment, and a review request often point to the same underlying job.

Cudgel should receive those signals, normalize them, decide what matters, group related context into tasks, and run bounded agent workflows that produce inspectable results.

The product should feel like a personal operator, not a chat app and not a generic todo list.

## Initial Audience

The first user is a solo technical builder who works across multiple repositories and tools, and wants fewer context switches when handling:

- GitHub pull requests, review requests, CI failures, issues, and mentions.
- Linear issues, assignments, comments, and status changes.
- Manual tasks that should become agent-executable work.
- Code generation, review, investigation, summarization, and follow-up loops.

## Non-Goals

Do not build these in the first version:

- A generic team task manager.
- A full chat-first AI assistant.
- A universal automation platform.
- Deep multi-user permissions.
- Autonomous merge, push, or external commenting without explicit confirmation.
- A broad connector marketplace.
- A large memory system before task execution proves value.

## Core Loop

See [Architecture](architecture.md) for the cloud control plane and local execution worker split.

1. Receive an external event.
2. Normalize it into a source-agnostic event.
3. Decide whether it matters and what should happen.
4. Create or update a task.
5. Run a bounded workflow when appropriate.
6. Produce an auditable result.
7. Ask for user approval before external side effects.

## Core Objects

See [Data Model](data-model.md) for the first implementable version of these objects.

### Event

A normalized record of something that happened outside Cudgel.

Fields:

- `source`: `github`, `linear`, `manual`, or another adapter.
- `event_type`: The adapter-specific event category normalized into a stable enum.
- `actor`: The external user or system that caused the event.
- `subject`: The PR, issue, comment, check run, task, or other object.
- `url`: The canonical external URL, when present.
- `repo`: Repository identity, when present.
- `project`: Project or workspace identity, when present.
- `raw_payload`: The original webhook payload.
- `received_at`: When Cudgel received the event.

### Decision

An explainable triage result for an event.

Fields:

- `event_id`
- `action`: `ignore`, `record`, `create_task`, `merge_task`, `run_workflow`, or `ask_user`.
- `confidence`
- `reason`
- `policy_used`
- `created_task_id`

### Task

The agent-executable unit of work.

Fields:

- `title`
- `status`: `inbox`, `planned`, `running`, `blocked`, `done`, or `archived`.
- `source_events`
- `context_refs`
- `desired_outcome`
- `acceptance_criteria`
- `agent_plan`
- `attempts`

Task types:

- Human task: needs the user's judgment or action.
- Agent task: can be progressed by a workflow.

### Workflow

A bounded procedure the agent can run repeatedly with predictable inputs and outputs.

Initial workflows:

- `github_pr_review`: Inspect a PR diff and relevant context, then produce review findings.
- `github_ci_fix`: Inspect a failing CI check, locate the failure, and propose or apply a fix.
- `linear_issue_codegen`: Convert a Linear issue into a plan, branch, implementation, and verification.
- `daily_digest`: Summarize what needs attention today.
- `stale_task_sweep`: Identify stuck tasks and explain the blocker.

### Run

An execution record for a workflow.

Fields:

- `task_id`
- `workflow`
- `status`
- `started_at`
- `finished_at`
- `inputs`
- `steps`
- `outputs`
- `files_changed`
- `external_actions`
- `final_summary`

### Memory

Reusable context that helps future decisions and workflow execution.

Memory is split between the cloud and the local worker. Cloud memory stores durable summaries, decisions, task history, preferences, and approved artifacts. Local memory stores machine-specific execution context, repository paths, local tool configuration, raw logs, and sensitive workspace details.

Initial memory types:

- User memory: preferences, automation policies, approval rules, and communication style. This belongs in the cloud after confirmation.
- Project memory: repository runbooks, test commands, PR workflow, and common failure patterns. Summaries belong in the cloud; machine-specific details belong local.
- Task memory: source events, decisions, attempts, blockers, artifacts, and outcomes. This belongs in the cloud.
- Execution memory: local repo paths, environment details, full command logs, agent caches, and raw workspace context. This belongs local unless explicitly uploaded as a summary or debug artifact.

Memory should support task execution. It should not become the product center before the event-to-task-to-workflow loop works.

## MVP

The first version should prove one narrow loop:

1. Receive GitHub webhooks.
2. Ingest PR, CI, mention, and issue events into an inbox.
3. Triage events into decisions and tasks.
4. Run one workflow: `github_pr_review`.
5. Produce a local review artifact.
6. Ask for user confirmation before posting anything back to GitHub.

Success means the system reliably reduces the cost of deciding what needs attention and produces useful review output with enough context to trust or reject it quickly.

## Product Principles

- Source-agnostic core, adapter-specific edges.
- Bounded workflows before general autonomy.
- Auditable decisions before silent automation.
- User confirmation before external side effects.
- Memory as execution leverage, not as the first product surface.
- Optimize for fewer context switches, not for more notifications.

## Roadmap

### Phase 1: Local Product Skeleton

- Product brief.
- Initial data model.
- Local task inbox.
- Manual task creation.
- GitHub webhook receiver stub.
- Decision log.

### Phase 2: GitHub Review Loop

- GitHub webhook verification.
- PR event ingestion.
- Repository checkout context.
- PR diff and file context loading.
- Review workflow.
- Local review artifact.
- User-approved GitHub comment.

### Phase 3: CI and Codegen

- Failing check ingestion.
- CI log inspection.
- Patch generation.
- Test command execution.
- Draft PR or branch workflow.

### Phase 4: Linear

- Linear webhook ingestion.
- Issue assignment and mention handling.
- Issue-to-task conversion.
- Linear issue codegen workflow.
- User-approved Linear updates.

### Phase 5: Personal Operating Layer

- Daily digest.
- Stale task sweep.
- Preference policies.
- Project runbooks.
- Historical task memory.
