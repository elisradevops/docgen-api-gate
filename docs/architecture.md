# DocGen Architecture

## Purpose

DocGen is an enterprise document-generation platform integrating Azure DevOps and SharePoint to produce Word and Excel documents from templates.

It is implemented as multiple independent repositories that together form one logical product.

This document describes stable cross-repository architecture and ownership.

Repository-local commands, implementation details, and stack-specific rules belong in each repository's local `CLAUDE.md`.

## Repositories

DocGen currently consists of:

- `docgen-frontend/` — user interface
- `docgen-api-gate/` — API gateway
- `docgen-content-control/` — document-processing and orchestration service
- `docgen-data-provider-package/` — Azure DevOps data-provider package
- `docgen-dg-skins-package/` — document skin/template package
- `docgen-json-to-word/` — Word/Excel rendering service

Each repository is an independent Git/codebase boundary.

Do not assume a change in one repository requires changes in another. Expand scope only when the requested behavior crosses an actual product boundary.

## Primary Document Generation Flow

The primary generation path is:

`Frontend → API Gateway → JsonDocumentGenerator → Content Control → Data Provider / Skins → Json-to-Word → MinIO → Download URL`

Use this flow as a routing aid when locating ownership.

Do not treat it as a substitute for verifying the current source when behavior has changed.

## Cross-Repository Ownership

### Frontend

Owns:

- user interaction
- client-side state
- document-generation requests
- Azure DevOps-facing UI flows
- MinIO / SharePoint-facing frontend integration

Important routing areas include:

- `src/store/DataStore.jsx`
- `src/store/actions/AzureDevopsRestApi.jsx`
- `src/store/data/docManagerApi.jsx`

### API Gateway

Owns transport-facing API orchestration and integrations exposed through the gateway.

Existing integration/controller areas include:

- `MinioController.ts`
- `SharePointController.ts`
- `DatabaseController.ts`

Keep request/response concerns and gateway-specific integration behavior here rather than pushing them into downstream domain processing.

### Content Control

Owns document-processing orchestration, transformations, adapters, and coordination of downstream DocGen packages/services.

Prefer extending an existing specialized adapter when the behavior belongs to an established transformation path.

Important routing areas include:

- `adapterUtils.ts`
- `tablePresentation.ts`
- `AzureDataService.ts`

### Data Provider Package

Owns Azure DevOps data retrieval and data-provider behavior used by DocGen processing.

Its implementation lives primarily under:

`src/modules/`

Changes here can affect multiple document-generation flows, so verify callers before broadening behavior.

### DG Skins Package

Owns document skin/template behavior used by the generation pipeline.

Treat it as a package boundary rather than embedding skin-specific behavior into Content Control or the renderer.

### Json-to-Word

Owns final Word/Excel rendering.

Important routing areas include:

- `WordService.cs`
- `ExcelService.cs`
- dependency registration through `Startup.cs`

Keep rendering concerns in this layer rather than moving document-format implementation upward into TypeScript services.

## Architectural Principles

### Respect Repository Ownership

Place behavior in the repository/layer that owns it.

Do not move logic across repository boundaries merely to make a local implementation easier.

Cross-repository changes should be justified by actual contract or behavior changes.

### Reuse Existing Extension Points

Before creating new cross-cutting behavior, identify whether the owning repository already has:

- an adapter,
- service,
- provider,
- controller,
- theme/token mechanism,
- request/backpressure abstraction,
- rendering service,
- or other established extension point.

Prefer extending the appropriate existing mechanism when ownership matches.

### Contracts Before Duplication

When behavior or data crosses repository boundaries, prefer existing package/contracts over manually duplicating business rules or data representations.

Do not independently reimplement the same business contract in multiple repositories unless the architecture explicitly requires it.

## Stable Cross-Repository Invariants

### Data Provider and Skins Packaging

Content Control consumes `docgen-data-provider` and `docgen-skins` as published npm packages (see [system-overview.md](system-overview.md)).

Do not replace that with `npm link` unless explicitly requested.

### Frontend Runtime Configuration

Environment-specific frontend configuration (the backend address) is injected at runtime through:

`window.APP_CONFIG`

Configuration that belongs to runtime injection should not require a frontend rebuild.

### Frontend State

DocGen frontend uses MobX.

Do not introduce Redux or another state-management layer merely for consistency with unrelated projects.

### Large Dataset Rendering

Existing virtualization mechanisms such as `react-virtuoso` / `react-window` should be preserved for large datasets unless a change explicitly replaces that strategy.

### Distributed Tracing

The API Gateway uses the existing Jaeger-based tracing infrastructure.

When touching traced flows, preserve the established tracing model rather than introducing a parallel mechanism.

### UI Theme and Tokens

Frontend UI work should reuse the existing project theme/design-token system.

Important routing anchor:

`src/theme/tokens.js`

Avoid hardcoding visual values that belong in shared theme/tokens.

### Azure DevOps Backpressure

Use the existing `requestQueue.js` mechanism for Azure DevOps API backpressure where applicable rather than introducing independent throttling behavior.

## Validation Strategy

Validation belongs to the affected repository.

Use the repository's current scripts/configuration as the source of truth for:

- build commands
- tests
- linting
- coverage
- runtime/deployment behavior

For cross-repository changes, validate each affected repository independently at the narrowest level that proves the requested behavior.

Do not rely on historical test counts or coverage values documented elsewhere.

## Source of Truth

This document is a routing and architectural guide.

When it conflicts with:

- current source code,
- package manifests,
- repository-local `CLAUDE.md`,
- deployment configuration,
- runtime configuration,

the current repository source/configuration is authoritative.

Do not duplicate volatile details such as ports, test counts, file sizes, dependency versions, or environment-specific values here.
