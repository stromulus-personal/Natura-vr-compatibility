[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string] $PatchPluginPath,

    [string] $DataPath,

    [string] $XDumpPath,

    [switch] $KeepWorkDirectory
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$expectedPluginName = 'Natura - VR Compatibility.esp'
$supportedNaturaSha256 = 'F47DC830DFC3AE321341B6AF44EFF9ED3BDAED2485847FFF3304107FF3CCCE82'
$requiredDataFiles = @(
    'Skyrim.esm',
    'Update.esm',
    'Dawnguard.esm',
    'Dragonborn.esm',
    'Natura.esp'
)

$expectedRecords = @(
    [pscustomobject]@{ Signature = 'MGEF'; LocalFormId = '000817'; EditorId = 'NAT_AspectofFuryFFSelf50' },
    [pscustomobject]@{ Signature = 'SPEL'; LocalFormId = '00081E'; EditorId = 'DAR_AspectofFury' },
    [pscustomobject]@{ Signature = 'SPEL'; LocalFormId = '000BC7'; EditorId = 'NAT_Wildness' },
    [pscustomobject]@{ Signature = 'SCRL'; LocalFormId = '000C00'; EditorId = 'NAT_WildnessScroll' },
    [pscustomobject]@{ Signature = 'NPC_'; LocalFormId = '000952'; EditorId = 'NAT_CallAnimalDeerSummon' },
    [pscustomobject]@{ Signature = 'NPC_'; LocalFormId = '000953'; EditorId = 'NAT_CallAnimalDeerValeSummon' },
    [pscustomobject]@{ Signature = 'ARMO'; LocalFormId = '000F82'; EditorId = 'NAT_AntlersCirclet' }
)

$aspectPerksThatMustNotBeOverridden = @(
    'NAT_AspectoftheViperPerk',
    'NAT_AspectoftheFireWyrmPerk',
    'NAT_AspectoftheFrostWyrmPerk',
    'NAT_AspectoftheShockWyrmPerk',
    'NAT_AspectoftheBearPerk'
)

function Resolve-ExistingFile {
    param(
        [Parameter(Mandatory = $true)]
        [string] $Path,

        [Parameter(Mandatory = $true)]
        [string] $Description
    )

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "Patch validation failed: $Description was not found at '$Path'."
    }

    return (Resolve-Path -LiteralPath $Path).Path
}

function Resolve-ExistingDirectory {
    param(
        [Parameter(Mandatory = $true)]
        [string] $Path,

        [Parameter(Mandatory = $true)]
        [string] $Description
    )

    if (-not (Test-Path -LiteralPath $Path -PathType Container)) {
        throw "Patch validation failed: $Description was not found at '$Path'."
    }

    return (Resolve-Path -LiteralPath $Path).Path
}

function Assert-Condition {
    param(
        [Parameter(Mandatory = $true)]
        [bool] $Condition,

        [Parameter(Mandatory = $true)]
        [string] $Message
    )

    if (-not $Condition) {
        throw "Patch validation failed: $Message"
    }

    Write-Host "[PASS] $Message"
}

function Assert-Matches {
    param(
        [Parameter(Mandatory = $true)]
        [AllowEmptyString()]
        [string] $Text,

        [Parameter(Mandatory = $true)]
        [string] $Pattern,

        [Parameter(Mandatory = $true)]
        [string] $Message
    )

    Assert-Condition -Condition ([regex]::IsMatch($Text, $Pattern)) -Message $Message
}

function Assert-DoesNotMatch {
    param(
        [Parameter(Mandatory = $true)]
        [AllowEmptyString()]
        [string] $Text,

        [Parameter(Mandatory = $true)]
        [string] $Pattern,

        [Parameter(Mandatory = $true)]
        [string] $Message
    )

    Assert-Condition -Condition (-not [regex]::IsMatch($Text, $Pattern)) -Message $Message
}

function Assert-Sequence {
    param(
        [Parameter(Mandatory = $true)]
        [AllowEmptyCollection()]
        [string[]] $Actual,

        [Parameter(Mandatory = $true)]
        [AllowEmptyCollection()]
        [string[]] $Expected,

        [Parameter(Mandatory = $true)]
        [string] $Message
    )

    $actualText = $Actual -join '|'
    $expectedText = $Expected -join '|'
    Assert-Condition -Condition ($actualText -ceq $expectedText) -Message "$Message (expected: $expectedText; actual: $actualText)"
}

