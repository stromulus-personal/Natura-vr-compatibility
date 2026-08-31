[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$PatchPluginPath,

    [ValidatePattern('^\d+\.\d+\.\d+(?:-[0-9A-Za-z.-]+)?$')]
    [string]$Version = '0.1.0',

    [string]$ValidationDataPath,
    [string]$XEditPath,
    [string]$XDumpPath,
    [string]$OutputDirectory,
    [switch]$Force
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$pluginName = 'Natura - VR Compatibility.esp'
$supportedPatchSha256 = '2C9D90891355BBDD1D7C8459B1BCA30703212D6C7D72AE11A3B88A86E3E1E701'
$archiveBaseName = "Natura-VR-Compatibility-$Version"
$repositoryRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$fomodSource = Join-Path $repositoryRoot 'packaging\fomod'
$validatorPath = Join-Path $PSScriptRoot 'Test-Patch.ps1'
$stagingParent = [IO.Path]::GetFullPath((Join-Path $repositoryRoot 'build\release-staging'))

if (-not $OutputDirectory) {
    $OutputDirectory = Join-Path $repositoryRoot 'dist'
}
$OutputDirectory = [IO.Path]::GetFullPath($OutputDirectory)

function Assert-ChildPath {
    param(
        [Parameter(Mandatory)][string]$Parent,
        [Parameter(Mandatory)][string]$Child,
        [Parameter(Mandatory)][string]$Description
    )

    $parentFull = [IO.Path]::GetFullPath($Parent).TrimEnd(
        [IO.Path]::DirectorySeparatorChar,
        [IO.Path]::AltDirectorySeparatorChar
    )
    $childFull = [IO.Path]::GetFullPath($Child)
    $requiredPrefix = $parentFull + [IO.Path]::DirectorySeparatorChar
    if (-not $childFull.StartsWith($requiredPrefix, [StringComparison]::OrdinalIgnoreCase)) {
        throw "$Description is outside its expected parent: $childFull"
    }
}

function Get-RelativeArchivePath {
    param(
        [Parameter(Mandatory)][string]$BasePath,
        [Parameter(Mandatory)][string]$FullPath
    )

    [IO.Path]::GetRelativePath($BasePath, $FullPath).Replace('\', '/')
}

if (-not (Test-Path -LiteralPath $PatchPluginPath -PathType Leaf)) {
    throw "Patch plugin does not exist: $PatchPluginPath"
}
$resolvedPatchPlugin = (Resolve-Path -LiteralPath $PatchPluginPath).Path
if ([IO.Path]::GetFileName($resolvedPatchPlugin) -cne $pluginName) {
    throw "Patch plugin must be named exactly '$pluginName'."
}
$patchPluginInfo = Get-Item -LiteralPath $resolvedPatchPlugin
if ($patchPluginInfo.Length -ne 2697) {
    throw "Patch plugin must be the exact 2,697-byte 0.1.0 candidate; found $($patchPluginInfo.Length) bytes."
}
$patchPluginSha256 = (Get-FileHash -LiteralPath $resolvedPatchPlugin -Algorithm SHA256).Hash
if ($patchPluginSha256 -cne $supportedPatchSha256) {
    throw "Patch plugin SHA-256 $patchPluginSha256 does not match the supported 0.1.0 artifact $supportedPatchSha256."
}

$infoPath = Join-Path $fomodSource 'info.xml'
$moduleConfigPath = Join-Path $fomodSource 'ModuleConfig.xml'
foreach ($requiredPath in @($infoPath, $moduleConfigPath, $validatorPath)) {
    if (-not (Test-Path -LiteralPath $requiredPath -PathType Leaf)) {
        throw "Required release file is missing: $requiredPath"
    }
}

[xml]$infoXml = Get-Content -LiteralPath $infoPath -Raw
[xml]$moduleConfigXml = Get-Content -LiteralPath $moduleConfigPath -Raw

$metadataVersion = [string]$infoXml.fomod.Version.MachineVersion
if ($metadataVersion -cne $Version) {
    throw "FOMOD MachineVersion '$metadataVersion' does not match requested release '$Version'."
}
if ([string]$moduleConfigXml.config.moduleName -cne 'Natura - VR Compatibility') {
    throw 'FOMOD moduleName is not the expected release name.'
}

$naturaDependency = @($moduleConfigXml.config.moduleDependencies.fileDependency) |
    Where-Object { $_.file -ceq 'Natura.esp' -and $_.state -ceq 'Active' }
if ($naturaDependency.Count -ne 1) {
    throw 'FOMOD must require exactly one active Natura.esp dependency.'
}

$installFile = @($moduleConfigXml.config.requiredInstallFiles.file) |
    Where-Object { $_.source -ceq $pluginName -and $_.destination -ceq $pluginName }
if ($installFile.Count -ne 1) {
    throw "FOMOD must install exactly one '$pluginName' from the archive root."
}

$validatorCommand = Get-Command -Name $validatorPath -ErrorAction Stop
$validatorArguments = @{ PatchPluginPath = $resolvedPatchPlugin }
foreach ($optionalArgument in @(
    @{ Name = 'DataPath'; Value = $ValidationDataPath },
    @{ Name = 'ValidationDataPath'; Value = $ValidationDataPath },
    @{ Name = 'XEditPath'; Value = $XEditPath },
    @{ Name = 'XDumpPath'; Value = $XDumpPath }
)) {
    if ($optionalArgument.Value -and $validatorCommand.Parameters.ContainsKey($optionalArgument.Name)) {
        $validatorArguments[$optionalArgument.Name] = $optionalArgument.Value
    }
}

& $validatorPath @validatorArguments
if (-not $?) {
    throw 'Patch validation failed.'
}

New-Item -ItemType Directory -Path $stagingParent -Force | Out-Null
$stagingRoot = [IO.Path]::GetFullPath((Join-Path $stagingParent ([guid]::NewGuid().ToString('N'))))
Assert-ChildPath -Parent $stagingParent -Child $stagingRoot -Description 'Release staging directory'

try {
    $stagingFomod = Join-Path $stagingRoot 'fomod'
    New-Item -ItemType Directory -Path $stagingFomod -Force | Out-Null
    Copy-Item -LiteralPath $resolvedPatchPlugin -Destination (Join-Path $stagingRoot $pluginName)
    Copy-Item -LiteralPath $infoPath -Destination (Join-Path $stagingFomod 'info.xml')
    Copy-Item -LiteralPath $moduleConfigPath -Destination (Join-Path $stagingFomod 'ModuleConfig.xml')

    $expectedFiles = @(
        'fomod/info.xml',
        'fomod/ModuleConfig.xml',
        $pluginName
    )
    $actualFiles = Get-ChildItem -LiteralPath $stagingRoot -Recurse -File |
        ForEach-Object { Get-RelativeArchivePath -BasePath $stagingRoot -FullPath $_.FullName } |
        Sort-Object
    $layoutDifference = Compare-Object -ReferenceObject $expectedFiles -DifferenceObject $actualFiles
    if ($layoutDifference) {
        throw "Unexpected release staging layout:`n$($layoutDifference | Out-String)"
    }

    New-Item -ItemType Directory -Path $OutputDirectory -Force | Out-Null
    $archivePath = [IO.Path]::GetFullPath((Join-Path $OutputDirectory "$archiveBaseName.zip"))
    $checksumPath = "$archivePath.sha256"
    $temporaryArchivePath = [IO.Path]::GetFullPath((Join-Path $stagingRoot "$archiveBaseName.zip"))
    $temporaryChecksumPath = "$temporaryArchivePath.sha256"
    Assert-ChildPath -Parent $OutputDirectory -Child $archivePath -Description 'Release archive'
    Assert-ChildPath -Parent $OutputDirectory -Child $checksumPath -Description 'Release checksum'
    Assert-ChildPath -Parent $stagingRoot -Child $temporaryArchivePath -Description 'Temporary release archive'
    Assert-ChildPath -Parent $stagingRoot -Child $temporaryChecksumPath -Description 'Temporary release checksum'

    foreach ($outputPath in @($archivePath, $checksumPath)) {
        if (Test-Path -LiteralPath $outputPath) {
            if (-not $Force) {
                throw "Release output already exists: $outputPath (use -Force to replace it)"
            }
        }
    }

    Add-Type -AssemblyName System.IO.Compression
    $fixedEntryTimestamp = [DateTimeOffset]::new(2026, 8, 30, 0, 0, 0, [TimeSpan]::Zero)
    $archiveStream = [IO.File]::Open($temporaryArchivePath, [IO.FileMode]::CreateNew, [IO.FileAccess]::ReadWrite, [IO.FileShare]::None)
    try {
        $writeArchive = [IO.Compression.ZipArchive]::new($archiveStream, [IO.Compression.ZipArchiveMode]::Create, $true)
        try {
            foreach ($relativePath in $expectedFiles) {
                $sourcePath = Join-Path $stagingRoot $relativePath.Replace('/', [IO.Path]::DirectorySeparatorChar)
                $entry = $writeArchive.CreateEntry($relativePath, [IO.Compression.CompressionLevel]::Optimal)
                $entry.LastWriteTime = $fixedEntryTimestamp
                $entryStream = $entry.Open()
                $sourceStream = [IO.File]::OpenRead($sourcePath)
                try {
                    $sourceStream.CopyTo($entryStream)
                }
                finally {
                    $sourceStream.Dispose()
                    $entryStream.Dispose()
                }
            }
        }
        finally {
            $writeArchive.Dispose()
        }
    }
    finally {
        $archiveStream.Dispose()
    }

    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $zip = [IO.Compression.ZipFile]::OpenRead($temporaryArchivePath)
    try {
        $archiveFiles = @($zip.Entries |
            Where-Object { $_.Name } |
            ForEach-Object { $_.FullName.Replace('\', '/') } |
            Sort-Object)
    } finally {
        $zip.Dispose()
    }
    $archiveDifference = Compare-Object -ReferenceObject $expectedFiles -DifferenceObject $archiveFiles
    if ($archiveDifference) {
        throw "Unexpected release archive layout:`n$($archiveDifference | Out-String)"
    }

    $archiveHash = (Get-FileHash -LiteralPath $temporaryArchivePath -Algorithm SHA256).Hash
    $checksumText = "$archiveHash  $([IO.Path]::GetFileName($archivePath))`n"
    [IO.File]::WriteAllText($temporaryChecksumPath, $checksumText, [Text.UTF8Encoding]::new($false))

    [IO.File]::Move($temporaryArchivePath, $archivePath, $Force.IsPresent)
    [IO.File]::Move($temporaryChecksumPath, $checksumPath, $Force.IsPresent)

    [pscustomobject]@{
        Archive = $archivePath
        Sha256 = $archiveHash
        Checksum = $checksumPath
        PatchPluginSha256 = $patchPluginSha256
    }
} finally {
    if (Test-Path -LiteralPath $stagingRoot) {
        Assert-ChildPath -Parent $stagingParent -Child $stagingRoot -Description 'Release staging cleanup target'
        Remove-Item -LiteralPath $stagingRoot -Recurse -Force
    }
}
