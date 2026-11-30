# Claude Code agents — {{PROJECT_NAME}}

Each `*.md` file in this folder defines a specialised **subagent**. The main Claude picks them on
its own from their `description` ("USE WHEN / DO NOT USE"); you can also list them with `/agents`.
Workflow and conventions: [`/AGENTS.md`](../../AGENTS.md).

## Routing table

The routing table lives in one place: [`CLAUDE.md` §8](../../CLAUDE.md), with its rules (most
specialised agent first, one question at most, when not to delegate, announce the chosen agent).
The order of the agents in a change is [`CLAUDE.md` §3](../../CLAUDE.md). This file explains the
agents themselves.

## Model and tools
- **Every agent runs on `model: {{AGENT_MODEL}}`**, written explicitly in each file rather than
  inherited: a session started on a cheaper model does not silently degrade an agent.
- Tools are those of each agent's frontmatter (source of truth). `architect` and
  `product-owner` have `Write`/`Edit`, restricted by instruction to their deliverables
  (`openspec/changes/<id>/`, `docs/adr/`; `proposal.md`); their `Bash` is for reading.
- `code-reviewer` has no `Edit`: it reports, it does not fix.
- Every agent has `Skill`: its definition names the skills it invokes and when. Without `Skill` in
  `tools`, an agent cannot invoke a skill at all, whatever its text says. The costly skills
  (handoff, retro, architecture audit, wayfinder) are the main session's: it proposes them and runs
  them once the owner asks; a sub-agent never runs them.

## Adding an agent
1. Create `<name>.md`:
   ```yaml
   ---
   name: <name>
   description: USE WHEN <concrete triggers>. DO NOT USE <neighbouring cases → other agent>.
   tools: [Read, Edit, Write, Bash, Grep, Glob, Skill]
   model: {{AGENT_MODEL}}
   ---
   ```
2. Describe mission, mandatory reading, hard rules, workflow, the skills it invokes and when,
   anti-patterns, deliverable.
3. Update the routing table of [`CLAUDE.md` §8](../../CLAUDE.md) and [`/AGENTS.md`](../../AGENTS.md).
4. Test it by invoking it on a small task.
