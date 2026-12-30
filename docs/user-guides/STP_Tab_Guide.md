# STP Tab – Test Content Selector (TFS/Azure DevOps Wiki Guide)

This guide explains how to assemble a System Test Plan (STP) section using the STP tab. It covers the cards, dialogs, and options that shape the generated document.

---

## Overview
- Pick a Test Plan and optionally limit to specific Test Suites.
- Flatten single-suite test cases is handled automatically when exactly one suite is selected.
- Enrich content with Automation Queries: Linked MOM and Trace Analysis.
- Control Attachments (embed or link; include contents) and Requirements (optionally include customer ID).
- STP does not generate manual hard-copy run printouts.

---

## Prerequisites
- You selected a Team Project and are authenticated to Azure DevOps.
- You can access the Test Plans and suites within the project.
- Shared queries exist if you plan to use Linked MOM or Trace Analysis in query mode.

If data is missing, some cards will appear disabled or show helper text.

---

## Card: Test Plan and Suites
Choose the plan and, if needed, limit the document to specific suites.

Steps
1) Select a Test Plan.
2) Optional: enable “Limit to specific suites” and pick suites.
   - Suites are grouped by parent for easier navigation.
   - Descendants of selected suites are automatically included.
3) Single-suite flattening is automatic (no manual toggle).

Validation
- Test Plan is required.
- If “Limit to specific suites” is enabled, select at least one suite.

---

## Card: Automation Queries
Configure Linked MOM and Trace Analysis to enrich the STP content.

Linked MOM
- Modes: None, By Relation, By Query.
- By Relation: include MOMs related to the scope.
- By Query: choose a query from the Linked MOM tree.

Trace Analysis
- Modes: No Trace, Linked Requirements, Queries.
- Queries mode:
  - Choose Requirement→Test Case and Test Case→Requirement queries.
  - “Include Common Columns” option: Both | Requirement Only | Test Case Only.

---

## Card: Attachments
Control how attachments are handled.

Options
- Enable/disable attachments for this document section.
- Attachment type: Embed attachments | Link attachments.
- Include attachment contents (when enabled).

---

## Card: Requirements
Toggle requirement details and optional customer identifiers.

Options
- Enable Requirements.
- Include customer ID (available when Requirements are enabled).

---

## Favorites and Restore
- Loading a favorite restores:
  - Test Plan and suite selections
  - Linked MOM and Trace Analysis settings (including query selections)
  - Attachments and Requirements options
- If a saved suite or query no longer exists, you’ll see a warning and must re-select.

---

## Validation
- Test Plan is required.
- If “Limit to specific suites” is enabled, at least one suite is required.
- Linked MOM / Trace Analysis query selections are only required when their mode is set to Query.

If validation fails, the UI shows a message and adding content remains blocked.

---

## What Gets Generated
When inputs are valid and you click “Add Content To Document”, the STP request includes:
- testPlanId
- testSuiteArray: selected suite IDs plus descendants (when suite-specific)
- nonRecursiveTestSuiteIdList: suites explicitly selected (when suite-specific)
- includeAttachments
- attachmentType: `asEmbedded` | `asLinked`
- includeHardCopyRun: forced to `false` for STP
- includeAttachmentContent
- includeRequirements
- includeCustomerId
- Flattening is resolved automatically server-side from selected suite scope (no manual request parameter)
- traceAnalysisRequest:
  - traceAnalysisMode: `none` | `linkedRequirement` | `query`
  - reqTestQuery, testReqQuery (when in query mode)
  - includeCommonColumnsMode: `both` | `reqOnly` | `testOnly`
- linkedMomRequest:
  - linkedMomMode: `none` | `relation` | `query`
  - linkedMomQuery (when in query mode)

The generated STP content includes:
- Items to Be Tested overview table (suite hierarchy order)
- Detailed test descriptions per suite and test case
- Bidirectional traceability tables

Use consistent selections to keep a stable, comparable STP output across runs.
