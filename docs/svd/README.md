# SVD (Software Version Description) Generation

Generates SVD documents by calling the DocGen API, comparing changes between
two pipeline builds or two releases.

> The script and job template are next to this file. The examples expect them in a `pipeline-templates` repository, as `scripts/Invoke-SvdGeneration.ps1` and `release-notes/svd-job.yaml`. Replace every `<PLACEHOLDER>` value.

## Files

| File | Purpose |
|------|---------|
| `scripts/Invoke-SvdGeneration.ps1` | Core logic - all SVD generation happens here |
| `release-notes/svd-job.yaml` | YAML job template - thin wrapper for YAML pipelines |

## Architecture

    Invoke-SvdGeneration.ps1    <-- single source of truth
             ^                ^
             |                |
        svd-job.yaml      Direct .ps1 call
        (thin YAML)      (PowerShell task)
             |                |
             v                v
        YAML Pipelines   Classic Releases

---

## Pipeline Range (Build SVD)

Use this when you want to compare changes **between two builds** of the same
pipeline. This is typically added as a job in your YAML build pipeline.

### How it works

1. The template/script looks at your pipeline definition
2. Finds the two builds to compare (auto-discover or explicit)
3. Calls DocGen API to generate the SVD document
4. Saves the document, uploads to JFrog, optionally sends email

### Range resolution

| Scenario | fromBuildId | toBuildId | What happens |
|----------|-------------|-----------|--------------|
| Auto-discover | empty | empty | Backend pages succeeded same-branch builds; if none found, walks merge-base on default branch and picks latest succeeded ancestor build; first run still produces a baseline SVD |
| Explicit from, current to | '95053' | '$(Build.BuildId)' | Compares build 95053 to the current running build |
| Both explicit | '95053' | '100124' | Compares build 95053 to build 100124 |

**Discovery order:** same-branch succeeded builds → ancestry walk on default branch (merge-base) → first-run baseline.

**First-run baseline:** if no previous successful build exists and `fromBuildId` is
omitted, the backend generates a baseline SVD from the current build's linked work
items. No extra configuration is required — baseline mode is enabled by default.

**Discovery failures:** if the Builds API call fails or returns an unexpected
response, the job fails with a clear `SvdRangeResolutionError` message. It will
not silently produce an empty document.

### Setup

Your YAML pipeline needs:

1. A repository resource pointing to the templates repo
2. Pipeline resources for the builds you want to track changes across
3. The template call

### Example - Auto-discover

    trigger: none

    resources:
      repositories:
        - repository: DevOpsTemplates
          type: git
          name: <PROJECT>/pipeline-templates
          ref: main
      pipelines:
        - pipeline: myBuild
          project: <PROJECT>
          source: My-Build-Pipeline
          branch: main

    jobs:
      - job: Build
        steps:
          - script: echo "Build steps here"

      - template: release-notes/svd-job.yaml@DevOpsTemplates
        parameters:
          orgUrl: 'http://<TFS_SERVER_HOST>/tfs/<COLLECTION_NAME>'
          sendEmail: 'true'
          mailTo: '<RECIPIENT_EMAIL>'

This will auto-discover the last 2 completed builds of this pipeline and
generate an SVD comparing them.

### Example - Explicit "from" compared to current build

    trigger: none

    resources:
      repositories:
        - repository: DevOpsTemplates
          type: git
          name: <PROJECT>/pipeline-templates
          ref: main
      pipelines:
        - pipeline: myBuild
          project: <PROJECT>
          source: My-Build-Pipeline
          branch: main

    jobs:
      - job: placeholder
        steps:
          - script: echo "Resources defined successfully."

      - template: release-notes/svd-job.yaml@DevOpsTemplates
        parameters:
          orgUrl: 'http://<TFS_SERVER_HOST>/tfs/<COLLECTION_NAME>'
          fromBuildId: '95053'
          toBuildId: '$(Build.BuildId)'
          sendEmail: 'true'
          mailTo: '<RECIPIENT_EMAIL>'