function Add-IsolatedDataFile {
    param(
        [Parameter(Mandatory = $true)]
        [string] $Source,

        [Parameter(Mandatory = $true)]
        [string] $Destination
    )

    try {
        $null = New-Item -ItemType HardLink -Path $Destination -Target $Source -ErrorAction Stop
    }
    catch {
        Copy-Item -LiteralPath $Source -Destination $Destination
    }
}

function Get-RecordBlocks {
    param(
        [Parameter(Mandatory = $true)]
        [string] $DumpText
    )

    $recordPattern = '(?m)^\s*Record Header[^\r\n]*?\s(?<Signature>[A-Z0-9_]{4})\s+-[^\r\n]*?\[(?<FormId>[0-9A-Fa-f]{8})\]\s+<(?<EditorId>[^>\r\n]+)>'
    $matches = [regex]::Matches($DumpText, $recordPattern)
    $records = @()

    for ($index = 0; $index -lt $matches.Count; $index++) {
        $match = $matches[$index]
        $end = if ($index + 1 -lt $matches.Count) { $matches[$index + 1].Index } else { $DumpText.Length }
        $records += [pscustomobject]@{
            Signature = $match.Groups['Signature'].Value.ToUpperInvariant()
            FormId = $match.Groups['FormId'].Value.ToUpperInvariant()
            LocalFormId = $match.Groups['FormId'].Value.Substring(2).ToUpperInvariant()
            EditorId = $match.Groups['EditorId'].Value
            Block = $DumpText.Substring($match.Index, $end - $match.Index)
        }
    }

    return $records
}

function Get-MasterFiles {
    param(
        [Parameter(Mandatory = $true)]
        [string] $DumpText
    )

    $pattern = '(?m)^\s*Master File #(?<Index>\d+)\s*\r?\n\s*MAST - FileName:\s*(?<FileName>[^\r\n]+?)\s*$'
    $masters = foreach ($match in [regex]::Matches($DumpText, $pattern)) {
        [pscustomobject]@{
            Index = [int] $match.Groups['Index'].Value
            FileName = $match.Groups['FileName'].Value
        }
    }

    return @($masters | Sort-Object -Property Index)
}

function Get-IndexedEditorIds {
    param(
        [Parameter(Mandatory = $true)]
        [string] $RecordBlock,

        [Parameter(Mandatory = $true)]
        [ValidateSet('Effect', 'Keyword')]
        [string] $Kind
    )

    $pattern = if ($Kind -eq 'Effect') {
        '(?m)^\s*Effect #(?<Index>\d+)\s+[^\r\n]*<(?<EditorId>[^>\r\n]+)>'
    }
    else {
        '(?m)^\s*Keyword #(?<Index>\d+):\s+[^\r\n]*<(?<EditorId>[^>\r\n]+)>'
    }

    $items = foreach ($match in [regex]::Matches($RecordBlock, $pattern)) {
        [pscustomobject]@{
            Index = [int] $match.Groups['Index'].Value
            EditorId = $match.Groups['EditorId'].Value
        }
    }

    return @($items | Sort-Object -Property Index | ForEach-Object { $_.EditorId })
}

function Get-EffectBlock {
    param(
        [Parameter(Mandatory = $true)]
        [string] $RecordBlock,

        [Parameter(Mandatory = $true)]
        [int] $Index
    )

    $pattern = "(?ms)^\s*Effect #$Index\s+.*?(?=^\s*Effect #\d+\s+|\z)"
    $match = [regex]::Match($RecordBlock, $pattern)
    if (-not $match.Success) {
        throw "Patch validation failed: effect #$Index was not present in the expected record."
    }

    return $match.Value
}

$repoRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$patchPath = Resolve-ExistingFile -Path $PatchPluginPath -Description 'patch plugin'
Assert-Condition -Condition ((Split-Path -Leaf $patchPath) -ceq $expectedPluginName) -Message "plugin basename is '$expectedPluginName'"

