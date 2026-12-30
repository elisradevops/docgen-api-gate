[CmdletBinding()]
param(
    # ── DocGen core ────────────────────────────────────────────────
    [string]$OrgUrl       = $env:SYSTEM_TEAMFOUNDATIONCOLLECTIONURI,
    [string]$ApiUrl       = 'http://<DOCGEN_HOST>:<PORT>/jsonDocument/create',
    [string]$TemplateFile = 'http://<TEMPLATE_SERVICE_HOST>/templates/shared/SVD/Software Version Description.dotx',
    [string]$TemplateFileName = '',
    [string]$Token        = $env:SYSTEM_ACCESSTOKEN,
    # ── Range type ─────────────────────────────────────────────────
    [string]$RangeType = '',
    # ── Pipeline-range parameters ──────────────────────────────────
    [string]$PipelineId   = '',
    [string]$PipelineName = '',
    [string]$FromBuildId  = '',
    [string]$ToBuildId    = '',
    # ── Release-range parameters ───────────────────────────────────
    [string]$ReleaseDefinitionId   = '',
    [string]$ReleaseDefinitionName = '',
    [string]$FromReleaseId         = '',
    [string]$ToReleaseId           = '',
    # ── Content-control options ────────────────────────────────────
    [string]$IncludePullRequests         = 'false',
    [string]$IncludePullRequestWorkItems = 'false',
    [string]$IncludeChangeDescription    = 'false',
    [string]$IncludeCommittedBy          = 'false',
    [string]$IncludeUnlinkedCommits      = 'false',
    [string]$ReplaceTaskWithParent       = 'false',
    [string]$CompareMode                 = 'consecutive',
    [string]$RequestedByBuild            = 'true',
    # Comma-separated repo/artifact names to exclude from the SVD (e.g. infrastructure repos
    # such as pipeline-templates). Empty = backend default exclusion list applies.
    [string]$ExcludedRepoNames           = '',
    # ── Document sections ──────────────────────────────────────────
    [string]$SystemOverviewQueryUrl = '',
    [string]$KnownBugsQueryUrl      = '',
    [string]$AttachmentWikiUrl      = '',
    # ── Work item options ──────────────────────────────────────────
    [string]$LinkedWiEnabled       = 'false',
    [string]$LinkedWiTypes         = 'both',
    [string]$LinkedWiRelationship  = 'both',
    [string]$WorkItemFilterEnabled = 'false',
    [string]$WorkItemFilterTypes   = '',
    [string]$WorkItemFilterStates  = '',
    # ── Output ─────────────────────────────────────────────────────
    [string]$OutputFolder = '',
    [string]$UploadBucket = '',
    # ── JFrog ──────────────────────────────────────────────────────
    [string]$UploadToJfrog = 'false',
    [string]$JfrogUrl      = 'http://<ARTIFACTORY_HOST>/artifactory',
    [string]$JfrogRepo     = '<ARTIFACTORY_GENERIC_REPO>',
    [string]$JfrogPath     = '',
    [string]$JfrogApiKey   = $env:JFROG_API_KEY,
    # ── Email ──────────────────────────────────────────────────────
    [string]$SendEmail   = 'false',
    [string]$MailFrom    = '<SENDER_EMAIL>',
    [string]$MailTo      = '',
    [string]$MailCC      = '',
    [string]$MailSubject = '',
    [string]$SmtpServer  = '<SMTP_SERVER_HOST>',
    [string]$SmtpPort    = '25'
)

$ErrorActionPreference = 'Stop'

# ================================================================
# HELPERS
# ================================================================
function Parse-Bool([string]$value) {
    if ([string]::IsNullOrWhiteSpace($value)) { return $false }
    $value = $value.Trim().ToLower()
    return ($value -eq 'true' -or $value -eq '1' -or $value -eq 'yes')
}

