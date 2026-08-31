# Changelog

## 0.1.0 - Unreleased

- Correct three unresolved current-SE keyword references for Skyrim VR.
- Replace Aspect of Fury's CARP-dependent attack-speed effect with +100% Stamina regeneration.
- Replace Wildness's CARP-dependent attack-speed effect with Natura's existing +20% physical-damage effect.
- Keep Natura's melee-aspect proc records intact for Poached Bugs VR's supported multiple-spells engine fix.
- Add a reproducible, assertion-driven xEdit build script and isolated validation workflow.
- Generate a plugin containing exactly seven overrides, no new records, and no `PERK` overrides.
- Pin the Natura 4.0.5 input and fail closed if its plugin hash or expected records differ.
- Validate every expected field and effect sequence, prove all seven records are Natura-owned overrides, verify the conventional non-ESL ESP header and Fury's 50-Magicka contract, reject unexpected records or unresolved references, and run a clean Skyrim VR xDump error check.
- Add FOMOD metadata plus exact input-hash enforcement and temporary, fixed-order, fixed-timestamp ZIP and SHA-256 release packaging.
- Document the Skyrim VR ESL Support, Poached Bugs VR, and Vokrii compatibility requirements and the seven-record in-game acceptance matrix.
- Produce a statically validated 2,697-byte candidate plugin with SHA-256 `2C9D90891355BBDD1D7C8459B1BCA30703212D6C7D72AE11A3B88A86E3E1E701`.

The 0.1.0 candidate has not yet completed in-game playtesting and is not release-ready.
