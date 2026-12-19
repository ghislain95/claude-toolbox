---
name: sdd-init
description: Installs the SDD workflow (OpenSpec + specialised agents + mandatory review + git guardrails + CI) in the current project, whatever the language — first reverse-documents the actual code, then generates CLAUDE.md, agents, OpenSpec rules, hook and CI from what was observed. Also `--refresh` to resync an installed project with a newer version of the kit.
argument-hint: "[--refresh]"
disable-model-invocation: true
---

# sdd-init — install the SDD workflow in a project

You install, in the current repository, the workflow described in the kit's `GUIDE.md`: spec-driven
development with OpenSpec, specialised sub-agents, mandatory review before verify, post-archive,
a mechanical git guardrail and CI. The process is **the same from one project to the next**; the
rules, however, **come out of the project's own code** — never from another project, never from a
guess.

This folder (the "base directory" given when the skill is invoked) contains:
- `templates/` — templates to fill in; the convention is in [`templates/VARIABLES.md`](templates/VARIABLES.md) (read it first);
- `references/recon.md` — the reverse-documentation checklist;
- `references/adoption.md` — projects that already have a `CLAUDE.md`, agents or OpenSpec (adoption mode,
  with its mapping table), and the `--refresh` mode;
- `scripts/refresh_merge.py` — the install marker's toolbox commit (`install-sha`, `read-marker`) and the
  three-way merge of `--refresh` (base fetched from the toolbox at the commit the marker records), with
  its tests `scripts/test_refresh_merge.py`.

`$ARGUMENTS` contains `--refresh` → go straight to `references/adoption.md` §3.

This skill is a command the user types (`/sdd-core:sdd-init`): it is not in an agent's skill list. An
agent asked to run it reads this `SKILL.md` and follows it, with this folder as the base directory.

## Principles (hold them for the whole install)

1. **Facts are your job.** Never ask the user what the code, the CI, the dependency files or the git
   history can tell you. You only ask for **choices**.
2. **Observed ≠ wished for.** A "non-negotiable" rule only goes into `CLAUDE.md` if it is verified in
   the code (cite `file:line`) **or** decided by the user. Everything else goes under "to confirm" in
   the final report.
3. **A mechanical rule becomes a check**, not an instruction: if a rule can be verified by a linter,
   an architecture test or CI, propose that check (a backlog line in `docs/ROADMAP.md`) instead of
   only writing prose.
4. **Nothing is overwritten without being read.** An existing target file → `references/adoption.md`.
   A project with its own agent environment and no kit marker is set up in **adoption mode**: an
   explicit mapping table (existing file or section → kit file or section → keep / merge / replace,
   with the reason) is approved by the owner before the first write, and the project's language and
   project-specific rules are kept.
5. **Few, but right.** An agent, skill or section that doesn't serve this project is not generated
   (e.g. no `devops` agent without Docker or CI; no `full-stack-dev` with a single module).
6. **Verify before concluding**: every check command written into a file has been run at least once
   during the install, and its result is in the report.

## Phase 0 — Pre-flight

1. `git rev-parse --show-toplevel` (not a git repository → offer `git init`, otherwise stop),
   `git status --short` (dirty tree → ask whether to go on: the install is committed separately),
   `git branch --show-current`, default branch (`git symbolic-ref refs/remotes/origin/HEAD` or, failing
   that, the local `main`/`master`), remote (`git remote -v` → GitHub remote? → option `github`; GitHub
   remote or `.github/workflows/` present → option `ci`). Today's date: `date +%F` (→ `{{INSTALL_DATE}}`).