# Splits a comma-separated value; tolerates stray quotes around items (e.g. a pipeline variable stored as 'A,B C')
function Split-CsvList([string]$value) {
    return @(($value -split ',') | ForEach-Object { $_.Trim().Trim("'", '"').Trim() } | Where-Object { $_ })
}

function Write-Section([string]$title) {
    Write-Host ''
    Write-Host '================================================================'
    Write-Host $title
    Write-Host '================================================================'
}

function Write-Field([string]$label, [string]$value) {
    Write-Host "  ${label}: $value"
}

# ================================================================
# PARSE BOOLEANS
# ================================================================
$bIncludePullRequests         = Parse-Bool $IncludePullRequests
$bIncludePullRequestWorkItems = Parse-Bool $IncludePullRequestWorkItems
$bIncludeChangeDescription    = Parse-Bool $IncludeChangeDescription
$bIncludeCommittedBy          = Parse-Bool $IncludeCommittedBy
$bIncludeUnlinkedCommits      = Parse-Bool $IncludeUnlinkedCommits
$bReplaceTaskWithParent       = Parse-Bool $ReplaceTaskWithParent
$bRequestedByBuild            = Parse-Bool $RequestedByBuild
$bLinkedWiEnabled             = Parse-Bool $LinkedWiEnabled
$bWorkItemFilterEnabled       = Parse-Bool $WorkItemFilterEnabled
$bUploadToJfrog               = Parse-Bool $UploadToJfrog
$bSendEmail                   = Parse-Bool $SendEmail
$nSmtpPort                    = [int]$SmtpPort

# ================================================================
# AUTO-DETECT CONTEXT
# ================================================================
$teamProject = $env:SYSTEM_TEAMPROJECT
$isRelease   = [bool]$env:RELEASE_DEFINITIONID
$isPipeline  = [bool]$env:BUILD_BUILDID

if (-not $OrgUrl)      { throw 'OrgUrl is required. Set SYSTEM_TEAMFOUNDATIONCOLLECTIONURI or pass -OrgUrl.' }
if (-not $Token)       { throw 'Token is required. Ensure OAuth token access is enabled or pass -Token.' }
if (-not $teamProject) { throw 'SYSTEM_TEAMPROJECT is not set.' }
if (-not $OrgUrl.EndsWith('/')) { $OrgUrl += '/' }

if (-not $RangeType) {
    if ($isRelease) {
        $RangeType = 'release'
    } elseif ($isPipeline) {
        $RangeType = 'pipeline'
    } else {
        throw 'Cannot auto-detect RangeType. Pass -RangeType pipeline or -RangeType release.'
    }
}

if ($RangeType -eq 'release') {
    if (-not $ReleaseDefinitionId)   { $ReleaseDefinitionId   = $env:RELEASE_DEFINITIONID }
    if (-not $ReleaseDefinitionName) { $ReleaseDefinitionName = $env:RELEASE_DEFINITIONNAME }
}

if (-not $OutputFolder) {
    if ($env:BUILD_ARTIFACTSTAGINGDIRECTORY)  { $OutputFolder = $env:BUILD_ARTIFACTSTAGINGDIRECTORY }
    elseif ($env:SYSTEM_DEFAULTWORKINGDIRECTORY) { $OutputFolder = $env:SYSTEM_DEFAULTWORKINGDIRECTORY }
    else { $OutputFolder = $PSScriptRoot }
}

if (-not $UploadBucket) { $UploadBucket = $teamProject }

if ($TemplateFileName.Trim()) {
    $templateServiceHost = ([uri]$TemplateFile).GetLeftPart([System.UriPartial]::Authority)
    $encodedFileName     = [uri]::EscapeDataString($TemplateFileName.Trim())
    $TemplateFile        = "$templateServiceHost/templates/$teamProject/SVD/$encodedFileName"
}

$createdBy = if ($env:RELEASE_REQUESTEDFOR) { $env:RELEASE_REQUESTEDFOR }
             elseif ($env:BUILD_QUEUEDBY)    { $env:BUILD_QUEUEDBY }
             else                            { 'Unknown' }

