[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$XEditPath,

    [Parameter(Mandatory)]
    [string]$DataPath,

    [string]$BuildScriptPath,
    [string]$OutputPath,

    [ValidateRange(30, 300)]
    [int]$TimeoutSeconds = 180
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$pluginName = 'Natura - VR Compatibility.esp'
$supportedNaturaSha256 = 'F47DC830DFC3AE321341B6AF44EFF9ED3BDAED2485847FFF3304107FF3CCCE82'
$supportedPatchSha256 = '2C9D90891355BBDD1D7C8459B1BCA30703212D6C7D72AE11A3B88A86E3E1E701'
$repositoryRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
if (-not $BuildScriptPath) {
    $BuildScriptPath = Join-Path $repositoryRoot 'src\xedit\NaturaVR_Build.pas'
}
if (-not $OutputPath) {
    $OutputPath = Join-Path $repositoryRoot "build\plugin\$pluginName"
}

function Get-NaturaWindowText {
    param([Parameter(Mandatory)][IntPtr]$Handle)
    $builder = [Text.StringBuilder]::new(1024)
    [void][NaturaVRXEditWindow]::GetWindowText($Handle, $builder, $builder.Capacity)
    $builder.ToString()
}

function Get-NaturaWindowClass {
    param([Parameter(Mandatory)][IntPtr]$Handle)
    $builder = [Text.StringBuilder]::new(256)
    [void][NaturaVRXEditWindow]::GetClassName($Handle, $builder, $builder.Capacity)
    $builder.ToString()
}

function Get-NaturaOwnedWindows {
    param([Parameter(Mandatory)][int]$ProcessId)

    $windows = [Collections.Generic.List[object]]::new()
    $callback = [NaturaVRXEditWindow+EnumWindowsProc]{
        param([IntPtr]$handle, [IntPtr]$unused)
        [uint32]$owner = 0
        [void][NaturaVRXEditWindow]::GetWindowThreadProcessId($handle, [ref]$owner)
        if ($owner -eq $ProcessId) {
            $windows.Add([pscustomobject]@{
                Handle = $handle
                Class = Get-NaturaWindowClass -Handle $handle
                Title = Get-NaturaWindowText -Handle $handle
            })
        }
        return $true
    }
    [void][NaturaVRXEditWindow]::EnumWindows($callback, [IntPtr]::Zero)
    $windows
}

function Get-NaturaChildWindows {
    param([Parameter(Mandatory)][IntPtr]$ParentHandle)

    $windows = [Collections.Generic.List[object]]::new()
    $callback = [NaturaVRXEditWindow+EnumWindowsProc]{
        param([IntPtr]$handle, [IntPtr]$unused)
        $windows.Add([pscustomobject]@{
            Handle = $handle
            Class = Get-NaturaWindowClass -Handle $handle
            Title = Get-NaturaWindowText -Handle $handle
        })
        return $true
    }
    [void][NaturaVRXEditWindow]::EnumChildWindows($ParentHandle, $callback, [IntPtr]::Zero)
    $windows
}

function Stop-NaturaBuildProcess {
    param([Diagnostics.Process]$Process)

    if ($Process -and -not $Process.HasExited) {
        Stop-Process -Id $Process.Id -Force
        $Process.WaitForExit(10000) | Out-Null
    }
}

if ($env:OS -cne 'Windows_NT') {
    throw 'The xEdit build wrapper requires Windows.'
}
foreach ($requiredFile in @($XEditPath, $BuildScriptPath)) {
    if (-not (Test-Path -LiteralPath $requiredFile -PathType Leaf)) {
        throw "Required file does not exist: $requiredFile"
    }
}

$XEditPath = (Resolve-Path -LiteralPath $XEditPath).Path
$BuildScriptPath = (Resolve-Path -LiteralPath $BuildScriptPath).Path
if ([IO.Path]::GetFileName($XEditPath) -cne 'xTESEdit64.exe') {
    throw 'Use xTESEdit64.exe for this build.'
}
$xEditVersion = (Get-Item -LiteralPath $XEditPath).VersionInfo.ProductVersion
if ($xEditVersion -notmatch '^4\.1\.5') {
    throw "Unsupported xEdit version '$xEditVersion'; expected 4.1.5f."
}

if (-not (Test-Path -LiteralPath $DataPath -PathType Container)) {
    throw "Isolated xEdit data directory does not exist: $DataPath"
}
$DataPath = (Resolve-Path -LiteralPath $DataPath).Path.TrimEnd(
    [IO.Path]::DirectorySeparatorChar,
    [IO.Path]::AltDirectorySeparatorChar
)
$possibleGameExecutable = @(
    (Join-Path $DataPath 'SkyrimVR.exe'),
    (Join-Path (Split-Path -Parent $DataPath) 'SkyrimVR.exe')
)
if ($possibleGameExecutable | Where-Object { Test-Path -LiteralPath $_ -PathType Leaf }) {
    throw 'Refusing to build against a live Skyrim VR game directory. Use an isolated data directory.'
}

$requiredDataFiles = @(
    'Skyrim.esm',
    'Update.esm',
    'Dawnguard.esm',
    'HearthFires.esm',
    'Dragonborn.esm',
    'SkyrimVR.esm',
    'Natura.esp'
)
foreach ($fileName in $requiredDataFiles) {
    $requiredPath = Join-Path $DataPath $fileName
    if (-not (Test-Path -LiteralPath $requiredPath -PathType Leaf)) {
        throw "Isolated data directory is missing $fileName."
    }
}

$naturaPath = Join-Path $DataPath 'Natura.esp'
$naturaSha256 = (Get-FileHash -LiteralPath $naturaPath -Algorithm SHA256).Hash
if ($naturaSha256 -cne $supportedNaturaSha256) {
    throw "Unsupported Natura.esp SHA-256 $naturaSha256; expected Natura 4.0.5 $supportedNaturaSha256."
}

$generatedPluginPath = Join-Path $DataPath $pluginName
if (Test-Path -LiteralPath $generatedPluginPath) {
    throw "Build target already exists in isolated data: $generatedPluginPath"
}
$OutputPath = [IO.Path]::GetFullPath($OutputPath)
if (Test-Path -LiteralPath $OutputPath) {
    throw "Promoted build output already exists: $OutputPath"
}

if (-not ('NaturaVRXEditWindow' -as [type])) {
    Add-Type @'
using System;
using System.Text;
using System.Runtime.InteropServices;

public static class NaturaVRXEditWindow {
    public delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);

    [DllImport("user32.dll")]
    public static extern bool EnumWindows(EnumWindowsProc callback, IntPtr lParam);

    [DllImport("user32.dll")]
    public static extern bool EnumChildWindows(IntPtr parent, EnumWindowsProc callback, IntPtr lParam);

    [DllImport("user32.dll")]
    public static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint processId);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    public static extern int GetWindowText(IntPtr hWnd, StringBuilder text, int maxCount);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    public static extern int GetClassName(IntPtr hWnd, StringBuilder text, int maxCount);

    [DllImport("user32.dll")]
    public static extern IntPtr SendMessage(IntPtr hWnd, uint message, IntPtr wParam, IntPtr lParam);

    [DllImport("user32.dll")]
    public static extern bool PostMessage(IntPtr hWnd, uint message, IntPtr wParam, IntPtr lParam);
}
'@
}