### Example - Pipeline with all options

    - template: release-notes/svd-job.yaml@DevOpsTemplates
      parameters:
        orgUrl: 'http://<TFS_SERVER_HOST>/tfs/<COLLECTION_NAME>'
        fromBuildId: '95053'
        toBuildId: '$(Build.BuildId)'
        includePullRequests: 'true'
        includePullRequestWorkItems: 'true'
        includeChangeDescription: 'true'
        includeCommittedBy: 'true'
        includeUnlinkedCommits: 'true'
        replaceTaskWithParent: 'true'
        systemOverviewQueryUrl: 'http://<TFS_SERVER_HOST>/tfs/<COLLECTION_NAME>/<PROJECT>/<TEAM>/_apis/wit/wiql/<QUERY_GUID>'
        knownBugsQueryUrl: 'http://<TFS_SERVER_HOST>/tfs/<COLLECTION_NAME>/<PROJECT>/<TEAM>/_apis/wit/wiql/<QUERY_GUID>'
        linkedWiEnabled: 'true'
        linkedWiTypes: 'both'
        linkedWiRelationship: 'coversOnly'
        workItemFilterEnabled: 'true'
        workItemFilterTypes: 'Bug,User Story'
        workItemFilterStates: 'Active,Resolved'
        sendEmail: 'true'
        mailTo: '<RECIPIENT_EMAIL>'
        mailCC: '<CC_EMAIL>'

### How to find a Build ID

1. Go to Pipelines -> Runs
2. Click on the build you want
3. The ID is in the URL: _build/results?buildId=95053 means ID is 95053
4. Or look at the build summary page, it shows the build ID

---

## Release Range (Release SVD)

Use this when you want to compare changes **between two releases** of the same
release definition. This is typically added as a final stage in your Classic
Release pipeline.

### How it works

1. The script detects it is running inside a Classic Release (from environment variables)
2. Auto-detects the release definition ID and name
3. Finds the two releases to compare (auto-discover or explicit)
4. Calls DocGen API to generate the SVD document
5. Saves the document, optionally uploads to JFrog, optionally sends email

### Range resolution

`from` and `to` are resolved independently — either can be auto-discovered while
the other is explicit.

| Scenario | FromReleaseId | ToReleaseId | What happens |
|----------|---------------|-------------|--------------|
| Both auto-discover | empty | empty | Backend finds latest successful release (`to`), then previous release from full paged history (`from`) |
| Explicit from, auto to | '5' | empty | Compares release 5 against the latest discovered release |
| Auto from, explicit to | empty | '10' | Backend finds the release preceding release 10 |
| Both explicit | '5' | '10' | Compares release 5 to release 10 directly |

**`releaseDefinitionId` is required for auto-discovery.** The backend needs it to
page release history. Omitting it when `from` or `to` is empty will fail the job.

**First-run baseline:** if no previous successful release exists and `FromReleaseId`
is omitted, the backend generates a baseline SVD from the current release's linked
work items.

**Release components section:** the artifact components table is generated on a
best-effort basis. If the components lookup fails, the section is skipped and a
warning is logged — the job does not fail.

**Discovery failures:** if the release history API call fails or a requested
release cannot be loaded, the job fails with a clear `SvdRangeResolutionError`
message. It will not silently produce an empty document.

### Setup (step by step)

#### Step 1: Add the Git artifact

In your Classic Release definition:

1. Click the Pipeline tab
2. In the Artifacts section, click + Add
3. Fill in:

        Source type:          Azure Repos Git
        Project:              <PROJECT>
        Source (repository):  pipeline-templates
        Default branch:       main
        Source alias:         _pipeline-templates

4. Click Add

Your artifacts now look like:

    Artifacts
    +-- _MyBuildArtifact        (your existing build artifact)
    +-- _pipeline-templates     (just added)

#### Step 2: Add the SVD stage

1. Click the Pipeline tab
2. Click + Add next to your last stage
3. Choose Empty job
4. Name it: Generate SVD

Your stages now look like:

    Stage 1: Deploy QA
    Stage 2: Deploy Prod
    Stage 3: Generate SVD    <-- new

