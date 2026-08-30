# Natura VR Compatibility

Compatibility work for using [Natura](https://www.nexusmods.com/skyrimspecialedition/mods/77826) safely with Skyrim VR.

## Status

Research and inspection only. No compatibility plugin or installable package has been built yet.

The first inspection confirms that Natura's 32 summon effects and bundled Papyrus scripts do not directly depend on SKSE DLL APIs. The known flat-Skyrim dependencies are concentrated in attack-speed effects and melee proc perks. The original plugin also contains three references that do not resolve against the Skyrim VR master files.

See [docs/inspection-4.0.5.md](docs/inspection-4.0.5.md) for the evidence and preliminary patch surface.

## Upstream requirement and permissions

This repository will not redistribute Natura's plugin, BSAs, scripts, meshes, textures, sounds, or installer. Users must obtain Natura from its original Nexus page. The upstream archive and extracted inspection tree are kept in the local `upstream/` directory, which is Git-ignored.

Inspected upstream artifact:

- Version: Natura 4.0.5
- Archive: `Natura-77826-4-0-5-1696964402.7z`
- Size: 102,532,713 bytes
- SHA-256: `1484FF44C67AF90542CF737BC16826F2051662041200AB8B491439125E1F8E17`
- Nexus file ID: 432959

## Project rule

The compatibility package must contain only original compatibility work and files the upstream permissions allow us to distribute. Natura remains a required separate download.