$scratchParent = [IO.Path]::GetFullPath((Join-Path $repositoryRoot 'build\xedit-wrapper'))
New-Item -ItemType Directory -Path $scratchParent -Force | Out-Null
$scratchPath = [IO.Path]::GetFullPath((Join-Path $scratchParent ([guid]::NewGuid().ToString('N'))))
$scratchPrefix = $scratchParent.TrimEnd('\', '/') + [IO.Path]::DirectorySeparatorChar
if (-not $scratchPath.StartsWith($scratchPrefix, [StringComparison]::OrdinalIgnoreCase)) {
    throw "Scratch path escaped its expected parent: $scratchPath"
}

$process = $null
$buildSucceeded = $false
$artifactSucceeded = $false
try {
    New-Item -ItemType Directory -Path $scratchPath -Force | Out-Null
    foreach ($subdirectory in @('Backups', 'Cache', 'Output', 'Temp')) {
        New-Item -ItemType Directory -Path (Join-Path $scratchPath $subdirectory) -Force | Out-Null
    }

    $utf8NoBom = [Text.UTF8Encoding]::new($false)
    $pluginsPath = Join-Path $scratchPath 'plugins.txt'
    $settingsPath = Join-Path $scratchPath 'SkyrimVR.ini'
    $logPath = Join-Path $scratchPath 'TES5VRScript.log'
    [IO.File]::WriteAllText($pluginsPath, "*Natura.esp`n", $utf8NoBom)
    [IO.File]::WriteAllText($settingsPath, "[General]`nsLanguage=ENGLISH`n", $utf8NoBom)

    $arguments = @(
        '-TES5VR',
        ('-D:"{0}"' -f $DataPath),
        ('-I:"{0}"' -f $settingsPath),
        ('-P:"{0}"' -f $pluginsPath),
        ('-T:"{0}"' -f (Join-Path $scratchPath 'Temp')),
        ('-B:"{0}"' -f (Join-Path $scratchPath 'Backups')),
        ('-C:"{0}"' -f (Join-Path $scratchPath 'Cache')),
        ('-O:"{0}"' -f (Join-Path $scratchPath 'Output')),
        ('-R:"{0}"' -f $logPath),
        '-skipbsa',
        '-nobuildrefs',
        ('-script:"{0}"' -f $BuildScriptPath)
    )
    $process = Start-Process -FilePath $XEditPath -ArgumentList $arguments -WindowStyle Hidden -PassThru

    $selectionDeadline = [DateTime]::UtcNow.AddSeconds(30)
    $selectionWindow = $null
    do {
        Start-Sleep -Milliseconds 250
        $process.Refresh()
        if (-not $process.HasExited) {
            $selectionWindow = Get-NaturaOwnedWindows -ProcessId $process.Id |
                Where-Object { $_.Class -ceq 'TfrmModuleSelect' -and $_.Title -ceq 'Module Selection' } |
                Select-Object -First 1
        }
    } until ($process.HasExited -or $selectionWindow -or [DateTime]::UtcNow -ge $selectionDeadline)

    if ($process.HasExited) {
        throw "xEdit exited before Module Selection. Scratch log: $logPath"
    }
    if (-not $selectionWindow) {
        throw "xEdit Module Selection did not appear within 30 seconds. Scratch log: $logPath"
    }

    $okButton = Get-NaturaChildWindows -ParentHandle $selectionWindow.Handle |
        Where-Object { $_.Class -ceq 'TButton' -and $_.Title -ceq 'OK' } |
        Select-Object -First 1
    if (-not $okButton) {
        throw 'The verified xEdit Module Selection OK button was not found.'
    }
    [void][NaturaVRXEditWindow]::SendMessage($okButton.Handle, 0x00F5, [IntPtr]::Zero, [IntPtr]::Zero)

    $buildDeadline = [DateTime]::UtcNow.AddSeconds($TimeoutSeconds)
    do {
        Start-Sleep -Milliseconds 500
        $process.Refresh()
        $logText = if (Test-Path -LiteralPath $logPath) {
            try { Get-Content -LiteralPath $logPath -Raw -ErrorAction Stop } catch { '' }
        } else { '' }
        if ($logText -match 'NATURA VR BUILD FAILED:') {
            $failureLine = ($logText -split "`r?`n" | Where-Object { $_ -match 'NATURA VR BUILD FAILED:' } | Select-Object -Last 1)
            throw "$failureLine Scratch log: $logPath"
        }
        $outputReady = (Test-Path -LiteralPath $generatedPluginPath -PathType Leaf) -and
            ((Get-Item -LiteralPath $generatedPluginPath).Length -eq 2697)
        if ($outputReady) {
            try {
                $candidateHash = (Get-FileHash -LiteralPath $generatedPluginPath -Algorithm SHA256 -ErrorAction Stop).Hash
                $artifactSucceeded = $candidateHash -ceq $supportedPatchSha256
            }
            catch {
                $artifactSucceeded = $false
            }
        }
    } until ($process.HasExited -or $artifactSucceeded -or [DateTime]::UtcNow -ge $buildDeadline)

    if (-not $artifactSucceeded) {
        throw "xEdit build did not produce the exact supported patch within $TimeoutSeconds seconds. Scratch log: $logPath"
    }

    # FileWriteToStream(..., False) deliberately leaves xEdit's in-memory file
    # modified. Closing the window would open the save workflow and can write a
    # second copy over the already verified artifact, so terminate only this
    # isolated xEdit process after the output has the pinned size and SHA-256.
    Stop-NaturaBuildProcess -Process $process

    $generatedPlugin = Get-Item -LiteralPath $generatedPluginPath
    if ($generatedPlugin.Length -le 185) {
        throw "Generated plugin is implausibly small ($($generatedPlugin.Length) bytes): $generatedPluginPath"
    }
    $generatedPluginHash = (Get-FileHash -LiteralPath $generatedPluginPath -Algorithm SHA256).Hash
    if ($generatedPluginHash -cne $supportedPatchSha256) {
        throw "Generated plugin SHA-256 $generatedPluginHash does not match the supported 0.1.0 artifact $supportedPatchSha256."
    }

    $outputDirectory = Split-Path -Parent $OutputPath
    New-Item -ItemType Directory -Path $outputDirectory -Force | Out-Null
    Move-Item -LiteralPath $generatedPluginPath -Destination $OutputPath
    $buildSucceeded = $true

    [pscustomobject]@{
        PatchPlugin = $OutputPath
        Sha256 = $generatedPluginHash
        XEditVersion = $xEditVersion
        NaturaSha256 = $naturaSha256
    }
} finally {
    Stop-NaturaBuildProcess -Process $process
    if (-not $buildSucceeded -and (Test-Path -LiteralPath $generatedPluginPath -PathType Leaf)) {
        Remove-Item -LiteralPath $generatedPluginPath -Force
    }
    if ($buildSucceeded -and (Test-Path -LiteralPath $scratchPath)) {
        if (-not $scratchPath.StartsWith($scratchPrefix, [StringComparison]::OrdinalIgnoreCase)) {
            throw "Refusing to clean unexpected scratch path: $scratchPath"
        }
        Remove-Item -LiteralPath $scratchPath -Recurse -Force
    }
}
