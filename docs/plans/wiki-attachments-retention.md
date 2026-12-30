# Wiki-Attachments MinIO Retention — Future Plan

Status: **Not started.** Design decided, implementation plan drafted, deprioritized by the owner (2026-09-23). Do not begin without an explicit go-ahead — this touches real stored files and a new DB schema.

## Problem

The `wiki-attachments` MinIO bucket (used by DocGen's SVD "Wiki File" upload, both Manual SVD and Auto SVD) has no storage-retention policy. Files accumulate forever — there is no dedup, no reference tracking, and no cleanup mechanism today.

Concrete scenario that motivated this: a user uploads one install-guide wiki file and reuses it across many releases over months/years. With many ADO projects each potentially uploading their own wiki files, unbounded growth is a real capacity-planning risk.

## Confirmed Investigation Findings

- **Object key**: `${teamProjectName}/${docType}/${originalFileName}` (`docgen-api-gate/src/controllers/MinioController.ts` ~line 255-260). No bucket versioning configured anywhere.
- Re-uploading with the **same filename** to the same project/docType silently **overwrites in place** (no duplicate object created). A **different filename** creates a new object that accumulates — this is the actual growth driver, not duplication.
- `attachmentWikiUrl` is **not a first-class persisted entity** today. It only survives durably inside the generic `Favorite.dataToSave` JSON blob (`docgen-api-gate/src/controllers/DatabaseController.ts`, `FavoriteSchema`). One-off (non-Favorited) generations never persist it anywhere — used once, forgotten.
- `docgen-content-control` has **no DB access at all** (stateless consumer only, via `ChangeDataFactory.ts` / `controllers/index.ts:350`) — any reference-tracking must live entirely in `docgen-api-gate`.
- **References are not append-only.** `DatabaseController.createFavorite` silently overwrites `dataToSave` in place on a name collision (dropping the old `attachmentWikiUrl` with no orphan check); `deleteFavorite` hard-deletes with no usage check either. Conversely, multiple Favorites can point at the same MinIO key — so a naive 1:1 delete-on-favorite-delete would also be wrong.
- **No existing reference-counting/usage-tracking pattern anywhere in the codebase** (checked both `docgen-api-gate` and `docgen-content-control` for `isUsed`/`inUse`/`referenceCount`/`refCount`/`usageCount`/`garbage`/`orphan` — no relevant hits). The closest analog, `MinioController.deleteFile` (~lines 359-402), only guards by a hardcoded project-name allowlist (`shared` templates), not usage. This is a new mechanism, not a reuse of an existing one.
- The existing **time-based** lifecycle pattern (`MinioController.setBucketLifecycle` + `Expiration.Days`, ~lines 313/523, gated behind `isMewpExternalIngestion`) is unsafe to copy directly onto `wiki-attachments`, because wiki files are long-lived and reused, unlike MEWP ingestion data which is write-once/time-boxed.

## Decided Direction

Reference-counting / usage-tracking — chosen over visibility-only reporting, measure-production-first, and a manual runbook. Rationale: only this approach lets still-in-use `AttachmentWikiUrl` references be safely protected from deletion while still enabling real cleanup, matching the confirmed reuse pattern above.

**Required invariant regardless of implementation details:** an `AttachmentWikiUrl` actively referenced by any content-control/release must never be silently deleted or become a broken link.

## Implementation Plan

### Step 1 — New model: `docgen-api-gate/src/models/WikiAttachmentReference.ts`
Follow the file-per-model convention (`models/SharePointConfig.ts`, etc.) — not the `Favorite` inline-in-controller outlier.

```
interface IWikiAttachmentReference extends Document {
  bucketName: string;      // e.g. 'wiki-attachments'
  objectName: string;      // teamProjectName/docType/fileName — the actual MinIO key
  referencedBy: string[];  // Favorite `id`s currently pointing at this object
  lastReferencedAt: Date;  // updated on every ref add; drives the TTL fallback for zero-ref objects
}
```
Unique compound index on `{ bucketName, objectName }`.

### Step 2 — Reference bookkeeping helper
A small internal service (e.g. `WikiAttachmentReferenceService`), not a new controller — pure DB bookkeeping, no transport concern, per `docgen-api-gate`'s controller/service layering rules.
- `addReference(bucketName, objectName, favoriteId)` — upsert, `$addToSet` on `referencedBy`, bump `lastReferencedAt`.
- `removeReference(bucketName, objectName, favoriteId)` — `$pull` from `referencedBy`; if it becomes empty, leave the doc in place (don't delete) so `lastReferencedAt` still drives the TTL fallback GC.

### Step 3 — Hook into `DatabaseController.ts` (`createFavorite` ~lines 39-93, `deleteFavorite` ~lines 147-179)
- `createFavorite`, update-existing-favorite branch (~line 54-58): before overwriting `dataToSave`, extract old `attachmentWikiUrl` (if any) from the previous `dataToSave` and the new one from the incoming payload. If they differ: `removeReference` old, `addReference` new. If unchanged, no-op.
- `createFavorite`, new-favorite branch (~line 66-75): if `dataToSave.attachmentWikiUrl` present, `addReference`.
- `deleteFavorite` (~line 158): after successful `findOneAndDelete`, extract `attachmentWikiUrl` from the deleted favorite's `dataToSave` and `removeReference` if present.
- Need a shared helper to safely parse `attachmentWikiUrl` out of `dataToSave` (a `JSON.stringify`'d `Schema.Types.Mixed`) — reuse the same parse-with-try/catch pattern already used in `getFavorites` (~line 126-127).
- Need a small parser to convert the full `attachmentWikiUrl` URL back to `{bucketName, objectName}`, mirroring how `MinioController.uploadFile` builds the URL (`${MINIOSERVER}/${bucketName}/${encodedObjectName}` or the public-endpoint variant) — watch for URL-encoding (`docgen-frontend/src/store/DataStore.jsx:2656-2659` URL-encodes spaces on the way in).

### Step 4 — GC check before delete
Add a guard before any MinIO delete of a `wiki-attachments` object: query `WikiAttachmentReference` for `{bucketName, objectName}`; only proceed with `s3Client.removeObject` if `referencedBy` is empty (or the doc doesn't exist and it's past the TTL grace period — Step 5). Prefer a dedicated GC path/job over overloading `MinioController.deleteFile`, to keep that endpoint's existing generic etag-based-delete contract unchanged.

### Step 5 — TTL fallback for one-off (non-Favorited) uploads
These never call `addReference`, so under Step 4's zero-`referencedBy` rule they'd be immediately GC-eligible — need a grace period. Borrow the existing convention: an env var like `WIKI_ATTACHMENT_GC_GRACE_DAYS`, mirroring `MEWP_EXTERNAL_INGESTION_RETENTION_DAYS` (`MinioController.ts` ~lines 18-20) and its `getMewpExternalRetentionDays()` default pattern. GC only deletes an object with empty `referencedBy` AND `lastReferencedAt`/upload-time older than the grace period. Means: on every upload (`MinioController.uploadFile`), also create a `WikiAttachmentReference` row (even with empty `referencedBy`, `lastReferencedAt = now`) so every object has an age to check.

### Step 6 — GC execution mechanism
Decide at implementation time: recurring job (check for an existing scheduling pattern in `docgen-api-gate` before adding a new dependency) vs. on-demand admin endpoint. Given the deletion blast radius, start with dry-run/report mode (log what *would* be deleted), then a manual-trigger endpoint — not an automatic cron delete on day one.

### Step 7 — Migration/backfill for existing data
Existing `Favorite` documents already embed `attachmentWikiUrl` with zero tracked references. A one-time backfill script must walk all existing Favorites, parse out `attachmentWikiUrl`, and `addReference` for each — otherwise every currently-in-use wiki attachment looks unreferenced and becomes GC-eligible on day one. **Highest-risk step** — must run and be verified before Step 6's GC ever executes for real.

### Step 8 — Mongo init script
Add the new collection + unique compound index to `docgen-api-gate/mongodb-initializer/init-scripts/01-init.js`, mirroring the existing `favorites` entry — for new/fresh deployments only. Confirmed: this does not require manual action on existing environments (Mongo only runs `docker-entrypoint-initdb.d` scripts on a first-init empty data volume); the `elisradevops/docgen-mongodb` image rebuild is already automatic via `mongodb-init-release.yml` on merge to `main`.

## Verification Plan (when resumed)

- Unit/integration test around `createFavorite`/`deleteFavorite` reference bookkeeping (create → ref count 1; update to new URL → old ref removed, new ref added; delete → ref removed).
- Manual test: two Favorites pointing at the same wiki file; delete one; confirm the MinIO object is NOT deleted (still referenced by the other).
- Manual test: one-off (non-Favorited) upload; confirm it survives until the grace period, then becomes GC-eligible.
- Backfill script dry-run against a copy of production/staging data before running for real; confirm reference counts match actual Favorite usage before enabling any real deletion.

## Open Risks / Unverified

- Real production MinIO scale/usage today (file counts, sizes, reuse rate) — not measured; worth getting real numbers before finalizing TTL/grace-period defaults, rather than reasoning from a hypothetical many-project scenario alone.
- Confirm `docgen-content-control` never needs to independently register/release a reference before implementing (current understanding: it's a stateless consumer only).