$now = Get-Date -Format 'yyyy-MM-dd-HHmmss'

# ================================================================
# LOG CONTEXT
# ================================================================
Write-Section 'SVD Generation -- Context'
Write-Field 'Project'   $teamProject
Write-Field 'RangeType' $RangeType
Write-Field 'CreatedBy' $createdBy
Write-Field 'TemplateFile' $TemplateFile

# ================================================================
# BUILD SHARED OBJECTS
# ================================================================
$sysOverviewObj = $null
if ($SystemOverviewQueryUrl.Trim()) {
    $sysOverviewObj = @{ wiql = @{ href = $SystemOverviewQueryUrl } }
}
$knownBugsObj = $null
if ($KnownBugsQueryUrl.Trim()) {
    $knownBugsObj = @{ wiql = @{ href = $KnownBugsQueryUrl } }
}
$systemOverviewQuery = @{
    sysOverviewQuery = $sysOverviewObj
    knownBugsQuery   = $knownBugsObj
}
$linkedWiOpts = @{
    isEnabled            = $bLinkedWiEnabled
    linkedWiTypes        = $LinkedWiTypes
    linkedWiRelationship = $LinkedWiRelationship
}
$wiFilterTypes  = @()
$wiFilterStates = @()
if ($WorkItemFilterTypes.Trim()) {
    $wiFilterTypes = Split-CsvList $WorkItemFilterTypes
}
if ($WorkItemFilterStates.Trim()) {
    $wiFilterStates = Split-CsvList $WorkItemFilterStates
}
$workItemFilterOptions = @{
    isEnabled      = $bWorkItemFilterEnabled
    workItemTypes  = $wiFilterTypes
    workItemStates = $wiFilterStates
}
$excludedRepoNamesArray = @()
if ($ExcludedRepoNames.Trim()) {
    $excludedRepoNamesArray = Split-CsvList $ExcludedRepoNames
}

