# Natura VR Compatibility

Compatibility work for using [Natura](https://www.nexusmods.com/skyrimspecialedition/mods/77826) safely with Skyrim VR.

## Status

The 0.1.0 compatibility candidate has been built and statically validated against Natura 4.0.5. The generated `Natura - VR Compatibility.esp` contains exactly seven overrides, no new records, and no `PERK` overrides. Its validated artifact is 2,697 bytes with SHA-256 `2C9D90891355BBDD1D7C8459B1BCA30703212D6C7D72AE11A3B88A86E3E1E701`.

The candidate removes three unresolved current-SE keyword references and replaces the two Comprehensive Attack Rate Patch-dependent mechanics with VR-safe effects. Natura's five melee-aspect perks remain untouched because Poached Bugs VR 0.6.0 provides the required multiple-spells and caster fixes when configured as documented. Static validation confirms the exact seven record changes, no unresolved references, no unexpected perk overrides, and a clean Skyrim VR xDump error check.

This build has **not yet been tested in game and is not release-ready**. See the [0.1.0 design](docs/design-0.1.0.md), [installation and focused test plan](docs/install-and-test.md), and [Natura 4.0.5 inspection](docs/inspection-4.0.5.md) for the exact scope, requirements, and remaining acceptance gate.

Developers can reproduce the isolated build, independent validation, and deterministic FOMOD package with [docs/build-and-validate.md](docs/build-and-validate.md). The workflow refuses to run against a live Skyrim VR game directory.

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