2. Create the working branch **before any write**, from the remote's default branch, never from the
   local one: the local checkout may be days behind (a developer who works in worktrees never pulls
   it). With a remote: `git fetch origin`, report how far the local default branch is behind
   `origin/<default>` if it is, then `git switch -c chore/sdd-init --no-track origin/<default>` (the
   kit's hook refuses a branch that tracks the default branch). Without a remote: `git switch -c
   chore/sdd-init` from the default branch. The recon and the baseline run on this branch.
3. Tools — check them, and for each missing one give the install command (don't install it without
   the user's go-ahead):

   | Tool | Check | Install | Required |
   |---|---|---|---|
   | Node ≥ 20 + npm | `node -v` | nodejs.org / `brew install node` | yes (OpenSpec) |
   | OpenSpec CLI | `openspec --version` | `npm install -g @fission-ai/openspec@latest` | yes |
   | jq | `jq --version` | `brew install jq` / `apt install jq` | yes (without jq, the hook blocks every `git`/`gh`) |
   | perl | `perl -v` | ships with macOS/Linux | yes (the hook's shell reader) |
   | Python 3.9+ with PyYAML | `python3 -c "import yaml"` | nothing to install with uv: `uv run --with pyyaml python3 .sdd/bin/merge_conditions.py …` (write the commands that way in the generated docs); otherwise `python3 -m pip install --user pyyaml`, or on an "externally managed" Python (Homebrew, PEP 668) `python3 -m pip install --user --break-system-packages pyyaml` (user site only) | yes (`.sdd/bin/merge_conditions.py`: classification checks, `merge-conditions`) |
   | gh | `gh auth status` | `brew install gh` | with option `github` |
   | uv + graphify | `graphify --version` | `uv tool install "graphifyy[sql]"` | with option `graphify` |

4. Companion plugins: run `claude plugin list` (or ask the user to open `/plugin`) and check that
   `superpowers`, `handoff`, `grilling` and `local-qa` are installed (the agents invoke
   `test-driven-development`, `systematic-debugging` and `verification-before-completion`; framing
   invokes `grilling`; the generated rules propose `/handoff:handoff` and `/local-qa:qa-prepare`).
   With a web interface (option `ui`, phase 2): `sdd-ui@claude-toolbox` and
   `frontend-design@claude-plugins-official` too — in adoption mode the vendored UI skills are
   replaced by `sdd-ui`, so without it they would vanish. Optional: `wayfinder@claude-toolbox`
   (planning efforts bigger than one change). Missing → give the `claude plugin install …@…` command
   for each and wait for the user's go-ahead.
5. Files that already exist (`CLAUDE.md`, `.claude/CLAUDE.md`, `AGENTS.md`, `.claude/agents/`,
   `.claude/hooks/`, `.claude/skills/`, `.claude/settings.json`, `openspec/`, `docs/`) → note them:
   they go through `references/adoption.md`. Rules, agents or hooks of the project's own and no kit
   marker → **adoption mode** (`references/adoption.md` §1): validation gate 1 moves to right after
   phase 1's step 3 and carries the mapping table; nothing is written before the owner approves it.

## Phase 1 — Reverse-documentation (code first)

Follow [`references/recon.md`](references/recon.md). Summary:

1. **Module map**: list the modules (VARIABLES.md §4), their stack and pinned versions, their build /
   test / lint commands **as CI runs them** (or, without CI, as the project's scripts define them).
2. **Parallel recon**: one `Explore` sub-agent ("very thorough") per module, plus one for
   cross-cutting concerns (CI, infra, existing docs, git history) — small project (single module, a
   few thousand lines): do the recon yourself, it is faster. Each returns a report structured
   according to `recon.md` §3, every claim sourced `file:line`. You aggregate.
3. **Baseline**: run each module's check commands. Red → record it as is ("the baseline is red: N
   failing tests"); **fix nothing** during the install.
4. Write the reverse-documentation from the templates (adoption mode: only once the mapping table is
   approved, and only what the table marks `create` or `merge` — existing architecture docs the
   table keeps are pointed to, not duplicated):
   - `docs/ARCHITECTURE.md` (`templates/docs/ARCHITECTURE.md`)
   - per module: `<module>/docs/CODING_RULES.md`, `MODULES.md`, `TESTING_STRATEGY.md`
     (`templates/module-docs/`) — single-module repo: straight into `docs/`
   - `docs/GLOSSARY.md`: seeded from the domain names (entities, aggregates, states, roles) found in
     the code — short definitions, marked "to confirm" when inferred
   - `docs/adr/ADR-001-…`: one ADR per **structural decision already taken** and visible in the code
     (choice of framework, database, auth, architecture style), status `Accepted (reverse-documented)`
   - `docs/ROADMAP.md`: goal taken from the README and existing docs (otherwise a "to confirm" line,
     without asking an extra question) + the backlog section fed by what the recon found (notable
     TODO/FIXME, debt, mechanical checks to add)
5. **Validation gate 1** — show the user a short summary: modules, stack, commands and their status,
   5 to 10 observed architecture rules (with evidence), assumed domain risks, points "to confirm".
   They correct it; you only move on to phase 2 once they agree.
6. **Options deduced, not asked**: `multi-module` (≥ 2 modules), `devops` (Docker, IaC or deployment
   scripts — CI alone is not enough), `migrations` (VARIABLES §3), `deploys` (a push to the default
   branch deploys something: a deploy workflow or a hosting configuration found by the recon,
   `references/recon.md` "Deployment"), `github`, `ci`, `lean` (single
   module and < ~5,000 lines of code: `wc -l` on source files, tests and dependencies excluded).
   With `github`, also read the repository's merge settings for `{{MERGE_METHOD}}` (VARIABLES §1).
   Announce them at gate 1; the user can challenge them.

## Phase 2 — Choices (a single round of questions)

Ask **in one go** (question tool, ≤ 4 questions, each option explained, your recommendation first)
the choices the code cannot settle:

1. **Merge method** — only when the repository allows both squash and merge commits (otherwise
   deduced, VARIABLES `{{MERGE_METHOD}}`): `squash` (recommended: one commit per change on the
   default branch, reverted as one) · `merge`. Rebase is never offered: the deploy guard needs the
   default branch before the merge as one commit. There is no question on who merges: the agent
   pushes and opens PRs, merges only through the verified route (`merge-conditions` green with
   `gates: none`, checked by the hook on GitHub), and a PR with an open gate is merged by the owner.
   Without a GitHub remote the agent does not push (`ALLOW_PUSH=0`): say so at gate 1, and set
   `ALLOW_PUSH=1` by hand only if the owner wants the agent to push to another remote.
2. **Language** of the docs and replies (English, French, or another one). The templates are written
   in English: with another language, translate the prose as you fill them. Code, commits and
   OpenSpec artifacts stay in English unless explicitly chosen otherwise.
3. **Options** (multi-select). Each option is shown with its concrete effect in one plain line —
   never its name alone — and whether it binds every developer of the project (it lands in a
   committed file) or only this machine:
   - `graphify` — "adds a queryable map of the code that agents read before grepping (§10 of
     CLAUDE.md, `docs/GRAPHIFY.md`); each developer installs the graphify tool once". Offered ticked
     above ~20k lines, unticked below (a small project is faster to read than to query).
   - `graphify-hooks` — "installs, on this machine only, git hooks that rebuild the map after each
     commit or branch switch". Only with `graphify`, offered ticked with it.
   - `ui` — "adds the UI review and polish skills (`sdd-ui` plugin), accessibility rules for the UI
     modules' agents and a preview configuration". Offered ticked if the project has a web interface.
   - `work-style` — "adds §12 to CLAUDE.md, binding every developer: framing in rounds of five
     questions with examples, the agent works all the way through once framing is agreed, one
     structured final report per change". Offered ticked.
   - `caveman` — "adds to CLAUDE.md that replies are compressed (needs the `caveman` plugin on each
     machine)".
   - `cockpit` — "adds to CLAUDE.md the display contract the desktop mods read (decision cards,
     cockpit block); useful only with the `openspec-cockpit` / `conversation-cards` mods". Offered
     ticked if `claude plugin list` shows them.
4. **Agent model** (`opus` recommended: the quality of the review and of the adversarial pass depends
   on it; `inherit` to follow the session's model).

`{{DOMAIN_RISKS}}`: propose a wording deduced from the recon and have it validated in the same round
(an "other" option to correct it).

## Phase 3 — Rules, agents, OpenSpec

1. **OpenSpec**:
   - `openspec init --tools claude` (non-interactive). It generates `openspec/` and the `/opsx:*`
     commands + `openspec-*` skills in `.claude/`.
   - The workflow uses the extended set (`new`, `ff`, `continue`, `apply`, `verify`, `sync`,
     `archive`, `bulk-archive`, `explore`, `onboard`, `propose`, and `update` — recent CLIs list it as
     a core workflow). `openspec config list`: if any are
     missing, ask the user to run `openspec config profile` in their terminal (interactive), then
     run `openspec update`.
   - Note `openspec --version` (→ `{{OPENSPEC_VERSION}}`, pinned in CI).
   - Replace `openspec/config.yaml` with `templates/openspec/config.yaml` filled in. `context` = a
     **short** summary (≤ 25 lines: pitch, stack, 5 to 8 critical architecture rules, risks,
     languages) that points to the docs for details — it is injected into every artifact, every line
     costs. In English. `rules` kept, `# sdd:if` blocks resolved.
   - **No massive reverse-spec.** Specs are born with changes. In the final report, propose 1 to 3
     `baseline-<domain>` changes for the most critical domains: `ADDED` spec deltas describing the
     **existing** behaviour, tasks = characterisation tests that pin it. It is the only clean way to
     reverse-spec (specs are never edited by hand). For each, give the ready-to-run command
     (`/opsx:new baseline-<domain>`) and the 3 to 5 behaviours it will pin.
2. **Root files**: `CLAUDE.md` and `AGENTS.md` from `templates/root/` (option `lean`:
   `AGENTS.lean.md`, written under the name `AGENTS.md`).
3. **Process docs**: `docs/CONTRIBUTING.md`, `docs/OPENSPEC_GUIDE.md`, `docs/AGENT_TOOLBOX.md`
   (except with option `lean`), and `docs/GRAPHIFY.md` with option `graphify`, from `templates/docs/`.
4. **Agents** (`templates/agents/` → `.claude/agents/`):
   - always: `product-owner`, `architect`, `code-reviewer`, `tester`, `doc-writer`, `README.md`;
   - `devops` with option `devops` (Docker, IaC, deployment; CI alone doesn't justify it);
   - `module-dev.md` instantiated **once per module** → `.claude/agents/<module>-dev.md`, filled with
     **that module's** stack, rules and commands;
   - `full-stack-dev` only with `multi-module` and when one module consumes the other (API + client).
   - `{{AGENT_MODEL}}` written verbatim in every frontmatter.
5. **Filling** — for each file: variables, `sdd:fill` (content taken from the reverse-documentation,
   never generic: "follow best practices" is forbidden — name the rule and its evidence),
   `sdd:if`/`sdd:endif` resolved (a marker alone on its line goes with its line), `sdd:each`
   expanded, `sdd:note` removed, paths normalised (VARIABLES §4). Translate the prose if the docs are
   not in English. Reverse-documented ADRs follow `templates/docs/adr/ADR-000-template.md`, and
   that template is written to `docs/adr/ADR-000-template.md` (translated) even when the project has
   no ADR file yet: `architect` copies it for every new ADR. In adoption mode it is a row of the
   mapping table like any kit file: a project that records its decisions elsewhere or in its own
   format, or forbids `docs/adr/`, keeps its rule — the template is then not written, and
   `.sdd/docs.yaml` says where decisions go (`adr`, `adr_template: null`).
6. **Marker**: the last line of `CLAUDE.md` = the install marker (`references/adoption.md` §2), with the
   toolbox commit `python3 <base directory>/scripts/refresh_merge.py install-sha --skill-dir <base
   directory>` gives — it is what `/sdd-core:sdd-init --refresh` merges from.

## Phase 4 — Guardrails

1. **Git hook**: copy `templates/claude/hooks/block-git-writes.{sh,pl,test.sh,conf}` into
   `.claude/hooks/` (`chmod +x` the `.sh` files), fill in the `.conf` (protected branch, `ALLOW_PUSH`
   from option `github`, `MERGE_METHOD`, `ALLOW_FORCE_WITH_LEASE=0`, `DEPLOYS=1` with option `deploys`, `DEPLOYS=0` without — the merge route then skips its `deploy-refused` query). Write or merge
   `.claude/settings.json` (below) **before** running the hook's suite: the suite checks the hook's
   timeout there. `templates/claude/settings.json` → `.claude/settings.json`: the `PreToolUse` hook plus a
   curated `permissions.allow` of safe commands (read-only git, `openspec`, `gh run`/`gh pr`
   read-and-create, graphify queries, the hook test suite); the hook carries `"timeout": 120`, well
   above the merge route's 40-second deadline (a hook that times out does not block the call). **Add the module checks**: one
   `Bash(<command>)` entry per command of `{{CHECK_COMMANDS}}` / each `{{MODULE_CHECK}}`, written
   exactly as run (plus a `Bash(<command> *)` form when the command takes arguments, e.g. a test
   filter) — without them, every check run asks for permission and working "all the way" stalls.
   Existing `settings.json` → merge: union of the `allow` lists and of the hooks, nothing removed or
   reordered. Run `bash .claude/hooks/block-git-writes.test.sh` → it must end
   with `ALL n CASES OK`.
   ⚠️ From then on the hook is active for you too: `git add` with explicit paths, never on the
   protected branch, long messages through `git commit -F <file>`.
2. **CI** (option `ci`): `templates/github/workflows/{openspec,tooling}.yml` → `.github/workflows/`;
   `checks.yml` → one `checks-<module>.yml` per module; `migrations.yml` with option `migrations` (no
   already-merged migration modified, deleted or renamed). CI already present → only add
   `openspec.yml`, `tooling.yml` (and `migrations.yml`), and check that the existing CI runs the same
   commands as `{{CHECK_COMMANDS}}` (otherwise, report the gap). Option `github` (it implies `ci`):
   `templates/github/workflows/merge-conditions.yml` → `.github/workflows/merge-conditions.yml`, with
   `workflow_run.workflows` listing the `name:` of **every** workflow that runs on `pull_request`,
   the project's existing ones included (a workflow left out is still required by the check, but its
   completion no longer re-triggers it, so the status stays `pending` until the next event).
3. **Misc files**: `templates/misc/gitignore-additions` → appended to `.gitignore` (no duplicates);
   `templates/misc/worktreeinclude` → `.worktreeinclude`. Option `graphify`:
   `templates/misc/graphifyignore` → `.graphifyignore`, then `graphify update .` and
   `graphify check-update .`; if the `graphify` skill is not in your list of skills, ask the user to
   run `graphify install --platform claude` and then restart the session. Option `graphify-hooks`:
   `graphify hook install`, then `graphify hook status` (both hooks `installed`).
4. `templates/claude/settings.local.example.json` → `.claude/settings.local.example.json` (committed,
   it holds no secret: it documents the token's exact permissions). **Never create
   `settings.local.json` yourself**: in the report, tell each developer to copy the example and put
   their own token in it.
5. **Doc paths**: `templates/sdd/docs.yaml` → `.sdd/docs.yaml`, the paths of the glossary, the roadmap
   and the ADRs as this project names them (the kit's defaults for a new install; in adoption mode,
   the files the mapping table keeps, `null` for what the project does not keep — e.g. `adr: null`
   under a rule "no `docs/adr/`"). The plugin skills read it instead of assuming the kit's names.
   **Review harness settings**: `templates/sdd/harness.yaml` → `.sdd/harness.yaml`. Fill `angles` with
   this project's globs and `mechanical` with the commands proven in phase 1 (architecture tests, lint,
   module tests, dependency audit, measured budgets). Mutation tooling: if the project has one
   (PIT, Stryker, mutmut, cargo-mutants…), its command scoped to `{files}`; otherwise `null`, and say
   in the report that test strength is judged without mutation evidence until one is added.
6. **Triggers and the matcher**: `templates/sdd/triggers.yaml` → `.sdd/triggers.yaml`, filled per
   project from the recon, every glob pointing at a folder that exists: **irreversible** — the
   migration folders (option `migrations`), stored formats (cache keys, serialised payloads, browser
   storage, published files: content patterns where paths cannot isolate them), infrastructure (IaC,
   production compose files, Dockerfiles, deploy scripts), public endpoints others consume (OpenAPI
   files, public controllers), scheduled jobs and rollout scripts, paid quota; **intent** — the UI
   modules' sources, user-facing texts, and the backend code that decides what users see (scoring,
   ranking, classification rules); **gate machinery** — besides the built-in list, every process doc
   the project keeps under a name of its own (adoption: `docs/<Project>_OpenSpec_Guide.md` for
   `OPENSPEC_GUIDE.md`, a renamed `CONTRIBUTING.md`, `AGENT_TOOLBOX.md` or `GRAPHIFY.md`, any doc that
   carries the cycle, the gates or the merge route), each with a comment naming the kit doc it stands
   for: the matcher only knows the kit's names, so without it a pull request touching only that doc is
   judged `docs`, `gates: none`, and merged by the agent alone (`references/adoption.md` §1b).
   `python3 .sdd/bin/merge_conditions.py validate .sdd/triggers.yaml` prints a `process doc?` line for
   each likely one left unprotected: add it, or say in the report why it is not one. What could not
   be proven goes to the report as "to confirm".
   `templates/sdd/bin/merge_conditions.py`, `test_merge_conditions.py`, `deploy-guard.sh` and
   `vercel-ignore.sh` → `.sdd/bin/`, **copied verbatim** (`chmod +x` all four; `vercel-ignore.sh` is
   only called with a Vercel target, and copied anyway so that `--refresh` keeps one file set); with option `ci`, the generated
   `tooling.yml` runs the matcher's and the deploy guard's tests on every change to `.sdd/`.
