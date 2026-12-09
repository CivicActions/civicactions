---
name: prioritize-work
description: Assesses codebase state, open/merged PRs, Jira backlog (MAHOM), and full context docs (including untracked handoffs, plans, and punchlists) to determine ranked top priorities for implementation with deep technical specs and worktree batching. Use when planning what to work on next, triaging project backlog, or preparing for a sprint. Trigger on phrases like "what should I work on", "prioritize work", "what's next on homesite", "prioritize my tasks", "triage the backlog", "help me pick the next issue", "what's worth doing next".
argument-hint: '[focus area or milestone e.g. "a11y", "editorial", "impact-report", "forms"]'
---

# Prioritize Work

A project-tailored prioritization sweep for the CivicActions homesite rebuild (Drupal 11, Drupal CMS 2.0, Drupal Canvas, and Omnichannel SDC theme).

This skill performs a 360-degree assessment across five pillars before ranking work:
1. **Codebase & Git state** (branch, working tree diffs, sync with `origin/master`).
2. **GitHub Pull Requests** (open PRs to avoid collisions; merged PRs to capture momentum).
3. **Context docs & handoff intake** (both tracked repo documentation and **git-excluded/ignored** local context files like `.handoff/latest.md`, `.agents/handoffs/`, `.agents/project-contract.md`, `.agents/plans/`, `.agents/reports/`, and `.context/`).
4. **Jira issue tracker** (project `MAHOM`, label `OmnichannelBuild`, keys `MAHOM-NNNN`).
5. **Architectural constraints** (Drupal SDC schema, `@scope` CSS, `css/global.css` design tokens, WCAG 2.1 AA a11y escalation, Canvas draft verification).

---

## 1. Discover Codebase & Git State

Check where the local working tree stands relative to remote `master`:

```bash
git status -s
git branch --show-current
git log -n 5 --oneline origin/master
```

Identify:
- **Active branch**: Are you on `master` or a feature branch (`feature/MAHOM-NNNN-...`)?
- **Uncommitted changes**: Is the working tree clean, or is work in progress?
- **Sync status**: Is local `master` behind `origin/master`? If behind, note that a fast-forward (`git pull --ff-only`) should be run before branching new work.

---

## 2. In-Flight & Merged Pull Requests Intake

Use GitHub CLI (`gh`) to check active development and recently completed milestones:

### Open PRs (Collision Avoidance)
```bash
gh pr list --state open --json number,title,headRefName,author,updatedAt,labels
```

Analyze open PRs:
- Are any candidates from Jira already being worked on in an open PR? If so, exclude them from new development (or flag them as "In Review / Awaiting QA").
- What files/components do open PRs touch? Any candidate ticket touching the same SDC component or configuration file cannot run in parallel.

### Recently Merged PRs (Momentum & Follow-ons)
```bash
gh pr list --state merged --limit 10 --json number,title,headRefName,mergedAt
```

