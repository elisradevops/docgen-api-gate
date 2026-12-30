# Common Dialogs – Comprehensive Guide (TFS/Azure DevOps)

This page documents the primary common dialogs/selectors used across the system. It explains purpose, options, validation behaviors, and expected outcomes.

---

## Template Selector
Location: common selector for choosing a document template.

Purpose
- Pick a Word template used to render the current document type (e.g., SVD, SRS, STD) for the selected Team Project.

Scope and Sourcing
- Project-scoped: the template list is fetched for the currently selected Team Project; switching projects refreshes the list.
- Doc-type aware: default shared templates for the active document type appear first to guide users to the recommended base.
- Shared vs Project templates:
  - Default shared templates are available to all projects but filtered to your active doc type.
  - Project templates (uploaded by users) are visible only within that specific project.

Behavior
- Loads available templates via the central API (`getBucketFileList`) using the selected Team Project and doc type context.
- Orders the list with default shared templates for the active doc type first, followed by project-specific templates.
- Displays a dropdown of template names; the parent is notified on change via `setTemplate(event, newValue)`.
 - SharePoint sync updates only project templates; shared templates are read‑only and are never synced or overwritten.

Upload Rules (Project Templates)
- File types: .docx and .dotx only.
- Scope: uploaded templates apply only to the currently selected Team Project; they do not become global.
- Visibility: once uploaded, project templates appear under that project’s list for any user with access to the project.
 - Sync behavior: syncing from SharePoint populates the project’s template space only; shared templates are not part of sync.

Usage
1) Confirm the correct Team Project and document type tab are selected.
2) Open the Template dropdown; default shared templates for this doc type are shown first.
3) Pick a template by name; the selection becomes the basis for document generation.
4) Optionally upload a .docx/.dotx template to the current project if a custom layout is needed; then select it.

Validation and Feedback
- If no Team Project is selected, the list may be empty. Select a project and reopen.
- Only .docx/.dotx uploads are accepted; other files are rejected.
- If a template referenced by a favorite is missing in this project, you’ll be prompted to choose an alternative.

---

## Favorites Dialog
Location: global dialog for saving, loading, filtering, and deleting “favorites” (saved configurations).

Purpose
- Save and reload complete configurations for the current document type and Team Project. Supports private and shared visibility.

Scope Model
- Project-scoped: favorites are tied to the currently selected Team Project.
- Doc-type-scoped: favorites are also tied to the active document type tab (SVD, SRS, STD, Test Reporter, etc.).
- Filtering: the dialog shows only favorites that match the current project AND current doc type.

Visibility Modes
- Shared (global to all users within the project scope): visible to anyone in the same Team Project for that doc type.
- Private (user-only): visible only to the creator.

Open/Close
- Opens from the Favorites action in the UI; resets its selection and filters on open.
- Refreshes when project/doc type changes to reflect the correct scope.

Main Areas
- Filter and Search
  - Toggle visibility: All | Shared | Private (within the current project + doc type scope).
  - Search by favorite name and, when present, its associated template label.
- Select and Load
  - Choose a favorite and click “Load selection” (or press Enter) to apply it to the current tab.
  - On load, content validations run (e.g., missing queries/templates produce warnings and require re-selection).
- Save New Favorite
  - Provide a non-empty name; choose “Share with everyone” to mark as shared or keep it private.
  - Duplicate name handling is within the same scope (project + doc type): you’ll be asked to confirm creating a duplicate or to rename.
- Delete Favorite
  - Click the trash icon. Shared favorites require additional confirmation by typing the exact favorite name.

Rules and Validations
- Scope enforcement: you can only load/save favorites within the active project and doc type; switching context changes the available list.
- Name rules: names cannot be empty; duplicates are permitted only with explicit confirmation (per scope).
- Shared deletion: deleting a shared favorite requires typing its exact name; this affects all users in the project for that doc type.
- Integrity checks on load: if saved queries, refs, suites, or templates are missing in the current project, the system warns and you must re-select.

Interaction Notes (Favorites dialog)
- Selection field: press Enter to load the highlighted favorite (when the selector has focus).
- Favorite name field: press Enter to save the new favorite (enabled only when the name is non‑empty).
- Delete confirmation dialog (shared favorites): press Enter to confirm deletion when the typed name exactly matches and the Delete action is enabled.
- Duplicate‑name dialog: press Enter to confirm creating a duplicate when the Create action is enabled.

---

## Formatting Settings Dialog
Location: formatting preferences for generated content.

Purpose
- Configure output cleanup and special processing options used across generated sections.

Settings
- Trim additional spacing in descriptions
  - Reduces extra whitespace and line breaks in description content.
- Trim additional spacing in tables
  - Applies tighter spacing to table cells for a more compact layout.
- Process Void List (collapsible details)
  - Summary: Parses “#VL-XX {content}#” patterns and exports an Excel file + validation report.
  - Details provide examples, expected formats, and known limitations (expand to view).

Behavior
- Initializes from your current stored settings when opened.
- “Save Changes” is enabled only when there are modifications.
- “Cancel” reverts to stored settings and closes the dialog.

Usage
1) Open the dialog from the Formatting/Settings action.
2) Toggle the desired options; expand “Process Void List” to view details.
3) Click “Save Changes” to persist or “Cancel” to discard.

---

## Troubleshooting
- Templates missing: Confirm the shared bucket contains templates and your user has access.
- Favorites missing: Ensure you’re in the correct project/context and have saved a favorite before.
- Shared favorite deletion blocked: Type the favorite name exactly to confirm.
- Formatting settings not applying: Verify you saved changes and re-run generation.

---

## See Also
- [SVD Tab Guide](SVD_Tab_Guide.md)
- [SRS Tab Guide](SRS_Tab_Guide.md)
- [Test Reporter Tab Guide](TestReporter_Tab_Guide.md)
- [STD Tab Guide](STD_Tab_Guide.md)
- [STP Tab Guide](STP_Tab_Guide.md)
