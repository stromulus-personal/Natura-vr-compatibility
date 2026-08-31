# Natura VR Compatibility 0.1.0 design

Date: 2026-08-30 (Pacific)

## Supported foundation

The patch targets Natura 4.0.5 and Skyrim VR. It deliberately relies on the current VR-native implementation of the engine fix Natura expects:

- [Poached Bugs VR 0.6.0](https://www.nexusmods.com/skyrimspecialedition/mods/107053) implements `perkEntryMultipleSpellsApplication` and explicitly lists Natura as compatible with that setting.
- The setting is disabled by default and must be changed to `true` in `Data/SKSE/Plugins/PoachedBugsVR.ini`.
- Poached Bugs VR's default-on `perkEntrySpellCasterFix` must remain enabled so the perk owner, not the struck target, is recognized as the caster.
- [Vokrii - Scrambled Bugs Compatibility 1.0.1](https://www.nexusmods.com/skyrimspecialedition/mods/52631) is required when Vokrii is present. Poached Bugs documents its multiple-spells behavior as equivalent to Scrambled Bugs for these record patches.

The compatibility plugin does not override Natura's five melee-aspect perks. A custom controller would duplicate procs when the supported Poached Bugs fix is enabled and could lose correct caster ownership without that engine fix.

Natura 4.0.5 is ESL-flagged, so Skyrim VR also requires [Skyrim VR ESL Support](https://www.nexusmods.com/skyrimspecialedition/mods/106712). Poached Bugs VR requires VR Address Library.

## Plugin surface

The generated plugin contains seven overrides and no new records.

The compatibility patch intentionally uses a conventional, non-ESL ESP header. It adds no FormIDs but consumes one normal plugin slot. Skyrim VR ESL Support remains required because the upstream `Natura.esp` is ESL-flagged.

| Record | Change | Reason |
|---|---|---|
| `NAT_AspectofFuryFFSelf50` `[04000817]` | `Weapon Speed Mult` becomes `Stamina Rate Mult`; description updated | Comprehensive Attack Rate Patch is not functional on Skyrim VR |
| `DAR_AspectofFury` `[0400081E]` | Main magnitude becomes 100; left-hand speed dummy removed | Replaces +20% attack speed with +100% Stamina regeneration for 10 seconds while preserving the 50 Magicka cost |
| `NAT_Wildness` `[04000BC7]` | Uses Natura's existing `NAT_FeralityFFSelfArea100`; speed dummy removed | Replaces attack speed with +20% physical damage while preserving area, duration, and target conditions |
| `NAT_WildnessScroll` `[04000C00]` | Same Wildness replacement | Keeps the scroll consistent with the spell |
| `NAT_CallAnimalDeerSummon` `[04000952]` | Removes unresolved keyword `[01002F95]` | Keyword is absent from Skyrim VR's `Update.esm` and is not needed for summon behavior |
| `NAT_CallAnimalDeerValeSummon` `[04000953]` | Removes unresolved keyword `[01002F95]` | Same |
| `NAT_AntlersCirclet` `[04000F82]` | Removes `Survival_ArmorCold` `[01002ED8]` | The newer-SE Survival keyword is absent from Skyrim VR |

The now-unreachable attack-speed dummy records and injected `AttackSpeedControllerVariable` global remain in Natura itself. A dependent compatibility plugin cannot delete its master's records, and unreachable records have no runtime effect.

## Balance choices

Aspect of Fury grants +100% Stamina regeneration for 10 seconds. This is intentionally lower than Natura's +300% Magicka regeneration effect: Stamina can immediately sustain blocking, bashing, sprinting, and power attacks, and the replacement should remain a short tactical buff rather than refill the bar almost instantly.

Wildness reuses Natura's own +20% physical-damage area effect rather than cloning or redefining it. This preserves the original 60-second duration, 50-foot area, and ally/non-hostile conditions.

## Build contract

`src/xedit/NaturaVR_Build.pas` pins every local FormID and asserts its EditorID, signature, relevant effect count, and removed keyword value before writing a plugin. It is designed to fail closed if Natura changes. The isolated build wrapper promotes output only when its size and SHA-256 exactly match the supported 0.1.0 artifact. Independent validation also proves that all seven full FormIDs belong to the `Natura.esp` master rather than to the patch, checks the exact cleaned master sequence and zero-flag conventional ESP header, and preserves Fury's single Magicka-damage script and single 50-Magicka condition.

The build input is the unmodified Natura 4.0.5 plugin from the archive whose SHA-256 is recorded in the inspection document. The original mod is never included in the repository or release archive.