# ================================================================
# PIPELINE RANGE
# ================================================================
if ($RangeType -eq 'pipeline') {
    if (-not $PipelineId)   { $PipelineId   = $env:SYSTEM_DEFINITIONID }
    if (-not $PipelineName) { $PipelineName = $env:BUILD_DEFINITIONNAME }
    if (-not $PipelineId)   { throw 'PipelineId is required for pipeline range.' }
    if (-not $PipelineName) { $PipelineName = "pipeline-$PipelineId" }

    $buildId = $env:BUILD_BUILDID

    Write-Section 'Pipeline Range'
    Write-Field 'Pipeline' "$PipelineName ($PipelineId)"

    if ($FromBuildId -and $ToBuildId) {
        $runFrom = $FromBuildId
        $runTo   = $ToBuildId
        Write-Field 'From (explicit)' $runFrom
        Write-Field 'To (explicit)'   $runTo
    } else {
        $runFrom = ''
        $runTo   = $buildId
        Write-Field 'From (auto-discover)' '(backend resolves previous build)'
        Write-Field 'To'                   $runTo
    }

    $safeName = $PipelineName -replace '[\\/:*?"<>|]', '-'
    $fileName = "$teamProject-SVD-pipeline-$PipelineId-$safeName-$now"

    $contentControlData = @{
        selectedPipeline            = @{ key = [int]$PipelineId; text = "$PipelineId - $PipelineName" }
        from                        = $runFrom
        to                          = $runTo
        rangeType                   = 'pipeline'
        linkTypeFilterArray         = $null
        systemOverviewQuery         = $systemOverviewQuery
        linkedWiOptions             = $linkedWiOpts
        workItemFilterOptions       = $workItemFilterOptions
        attachmentWikiUrl           = $AttachmentWikiUrl
        allowBaselineSvd            = $true
        baselineChangeSource        = 'currentTargetChanges'
        includePullRequests         = $bIncludePullRequests
        includePullRequestWorkItems = $bIncludePullRequestWorkItems
        includeChangeDescription    = $bIncludeChangeDescription
        includeCommittedBy          = $bIncludeCommittedBy
        includeUnlinkedCommits      = $bIncludeUnlinkedCommits
        replaceTaskWithParent       = $bReplaceTaskWithParent
        compareMode                 = $CompareMode
        requestedByBuild            = $bRequestedByBuild
        excludedRepoNames           = $excludedRepoNamesArray
    }

# ================================================================
# RELEASE RANGE
# ================================================================
} elseif ($RangeType -eq 'release') {
    if (-not $ReleaseDefinitionId) { throw 'ReleaseDefinitionId is required for release range.' }
    if (-not $ReleaseDefinitionName) { $ReleaseDefinitionName = "Release-Definition-$ReleaseDefinitionId" }

    Write-Section 'Release Range'
    Write-Field 'Definition' "$ReleaseDefinitionName ($ReleaseDefinitionId)"

    # to: explicit -ToReleaseId wins; otherwise default to the CURRENT running release
    #     (RELEASE_RELEASEID, set automatically when this job runs inside a release pipeline);
    #     otherwise leave blank and let the backend auto-discover the latest release.
    # from: passed as-is; empty/omitted from → backend finds the previous release from full
    #       paged history. Discovery failures surface as clear errors and fail the job.
    $fromId   = $FromReleaseId
    $toId     = $ToReleaseId
    if (-not $toId -and $env:RELEASE_RELEASEID) {
        $toId = $env:RELEASE_RELEASEID
        # TODO: remove once RELEASE_RELEASEID is confirmed correct on a real release run.
        Write-Host "  [diag] env:RELEASE_RELEASEID = '$($env:RELEASE_RELEASEID)'"
    }
    $fromName = if ($fromId) { "Release-$fromId" } else { '(backend auto-discovers previous release)' }
    $toName   = if ($toId)   { "Release-$toId" }   else { '(backend auto-discovers latest release)' }
    Write-Field 'From' $fromName
    Write-Field 'To'   $toName

    $safeName = $ReleaseDefinitionName -replace '[\\/:*?"<>|]', '-'
    $fileName = "$teamProject-SVD-release-$ReleaseDefinitionId-$safeName-$now"

    $contentControlData = @{
        selectedRelease             = @{ key = [int]$ReleaseDefinitionId; text = "$ReleaseDefinitionId - $ReleaseDefinitionName" }
        repoId                      = $ReleaseDefinitionId
        from                        = $fromId
        fromText                    = $fromName
        to                          = $toId
        toText                      = $toName
        rangeType                   = 'release'
        linkTypeFilterArray         = $null
        systemOverviewQuery         = $systemOverviewQuery
        linkedWiOptions             = $linkedWiOpts
        workItemFilterOptions       = $workItemFilterOptions
        attachmentWikiUrl           = $AttachmentWikiUrl
        allowBaselineSvd            = $true
        baselineChangeSource        = 'currentTargetChanges'
        includePullRequests         = $bIncludePullRequests
        includePullRequestWorkItems = $bIncludePullRequestWorkItems
        includeChangeDescription    = $bIncludeChangeDescription
        includeCommittedBy          = $bIncludeCommittedBy
        includeUnlinkedCommits      = $bIncludeUnlinkedCommits
        replaceTaskWithParent       = $bReplaceTaskWithParent
        compareMode                 = $CompareMode
        requestedByBuild            = $bRequestedByBuild
        excludedRepoNames           = $excludedRepoNamesArray
    }
} else {
    throw "Unsupported RangeType '$RangeType'. Valid values are: pipeline, release."
}