$patchBytes = [IO.File]::ReadAllBytes($patchPath)
Assert-Condition -Condition ($patchBytes.Length -ge 24) -Message 'plugin contains a complete TES4 record header'
$patchSignature = [Text.Encoding]::ASCII.GetString($patchBytes, 0, 4)
Assert-Condition -Condition ($patchSignature -ceq 'TES4') -Message 'plugin begins with a TES4 record header'
$patchRecordFlags = [BitConverter]::ToUInt32($patchBytes, 8)
Assert-Condition -Condition ($patchRecordFlags -eq 0) -Message 'compatibility patch uses a conventional ESP header with neither ESM nor ESL flags'

if ([string]::IsNullOrWhiteSpace($DataPath)) {
    $DataPath = Join-Path $repoRoot 'upstream\inspection-data'
}
$resolvedDataPath = Resolve-ExistingDirectory -Path $DataPath -Description 'isolated source data directory'
$possibleGameExecutables = @(
    (Join-Path $resolvedDataPath 'SkyrimVR.exe'),
    (Join-Path (Split-Path -Parent $resolvedDataPath) 'SkyrimVR.exe')
)
if ($possibleGameExecutables | Where-Object { Test-Path -LiteralPath $_ -PathType Leaf }) {
    throw 'Patch validation failed: refusing to use a live Skyrim VR game directory. Supply an isolated -DataPath.'
}

if ([string]::IsNullOrWhiteSpace($XDumpPath)) {
    $candidate64 = Join-Path $repoRoot '.tools\xEdit-4.1.5f\xDump64.exe'
    $candidate32 = Join-Path $repoRoot '.tools\xEdit-4.1.5f\xDump.exe'
    if (Test-Path -LiteralPath $candidate64 -PathType Leaf) {
        $XDumpPath = $candidate64
    }
    else {
        $XDumpPath = $candidate32
    }
}
$resolvedXDumpPath = Resolve-ExistingFile -Path $XDumpPath -Description 'xDump executable'
$xDumpVersion = (Get-Item -LiteralPath $resolvedXDumpPath).VersionInfo.ProductVersion
Assert-Condition -Condition ($xDumpVersion -match '^4\.1\.5(?:\.|$)') -Message "xDump version $xDumpVersion is compatible with the pinned 4.1.5 output parser"

$buildRoot = Join-Path $repoRoot 'build'
if (-not (Test-Path -LiteralPath $buildRoot -PathType Container)) {
    $null = New-Item -ItemType Directory -Path $buildRoot
}

$workRoot = Join-Path $buildRoot ("patch-validation-{0}" -f [guid]::NewGuid().ToString('N'))
$stagedDataPath = Join-Path $workRoot 'Data'
$stdoutPath = Join-Path $workRoot 'xdump.out.txt'
$stderrPath = Join-Path $workRoot 'xdump.err.txt'
$workRootCreated = $false

