# sdd-init template convention

The templates are **not** rendered by an engine: Claude (the `sdd-init` skill) fills them in from the
target project's reverse-documentation. The convention below makes the filling verifiable: at the end,
`grep -rnE '(^|[^$])\{\{[A-Z_]+\}\}|sdd:(fill|if|endif|each|endeach|note)' <generated files>` must be empty.

The templates are written in **English**. If the project chooses docs in another language (French,
for instance), Claude translates the prose while filling them in (identifiers, paths and commands
unchanged).

**Never translated** — skills and scripts search for these literals: `Last architecture audit:`,
`Backlog — flagged work`, `Update process`, the `review.md` headings of the review harness, the
`classification.yaml` / `.sdd/*.yaml` keys, the cockpit prefixes (`trancher:`, `confirmer:`,
`faire:`, `vérifier:`, `info:`), commit types and scopes, label names (`in-flight`,
`deploy-refused`).

**One term per concept.** Before translating, pick one word for each kit concept and keep it in
every file, then list the choices in the final report. French defaults:

| Concept | English | French |
|---|---|---|
| the person who approves framings and merges gated PRs | owner | porteur |
| intent gate / irreversible gate | intent gate / irreversible gate | porte intention / porte irréversible |
| framing, framing merge | framing, framing merge | cadrage, merge de cadrage |
| change (OpenSpec) | change | change |
| review harness | review harness | harnais de review |

Translate file by file, never with a global search-and-replace: a word such as `propriétaire` or
`owner` may also be a domain term of the project (the owner of a subscription) that must not change.

## 1. Simple values — `{{NAME}}`