# ================================================================
# CALL DOCGEN API
# ================================================================
$payload = @{
    tfsCollectionUri = $OrgUrl
    PAT              = $Token
    teamProjectName  = $teamProject
    templateFile     = $TemplateFile
    uploadProperties = @{
        bucketName           = $UploadBucket
        fileName             = $fileName
        createdBy            = $createdBy
        enableDirectDownload = $bRequestedByBuild
    }
    contentControls  = @(
        @{
            title        = 'required-states-and-modes'
            type         = 'change-description-table'
            skin         = 'change-table'
            headingLevel = 1
            data         = $contentControlData
        }
    )
    documentId       = [guid]::NewGuid().ToString()
}

$payloadJson = $payload | ConvertTo-Json -Depth 20

Write-Section 'DocGen API Request'
Write-Host "POST $ApiUrl"
Write-Host ''
Write-Host ($payloadJson -replace '"PAT":\s*"[^"]*"', '"PAT": "***MASKED***"')

$apiResponse = Invoke-RestMethod -Uri $ApiUrl -Method POST `
    -ContentType 'application/json' -Body $payloadJson

# ================================================================
# SAVE DOCUMENT
# ================================================================
$outFileName = $apiResponse.DocumentUrl.fileName
$base64      = $apiResponse.DocumentUrl.base64
$outputFile  = Join-Path $OutputFolder $outFileName

Write-Section 'DocGen API Response'
Write-Field 'File'          $outFileName
Write-Field 'Base64 length' "$($base64.Length) chars"

if (-not (Test-Path $OutputFolder)) {
    New-Item -Path $OutputFolder -ItemType Directory | Out-Null
}

$bytes = [System.Convert]::FromBase64String($base64)
[IO.File]::WriteAllBytes($outputFile, $bytes)
Write-Host "  Saved: $outputFile"

# ================================================================
# JFROG UPLOAD
# ================================================================
if ($bUploadToJfrog) {
    if (-not $JfrogPath) {
        $defName = if ($env:RELEASE_DEFINITIONNAME) { $env:RELEASE_DEFINITIONNAME }
                   elseif ($env:BUILD_DEFINITIONNAME) { $env:BUILD_DEFINITIONNAME }
                   else { 'unknown' }
        $defNum  = if ($env:RELEASE_RELEASENAME) { $env:RELEASE_RELEASENAME }
                   elseif ($env:BUILD_BUILDNUMBER) { $env:BUILD_BUILDNUMBER }
                   else { $now }
        $JfrogPath = "$JfrogRepo/$defName/$defNum/$outFileName"
    }
    $uploadUrl = "$JfrogUrl/$JfrogPath"

    Write-Section 'JFrog Upload'
    Write-Host "  URL: $uploadUrl"

    $jfrogHeaders = @{}
    if ($JfrogApiKey) { $jfrogHeaders['X-JFrog-Art-Api'] = $JfrogApiKey }

    Invoke-RestMethod -Uri $uploadUrl -Method PUT `
        -InFile $outputFile `
        -Headers $jfrogHeaders `
        -ContentType 'application/octet-stream'

    Write-Host "  [DOC] $uploadUrl"
}