7. **Deployment profile and deploy guard**: `templates/sdd/deployment.yaml` → `.sdd/deployment.yaml`,
   from the recon's "Deployment" findings: option `deploys` → one target per deploy target (its
   trigger = the deploy workflow's push path filter, or `every_push` for a platform that builds every
   push, Vercel by default), its rollback command, its probes; otherwise `deploys_nothing: true`;
   and every scheduled job that runs the repository's code. A value no file proves — typically the
   rollback command — is written with `unconfirmed: true`, never guessed silently. Run
   `python3 .sdd/bin/merge_conditions.py validate .sdd/deployment.yaml`: no error, and each
   `unconfirmed:` line it prints goes to the report's "to confirm" list. Then, with options
   `github` and `deploys`:
   - each deploy workflow: the guard block of `templates/github/workflows/deploy.yml` (job-level
     `concurrency: { group: deploy-${{ github.workflow }}, cancel-in-progress: false }`,
     `workflow_dispatch`, checkout with `fetch-depth: 0` and `persist-credentials: false`, Python, the
     "Deploy guard" step that reads the guard from the trusted commit, its values through `env:` —
     `DEPLOY_GUARD_TARGET` set to the target's `name` and `DEPLOY_GUARD_RESET` to
     `${{ vars.DEPLOY_GUARD_RESET_<NAME> }}`, the name upper-cased, every other character `_`)
     merged at the top of the job that deploys, the project's own steps unchanged after it, and the
     three read permissions added; a target without a workflow gets none (it is guarded by its
     platform, below, or reported as unguarded);
   - a Vercel target: `ignoreCommand` of `templates/vercel/vercel.json` added to the project's
     `vercel.json` (in Vercel's Root Directory, read from the project's settings or asked; a different
     existing `ignoreCommand` is shown to the owner, never dropped silently), `{{VERCEL_ROOT}}` and
     `{{VERCEL_PATHS}}` filled (VARIABLES §1). The command only calls `.sdd/bin/vercel-ignore.sh`:
     never inline its logic, Vercel refuses an `ignoreCommand` over 256 characters and then fails
     every deployment, production included. The report gives the owner the Vercel procedure below;
     **Vercel procedure** — copied into the report with the repository's values, in this order:
     1. *Token, before the merge*: Vercel → the project → Settings → Environment Variables →
        `DEPLOY_GUARD_TOKEN` = the read-only token of `docs/CONTRIBUTING.md` ("Deploy guard access"),
        environment **Production** (previews build without it).
     2. *The owner merges the adoption pull request.* Vercel skips that commit's production build: the
        last production deployment has no guard to download yet ("Canceled by Ignored Build Step").
     3. *One production redeploy without the Ignored Build Step*: the deployments list hides canceled
        deployments, so open the skipped one directly — the `target_url` of the `Vercel` commit status
        on the merge commit: `gh api "repos/<owner>/<repo>/commits/<merge sha>/statuses" --jq '[.[] |
        select(.context == "Vercel")][0].target_url'` (a repository linked to several Vercel projects
        has one context per project: read them on the commit) — then ⋯ → **Redeploy**, **untick "Use
        project's Ignore Build Step"**, Redeploy. That deployment carries the guard: from then on every
        production build is judged by it.
     4. *Until step 3 is done*, production does not serve any merged commit, so the Vercel target's
        first probe fails by construction (`docs/OPENSPEC_GUIDE.md` §8): it is the adoption, not a failed
        deploy — the agent reports it to the owner and neither rolls back nor reverts for it.
   - `templates/github/workflows/deploy-alert.yml` → `.github/workflows/deploy-alert.yml`;
   - (the `in-flight` label: step 9, with option `github`);
   - rebase merges: when the repository allows them (`gh api repos/{owner}/{repo} --jq
     .allow_rebase_merge`), the report gives the owner the command that turns them off — the guard
     refuses every "Rebase and merge" of several commits: `gh api -X PATCH repos/{owner}/{repo} -F
     allow_rebase_merge=false` (an admin action: the owner runs it).
   Run `actionlint` on every workflow written or changed when it is installed (otherwise say so).
