# SVD Tab – Change Table Selector (TFS/Azure DevOps Wiki Guide)

This guide describes the SVD tab exactly as implemented: the cards you see, how they interact, and which component loads for each Base Data mode.

---

Overview
- Pick a Base Data mode: Git Object Range, Commit Date, Pipeline Range, Release Range.
- Refine the scope with Work Item Filters and Queries.
- Optionally attach a Wiki file and configure Linked Work Items.

---

Prerequisites
- Select a Team Project and authenticate to Azure DevOps.
- Ensure access to repositories, pipelines, and releases.
- Shared queries should exist if you plan to use System Overview / Known Bugs.

If data is missing, related controls are disabled or show helper text.

---

Card: Base Data
Choose the primary source of changes. The selector loads a different component per mode.

- Git Object Range (component: GitObjectRangeSelector)
  - Compare two Git refs (tag/branch/commit) in a repository.
  - Steps:
    1) Select a repository
    2) Set From type + ref and To type + ref (or use presets: HEAD, Default branch, Latest tag)
    3) Review the inline range summary
  - Validation: repository, From, and To are required.

- Commit Date (component: CommitDateSelector)
  - Build a table for a time window on a branch.
  - Steps:
    1) Select repository and branch
    2) Choose Start Date and End Date (End ≥ Start)
    3) Optional: Only Pull Requests, Include Description
  - Validation: repository and valid dates (End ≥ Start).

- Pipeline Range (component: PipelineSelector)
  - Compare changes between two pipeline runs.
  - Steps:
    1) Select a pipeline
    2) Choose start run and end run (End > Start)
  - Validation: pipeline, start run, end run (End > Start).

- Release Range (component: ReleaseSelector)
  - Compare changes between two releases of a definition.
  - Steps:
    1) Select a Release Definition
    2) Choose start release and end release (End > Start)
  - Validation: release definition, start, end (End > Start).

Also in Base Data
- Include commits without linked work items (toggle)
- Include committer (toggle)
- A short “Base type” summary appears when inputs are complete.

---

Card: Work Item Filters
Filter results by work item Type and State.

- Enable “Filter by work item type and state”.
- Select one or more Types; States list adapts to selected Types.
- Helpers: Select all / Clear for Types and for States.
- “Configured values” shows a concise summary of your choices.

---

Card: Queries
Contains both System Overview and Known Possible Bugs.

- Include system overview: toggle on, then select a query from the tree (disabled if none available).
- Include known possible bugs: toggle on, then select a query from the tree (disabled if none available).
- If a saved query is missing, you’ll be prompted to re‑select.

---

Card: Wiki File
Attach a supporting Wiki file to include with the output (PDF, DOC, DOCX, TXT). You can remove it later.

---

Card: Linked Work Items
Configure inclusion of related items via the dialog, then review a summary.

- Enable/disable linked WI
- Types: Both | Requirement Only | Feature Only
- Relationship: Both | Affects Only | Covers Only
- “Configured values” shows the current selection.

---

Favorites and Restore
Loading a saved favorite restores:
- Base mode and its inputs (repo/refs, dates, pipeline runs, release runs)
- Include committer / Include commits without linked items
- Work item filters (types/states)
- System Overview / Known Bugs queries
- Linked WI settings and Wiki file

Missing or renamed items (e.g., refs, branches, queries) trigger warnings and require re‑selection.

---

Troubleshooting
- Ensure Base Data inputs are complete and valid (repo/refs, dates, runs, releases).
- Queries disabled? Verify shared queries exist for the project.
- States list empty? Select at least one Type first.
- File upload errors? Only PDF, DOC, DOCX, and TXT are allowed.

---

What Gets Generated
When inputs are valid, “Add Content To Document” (or auto‑add in non‑editing mode) builds a change‑description request including:
- Base selection and parameters (Git range / Commit date / Pipeline / Release)
- Flags: includeCommittedBy, includeUnlinkedCommits
- Work item filter options (types, states)
- Queries: system overview / known bugs (when enabled)
- Linked WI options and optional Wiki attachment

Use these same inputs later to reload a favorite and keep SVD output consistent.

