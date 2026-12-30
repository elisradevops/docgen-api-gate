# DocGen logging conventions

Written for: engineers adding or changing log statements in any DocGen service or package.

The Monitoring dashboard is only as useful as the records behind it. These rules keep a generation traceable from the UI down to the call that failed.

## Levels

| Level | Meaning | Persisted in normal mode? | Creates an Issue? |
|---|---|---|---|
| `error` | The operation failed and someone should look. | Yes | Yes (one per message signature) |
| `warn` | It continued, but degraded or misconfigured, and a person can act on it. Once per cause. | Yes | No |
| `info` | A normal milestone. | Only for a run with verbose capture | No |
| `debug` | Mechanics. | Only for a run with verbose capture | No |

**Expected outcomes are not warnings.** A repository with no `.gitmodules`, a saved query that references a deleted work item, a feature that simply is not configured for a pipeline: these are `debug` or `info`. Reserve `warn` for a real misconfiguration (for example, only some of the three services-JSON release variables are set).

**One failure, one error.** The code that first sees the failure records it at `error` (for Azure DevOps calls, `TFSServices` does this). Callers that relay the same failure log at `warn`: use `logCaughtError` (data-provider) or `logRelayedError` (content-control).

## What a record must say

- **Name things.** Project name, saved query path, release and pipeline name, content control title. **Never a project GUID** where a name is known: the record's own `project` field already carries the name. A raw Azure DevOps URL in the Request line is the exception (it identifies the exact call).
- **Say what happens next** for a warning ("service-level changes are omitted for it"), and **say what is missing** ("missing variable(s) servicesJsonVersionType"), not a generic list of what is required.
- **Never log credentials**, fingerprints or lengths of them, or bodies that may hold them. Pass an error's message and stack (`describeError`), not the whole `AxiosError`.

## Attribution (automatic)

Every record emitted while serving a generation request is stamped, from the ambient run context, with:

| Field | Source |
|---|---|
| `runId` | api-gate (`req-<uuid>` for requests that are not a generation, `ses-<uuid>` for a UI working session) |
| `project`, `docType` | the request body (generation) or the `x-docgen-project` / `x-docgen-doc-type` headers (pickers) |
| `step` | `validate-template`, `generate-doc-template`, `generate-content-controls`, `generate-content-control`, `render-document` |
| `contentControlType`, `contentControlTitle` | content-control, from the request for a content control |

You do not pass these by hand, with one exception: code that fans out concurrently inside one request (api-gate's per-content-control calls) cannot use the shared store and passes `step`, `contentControlType` and `contentControlTitle` in the log call's **single** metadata object (winston merges only the first one).

## Capture modes

`normal` persists `warn` and `error`. A run started with the diagnostics button (`x-docgen-capture-mode: verbose`, honoured only after the request's Azure DevOps credentials validate) also persists `info` and `debug` from every service, json-to-word included. Console output is unaffected by the mode.