8. Option `ui`: `templates/claude/launch.json` → `.claude/launch.json`, one configuration per UI
   module, filled from the recon (the module's dev-server script: `runtimeExecutable`,
   `runtimeArgs`, `port`). It lets Claude's preview tools start and check the UI. Keep `autoPort:
   true` unless a backend's CORS configuration expects a fixed port (then a fixed port, and say why
   in the report).
9. Option `github`, with or without `deploys`: the `in-flight` label, which the merge route of
   `CLAUDE.md` §7 adds in the merge command itself (without it, that command fails right after the
   merge): `gh label create in-flight --description "<text>"`, the text being "Merged, not yet
   verified in production" with `deploys` and "Merged, post-merge checks not done yet" without (or
   the report asks the owner when the token cannot create labels).

## Phase 5 — Checks

Everything must pass; otherwise fix it before delivering:

```bash
git add <every file written or merged> && git diff --check origin/<default> -- <every file written or merged>   # (no remote: the default branch) — only the install's own lines, not a merged default branch's; no "leftover conflict marker" line but the template's own examples; a trailing-whitespace line the project's file already had is listed in the report, not fixed
grep -nE '^(<<<<<<<|\|\|\|\|\|\|\||>>>>>>>)( |$)' <every path of the refresh manifest>   # --refresh: no conflict left (a marker-looking line the template itself ships, an example in a code block, is not one)
grep -rnE '(^|[^$])\{\{[A-Z_]+\}\}|sdd:(fill|if|endif|each|endeach|note)' CLAUDE.md AGENTS.md .claude/agents .claude/hooks .claude/settings.json docs openspec/config.yaml .sdd .github .gitignore .worktreeinclude .graphifyignore $(find . -name vercel.json -not -path '*/node_modules/*') 2>/dev/null   # empty
openspec validate --specs                                        # then each change past framing (not --all: a framing-stage change has no delta yet)
for d in openspec/changes/*/; do i=$(basename "$d"); [ "$i" = archive ] && continue
  if [ -d "${d}specs" ] || grep -qs '^skip_specs: *true' "${d}.openspec.yaml"; then openspec validate "$i" --type change; fi; done
bash .claude/hooks/block-git-writes.test.sh                      # ALL n CASES OK, whatever the settings (gh is stubbed)
python3 .sdd/bin/test_merge_conditions.py                       # OK: the matcher and the deploy guard work on this machine
python3 .sdd/bin/merge_conditions.py validate .sdd/triggers.yaml .sdd/deployment.yaml .sdd/docs.yaml   # exit 0; `unconfirmed:` lines into the report; each `process doc?` line added to gate_machinery or explained in the report
python3 -c "import json; json.load(open('.claude/settings.json'))"
for f in $(find . -name vercel.json -not -path '*/node_modules/*'); do python3 -c "import json,sys; c=json.load(open(sys.argv[1])).get('ignoreCommand', ''); sys.exit(f'{sys.argv[1]}: ignoreCommand of {len(c)} characters, Vercel accepts 256 at most' if len(c) > 256 else 0)" "$f"; done   # silent
(cd <Vercel's Root Directory> && test -f {{VERCEL_ROOT}}.sdd/bin/vercel-ignore.sh) && echo ok   # with a Vercel target: the command reaches the script from where Vercel runs it
# YAML: the first tool available
for f in openspec/config.yaml .sdd/*.yaml .github/workflows/*.yml; do ruby -ryaml -e "YAML.load_file('$f')" 2>/dev/null || python3 -c "import yaml,sys; yaml.safe_load(open('$f'))" || echo "YAML KO: $f"; done
```

plus: every command cited in the "Before finishing" section of `CLAUDE.md` run at least once; every
relative link in the generated files points to an existing file (check them one by one, especially
with `MODULE_PATH=.`); no mention of a stack, tool or domain the project doesn't have.

Then dispatch `code-reviewer` (the project's new agent) on the install diff: its mission = consistency
of the generated rules with the actual code (an unproven rule = 🔴 MAJOR). Fix BLOCKER/MAJOR findings.

## Phase 6 — Delivery

1. Two commits on `chore/sdd-init`, explicit paths:
   - `docs(sdd-init): reverse-document architecture, modules and conventions` (phase 1);
   - `chore(sdd-init): install spec-driven workflow, agents and git guardrails` (phases 3-4).
   Body: what was observed vs decided, test baseline.
2. Option `github`: `git push -u origin chore/sdd-init` and `gh pr create`, then stop: **the owner
   merges it** (it is gate machinery, and `merge-conditions` is not on the default branch yet, so the
   hook would refuse the agent's merge anyway). Without `github`: stop at the commits.
3. **Final report** (structured):
   - **Done**: generated files, by phase.
   - **Decisions**: phase 2 choices.
   - **Observed vs to confirm**: proven rules (count); list of "to confirm" items, the deployment
     profile's `unconfirmed` values first (each with the question to the owner, e.g. "how is the
     api rolled back to the previous revision?").
   - **Baseline**: check commands and their result, with numbers.
   - **Expected from you**: create `.claude/settings.local.json` (gh token), re-read §5 of
     `CLAUDE.md`, install the optional plugins chosen; with a Vercel target, the Vercel procedure of
     phase 4 step 7 (token, merge, redeploy without the Ignored Build Step, the probe failing until
     then), with the exact command that gives the link to redeploy;
     the `in-flight` label if it could not be created; `allow_rebase_merge=false` when rebase merges
     are allowed.
   - **Next step**: `/opsx:onboard` for a first guided cycle, or the first `baseline-<domain>`
     proposed, or `/opsx:new <id>` on the first ticket of `docs/ROADMAP.md`.