#### Step 3: Configure the Agent Job

1. Click on Stage 3: Generate SVD
2. Click on Agent job
3. Set Agent pool to: windows
4. Expand Additional options
5. Check "Allow scripts to access the OAuth token"

    This is critical - without it the token will be empty and the
    script will fail with "Token is required".

#### Step 4: Add the PowerShell task

1. Inside the Agent job, click + to add a task
2. Search for PowerShell
3. Add the PowerShell task
4. Set Type to: Inline
5. Paste one of the examples below in the Script box

### Example - Auto-discover releases with email

    & "$(System.DefaultWorkingDirectory)/_pipeline-templates/scripts/Invoke-SvdGeneration.ps1" `
        -Token         $env:SYSTEM_ACCESSTOKEN `
        -OrgUrl        'http://<TFS_SERVER_HOST>/tfs/<COLLECTION_NAME>' `
        -UploadToJfrog 'true' `
        -SendEmail     'true' `
        -MailTo        '<RECIPIENT_EMAIL>'

This will:
- Auto-detect range type as "release"
- Auto-detect the release definition ID and name
- Auto-discover the latest and previous successful releases and compare them
- Upload the document to JFrog
- Send the document via email

### Example - Explicit "from" to current release

    & "$(System.DefaultWorkingDirectory)/_pipeline-templates/scripts/Invoke-SvdGeneration.ps1" `
        -Token         $env:SYSTEM_ACCESSTOKEN `
        -OrgUrl        'http://<TFS_SERVER_HOST>/tfs/<COLLECTION_NAME>' `
        -FromReleaseId '5' `
        -ToReleaseId   "$(Release.ReleaseId)" `
        -UploadToJfrog 'true' `
        -SendEmail     'true' `
        -MailTo        '<RECIPIENT_EMAIL>'

This will compare release #5 to the current running release.

### Example - Both releases explicit

    & "$(System.DefaultWorkingDirectory)/_pipeline-templates/scripts/Invoke-SvdGeneration.ps1" `
        -Token         $env:SYSTEM_ACCESSTOKEN `
        -OrgUrl        'http://<TFS_SERVER_HOST>/tfs/<COLLECTION_NAME>' `
        -FromReleaseId '5' `
        -ToReleaseId   '10' `
        -UploadToJfrog 'true' `
        -SendEmail     'true' `
        -MailTo        '<RECIPIENT_EMAIL>'

This will compare release #5 to release #10 regardless of the current release.

### Example - All options

    & "$(System.DefaultWorkingDirectory)/_pipeline-templates/scripts/Invoke-SvdGeneration.ps1" `
        -Token                       $env:SYSTEM_ACCESSTOKEN `
        -OrgUrl                      'http://<TFS_SERVER_HOST>/tfs/<COLLECTION_NAME>' `
        -FromReleaseId               '5' `
        -ToReleaseId                 "$(Release.ReleaseId)" `
        -IncludePullRequests         'true' `
        -IncludePullRequestWorkItems 'true' `
        -IncludeChangeDescription    'true' `
        -IncludeCommittedBy          'true' `
        -IncludeUnlinkedCommits      'true' `
        -ReplaceTaskWithParent       'true' `
        -SystemOverviewQueryUrl      'http://<TFS_SERVER_HOST>/tfs/<COLLECTION_NAME>/<PROJECT>/<TEAM>/_apis/wit/wiql/<QUERY_GUID>' `
        -KnownBugsQueryUrl           'http://<TFS_SERVER_HOST>/tfs/<COLLECTION_NAME>/<PROJECT>/<TEAM>/_apis/wit/wiql/<QUERY_GUID>' `
        -LinkedWiEnabled             'true' `
        -LinkedWiTypes               'both' `
        -LinkedWiRelationship        'coversOnly' `
        -WorkItemFilterEnabled       'true' `
        -WorkItemFilterTypes         'Bug,User Story' `
        -WorkItemFilterStates        'Active,Resolved' `
        -UploadToJfrog               'true' `
        -SendEmail                   'true' `
        -MailFrom                    '<SENDER_EMAIL>' `
        -MailTo                      '<RECIPIENT_EMAIL>' `
        -MailCC                      '<CC_EMAIL>'

