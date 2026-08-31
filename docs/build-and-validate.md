# Build and validate Natura VR Compatibility 0.1.0

The build is Windows-only and deliberately isolated from a playable Skyrim VR installation. Do not point any command below at the game's live `Data` directory.

## Inputs

Use legally obtained, unmodified copies of these files in one isolated data directory:

- `Skyrim.esm`
- `Update.esm`
- `Dawnguard.esm`
- `HearthFires.esm`
- `Dragonborn.esm`
- `SkyrimVR.esm`
- `Natura.esp` from Natura 4.0.5

The build pins `Natura.esp` SHA-256 `F47DC830DFC3AE321341B6AF44EFF9ED3BDAED2485847FFF3304107FF3CCCE82`. It requires xEdit 4.1.5f, using `xTESEdit64.exe` for the build and `xDump64.exe` for independent validation.

The repository does not supply Bethesda masters, Natura files, or xEdit binaries.

## Commands

From the repository root in PowerShell, choose local paths outside the live game directory:

```powershell
$naturaBuildData = 'D:\NaturaVRBuild\Data'
$naturaXEditRoot = 'D:\Tools\xEdit-4.1.5f'

.\scripts\Invoke-XEditBuild.ps1 `
  -XEditPath (Join-Path $naturaXEditRoot 'xTESEdit64.exe') `
  -DataPath $naturaBuildData `
  -TimeoutSeconds 180

.\scripts\Test-Patch.ps1 `
  -PatchPluginPath '.\build\plugin\Natura - VR Compatibility.esp' `
  -DataPath $naturaBuildData `
  -XDumpPath (Join-Path $naturaXEditRoot 'xDump64.exe')

.\scripts\Package-Release.ps1 `
  -PatchPluginPath '.\build\plugin\Natura - VR Compatibility.esp' `
  -ValidationDataPath $naturaBuildData `
  -XDumpPath (Join-Path $naturaXEditRoot 'xDump64.exe') `
  -Force
```

`Invoke-XEditBuild.ps1` refuses a data directory that contains `SkyrimVR.exe` or whose parent contains it. It also refuses an unexpected Natura input, existing build output, unsupported xEdit version, and any generated binary whose size or SHA-256 differs from the pinned 0.1.0 candidate.

`Test-Patch.ps1` stages hardlinks or copies in a temporary ignored directory and runs xDump in TES5VR mode. It proves the exact master sequence, zero-flag conventional ESP header, seven Natura-owned overrides, no new or `PERK` records, expected effect arrays and values, keyword removals, exact Fury script/condition contract, and absence of unresolved or CARP-dependent references. Temporary validation data is removed unless `-KeepWorkDirectory` is supplied.

`Package-Release.ps1` accepts only the official 0.1.0 plugin size and SHA-256 and always runs that validator before packaging. It creates and verifies a three-file FOMOD archive with fixed entry order and timestamps in a temporary staging directory, then promotes the complete archive and SHA-256 sidecar to `dist/`. Generated output remains Git-ignored under `build/` and `dist/`.

## Expected 0.1.0 artifacts

- `Natura - VR Compatibility.esp`: 2,697 bytes; SHA-256 `2C9D90891355BBDD1D7C8459B1BCA30703212D6C7D72AE11A3B88A86E3E1E701`
- `Natura-VR-Compatibility-0.1.0.zip`: SHA-256 `4401E8A57F40791387D4D43DFED126C35CEBC5808BC7923630C2881502F9C716` with PowerShell 7.6.4 on .NET 10.0.10; other compression runtimes must be validated independently

Matching static output does not replace the in-game acceptance gate in [install-and-test.md](install-and-test.md).