# ================================================================
# EMAIL
# ================================================================
if ($bSendEmail -and $MailTo.Trim()) {
    if (-not $MailSubject) {
        $defName = if ($env:RELEASE_DEFINITIONNAME) { $env:RELEASE_DEFINITIONNAME }
                   elseif ($env:BUILD_DEFINITIONNAME) { $env:BUILD_DEFINITIONNAME }
                   else { 'SVD' }
        $defNum  = if ($env:RELEASE_RELEASENAME) { $env:RELEASE_RELEASENAME }
                   elseif ($env:BUILD_BUILDNUMBER) { $env:BUILD_BUILDNUMBER }
                   else { '' }
        $MailSubject = "SVD generated for $defName $defNum"
    }

    # -- Build range section --
    if ($RangeType -eq 'release') {
        $rangeSection = @"
  Range Type:                release
  Release Definition:        $ReleaseDefinitionName ($ReleaseDefinitionId)
  From:                      $fromName ($fromId)
  To:                        $toName ($toId)
"@
    } else {
        $rangeSection = @"
  Range Type:                pipeline
  Pipeline:                  $PipelineName ($PipelineId)
  From:                      $runFrom
  To:                        $runTo
"@
    }

    # -- Build enabled options section (only non-defaults) --
    $enabledOptions = @()
    if ($bIncludePullRequests)         { $enabledOptions += '  - Include Pull Requests' }
    if ($bIncludePullRequestWorkItems) { $enabledOptions += '  - Include PR Work Items' }
    if ($bIncludeChangeDescription)    { $enabledOptions += '  - Include Change Description' }
    if ($bIncludeCommittedBy)          { $enabledOptions += '  - Include Committed By' }
    if ($bIncludeUnlinkedCommits)      { $enabledOptions += '  - Include Unlinked Commits' }
    if ($bReplaceTaskWithParent)       { $enabledOptions += '  - Replace Task With Parent' }
    if ($CompareMode -ne 'consecutive') { $enabledOptions += "  - Compare Mode: $CompareMode" }

    $optionsSection = ''
    if ($enabledOptions.Count -gt 0) {
        $optionsSection = @"

Enabled Options
----------------------------------------------------------------
$($enabledOptions -join "`n")
"@
    }

    # -- Build document sections (only if set) --
    $docSections = @()
    if ($SystemOverviewQueryUrl) { $docSections += '  - System Overview Query' }
    if ($KnownBugsQueryUrl)      { $docSections += '  - Known Bugs Query' }
    if ($AttachmentWikiUrl)      { $docSections += '  - Installation Instructions (Wiki)' }

    $docSection = ''
    if ($docSections.Count -gt 0) {
        $docSection = @"

Document Sections
----------------------------------------------------------------
$($docSections -join "`n")
"@
    }

    # -- Build work item section (only if enabled) --
    $wiSection = ''
    if ($bLinkedWiEnabled -or $bWorkItemFilterEnabled) {
        $wiLines = @()
        if ($bLinkedWiEnabled) {
            $wiLines += "  - Linked WI: Types=$LinkedWiTypes, Relationship=$LinkedWiRelationship"
        }
        if ($bWorkItemFilterEnabled) {
            $wiLines += "  - WI Filter: Types=$WorkItemFilterTypes, States=$WorkItemFilterStates"
        }
        $wiSection = @"

Work Item Options
----------------------------------------------------------------
$($wiLines -join "`n")
"@
    }

    $bodyText = @"
SVD Document Generation Report
================================================================

General
----------------------------------------------------------------
  Project:                   $teamProject
  Created By:                $createdBy
  Generated:                 $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
  File:                      $outFileName

Range
----------------------------------------------------------------
$rangeSection
$optionsSection
$docSection
$wiSection
================================================================
The SVD document is attached to this email.
"@

    Write-Section 'Email'
    Write-Field 'To'      $MailTo
    if ($MailCC.Trim()) { Write-Field 'CC' $MailCC }
    Write-Field 'Subject' $MailSubject

    $emailParams = @{
        From        = $MailFrom
        To          = Split-CsvList $MailTo
        Subject     = $MailSubject
        Body        = $bodyText
        SmtpServer  = $SmtpServer
        Port        = $nSmtpPort
        Attachments = $outputFile
    }
    if ($MailCC.Trim()) {
        $emailParams.Cc = Split-CsvList $MailCC
    }

    Send-MailMessage @emailParams
    Write-Host '  Email sent.'
}

# ================================================================
# OUTPUT VARIABLES
# ================================================================
if ($env:TF_BUILD) {
    Write-Host "##vso[task.setvariable variable=svdDocFile]$outFileName"
    Write-Host "##vso[task.setvariable variable=svdDocFileFull]$outputFile"
}

Write-Section '[OK] SVD generation complete'
Write-Host "  File: $outputFile"
