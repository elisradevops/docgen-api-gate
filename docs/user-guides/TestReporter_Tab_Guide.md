# Test Reporter Tab – Execution Report Selector (TFS/Azure DevOps Wiki Guide)

This guide explains how to configure and export a Test Execution report using the Test Reporter tab. It covers each card in the UI, the filters, and what is generated.

---

## Overview
- Define scope by selecting a Test Plan and one or more Test Suites.
- Apply execution filters (grouping, cross-plan inclusion, executed-only, error filtering).
- Choose how to include linked work items (none, linked, or by query).
- Pick the columns to export to a spreadsheet.

---

## Prerequisites
- You selected a Team Project and are authenticated to Azure DevOps.
- You have access to Test Plans and their suites in the project.
- Shared queries are configured if you plan to use a query-driven linked items mode.

When no data exists, relevant cards are disabled or show helper text.

---

## Card: Scope
Select the Test Plan and the suites included in the export.

Steps
1) Pick a Test Plan from the dropdown.
2) Select one or more Test Suites. Descendants of selected suites are automatically included.

Details
- Suites are grouped by parent for easier navigation.
- Helper text indicates when descendants are auto-included.
- Changing the Test Plan clears previously selected suites.

Validation
- A Test Plan is required.
- At least one Test Suite is required.

---

## Card: Execution Filters
Limit which runs and steps are exported, and highlight failures.

Options
- Group results by suite: groups output by suite for readability.
- Include runs from other test plans: allow cross-plan runs to appear.
- Only include executed test cases: filters out unexecuted cases.
- Only include executed steps: filters out steps with no execution result.
- Error filter mode: keep only runs that failed at the selected level:
  - None
  - Test case level
  - Step level
  - Both levels

---

## Card: Linked Items
Choose how related work items are pulled into the report.

Modes
- None: do not include linked items.
- Linked: include items directly linked to the selected tests/runs.
- Query: drive inclusion via a query selection.

If you select Query mode, choose a query from the tree.

---

## Card: Columns
Pick which fields appear in the exported spreadsheet. Use the dual-list control to move fields.

- Base fields include execution date, result, failure type, comments, steps, run-by, and configuration.
- Linked mode fields (Requirement, Bug, CR) are only available when Linked mode is selected.
- Custom fields from Test Case work items are included and sorted alphabetically.
- Searching within each list helps locate fields quickly.

---

## Favorites and Restore
- Loading a saved favorite restores:
  - Test Plan and selected Suites
  - Selected fields and all filter settings
  - Linked items mode and (if applicable) the selected query
- If a saved query or suite no longer exists, a warning appears and you’ll need to re-select.

---

## Validation
- Test Plan and at least one Suite are required.
- Query selection is only required when Linked Items is set to Query mode.

If validation fails, the UI shows a message and content export remains blocked.

---

## What Gets Generated
When inputs are valid, the tab composes a spreadsheet export request with:
- testPlanId
- testSuiteArray: selected suites including descendants
- nonRecursiveTestSuiteIdList: the suites you explicitly selected
- allowCrossTestPlan
- enableRunTestCaseFilter, runFilterMode
- enableRunStepStatusFilter, runStepFilterMode
- errorFilterMode, allowGrouping
- selectedFields
- linkedQueryRequest:
  - linkedQueryMode: `none` | `linked` | `query`
  - testAssociatedQuery (when in query mode)

Use consistent selections to maintain comparable reports across runs.

