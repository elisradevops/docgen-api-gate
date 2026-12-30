# DocGen system overview

DocGen produces engineering documents (SRS, STD, STP, STR, SVD, traceability, test and release documents) from Azure DevOps and SharePoint data, using Word and Excel templates.

## Repositories

| Repository | Stack | Role | Ships as |
|---|---|---|---|
| `docgen-frontend` | React, Vite, MobX, nginx | UI and Azure DevOps extension | images `docgen-frontend`, `docgen-vsix-builder` |
| `docgen-api-gate` | Express, TypeScript | the HTTP gateway: orchestration, files, SharePoint, favorites, diagnostics | image `docgen-api-gate` and three helper images |
| `docgen-content-control` | Express, TypeScript | fetches data and builds the content of each document section | image `docgen-content-control` |
| `docgen-data-provider-package` | TypeScript library | Azure DevOps API access | npm `@elisra-devops/docgen-data-provider` |
| `docgen-dg-skins-package` | TypeScript library | data to Word-shaped JSON | npm `@elisra-devops/docgen-skins` |
| `docgen-json-to-word` | ASP.NET Core 6, OpenXML | renders Word and Excel files | image `docgen-json-to-word` |

## How the parts connect

```mermaid
flowchart LR
  U[Browser or ADO extension] --> FE[docgen-frontend]
  FE --> GW[docgen-api-gate]
  GW --> CC[docgen-content-control]
  GW --> JW[docgen-json-to-word]
  CC -- library --> DP[data-provider]
  CC -- library --> SK[dg-skins]
  DP --> ADO[(Azure DevOps)]
  CC --> S3[(MinIO)]
  JW --> S3
  GW --> S3
  GW --> DB[(MongoDB)]
  GW --> SP[SharePoint]
  CC --> DL[download-manager]
```

## Generating a document

```mermaid
sequenceDiagram
  participant UI as Frontend
  participant GW as API gateway
  participant CC as Content control
  participant JW as JSON-to-Word
  participant S3 as MinIO
  UI->>GW: POST /jsonDocument/create
  GW->>CC: generate-doc-template
  loop each content control
    GW->>CC: generate-content-control
    CC->>S3: store the section JSON and attachments
  end
  GW->>JW: create (word or excel)
  JW->>S3: read the inputs, store the file
  GW-->>UI: document URL
```

## Contracts that cross repositories

A change to any of these touches more than one repository:

| Contract | Producer → consumer |
|---|---|
| request body of `/jsonDocument/create` (content control types and options) | frontend → api-gate → content-control |
| data shapes returned from Azure DevOps | data-provider → content-control |
| skin JSON (paragraph, table, file blocks) | dg-skins → json-to-word |
| saved favorites and query keys (including legacy names) | frontend ↔ api-gate ↔ data-provider |

## Release order

1. `data-provider` and `dg-skins` (libraries).
2. `content-control`, after raising their versions in its `package.json`.
3. `json-to-word`, `api-gate` and its helper images, `frontend` and the VSIX builder.

## Running it locally

Each service runs natively; Docker is not required for the Node and .NET services. MinIO and MongoDB must be reachable.

| Service | Port in the default setup | Command |
|---|---|---|
| frontend | 5173 (dev server) | `npm run dev` |
| api-gate | 30001 → 3000 | `npm run dev` |
| content-control | 3002 → 3000 | `npm run dev` |
| json-to-word | 5001 → 5000 | `dotnet run --project src/JsonToWord.csproj` |
| download-manager | 8000 | `python app.py` |
| MinIO, MongoDB | 9000, 27017 | native install or a server |

The gateway finds the others through `dgContentControlUrl`, `jsonToWordPostUrl`, `downloadManagerUrl` and the `MINIO*` settings.

## Release and deployment

Today each repository releases from GitHub Actions on merge to `main`: tests, a version bump from the commit messages, then images to Docker Hub (`elisradevops/...`) and libraries to npm.

After the move to Azure DevOps Server, those workflows don't run. Pipelines there must keep the same version rules, push images and npm packages to JFrog, and use exact image tags in deployments. Dependencies and base images must also come through JFrog.

### npm libraries and JFrog

The two libraries are published, not deployed. Only images are deployed.

```mermaid
flowchart LR
  DP[data-provider] -- npm publish --> NPM[(JFrog npm)]
  SK[dg-skins] -- npm publish --> NPM
  NPM -- npm ci in the image build --> CC[content-control image]
  CC -- docker push --> DR[(JFrog Docker)] --> RUN[Deployment]
```

Publish to the npm local repository and install from the virtual one. Every image build that installs npm packages needs the registry settings, passed as a build secret. The steps are in the READMEs of the two libraries and of `docgen-content-control`.

## Logging

All services stamp records with the run id, project, document type and step. `warn` and `error` are kept; `info` and `debug` only for a run started with the diagnostics button. Log an expected outcome at `info` or `debug`, report one failure once, name things by name rather than GUID, and never log credentials or request bodies that may hold them.
