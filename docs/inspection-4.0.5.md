# Natura 4.0.5 VR inspection

Date: 2026-08-30 (Pacific)

This document records the read-only inspection of Natura 4.0.5 before any compatibility patch is built.

## Artifact provenance

| Field | Value |
|---|---|
| Upstream mod | Natura |
| Upstream author | Darenii (plugin header author: `Dareni`) |
| Nexus mod | 77826 |
| Nexus file | 432959 |
| Archive | `Natura-77826-4-0-5-1696964402.7z` |
| Archive size | 102,532,713 bytes |
| SHA-256 | `1484FF44C67AF90542CF737BC16826F2051662041200AB8B491439125E1F8E17` |
| Plugin CRC32 reported by xDump | `CC488205` |

The original archive and extracted files are stored only in the local Git-ignored `upstream/` tree. They must not be committed or redistributed.

## Package inventory

The archive contains:

- `Natura.esp`
- `Natura.bsa` — Skyrim SE/AE BSA v0x69, 271 files
- `Natura - Textures.bsa` — Skyrim SE/AE BSA v0x69, 97 files
- 12 compiled Papyrus scripts and their 12 source files
- an optional Adamant patch
- optional SPID NPC-spell and loot distribution files
- a CID loot file that is present in the archive but is not selected anywhere by the FOMOD
- an Inventory Injector JSON used only for inventory icon presentation

The FOMOD's required core selection installs `NaturaNPC_DISTR.ini` and the Inventory Injector JSON unconditionally alongside the ESP and BSAs. The two additional SPID files and the Adamant patch are optional. The package does not include Scrambled Bugs or Comprehensive Attack Rate Patch; those are external Nexus requirements.

## Plugin header

`Natura.esp` has:

- Form version 44
- ESL flag set
- 1,700 records
- Next object ID `00000E60`
- Masters: `Skyrim.esm`, `Update.esm`, `Dawnguard.esm`, and `Dragonborn.esm`

Skyrim VR does not natively implement current Special Edition ESL handling. A release plan must explicitly decide whether to require Skyrim VR ESL Support or provide a non-ESL compatibility strategy.

## Read-only VR error check

xDump 4.1.5f was run in `TES5VR` mode against the installed Skyrim VR masters. It found exactly three unresolved keyword references:

1. `NAT_CallAnimalDeerSummon` `[04000952]`, keyword `[01002F95]`
2. `NAT_CallAnimalDeerValeSummon` `[04000953]`, keyword `[01002F95]`
3. `NAT_AntlersCirclet` `[04000F82]`, keyword `[01002ED8]`

`[01002ED8]` is the newer Special Edition `Survival_ArmorCold` keyword and is absent from Skyrim VR's `Update.esm`. `[01002F95]` is also absent from the VR master; its exact current-SE EditorID remains to be verified against a legal local copy of the current Special Edition `Update.esm`. The references appear nonessential to the underlying summon behavior, but that conclusion must be verified before editing.

## Dependency map

### Comprehensive Attack Rate Patch

The CARP-dependent surface is narrow and identifiable:

- Injected global `[01ADA616]` `AttackSpeedControllerVariable`
- `[04000817]` `NAT_AspectofFuryFFSelf50` modifies `Weapon Speed Mult`
- `[04000819]` `NAT_AspectofFuryFFSelf50Dummy` modifies `Left Weapon Speed Multiply`
- `[04000BC6]` `NAT_WildnessFFSelfArea100` modifies `Weapon Speed Mult`
- `[04000E05]` `NAT_WildnessFFSelfArea100Dummy` modifies `Left Weapon Speed Multiply`

These records implement two abilities: **Aspect of Fury** and **Wildness**. CARP's own page states that it is not functional on Skyrim VR. A VR patch should remove, replace, or explicitly disable these mechanics rather than require CARP.

### Scrambled Bugs

Five Natura perks use the `Apply Combat Hit Spell` entry point, whose multi-spell behavior is the reason Natura requests Scrambled Bugs' `Perk Entry Points: Apply Multiple Spells` fix:

- `[04000869]` `NAT_AspectoftheViperPerk`
- `[040009C0]` `NAT_AspectoftheFireWyrmPerk`
- `[040009C1]` `NAT_AspectoftheFrostWyrmPerk`
- `[04000A29]` `NAT_AspectoftheShockWyrmPerk`
- `[04000A2A]` `NAT_AspectoftheBearPerk`

The remaining perk-entry records need conflict analysis, but they are not themselves proof of a Scrambled Bugs dependency. The VR port Poached Bugs does not currently provide the required multi-spell entry-point fix. A VR patch therefore needs a record-level replacement or a documented degradation policy for these five melee aspect procs.

### Distribution and UI integrations

- The included Papyrus scripts use vanilla script APIs only; no SKSE DLL API calls were found.
- `NaturaNPC_DISTR.ini` and the optional distribution files require a VR-compatible distributor to do anything. They are inert data files when no matching runtime is installed.
- `SKSE/Plugins/InventoryInjector/Natura.json` affects icons only. It is not required for spells or summons.
- The archived CID file is not wired into the FOMOD and should not be treated as a core requirement without further upstream-history research.

## Summon framework

Thirty-two magic effects use the standard `Summon Creature` archetype:

- Spriggan, Spriggan Matron, Burnt Spriggan, Spriggan Earth Mother
- Nature Spirit
- Frostbite Spider, Albino Spider
- Mudcrab
- Wolf, Dire Wolf
- Deer, Vale Deer
- Chaurus, Chaurus Reaper, Chaurus Hunter
- Sabre Cat, Vale Sabre Cat
- Bear
- Frostbitten and Electrocuted Spriggans
- Stone Atronach and Potent Stone Atronach
- Stone Monarch and Potent Stone Monarch
- Water Atronach and Potent Water Atronach
- Water Monarch and Potent Water Monarch
- Wind Atronach and Potent Wind Atronach
- Wind Monarch and Potent Wind Monarch

No direct link was found between these summon magic effects and either CARP or the five `Apply Combat Hit Spell` perks. The two deer actor records do carry one unresolved newer-Update keyword, so they still require a small VR record correction.

## Papyrus review

The included source scripts perform simple vanilla operations: add/remove/cast spells, play/stop visual effects, change race, root or slow actors, damage actor values, toggle spells, and respond to effect/hit/death events. No SKSE functions or external script imports were found.

This is encouraging for VR, but a runtime playtest is still required after a patch exists.

## Preliminary patch surface — not yet implemented

1. Correct or remove the three unresolved SE-only keyword references.
2. Decide and document the ESL strategy for Skyrim VR.
3. Replace or disable Aspect of Fury and Wildness attack-speed behavior without CARP.
4. Replace or gracefully degrade the five melee aspect hit-proc perks without Scrambled Bugs.
5. Make distribution and icon integrations explicitly optional and VR-safe in the installer.
6. Verify the untouched summon, vendor, spell-tome, scroll, staff, and script paths in game.
7. Run xEdit/xDump error checks and conflict checks against the actual target mod stack.

No compatibility plugin, script, archive, or installer has been created during this inspection phase.