### How to find a Release ID

1. Go to Pipelines -> Releases
2. Click on the release you want as "from"
3. The ID is in the URL: _release?releaseId=5 means ID is 5
4. Or look at the release name, it usually shows as Release-5

### Visual summary

    MyProduct (any project)
    +-- Release Definition: MyProduct-Release
        |
        +-- Artifacts
        |   +-- _MyBuild              (build artifact)
        |   +-- _pipeline-templates   (Git: <PROJECT>/pipeline-templates)
        |
        +-- Stage 1: Deploy QA
        +-- Stage 2: Deploy Prod
        +-- Stage 3: Generate SVD
            +-- Agent Job (pool: windows)
                +-- [x] Allow scripts to access OAuth token
                +-- PowerShell (Inline)
                    & "$(System.DefaultWorkingDirectory)/..." `
                        -Token $env:SYSTEM_ACCESSTOKEN `
                        -UploadToJfrog 'true' `
                        -SendEmail 'true' `
                        -MailTo '<RECIPIENT_EMAIL>'

---

## Release SVD from a YAML Pipeline

You can also generate a release SVD from a YAML pipeline by passing the
release parameters explicitly:

    - template: release-notes/svd-job.yaml@DevOpsTemplates
      parameters:
        orgUrl: 'http://<TFS_SERVER_HOST>/tfs/<COLLECTION_NAME>'
        rangeType: 'release'
        releaseDefinitionId: '42'
        releaseDefinitionName: 'My-Release'
        fromReleaseId: '5'
        toReleaseId: '10'
        sendEmail: 'true'
        mailTo: '<RECIPIENT_EMAIL>'

---

## Parameter Reference

### Range Parameters

| Parameter | Default | Description |
|-----------|---------|-------------|
| rangeType | auto-detected | pipeline or release |
| fromBuildId | auto-discovered | Starting build ID (pipeline range) |
| toBuildId | auto-discovered | Ending build ID (pipeline range) |
| releaseDefinitionId | from env var | Release definition ID — required for release auto-discovery |
| releaseDefinitionName | from env var | Release definition name (release range) |
| fromReleaseId | auto-discovered | Starting release ID (release range) |
| toReleaseId | auto-discovered | Ending release ID (release range) |

### Content Options

| Parameter | Default | Description |
|-----------|---------|-------------|
| includePullRequests | false | Include pull request info |
| includePullRequestWorkItems | false | Include work items from PRs |
| includeChangeDescription | false | Include the full commit message body |
| includeCommittedBy | false | Show who committed changes |
| includeUnlinkedCommits | false | Include commits not linked to work items |
| replaceTaskWithParent | false | Show parent work item instead of task |
| compareMode | consecutive | `consecutive` or `allPairs` (every release vs. every other in the range) |

### Document Sections

| Parameter | Default | Description |
|-----------|---------|-------------|
| systemOverviewQueryUrl | empty | WIQL query URL for system overview |
| knownBugsQueryUrl | empty | WIQL query URL for known bugs |
| attachmentWikiUrl | empty | Wiki page URL for attachments |

### Work Item Options

| Parameter | Default | Description |
|-----------|---------|-------------|
| linkedWiEnabled | false | Include linked work items |
| linkedWiTypes | both | both, direct, or indirect |
| linkedWiRelationship | both | both, coversOnly, or coveredBy |
| workItemFilterEnabled | false | Filter work items by type/state |
| workItemFilterTypes | empty | Comma-separated: Bug,User Story (do not wrap the value in quotes) |
| workItemFilterStates | empty | Comma-separated: Active,Resolved |

### Email

