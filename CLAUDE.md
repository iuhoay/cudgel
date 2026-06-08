# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What Cudgel is

Cudgel is a personal AI work agent that turns developer notifications (GitHub, Linear, …) into auditable tasks and runs bounded workflows like PR review and codegen. It splits into a **cloud control plane** (receives webhooks, normalizes events, triages, stores tasks/approvals, performs approved external actions) and a **local execution worker** (runs on the user's machine, accesses local repos, invokes agent adapters, runs commands/tests, produces artifacts).

**Status: planning only — no code yet.** `docs/` is the source of truth; read it before implementing and keep it in sync when direction changes:

- @docs/product.md — positioning, core objects, non-goals, roadmap
- @docs/architecture.md — cloud/local split, contracts, security principles
- @docs/data-model.md — cloud tables, local worker state, permission levels

## Planned stack

- Cloud control plane: **Ruby on Rails**.
- Local worker: **Ruby** CLI (same language as cloud).

## Architecture invariants (do not violate)

These are load-bearing security/design boundaries, not preferences:

- **Local worker pulls work; the cloud never calls into the machine.** No cloud-to-local SSH, reverse tunnels, or remote shell. The worker initiates the connection (long polling first).
- **Workflow requests are typed and allowlisted.** A request maps a known workflow name to local code; its `input` is schema-validated and **must never contain shell commands**.
- **External side effects require user approval by default** — posting GitHub comments/reviews, pushing branches, opening PRs, updating Linear. The cloud stores these as pending approvals and executes only after the user approves.
- **Secrets stay local.** The cloud stores durable summaries, decisions, and approved artifacts — not local secrets, tokens, full raw logs, or full repository contents. Raw logs/workspace context are opt-in uploads.

## MVP scope discipline

The first version proves **one loop only**: GitHub webhook → normalized event → decision → task → `github_pr_review` workflow → local review artifact → user approval before posting back. The only workflow is `github_pr_review`.

Do **not** build (explicit non-goals): a generic team task manager, a chat-first assistant, a universal automation platform, multi-user permissions, autonomous merge/push/comment without confirmation, a connector marketplace, or a large memory system before the event→task→workflow loop works.

## Conventions

- Commits: **Conventional Commits** (`feat:`, `fix:`, `docs:`, `chore:`, …).
- Branching: work on feature branches and open PRs into `main`; no direct commits to `main`.