| Variable | Content | Example |
|---|---|---|
| `{{PROJECT_NAME}}` | Project name | `Billing` |
| `{{PROJECT_PITCH}}` | 1 to 2 sentences: what the product does, for whom | `Invoicing API for small businesses…` |
| `{{DOMAIN_RISKS}}` | What is expensive when it breaks in this domain (to be flagged explicitly) | `double billing, lost payment, customer data leak` |
| `{{STACK_SUMMARY}}` | Stack, one line per module | `api: Python 3.12 / FastAPI / SQLAlchemy / Alembic` |
| `{{DEFAULT_BRANCH}}` | Protected branch | `main` |
| `{{REPO_SLUG}}` | GitHub `owner/name` (empty without a GitHub remote) | `acme/billing` |
| `{{MERGE_METHOD}}` | Method of the agent's merge route, `squash` or `merge`, one the repository allows (`gh api repos/{owner}/{repo} --jq '[.allow_squash_merge, .allow_merge_commit]'`): only one allowed → that one; both → asked in phase 2 (`squash` recommended); neither (rebase only) → `squash`, and the report asks the owner to allow it; no GitHub remote → `merge`. Never `rebase` | `squash` |
| `{{DOC_LANG}}` | Language of the Markdown docs and of the replies, **named** in the docs' language (readable prose: "in English") | `English` |
| `{{CODE_LANG}}` | Language of the code, commits and OpenSpec artifacts, named in the docs' language | `English` |
| `{{INSTALL_DATE}}` | Install date, `YYYY-MM-DD` (read with `date +%F`) | `2026-11-07` |
| `{{AGENT_MODEL}}` | Model written into every agent (`opus`, `sonnet`, `inherit`) | `opus` |
| `{{CHECK_COMMANDS}}` | The CI checks, all modules, in their **locally runnable** form (same tool, same arguments; only the executable may differ, e.g. `python` in CI → `python3` locally — the difference is then written next to it). Several modules: one line per module, each in a subshell so the block can be pasted as is (`(cd api && uv run pytest)`), never successive bare `cd` | `(cd api && uv run pytest && uv run ruff check .)` |
| `{{OPENSPEC_VERSION}}` | Output of `openspec --version` at install time, pinned in CI | `1.16.1` |
| `{{MIGRATION_PATHS}}` | Globs of the migration folders (option `migrations`), for `migrations.yml` | `migrations/**` |
| `{{ARCH_STYLE}}` | Architecture style as observed (not wished for: observed) | `modular monolith, api/service/repository layers` |
| `{{VERCEL_PATHS}}` | `vercel/vercel.json`: the Vercel target's `trigger.paths` from `.sdd/deployment.yaml`, each single-quoted, separated by spaces; empty for `every_push` | `'frontend/**' 'shared/**'` |
| `{{VERCEL_ROOT}}` | `vercel/vercel.json`: the path from Vercel's Root Directory (where Vercel runs `ignoreCommand`, and where the `vercel.json` it reads lives) back to the repository root, ending in `/`; empty when the Root Directory is the repository root | `../` (Root Directory `frontend`), `../../` (`apps/web`) |

## 2. Sections to write — `<!-- sdd:fill: <instruction> -->`

An HTML comment carrying an instruction. Claude **replaces** it with content taken from the actual
code (reverse-documentation), never invented. Whatever can't be verified in the code is marked
"to confirm" and listed in the `sdd-init` final report.

```markdown
## Non-negotiable rules
<!-- sdd:fill: observed architecture rules (layers, forbidden dependencies, root packages) -->
```

## 3. Optional blocks — `<!-- sdd:if <option> -->` … `<!-- sdd:endif -->`

Kept (without the markers) if the option is active, removed otherwise. One level of nesting at
most, and only `sdd:if` around `sdd:each` or `sdd:each` around a per-module `sdd:if module.*`
(§4); a block-level `sdd:if` never sits inside another one (use a combined condition, below). An
**inline** block (both markers on one line) may sit inside a block.
`<!-- sdd:if !<option> -->` for the opposite. Several options separated by spaces must **all** hold:
`<!-- sdd:if github deploys -->`, `<!-- sdd:if github !deploys -->` (use this instead of nesting). A block can also be **inline**, inside a sentence:
`… run the tests<!-- sdd:if graphify --> then `graphify update .`<!-- sdd:endif -->.`
In a YAML or config file, the markers are comments (`# sdd:if graphify` … `# sdd:endif`).

**A marker alone on its line goes away with its line** (no blank line left in its place: it would
break a Markdown table or list).

| Option | Active when |
|---|---|
| `graphify` | the user chose the graphify code map |
| `ui` | the project has a web interface (also enables the `sdd-ui` plugin) |
| `graphify-hooks` | with `graphify`: the developer installs graphify's local git hooks (`graphify hook install`) |
| `migrations` | the database schema evolves through versioned files applied in order: a tool (Flyway, Alembic, Prisma, Rails, golang-migrate…) **or** numbered SQL files (`001_….sql`). A schema recreated at every start or generated by the ORM doesn't count |
| `caveman` | the user chose caveman mode |
| `cockpit` | the user installed the claude-toolbox desktop mods (display contract) |
| `github` | GitHub remote present: the agent pushes (`ALLOW_PUSH=1`), opens PRs with `gh`, and merges through the verified route when `merge-conditions` reports `gates: none` (the owner merges otherwise). Without it → the agent never pushes (`ALLOW_PUSH=0`) and a human merges ("merge done by a human" wording) |
| `ci` | the kit's workflows are generated: GitHub remote **or** `.github/workflows/` already present |
| `work-style` | the team adopts the kit's way of working (`CLAUDE.md` §12: short framing, all the way through, structured report, handoff) |
| `multi-module` | ≥ 2 modules |
| `deploys` | a push to the default branch deploys something: a deploy workflow or a hosting configuration (Vercel, Netlify, Fly…) found by the recon. Without it, `.sdd/deployment.yaml` says `deploys_nothing: true` |
| `devops` | Docker / compose, IaC or deployment scripts present (CI alone is not enough) |
| `lean` | single module **and** fewer than ~5,000 lines of code: reduced file set (no `AGENT_TOOLBOX.md`, `AGENTS.md` reduced to a pointer) |

## 4. Repetition per module — `<!-- sdd:each module -->` … `<!-- sdd:endeach -->`

The block is duplicated for each detected module, with:

| Variable | Content |
|---|---|
| `{{MODULE_NAME}}` | short name, kebab-case (`api`, `web`, `worker`) |
| `{{MODULE_PATH}}` | folder relative to the root |
| `{{MODULE_STACK}}` | language, framework, pinned versions |
| `{{MODULE_CHECK}}` | the module's check command, local form of what CI runs (same rule as `{{CHECK_COMMANDS}}`) |
| `{{MODULE_TEST_KINDS}}` | kinds of tests used (`pytest unit + integration`, `Vitest + Playwright`) |
| `{{MODULE_DEPS_FILE}}` | file where versions are pinned (`pyproject.toml`, `package.json`, `pom.xml`) |
| `{{MODULE_TRIGGERS}}` | trigger keywords for the module's agent, for its `description` (e.g. `endpoint, service, migration, worker`) |

A single-module repo has `{{MODULE_PATH}}` = `.`: its module docs go into `docs/`. After filling,
**normalise the paths**: `./docs/x` → `docs/x`, `../.././docs/x` → `../../docs/x`,
`.././docs/x` → `../docs/x`, and check that every relative link points to an existing file.

A **module** = a unit the CI builds and tests as one (its own workflow or job, its own check
command), with its own dependency file. A monorepo workspace built and tested by one command (one
`pnpm -r test`, one CI job) is **one** module, however many packages it holds; a simple repo is a
single module. A folder with no build of its own (infrastructure, deployment files) is not a
module: it belongs to the `devops` agent. In adoption mode, the project's existing agent names stay
(`backend-dev`, not `<project>-backend-dev`).

**Per-module conditions** — inside a `sdd:each module` block, `<!-- sdd:if module.ui -->` and
`<!-- sdd:if module.migrations -->` (and their `!` forms) keep a block only for the modules that
have a web interface, or versioned migrations, themselves: the backend's agent gets no
accessibility rules, the front end's no "migrations first" step. In a file instantiated once per
module (`agents/module-dev.md`, `module-docs/*`), the same markers apply to that module. Renumber a
numbered list after removing a step.

## 5. Generation instructions — `<!-- sdd:note: … -->`

An instruction for `sdd-init` (e.g. "only generate with ≥ 2 modules"), **always removed** from the
generated file. Placed before a YAML frontmatter, it breaks it if it stays: phase 5 of `sdd-init`
looks for it explicitly.

## 6. Conditional and per-module files

Whole files under a condition (flagged by a `sdd:note` at the top): `docs/GRAPHIFY.md` and
`misc/graphifyignore` → option `graphify`; `github/workflows/*` → option `ci`;
`github/workflows/migrations.yml` → `ci` **and** `migrations`;
`github/workflows/merge-conditions.yml` → `github` (which implies `ci`).
`sdd/triggers.yaml` → always, generated as `.sdd/triggers.yaml`. `sdd/bin/merge_conditions.py`,
`sdd/bin/test_merge_conditions.py`, `sdd/bin/deploy-guard.sh` and `sdd/bin/vercel-ignore.sh` → always,
**copied verbatim** into `.sdd/bin/` (no markers: they are code, and `--refresh` replaces them).
`sdd/deployment.yaml` → always, generated as `.sdd/deployment.yaml` (option `deploys` picks its shape).
`github/workflows/deploy.yml` → `github` + `deploys`: its guard block is merged into each existing
deploy workflow; a new `.github/workflows/deploy-<target>.yml` only for a target with no workflow.
`github/workflows/deploy-alert.yml` → `github` + `deploys`. `vercel/vercel.json` → a Vercel target:
its `ignoreCommand` is added to the project's `vercel.json` in Vercel's Root Directory (JSON, so no
markers; its variables are §1's `{{VERCEL_ROOT}}` and `{{VERCEL_PATHS}}`). It only calls
`.sdd/bin/vercel-ignore.sh`, read from the pushed commit like `vercel.json`, which builds previews
and downloads the guard of the last production deployment for production builds. **Vercel refuses
an `ignoreCommand` over 256 characters** (and then fails every deployment): never inline the
script's logic, and check the filled command's length (`SKILL.md` phase 5).
`root/AGENTS.lean.md` replaces `root/AGENTS.md` (generated under the name `AGENTS.md`) with `lean`;
`docs/AGENT_TOOLBOX.md` → except with `lean`; `agents/devops.md` → `devops`;
`agents/full-stack-dev.md` → `multi-module` and one module consumes the other (API + client).
`sdd/harness.yaml` → always, generated as `.sdd/harness.yaml`. `sdd/docs.yaml` → always, generated as
`.sdd/docs.yaml` (the kit's defaults, or the project's own paths in adoption mode).
`claude/launch.json` → `ui` (one configuration per UI module; JSON, so no markers: built from
the recon, not from markers). `claude/settings.local.example.json` → always, copied as is.

`github/workflows/checks.yml` is instantiated **once per module** as
`.github/workflows/checks-{{MODULE_NAME}}.yml` (path filter specific to the module).

Careful: the workflows contain GitHub `${{ … }}` expressions — those are **not** kit variables. The
final check ignores `{{` preceded by `$`.

The `module-docs/` templates and `agents/module-dev.md` are instantiated **once per module**:
`<MODULE_PATH>/docs/CODING_RULES.md`, `.claude/agents/<MODULE_NAME>-dev.md`, etc.