| Parameter | Default | Description |
|-----------|---------|-------------|
| sendEmail | false | Enable email notification |
| mailFrom | `<SENDER_EMAIL>` | Sender address |
| mailTo | empty | Comma-separated recipients |
| mailCC | empty | Comma-separated CC recipients |
| mailSubject | auto-generated | Custom email subject |
| smtpServer | `<SMTP_SERVER_HOST>` | SMTP server |
| smtpPort | 25 | SMTP port |

### JFrog

For YAML pipelines, JFrog upload is handled by svd-job.yaml using JFrog ADO
tasks (publishJfrog parameter). For Classic Releases, use the direct upload:

| Parameter | Default | Description |
|-----------|---------|-------------|
| publishJfrog | true | Upload document to JFrog (YAML only) |
| JfrogBuildInfo | true | Collect JFrog Build Info (YAML only) |
| uploadToJfrog | false | Upload document to JFrog (Classic Release / PS1) |
| jfrogUrl | `http://<ARTIFACTORY_HOST>/artifactory` | JFrog base URL |
| jfrogRepo | `<ARTIFACTORY_GENERIC_REPO>` | Target repository |
| jfrogPath | auto-generated | Custom upload path |

---

## Auto-Detection

The script auto-detects context from environment variables. You do not need
to pass these values unless you want to override them.

| What | Pipeline env var | Release env var |
|------|-----------------|-----------------|
| Range type | BUILD_BUILDID exists = pipeline | RELEASE_DEFINITIONID exists = release |
| Project | SYSTEM_TEAMPROJECT | SYSTEM_TEAMPROJECT |
| TFS URL | SYSTEM_TEAMFOUNDATIONCOLLECTIONURI | SYSTEM_TEAMFOUNDATIONCOLLECTIONURI |
| Pipeline ID | SYSTEM_DEFINITIONID | N/A |
| Pipeline name | BUILD_DEFINITIONNAME | N/A |
| Release def ID | N/A | RELEASE_DEFINITIONID |
| Release def name | N/A | RELEASE_DEFINITIONNAME |
| Output folder | BUILD_ARTIFACTSTAGINGDIRECTORY | SYSTEM_DEFAULTWORKINGDIRECTORY |
| Created by | BUILD_QUEUEDBY | RELEASE_REQUESTEDFOR |

---

## Important Notes

- All boolean parameters must be passed as strings: 'true' or 'false'
- Do not use # comments between backtick-continued lines in PowerShell
- For Classic Release, always check "Allow scripts to access the OAuth token"
- `releaseDefinitionId` is required for release auto-discovery (when `from` or `to` is empty)
- When using auto-discover for pipelines, at least 1 completed build must exist (first run generates a baseline automatically)
- Auto-discovery failures throw a clear `SvdRangeResolutionError` and fail the job — they do not produce empty documents

---

## Troubleshooting

| Problem | Solution |
|---------|----------|
| Token is required | Check "Allow scripts to access OAuth token" in agent job |
| SvdRangeResolutionError: missing release definition id | Pass `-ReleaseDefinitionId` — required for release auto-discovery |
| SvdRangeResolutionError: Pipeline auto-discovery failed | Check the Builds API is accessible; pass explicit `-FromBuildId` to bypass |
| SvdRangeResolutionError: Release auto-discovery failed | Check the Releases API is accessible; pass explicit `-FromReleaseId`/`-ToReleaseId` to bypass |
| SvdRangeResolutionError: Could not load target release | The specified release ID does not exist or is not accessible |
| No previous completed run found | First run generates a baseline SVD automatically — no action needed |
| Boolean conversion errors | Pass booleans as strings: 'true' not true |
| -SendEmail not recognized | Remove comments or blank lines between backtick lines |
| Script not found | Verify the artifact alias matches _pipeline-templates |

---

## Working with Other Environments

When setting up SVD generation in a different TFS environment, the following
URLs need to be updated.

### URLs to change