Analyze merged PRs:
- What just landed in `master`? (e.g. `PR #155` case study teaser links, `PR #153` canon documentation reconciliation).
- Did a merged PR unlock immediate follow-up tickets? (e.g. PR #155 unblocked `MAHOM-1219` heading hierarchy).

---

## 3. Context Docs & Handoff Intake (Tracked and Excluded/Ignored)

Institutional memory and current project direction live across both tracked files and git-excluded files. Inspect these specific locations:

### A. Active Session Continuity
1. **`.handoff/latest.md`** (git-excluded):
   - Read the immediate post-merge or end-of-session handoff.
   - Note PR context, work completed, CI status, and specifically **Next Steps** (e.g. explicit Jira follow-ons listed by previous developers).
2. **`.handoff/known-issues.md`** (git-excluded):
   - Check the active Known Issues Log for ongoing CI workflow bugs, path resolution quirks, or multidev anomalies. Do not pick a task that relies on broken infrastructure unless fixing that infrastructure is the priority.

### B. Local Engineering Knowledge Base (`.agents/`, git-excluded)
1. **`.agents/handoffs/`**:
   - Inspect the 2-3 most recent timestamped handoff files (e.g. `MAHOM-ROADMAP-*-handoff.md`, `NO-ISSUE-*-handoff.md`).
   - Extract carryover tasks, unresolved stakeholder questions, and blockers.
2. **`.agents/project-contract.md`**:
   - Review team context, active Phase 2 milestone goals (e.g. Late December 2026 Impact Report launch, Pillar pages rollout, 2026 content backlog publication).
   - Enforce the **Accessibility Priority Rule**: any WCAG 2.1 AA failure automatically elevates an issue's priority to at least **Major**.
3. **`.agents/plans/`**:
   - Review draft proposals (`phase-2-roadmap-proposal.md`, `operational-playbook-proposal.md`, `marketing-experiments.md`, `adr-0003-proposal.md`).
   - Check existing ticket implementation plans (`MAHOM-NNNN-plan.md`). If a ticket already has a vetted plan, it has lower implementation risk and higher dev readiness.
4. **`.agents/reports/`**:
   - Check `post-launch-punchlist-notes.md` for triage findings.
   - Check `MAHOM-backlog-jira-stubs.md` and `MAHOM-1185-followup-jira-stubs.md` for pre-drafted Jira ticket stubs and MVP carryover.
5. **`.agents/qa/` & `.agents/lessons/`**:
   - Consult `visual-crawl-ticketization-guide.md` and past QA sheets (`MAHOM-*-qa.md`).
   - Consult component retrospectives (`MAHOM-FORMS-lessons.md`, `MAHOM-1207-lessons.md`, `MAHOM-1185-lessons.md`) to identify known traps (e.g. Drupal messages container alignment, views field formatters, Friendly Captcha isolation).

### C. Discovery & Requirements (`.context/`, git-excluded)
1. **`.context/PLAN.md`**: Sprint roadmap, MVP scope boundaries, and phase tracking.
2. **`.context/design.md`**: Design tokens, typography (`Merriweather` / `Nunito`), colors, and container widths.
3. **`.context/component-audit-and-planning-matrix.md`** & **`.context/jira-batch-issues.md`**: Historical component audit and batch groupings.
4. **`.context/content-hub/`**: Content Hub CSV models for component fields, content types, and taxonomies.

### D. Tracked Repository Documentation (`docs/`)
1. **`docs/specs/canon.md`**: Established SDC component inventory, 3 container layout models (`is_canvas_page` full-width, `.ca-container` 1200px, `.ca-container--narrow` 720px), and CSS `@scope` rules.
2. **`docs/plans/component-migration.md`**: 39-component audit table and post-launch migration reconciliation.
3. **`docs/decisions/`**: Architecture Decision Records.

---

## 4. Jira Issue Intake (Project `MAHOM`)

Query Jira using the Atlassian MCP tool `atlassian-jira_search` with JQL:

```json
{
  "jql": "project = MAHOM AND labels = OmnichannelBuild AND resolution = Unresolved ORDER BY priority DESC, updated DESC",
  "limit": 30
}
```

If the user provided a focus argument (e.g. `a11y`, `editorial`, `media`, `forms`), narrow the JQL:
```json
{
  "jql": "project = MAHOM AND labels = OmnichannelBuild AND resolution = Unresolved AND (summary ~ \"a11y\" OR description ~ \"a11y\" OR labels = \"a11y\") ORDER BY priority DESC, updated DESC",
  "limit": 20
}
```

*Fallback if Jira MCP is offline or unauthenticated*: Read `.agents/reports/MAHOM-backlog-jira-stubs.md` and `.context/jira-batch-issues.md` for pre-drafted backlog tickets.

---

## 5. Pre-Filter & Cross-Reference

Before scoring, filter candidate issues:
1. **Exclude already addressed issues**: Cross-reference against merged PRs and `.handoff/latest.md`. If already resolved, note it and discard.
2. **Exclude in-flight issues**: Cross-reference against open PRs (`gh pr list --state open`). If a PR is actively open, mark it as "In Review" or "QA in Progress" — do not select it for fresh development.
3. **Exclude blocked/pending issues**: If a ticket description or recent comment says "waiting on client copy", "blocked by PR #X", or "needs spending approval", discard it from the active candidate pool and flag what it is waiting on.
4. **Read ticket bodies**: Never score off title and labels alone. Read the Problem, Proposed Technical Approach, and Acceptance Criteria.

---

## 6. CivicActions Homesite Prioritization Scoring

Score each surviving candidate across Value vs Effort, applying homesite-specific modifiers.

### Value (0-10)

| Factor | Points | Homesite Rationale |
|---|---|---|
| Live / production defect affecting visitors or editors | +3 | Breaks live experience (e.g. mobile drawer styling, broken media derivatives). |
| Accessibility defect (WCAG 2.1 AA) | +3 | **Mandatory contract rule**: any a11y defect escalates priority to at least Major. |
| Immediate follow-on listed in `.handoff/latest.md` | +3 | Preserves momentum from the immediately preceding session. |
| Active Phase 2 Milestone alignment | +2 | Aligns with upcoming targets (e.g. Late Dec 2026 Impact Report, Pillar pages, Content Backlog). |
| Unblocks multiple other tickets or editorial entry | +2 | Foundational layout, component schema, or media library unblocker. |
| Unblocks one other ticket | +1 | Single-dependency unblocker. |
| Secondary styling polish or cosmetic cleanup | +1 | Non-breaking visual adjustment. |
| Internal chore / refactor with no visitor/editor impact | +0-1 | Low external value. |

### Effort (0-10, lower is better)

| Factor | Points | Homesite Rationale |
|---|---|---|
| Major architectural change or migration pipeline | +4 | Custom module, data migration, or CRM/API integration. |
| Multi-system cross-cutting change | +3 | Touches PHP module + Drupal config + SDC theme + database. |
| Moderate SDC complexity | +2 | SDC schema update, Twig markup, `@scope` CSS, Storybook story, and Canvas verification. |
| Isolated, surgical SDC CSS or template fix | +1 | Single component, existing tokens in `css/global.css`, no config changes. |
| Low-risk documentation or single token update | +0-1 | Minimal surface area. |
| Requires multi-environment multidev verification | +2 | Affects Pantheon deployment or live environment routing. |
| Label `quick`, `small`, or `theming-only` | -1 | Lower effort. |

### Age Bonus (Tiebreaker)
- Open 2-8 weeks: +0.1
- Open 2-6 months: +0.3
- Open 6+ months: +0.5

### Priority Score Formula
Clamp modified effort to a minimum of 0 so that `-1` label modifiers on zero-point tasks do not cause division by zero:
```text
effective_effort = max(0, effort)
score = (value * 2) / (effective_effort + 1) + age_bonus
```

---

## 7. Select Top 5 Candidates

Rank all scored candidates. In case of ties:
1. Prefer issues unblocking active milestones or editorial content entry.
2. Prefer issues explicitly named as "Next Steps" in `.handoff/latest.md`.
3. Prefer issues with existing vetted plans in `.agents/plans/MAHOM-NNNN-plan.md`.

---

## 8. Create Technical Specs for Top 3

For each of the Top 3 candidates, produce an actionable technical specification strictly grounded in project standards:

1. **Problem Statement**: 1-2 sentences summarizing the visitor or content editor defect, symptom, and root cause.
2. **Scope Boundaries**:
   - What IS in scope (surgical focus).
   - What is OUT of scope (prevent scope creep into adjacent components or modules).
3. **Technical Approach**:
   - SDC Component: path in `web/themes/omnichannel/components/<name>/`.
   - CSS Encapsulation: `@scope (.ca-<component>)` with BEM fallback; zero bare HTML tag selectors.
   - Design Tokens: Map all colors, spacing, and typography to `web/themes/omnichannel/css/global.css` tokens (e.g. `var(--gray-90, #171717)`).
   - Twig & Security: `attributes|default(create_attribute())`, `|e('html_attr')`, trusted callbacks for user URLs via `UrlHelper::stripDangerousProtocols()`.
   - Drupal Config / Module: configuration entity paths or module hooks involved.
4. **Existing Code to Leverage**:
   - Name existing SDC components, global CSS tokens, or views hooks that apply.
5. **Implementation Plan**:
   - 3-5 concrete steps adhering to the project Definition of Done.
6. **MVP Verification & QA Plan**:
   - Viewport testing: Mobile (375px/480px), Tablet (768px), Desktop (1024px/1280px).
   - A11y verification: Axe DevTools (0 violations), WCAG 2.1 AA color contrast and keyboard focus.
   - Canvas verification: Disposable draft page at `/canvas/editor/canvas_page/1` (never use published Home page).
   - Linting: `ddev lint-css` and `ddev lint-js` exit 0.
7. **Files to Modify / Create**:
   - Concrete, verified paths in the repository.
8. **Success Criteria**:
   - Checkbox list (`- [ ]`) matching Jira acceptance criteria.

---

## 9. Parallel Worktree Batching Assessment

Determine which of the Top 3 candidates can run **in parallel** without collision:
- **Disqualifiers for parallel execution**:
  - **File collision**: Both touch the same component directory, `page.html.twig`, `global.css`, or config files.
  - **Dependency**: One candidate depends on the output of another.
  - **Shared lockfile/regenerated artifact**: Both update `composer.lock` or `package-lock.json`.
  - **Open decision**: Ticket requires an unresolved stakeholder decision.
- **Batching rule**:
  - Group up to 3 non-colliding candidates that can be executed concurrently in isolated git worktrees on their own branches.
  - If tasks collide or only one is ready, recommend a single-task run.

---

## 10. Output Format

```markdown
# Work Prioritization Analysis

Total active backlog candidates analyzed: [N]
In-flight PRs inspected: [N]
Recent context sources scanned: [.handoff/latest.md, .agents/handoffs/, .agents/project-contract.md, .agents/plans/, .agents/reports/, docs/specs/canon.md, Jira MAHOM]

---

## Current State Snapshot

- **Git & Branch**: `[current branch]`, [clean / dirty], [synced with master / behind by N commits]
- **In-Flight Work**: PR #[N] ([title]) — [status / notes]
- **Recently Merged**: PR #[N] ([title]) — [unlocked follow-ons]
- **Active Handoff Context**: [Summary of next steps from .handoff/latest.md and latest .agents/handoffs/]
- **Active Milestone**: [Phase 2 target from project contract]

---

## Top 5 Candidates

### 1. [KEY] — [Title]
- **Priority Score**: [X.X]
- **Value / Effort**: [Ratio and homesite rationale]
- **Type**: [Bug / Task / Story] | **Jira Priority**: [Critical / Major / Medium / Low]
- **Roadmap / Handoff Alignment**: [Why this matters right now]
- **Dependencies / Collision Risk**: [None / lists dependencies or files]

[Repeat for 2-5]

---

## Technical Specifications (Top 3)

### 1. [KEY]: [Title]

**Problem**
[1-2 sentences on visitor/editor problem and root cause]

**Scope**
- **In**: [Scoped items]
- **Out**: [Out-of-scope items]

**Technical Approach**
- [SDC / Drupal / Config approach, tokens from global.css, @scope encapsulation]

**Existing Code to Leverage**
- [SDC components, tokens, or hooks]

**Implementation Plan**
1. [Step 1]
2. [Step 2]
3. [Step 3]

**MVP Verification Plan**
- Responsive: 375px, 768px, 1024px, 1280px
- A11y: Axe DevTools (0 violations), contrast, focus
- Canvas: Disposable draft page (/canvas/editor/canvas_page/1)
- Linting: `ddev lint-css`, `ddev lint-js`

**Files to Modify / Create**
- `[exact paths]`

**Success Criteria**
- [ ] [Criterion 1]
- [ ] [Criterion 2]

---

[Repeat for Top 2 and Top 3]

---

## Parallel Batching Assessment

- **Batchability**: [Can Top 1, 2, 3 run in parallel worktrees? Yes / No / Partial]
- **Collision Analysis**: [Explain file/config overlap or lack thereof]
- **Recommended Batch**: [List batch members, e.g. MAHOM-A and MAHOM-B, or "Single task recommended"]
- **Held Back**: [Items held back and what they are waiting on]

---

## Recommended Next Action

**Start [KEY]: [Title]**
[1-2 sentences explaining why this specific task should be picked up right now].

### Execution Command
```bash
# Branch and worktree setup
git checkout master && git pull --ff-only
git worktree add -b feature/[KEY]-[slug] ../[repo]-[KEY] master
```
```

Leave out emojis. Keep output scannable and directly actionable.
