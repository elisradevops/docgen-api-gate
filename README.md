# docgen-api-gate

The HTTP gateway of DocGen. The frontend talks only to this service: it orchestrates document generation, proxies Azure DevOps reads, manages files in MinIO, syncs templates from SharePoint, stores favorites and keeps run diagnostics.

The whole product is described in [docs/system-overview.md](docs/system-overview.md). Also in `docs/`:

- [architecture.md](docs/architecture.md): which repository owns what.
- [logging-conventions.md](docs/logging-conventions.md): rules for log statements.
- [user-guides/](docs/user-guides/): how each tab of the app is used.
- [svd/](docs/svd/README.md): generating SVD documents from pipelines and releases.
- [plans/](docs/plans/): designed but not started work.

## API

| Area | Routes |
|---|---|
| generation | `POST /jsonDocument/create`, `POST /jsonDocument/create-test-reporter-flat`, `POST /jsonDocument/validate-mewp-external-files` |
| Azure DevOps | `/azure/*` (projects, user, queries, fields, tests, git, pipelines, releases), `POST /time-machine/as-of`, `POST /time-machine/compare` |
| files | `/minio/*` (upload, list, download, delete, buckets) |
| favorites | `/dataBase/createFavorite`, `getFavorites`, `deleteFavorite/:id` |
| SharePoint | `/sharepoint/*` (test, list, conflicts, sync templates, configs), `/auth/*` (sign-in and session) |
| diagnostics | `/diagnostics/*` (runs, issues, events, compare, log ingest) |
| health | `GET /health`, `GET /ready` |

Routes are defined in `src/routes/JsonDocRoutes.ts`. Azure DevOps calls take the headers `X-Ado-Org-Url` and `X-Ado-PAT`.

### Generation request

`POST /jsonDocument/create` takes the project, the template and a list of content controls:

```json
{
  "projectName": "DevOps",
  "templateFile": "<template URL in MinIO>",
  "contentControls": [
    { "title": "required-states-and-modes", "skin": "table", "headingLevel": 3,
      "data": { "type": "query", "queryId": "<query id>" } }
  ]
}
```

The content control types are listed in the `docgen-content-control` README; `samples/` has request examples.

Test-based and traceability controls take these `data` forms (`specificSuitesId` is optional):

```json
{ "title": "test-description", "skin": "test-std", "headingLevel": 3,
  "data": { "type": "test", "planId": 148, "specificSuitesId": [35, 48] } }
```

```json
{ "title": "trace-query", "skin": "trace-table", "headingLevel": 5,
  "data": { "type": "query", "queryId": "<query id>" } }
```

## Historical Query Endpoints

The API gate exposes both contract-level and legacy Azure historical-query routes used by the standalone frontend tab.

- `POST /time-machine/as-of`
  - Body: `teamProject`, `queryId`, `asOf` (ISO date-time)
  - Contract entrypoint. Internally mapped to historical snapshot retrieval.

- `POST /time-machine/compare`
  - Body: `teamProject`, `queryId`, `baselineTimestamp`, `compareToTimestamp` (ISO date-times)
  - Contract entrypoint. Internally mapped to historical compare retrieval.

Legacy compatibility routes remain available:

- `GET /azure/queries/historical`
  - Query params: `teamProjectId`, optional `path` (default: `shared`)
  - Returns a flat list of shared queries `{ id, queryName, path }`.

- `GET /azure/queries/:queryId/historical-results`
  - Query params: `teamProjectId`, `asOf` (ISO date-time)
  - Returns the query snapshot at the requested timestamp with flat work-item rows:
    - `id`, `workItemType`, `title`, `state`, `areaPath`, `iterationPath`, `versionId`, `versionTimestamp`, `workItemUrl`

- `GET /azure/queries/:queryId/historical-compare`
  - Query params: `teamProjectId`, `baselineAsOf`, `compareToAsOf` (ISO date-times)
  - Returns compare rows and summary counts according to noise-control rules:
    - statuses: `Added`, `Deleted`, `Changed`, `No changes`
    - changed fields tracked: `Description`, `Title`, `State`, `Steps` (Test Case), `Test Phase`, `Related Link Count` (Test Case)

### Historical Compare Word Report (template-less)

`POST /jsonDocument/create` supports Historical Compare report generation with an empty `templateFile`.
The request should include a `historical-compare-report` content control and the compare payload in `data.compareResult`.

## Settings

| Variables | Purpose |
|---|---|
| `dgContentControlUrl`, `jsonToWordPostUrl`, `downloadManagerUrl` | the services it calls |
| `MINIO_ENDPOINT`, `MINIOSERVER`, `MINIO_ROOT_USER`, `MINIO_ROOT_PASSWORD`, `MINIO_REGION`, `minioPublicEndPoint`, `MINIO_CLIENT_URL` | object storage |
| `MONGODB_URI` | favorites, diagnostics, SharePoint configuration, sessions |
| `CLIENT_ID`, `TENANT_ID`, `CLIENT_SECRET`, `REDIRECT_URI`, `SESSION_SECRET` | SharePoint sign-in (rules in `src/util/authConfig.ts`: HTTPS redirect, secret of 32+ characters) |
| `CORS_ALLOWED_ORIGINS`, `PORT` | web access |
| `DIAGNOSTICS_*`, `LOG_*`, `DOCUMENT_RUN_RETENTION_DAYS`, `JAEGER_ENDPOINT` | logging and diagnostics |
| `UPLOAD_MAX_FILE_SIZE_BYTES`, `API_JSON_BODY_MAX_BYTES`, `MEWP_EXTERNAL_*`, `CC_HISTORICAL_TIMEOUT_MS`, `SHUTDOWN_TIMEOUT_MS` | limits and timeouts |

Keep secrets in the deployment's secret store, never in files in this repository.

## Layout

| Path | Contents |
|---|---|
| `src/controllers/` | generation, data provider, MinIO, database, SharePoint, auth, diagnostics |
| `src/helpers/`, `src/services/` | document orchestration, SharePoint, auth and diagnostics services |
| `src/models/`, `src/util/` | MongoDB models, logging, auth configuration |
| `download-manager/` | Python service that fetches attachments (image `docgen-download-manager`) |
| `s3-initializer/` | prepares the MinIO buckets (image `docgen-initializer`) |
| `mongodb-initializer/` | MongoDB image (`docgen-mongodb`) |

## Develop

Node 22 (the version of the image).

```bash
npm ci
npm run dev        # listens on PORT, 3000 by default
npm test
npm run lint
npm run build
```

`docker-compose.yml` shows the settings of a full local stack.

## Release

Today (GitHub Actions, merge to `main`): `release.yml` tests, bumps the version and pushes `elisradevops/docgen-api-gate`. Each helper image has its own workflow (`dg-download-manager.yml`, `initializer-release.yml`, `mongodb-init-release.yml`).

After the move to Azure DevOps Server, the pipelines there must do the same and push to the JFrog Docker repository with exact version tags.

## Rules

- Keep request handling and integrations here; document logic belongs in content-control, rendering in json-to-word.
- Keep the existing tracing (Jaeger) and run-context logging on new flows.
- Never log tokens, PATs or request bodies that may hold them.
