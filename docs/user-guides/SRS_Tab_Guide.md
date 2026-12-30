# SRS Tab – System Requirements Selector (TFS/Azure DevOps Wiki Guide)

This guide explains how to assemble a System Requirements Specification (SRS) section using the SRS tab. It covers each card in the UI, what it controls, and how your selections shape the generated document.

---

## Overview
- Choose a display mode for how requirements appear in the document.
- Select the base System Requirements query (required).
- Optionally include cross-level trace analysis:
  - System → Software requirements
  - Software → System requirements
- A summary of selected queries is shown within each card.

---

## Prerequisites
- You selected a Team Project and are authenticated to Azure DevOps.
- Shared queries are available for System Requirements and optional trace analysis.
- The queries you plan to use are visible to your user.

If no queries are available, related cards will show disabled states or informational placeholders.

---

## Card: Display Mode
Choose how requirements are organized in the generated document.

- Hierarchical
  - Displays the full tree structure with all work item types (Features, Epics, Requirements) and their parent-child relationships.
  - Best for end-to-end context and navigation.
- Categorized
  - Focuses on Requirement-type work items only and groups them by type.
  - Filters out Features/Epics for a concise, requirement-centric document.

---

## Card: System Requirements (Required)
This card seeds the SRS document. You must select a System Requirements query.

- Toggle “Include” to enable selection.
- Use the query tree to choose the System Requirements query.
- A small summary shows the currently selected query.
- Validation prevents generating content until this query is set.

---

## Card: Trace Analysis (Optional)
Add cross-level mappings to enrich traceability.

- System → Software requirements
  - Enable the toggle, then select a query from the tree.
  - A summary line shows the selected query.
- Software → System requirements
  - Enable the toggle, then select a query from the tree.
  - A summary line shows the selected query.

Both toggles are independent. Leave disabled if you don’t need the mapping in the document.

---

## Favorites and Restore
- If you load a previously saved favorite, the SRS tab restores:
  - Selected queries (System Requirements, System→Software, Software→System)
  - Which trace toggles are enabled
  - Display Mode (Hierarchical or Categorized)
- If a saved query no longer exists, you’ll be prompted to re-select.

---

## Validation
- System Requirements query is required.
- Trace analysis queries are only required if their toggles are enabled.

If validation fails, the UI shows a message and the action to add content remains blocked.

---

## Generate Content
When inputs are valid:
- Click “Add Content To Document”.
- The request includes:
  - displayMode
  - queriesRequest with only the enabled and selected queries
  - include flags and the full selection set for reference

---

## Troubleshooting
- No queries in a card: Ensure shared queries are configured and you have access.
- Previously saved query missing: Re-select a valid query from the tree.
- Disabled toggles: Cards remain disabled while queries load or when no data is available.

---

## What Gets Generated (Fields)
- displayMode: `hierarchical` or `categorized`
- queriesRequest: object containing only the selected/enabled queries, e.g.:
  - `systemRequirements`
  - `systemToSoftwareRequirements` (if enabled)
  - `softwareToSystemRequirements` (if enabled)
- include flags and selectedQueries snapshot for traceability

Use consistent selections across runs to keep a stable SRS output.

