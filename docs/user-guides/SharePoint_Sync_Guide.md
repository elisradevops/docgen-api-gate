# SharePoint Sync – Templates, Management, and Dialogs (TFS/Azure DevOps)

This guide explains how SharePoint-based template synchronization works across the app: using the Templates tab, managing per‑project SharePoint locations from the Developer Form, and the related configuration/auth/conflict dialogs.

---

## Overview
- Sync Word templates from SharePoint into the internal templates bucket for use by document generation.
- Scope matters:
  - Project-scoped: every configuration and sync runs against the currently selected Team Project.
  - Doc‑type aware: templates are grouped by document type folders (STD, STP, STR, SVD, SRS, SYSRS, Meeting-Summary). Only valid types are imported.
- Sources:
  - Default shared templates (global, filtered to the active document type)
  - Project templates (uploaded or synced for the selected project)

---

## Prerequisites
- Select the Team Project before syncing. Without a project, SharePoint sync is disabled.
- Ensure you have a SharePoint location that contains your templates organized by subfolders per doc type (STD/STP/STR/SVD/SRS/SYSRS/Meeting-Summary).
- Have valid credentials:
  - SharePoint Online (sharepoint.com): paste a sharing/folder link and sign in with your Microsoft account (a popup, supports MFA). No token is ever pasted manually — the app never sees or stores your password, and only reads what your account can already access (delegated `Files.Read.All`).
  - On‑prem SharePoint: site URL + library + folder, with domain/username/password (NTLM).

---

## Templates Tab (TemplatesTab.jsx)
Use this tab to browse, filter, and manage templates for the selected project, and to pull templates from SharePoint.

- Project selection and listing
  - Selecting a project filters the listing to that project’s templates; leaving it blank shows the shared library.
  - Default shared templates are read‑only (non‑deletable in the UI).

- Search and sort
  - Column search (name) and sorting (name, last modified) are available.

- Delete behavior
  - Project templates can be deleted.
  - Shared templates cannot be deleted from the UI.
  - If you delete a currently selected template, the selection is cleared and a notice is shown.

- Sync from SharePoint
  - Requires a project to be selected. If no configuration exists, clicking Sync opens the configuration flow.
  - Steps:
    1) Configure location and authenticate (SharePointConnectDialog — one dialog, tabbed by On‑premises/Online)
    2) Conflict check (files in SharePoint vs existing bucket) and resolution (SharePointConflictDialog)
    3) Sync execution with summary (synced, skipped as up‑to‑date, failed)
  - Target scope
    - Sync writes only to the selected project's templates. Shared templates are never created or updated by sync.
  - Doc type validation
    - Only files found under STD, STP, STR, SVD, SRS, SYSRS, Meeting-Summary subfolders are imported.
    - Files with invalid/mismatched doc types are skipped with a warning listing file names and valid types.

---

## SharePoint Configuration Management (DeveloperForm.jsx)
Manage SharePoint sources centrally per project via the Developer Form.

- Access
  - Open Developer form → SharePoint Configuration Management → Manage SharePoint Configurations.

- Config list and actions (SharePointConfigManager)
  - Shows all saved configurations (by project name) for your user.
  - Actions: Add, Edit, Delete.
  - The current project is highlighted ("Current").

- Add/Edit configuration (SharePointConfigDialog via manager)
  - Required fields: Site URL, Document Library, Folder Path, Project Name (for new entries).
  - Optional: Display Name (friendly label for the UI).
  - Validation: URL format, required fields; Project Name cannot be empty when creating a new mapping.
  - Saving persists the mapping and makes it available for the Templates tab sync flow.

- Delete configuration
  - Removes the mapping for that project. Does not remove any already‑synced templates.

---

## SharePoint Dialogs
These dialogs appear during configuration and sync.

- SharePointConnectDialog.jsx
  - Purpose: define the SharePoint location and authenticate, in one tabbed dialog.
  - On‑premises tab: site URL + library + folder (or paste the folder's browser URL to auto‑resolve them), plus NTLM domain/username/password. Credentials can be remembered for the session (encrypted client‑side via secureStorage.js).
  - Online tab: paste a SharePoint/OneDrive sharing or folder link, then "Sign in with Microsoft" — a popup opens the real Microsoft login (supports MFA). On success the backend holds a server‑side session on your behalf; the app itself never sees or stores a password or access token. If the session expires or is revoked, sync stops and prompts you to sign in again (reauth) instead of failing silently.
  - Both tabs: Test Connection must succeed before Connect enables; a folder‑structure hint shows the expected per‑doc‑type subfolder layout.

- SharePointConflictDialog.jsx
  - Purpose: review conflicts (files existing in bucket) and choose which to overwrite. New files are listed separately.
  - Actions: Select/Deselect All, toggle individual files. Proceed continues the sync; unselected conflicted files are skipped.
  - Hints: shows file sizes and doc types when available.

---

## Validation and Rules
- Project scope is mandatory for syncing and determines where templates are stored and listed.
- Sync affects only project templates; shared templates are read‑only and are not part of sync.
- Doc type enforcement: only STD, STP, STR, SVD, SRS, SYSRS, Meeting-Summary are accepted; misfiled items are ignored with a warning.
- Shared templates are read‑only in the UI; project templates can be deleted by users with access.
- On load of a Favorite that references a missing template in the current project, users are prompted to re‑select a template.

---

## Troubleshooting
- Sync button disabled or warning to select project
  - Pick a Team Project first; configuration and sync are project‑scoped.
- “Invalid docType” warning during sync
  - Ensure files are placed under proper subfolders (STD/STP/STR/SVD/SRS/SYSRS/Meeting-Summary) in SharePoint.
- Authentication issues
  - For SharePoint Online, sign in again via the "Sign in with Microsoft" button if you see a re‑authentication prompt (session expired, revoked, or MFA required again); for on‑prem, supply NTLM credentials (optionally a domain).
  - If the browser blocked the sign‑in popup, allow popups for this site and retry.
- No templates listed after sync
  - Check the configured path; confirm files exist and are readable. Review the sync summary toast for counts.
- Cannot delete a template
  - Shared templates are non‑deletable. For project templates, ensure you have permissions and the file isn’t locked server‑side.

---

## Related Files
- Templates tab: docgen-frontend/src/components/forms/templatesTab/TemplatesTab.jsx
- Connect dialog (config + auth): docgen-frontend/src/components/dialogs/SharePointConnectDialog.jsx
- Conflict dialog: docgen-frontend/src/components/dialogs/SharePointConflictDialog.jsx
- Sync results dialog: docgen-frontend/src/components/dialogs/SharePointSyncResultsDialog.jsx
- OAuth session helpers: docgen-frontend/src/utils/sharePointSession.js, authPopup.js, authTransport.js
- Backend auth (BFF): docgen-api-gate/src/controllers/AuthController.ts, docgen-api-gate/src/services/auth/