try {
    $null = New-Item -ItemType Directory -Path $stagedDataPath
    $workRootCreated = $true

    foreach ($fileName in $requiredDataFiles) {
        $sourcePath = Resolve-ExistingFile -Path (Join-Path $resolvedDataPath $fileName) -Description "validation dependency $fileName"
        if ($fileName -ceq 'Natura.esp') {
            $naturaSha256 = (Get-FileHash -LiteralPath $sourcePath -Algorithm SHA256).Hash
            Assert-Condition -Condition ($naturaSha256 -ceq $supportedNaturaSha256) -Message 'validation uses the supported Natura 4.0.5 plugin'
        }
        Add-IsolatedDataFile -Source $sourcePath -Destination (Join-Path $stagedDataPath $fileName)
    }

    $stagedPatchPath = Join-Path $stagedDataPath $expectedPluginName
    Add-IsolatedDataFile -Source $patchPath -Destination $stagedPatchPath

    Write-Host "Running isolated TES5VR xDump validation in '$workRoot'..."
    Push-Location -LiteralPath $workRoot
    try {
        & $resolvedXDumpPath '-TES5VR' '-q' "-d:$stagedDataPath" '-dcr' $stagedPatchPath 1> $stdoutPath 2> $stderrPath
        $xDumpExitCode = $LASTEXITCODE
    }
    finally {
        Pop-Location
    }

    $dumpText = Get-Content -LiteralPath $stdoutPath -Raw
    Assert-Condition -Condition ($xDumpExitCode -eq 0) -Message 'xDump completed successfully'
    Assert-DoesNotMatch -Text $dumpText -Pattern '(?i)<Error:\s*Could not be resolved>|Above errors were found in:' -Message 'xDump found no unresolved references or record errors'
    Assert-Matches -Text $dumpText -Pattern '(?m)^\s*MAST - FileName:\s*Natura\.esp\s*$' -Message 'patch retains Natura.esp as a master'

    $masters = @(Get-MasterFiles -DumpText $dumpText)
    Assert-Sequence -Actual @($masters | ForEach-Object { $_.FileName }) -Expected @('Skyrim.esm', 'Update.esm', 'Dawnguard.esm', 'Natura.esp') -Message 'patch has the exact cleaned master sequence'
    $naturaMaster = @($masters | Where-Object { $_.FileName -ceq 'Natura.esp' })
    Assert-Condition -Condition ($naturaMaster.Count -eq 1) -Message 'Natura.esp appears exactly once in the master table'
    Assert-Condition -Condition ($naturaMaster[0].Index -ge 0 -and $naturaMaster[0].Index -le 255) -Message 'Natura.esp master index fits a full-plugin FormID prefix'
    $naturaFormIdPrefix = '{0:X2}' -f $naturaMaster[0].Index

    $recordCountMatch = [regex]::Match($dumpText, '(?m)^\s*Number of Records:\s*(?<Count>\d+)\s*$')
    Assert-Condition -Condition $recordCountMatch.Success -Message 'xDump exposed the plugin record count'
    Assert-Condition -Condition ([int] $recordCountMatch.Groups['Count'].Value -eq 12) -Message 'plugin header declares seven overrides plus five top-level groups'

    $records = @(Get-RecordBlocks -DumpText $dumpText)
    Assert-Condition -Condition ($records.Count -eq 7) -Message 'xDump decoded exactly seven non-header records'
    Assert-DoesNotMatch -Text $dumpText -Pattern '(?m)^GRUP Top "PERK"\s*$' -Message 'plugin contains no PERK override group'
    Assert-Condition -Condition (@($records | Where-Object { $_.Signature -eq 'PERK' }).Count -eq 0) -Message 'plugin contains no PERK records'

    foreach ($perkEditorId in $aspectPerksThatMustNotBeOverridden) {
        Assert-DoesNotMatch -Text $dumpText -Pattern ("(?m)^\s*EDID - Editor ID:\s*{0}\s*$" -f [regex]::Escape($perkEditorId)) -Message "$perkEditorId is not overridden"
    }

    foreach ($expected in $expectedRecords) {
        $matchingRecords = @($records | Where-Object { $_.EditorId -ceq $expected.EditorId })
        Assert-Condition -Condition ($matchingRecords.Count -eq 1) -Message "$($expected.EditorId) appears exactly once"
        Assert-Condition -Condition ($matchingRecords[0].Signature -ceq $expected.Signature) -Message "$($expected.EditorId) has signature $($expected.Signature)"
        Assert-Condition -Condition ($matchingRecords[0].LocalFormId -ceq $expected.LocalFormId) -Message "$($expected.EditorId) overrides Natura local FormID $($expected.LocalFormId)"
        $expectedFullFormId = $naturaFormIdPrefix + $expected.LocalFormId
        Assert-Condition -Condition ($matchingRecords[0].FormId -ceq $expectedFullFormId) -Message "$($expected.EditorId) is an override owned by the Natura.esp master"
    }

    $expectedEditorIds = @($expectedRecords | ForEach-Object { $_.EditorId } | Sort-Object)
    $actualEditorIds = @($records | ForEach-Object { $_.EditorId } | Sort-Object)
    Assert-Sequence -Actual $actualEditorIds -Expected $expectedEditorIds -Message 'record surface has no unexpected overrides or new records'

    $recordByEditorId = @{}
    foreach ($record in $records) {
        $recordByEditorId[$record.EditorId] = $record
    }

    $furyEffect = $recordByEditorId['NAT_AspectofFuryFFSelf50'].Block
    Assert-Matches -Text $furyEffect -Pattern '(?m)^\s*Actor Value:\s*Stamina Rate Mult(?:\s+\(157\))?\s*$' -Message 'Aspect of Fury modifies Stamina Rate Mult'
    Assert-Matches -Text $furyEffect -Pattern '(?m)^\s*DNAM - Magic Item Description:\s*Your Stamina regenerates <mag>% faster for <dur> seconds\. Cost <50> Magicka\.\s*$' -Message 'Aspect of Fury describes the VR stamina-regeneration replacement'
    Assert-Condition -Condition ([regex]::Matches($furyEffect, '(?m)^\s*Script #\d+ \[S\]:').Count -eq 1) -Message 'Aspect of Fury contains exactly one VMAD script'
    Assert-Matches -Text $furyEffect -Pattern '(?m)^\s*Script #0 \[S\]:\s*dar_oesdamageavscript\(<2 properties>\)\s*$' -Message 'Aspect of Fury retains the upstream Magicka-damage script'
    Assert-Matches -Text $furyEffect -Pattern '(?m)^\s*ScriptName:\s*dar_oesdamageavscript\s*$' -Message 'Aspect of Fury script identity is unchanged'
    Assert-Matches -Text $furyEffect -Pattern '(?m)^\s*Properties \[S\]:\s*fDamage: Float \(4\) = 50, sActorValue: String \(2\) = Magicka\s*$' -Message 'Aspect of Fury still spends 50 Magicka through its upstream effect script'
    Assert-Condition -Condition ([regex]::Matches($furyEffect, '(?m)^\s*Condition #\d+ \[S\]:').Count -eq 1) -Message 'Aspect of Fury contains exactly one casting condition'
    Assert-Matches -Text $furyEffect -Pattern '(?m)^\s*Conditions \[S\]:\s*Subject\(0\)\.GetActorValue\(Magicka \(25\)\) >= 50\s*$' -Message 'Aspect of Fury still requires at least 50 Magicka'

    $furySpell = $recordByEditorId['DAR_AspectofFury'].Block
    Assert-Sequence -Actual (Get-IndexedEditorIds -RecordBlock $furySpell -Kind Effect) -Expected @('NAT_AspectofFuryFFSelf50', 'DAR_PowerFFSelfDummy') -Message 'Aspect of Fury contains only the stamina effect and shared power helper'
    $furySpellEffect0 = Get-EffectBlock -RecordBlock $furySpell -Index 0
    Assert-Matches -Text $furySpellEffect0 -Pattern '(?m)^\s*Magnitude:\s*100(?:\.0+)?\s*$' -Message 'Aspect of Fury applies +100 percent stamina regeneration'
    Assert-Matches -Text $furySpellEffect0 -Pattern '(?m)^\s*Duration:\s*10\s*$' -Message 'Aspect of Fury replacement lasts ten seconds'

    $wildnessSpell = $recordByEditorId['NAT_Wildness'].Block
    $wildnessScroll = $recordByEditorId['NAT_WildnessScroll'].Block
    $expectedWildnessEffects = @('NAT_FeralityFFSelfArea100', 'NAT_PerkGuidanceHelperFFSelfDummy', 'DAR_IllusionFFSelfDummy')
    Assert-Sequence -Actual (Get-IndexedEditorIds -RecordBlock $wildnessSpell -Kind Effect) -Expected $expectedWildnessEffects -Message 'Wildness spell uses Ferality plus its two original helpers'
    Assert-Sequence -Actual (Get-IndexedEditorIds -RecordBlock $wildnessScroll -Kind Effect) -Expected $expectedWildnessEffects -Message 'Wildness scroll uses Ferality plus its two original helpers'

    foreach ($wildnessRecord in @($wildnessSpell, $wildnessScroll)) {
        $wildnessEffect0 = Get-EffectBlock -RecordBlock $wildnessRecord -Index 0
        Assert-Matches -Text $wildnessEffect0 -Pattern '(?m)^\s*Magnitude:\s*0\.2(?:0+)?\s*$' -Message 'Wildness/Ferality magnitude remains 20 percent'
        Assert-Matches -Text $wildnessEffect0 -Pattern '(?m)^\s*Area:\s*50\s*$' -Message 'Wildness/Ferality area remains 50'
        Assert-Matches -Text $wildnessEffect0 -Pattern '(?m)^\s*Duration:\s*60\s*$' -Message 'Wildness/Ferality duration remains 60 seconds'
    }

    $expectedDeerKeywords = @('ActorTypeAnimal', 'ActorTypeFamiliar')
    foreach ($deerEditorId in @('NAT_CallAnimalDeerSummon', 'NAT_CallAnimalDeerValeSummon')) {
        $deerBlock = $recordByEditorId[$deerEditorId].Block
        Assert-Matches -Text $deerBlock -Pattern '(?m)^\s*KSIZ - Keyword Count:\s*2\s*$' -Message "$deerEditorId declares two keywords"
        Assert-Sequence -Actual (Get-IndexedEditorIds -RecordBlock $deerBlock -Kind Keyword) -Expected $expectedDeerKeywords -Message "$deerEditorId retains only its VR-valid animal/familiar keywords"
    }

    $antlersBlock = $recordByEditorId['NAT_AntlersCirclet'].Block
    Assert-Matches -Text $antlersBlock -Pattern '(?m)^\s*KSIZ - Keyword Count:\s*4\s*$' -Message 'Antlers circlet declares four keywords'
    Assert-Sequence -Actual (Get-IndexedEditorIds -RecordBlock $antlersBlock -Kind Keyword) -Expected @('ArmorJewelry', 'VendorItemJewelry', 'JewelryExpensive', 'ClothingCirclet') -Message 'Antlers circlet retains only its four VR-valid jewelry/circlet keywords'

    Assert-DoesNotMatch -Text $dumpText -Pattern '(?m)^\s*Actor Value:\s*(?:Weapon Speed Mult|Left Weapon Speed Multiply)(?:\s+\(\d+\))?\s*$' -Message 'patch contains no CARP-dependent attack-speed actor values'
    Assert-DoesNotMatch -Text $dumpText -Pattern '(?:01002F95|01002ED8)' -Message 'patch contains neither unresolved Special Edition keyword FormID'
    Assert-DoesNotMatch -Text $dumpText -Pattern '<(?:NAT_AspectofFuryFFSelf50Dummy|NAT_WildnessFFSelfArea100(?:Dummy)?)>' -Message 'patch does not reference either removed attack-speed helper'

    Write-Host "Patch validation succeeded: seven intended overrides, no PERK overrides, and no live-game writes."
}
catch {
    if ($workRootCreated -and (Test-Path -LiteralPath $stdoutPath -PathType Leaf)) {
        $errorReportLines = @(Select-String -LiteralPath $stdoutPath -Pattern 'Could not be resolved|Above errors were found in:' |
            Select-Object -Last 30 |
            ForEach-Object { $_.Line })
        if ($errorReportLines.Count -gt 0) {
            Write-Host 'xDump error report:'
            $errorReportLines | ForEach-Object { Write-Host $_ }
        }
    }

    if ($workRootCreated -and (Test-Path -LiteralPath $stderrPath -PathType Leaf)) {
        $diagnosticTail = @(Get-Content -LiteralPath $stderrPath -Tail 20)
        if ($diagnosticTail.Count -gt 0) {
            Write-Host 'xDump diagnostic tail:'
            $diagnosticTail | ForEach-Object { Write-Host $_ }
        }
    }

    throw
}
finally {
    if ($workRootCreated) {
        if ($KeepWorkDirectory) {
            Write-Host "Validation work directory retained at '$workRoot'."
        }
        else {
            $resolvedBuildRoot = [System.IO.Path]::GetFullPath($buildRoot).TrimEnd('\')
            $resolvedWorkRoot = [System.IO.Path]::GetFullPath($workRoot).TrimEnd('\')
            if ($resolvedWorkRoot.StartsWith($resolvedBuildRoot + '\', [System.StringComparison]::OrdinalIgnoreCase) -and
                (Split-Path -Leaf $resolvedWorkRoot).StartsWith('patch-validation-', [System.StringComparison]::Ordinal)) {
                Remove-Item -LiteralPath $resolvedWorkRoot -Recurse -Force
            }
            else {
                Write-Warning "Refusing to remove unexpected validation path '$resolvedWorkRoot'."
            }
        }
    }
}