| Parameter | What it is | Example |
|-----------|-----------|---------|
| orgUrl | Your TFS collection URL | http://<TFS_SERVER_HOST>/tfs/<COLLECTION_NAME> |
| apiUrl | DocGen service endpoint | http://<DOCGEN_HOST>:<PORT>/jsonDocument/create |
| templateFile | SVD Word template location | http://<TEMPLATE_SERVICE_HOST>/templates/shared/SVD/Software Version Description.dotx |
| systemOverviewQueryUrl | WIQL query for system overview section | http://<TFS_SERVER_HOST>/tfs/<COLLECTION_NAME>/<PROJECT>/<TEAM>/_apis/wit/wiql/<QUERY_GUID> |
| knownBugsQueryUrl | WIQL query for known bugs section | http://<TFS_SERVER_HOST>/tfs/<COLLECTION_NAME>/<PROJECT>/<TEAM>/_apis/wit/wiql/<QUERY_GUID> |
| smtpServer | Your environment SMTP relay | <SMTP_SERVER_HOST> |

### URLs inside the script (Invoke-SvdGeneration.ps1)

These are default parameter values inside the script. Override them via parameters
or update the defaults to match your environment.

| Default | What it is | When to change |
|---------|-----------|----------------|
| `http://<DOCGEN_HOST>:<PORT>/jsonDocument/create` | DocGen API | Different DocGen host |
| `http://<ARTIFACTORY_HOST>/artifactory` | JFrog URL | Different Artifactory server |
| `<ARTIFACTORY_GENERIC_REPO>` | JFrog repository name | Different target repository |
| `<SMTP_SERVER_HOST>` | SMTP server | Different mail relay |
| `<SENDER_EMAIL>` | Email sender address | Different sender address |

### YAML Pipeline example for a different environment

    trigger: none

    resources:
      repositories:
        - repository: DevOpsTemplates
          type: git
          name: <PROJECT>/pipeline-templates
          ref: main
      pipelines:
        - pipeline: myBuild
          project: <PROJECT>
          source: My-Build-Pipeline
          branch: main

    jobs:
      - job: Build
        steps:
          - script: echo "Build steps here"

      - template: release-notes/svd-job.yaml@DevOpsTemplates
        parameters:
          orgUrl: 'http://<TFS_SERVER_HOST>/tfs/<COLLECTION_NAME>'
          apiUrl: 'http://<DOCGEN_HOST>:<PORT>/jsonDocument/create'
          templateFile: 'http://<TEMPLATE_SERVICE_HOST>/templates/shared/SVD/Software Version Description.dotx'
          smtpServer: '<SMTP_SERVER_HOST>'
          sendEmail: 'true'
          mailTo: '<RECIPIENT_EMAIL>'

### Classic Release example for a different environment

    & "$(System.DefaultWorkingDirectory)/_pipeline-templates/scripts/Invoke-SvdGeneration.ps1" `
        -Token      $env:SYSTEM_ACCESSTOKEN `
        -OrgUrl     'http://<TFS_SERVER_HOST>/tfs/<COLLECTION_NAME>' `
        -ApiUrl     'http://<DOCGEN_HOST>:<PORT>/jsonDocument/create' `
        -SmtpServer '<SMTP_SERVER_HOST>' `
        -UploadToJfrog 'true' `
        -JfrogUrl   'http://<ARTIFACTORY_HOST>/artifactory' `
        -JfrogRepo  '<ARTIFACTORY_GENERIC_REPO>' `
        -SendEmail  'true' `
        -MailFrom   '<SENDER_EMAIL>' `
        -MailTo     '<RECIPIENT_EMAIL>'

### How to find your WIQL query URL

1. Go to your TFS project
2. Navigate to Boards -> Queries
3. Create or find the query you want to use
4. Click on the query to open it
5. The URL in your browser looks like:

        http://<TFS_SERVER_HOST>/tfs/<COLLECTION_NAME>/<PROJECT>/<TEAM>/_queries/query/<QUERY_GUID>

6. Convert it to the WIQL API format:

        http://<TFS_SERVER_HOST>/tfs/<COLLECTION_NAME>/<PROJECT>/<TEAM>/_apis/wit/wiql/<QUERY_GUID>

7. Use this URL for systemOverviewQueryUrl or knownBugsQueryUrl
