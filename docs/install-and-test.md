# Installation and focused test plan

> **Status:** This is an installation and test plan for the first Natura VR compatibility build. `Natura - VR Compatibility.esp` has **not yet completed in-game playtesting**. Static record validation is not a substitute for the tests below. Use a disposable Vortex profile and a new test save before adding the patch to a real playthrough.

## Target stack

The initial compatibility build targets the following versions:

| Component | Target / requirement | Notes |
| --- | --- | --- |
| Skyrim VR | Steam runtime 1.4.15 | Launch through `sksevr_loader.exe`, not the standard Skyrim VR launcher. |
| SKSEVR | Official 2.0.12 | Skyrim VR ESL Support patches this official build only; custom SKSEVR builds are not supported. |
| Microsoft Visual C++ Redistributable | Current x64 package | Runtime requirement of Skyrim VR ESL Support. |
| VR Address Library for SKSEVR | Latest release | Skyrim VR ESL Support requires at least 0.109.0; current Engine Fixes and Poached Bugs builds may require a newer release, so use the latest. |
| Engine Fixes VR | Current VR release, including its root/Part 2 files | Required by Skyrim VR ESL Support. Confirm MaxStdio is enabled as described below. |
| Skyrim VR ESL Support | 1.3.2 | Required because Natura 4.0.5 is an ESL-flagged ESP. A new save is strongly recommended by its authors. |
| Poached Bugs VR | 0.6.0 | Provides the VR implementation of the two perk-entry fixes Natura needs. |
| Natura | 4.0.5 | Install the core `Natura.esp`. |
| Vokrii (optional, profile-specific) | 3.8.2 | Not required by Natura or this patch. This is the version in the studio test profile. |
| Vokrii - Scrambled Bugs Compatibility (conditional) | 1.0.1, ordinary main file | Required only when Vokrii and Poached's multiple-spells tweak are both active. Do not use the Scaling Rebalance variant unless that rebalance is also installed. |
| Natura VR Compatibility | 0.1.0 (`Natura-VR-Compatibility-0.1.0.zip`) | Supplies `Natura - VR Compatibility.esp`. |

Do **not** install the flat-screen Scrambled Bugs DLL in Skyrim VR. Poached Bugs VR implements the relevant behavior, and its author explicitly states that record patches written for Scrambled Bugs' “Apply Multiple Spells” setting also work with Poached Bugs VR.

Do **not** install Comprehensive Attack Speed Patch - SKSE merely to satisfy Natura's original dependency list. Its attack-speed mechanism is not functional in Skyrim VR. This compatibility plugin replaces Natura's two affected attack-speed mechanics with VR-safe effects.

## Required configuration

### Engine Fixes VR

In the current `Data\SKSE\Plugins\EngineFixes.toml` format, confirm this setting is present:

```toml
[Patches]
bMaxStdIO = true
```

Older Engine Fixes VR releases may call the setting `MaxStdio` and use `true` or `4096`. Follow the schema shipped with the installed Engine Fixes version; do not add a second, differently named setting. The current target stack uses `bMaxStdIO = true`.

### Poached Bugs VR 0.6.0

Edit the copy managed by Vortex, not only the deployed file in the game folder. Open the Poached Bugs VR mod's staging folder and edit `SKSE\Plugins\PoachedBugsVR.ini`. Preserve all unrelated settings and ensure these exact values are present:

```ini
[Fixes]
perkEntrySpellCasterFix = true

[Tweaks]
perkEntryMultipleSpellsApplication = true
```

`perkEntrySpellCasterFix` is enabled by default but is written explicitly here because Natura's hit-triggered spells must recognize the perk owner as their caster. `perkEntryMultipleSpellsApplication` is disabled by default and must be enabled so Natura's Apply Combat Hit Spell entries can coexist with other valid entries.

If a Poached optional configuration overwrites the INI, re-check both values afterward. Do not combine this setting with a separate “shared controller spell” workaround: that would reintroduce duplicate or suppressed procs.

### Vokrii compatibility

This section is conditional: Natura and the compatibility plugin do not require Vokrii. If Vokrii is installed, Poached's multiple-spells tweak exposes a Vokrii assumption that is normally hidden by the vanilla one-spell limit. Without a compatibility patch, some Vokrii effects can fire more than once. Install the ordinary main file from **Vokrii - Scrambled Bugs Compatibility 1.0.1**. Its Nexus requirements still name Scrambled Bugs because it was authored for the equivalent flat-screen setting; Poached Bugs VR supplies that setting in VR.

The Vokrii patch is only correct while `perkEntryMultipleSpellsApplication = true`. If that tweak is later disabled, disable the Vokrii compatibility patch too.

For any other perk overhaul, use a compatibility patch specifically documented for that overhaul's combat-hit perk entries. Do not assume the Vokrii patch applies.

## Install with Vortex

1. Create or clone a dedicated Skyrim VR test profile. Enable profile-specific saves if available.
2. Confirm official SKSEVR 2.0.12, the current x64 Visual C++ runtime, latest VR Address Library, Engine Fixes VR (including its root/Part 2 files), and Skyrim VR ESL Support 1.3.2 are installed.
3. Open Engine Fixes VR's managed configuration and confirm MaxStdio is enabled using the schema above.
4. Install and enable Poached Bugs VR 0.6.0. In Vortex's Mods view, open that mod's menu, choose **Open in File Manager**, edit its staged `SKSE\Plugins\PoachedBugsVR.ini`, and set the two required values above.
5. If this test profile uses Vokrii, install Vokrii 3.8.2.
6. If Vokrii is active, install **Vokrii - Scrambled Bugs Compatibility 1.0.1** and choose its ordinary main file. Do not choose the Scaling Rebalance variant unless that rebalance is installed. Do not install the non-VR Scrambled Bugs DLL to silence a metadata warning.
7. Install Natura 4.0.5 with its required core file. Do not select an Adamant-specific Natura patch unless the profile actually uses Adamant. Optional NPC-spell or loot-distribution integrations can remain off for the first focused test; they are outside this compatibility patch's seven-record scope.
8. In Vortex, choose **Install From File** and select `Natura-VR-Compatibility-0.1.0.zip`. Enable it and confirm `Natura - VR Compatibility.esp` appears in Plugins.
9. Sort plugins, add explicit “load after” rules where necessary, and verify the winning order below.
10. Deploy. Resolve no file conflict by allowing another mod to replace either `PoachedBugsVR.ini` or `Natura - VR Compatibility.esp`.
11. Add `sksevr_loader.exe` as a Vortex tool if needed, make it primary, and launch Skyrim VR through that tool.

## Plugin order

DLL mods do not occupy a plugin slot, so Poached Bugs VR and Skyrim VR ESL Support do not appear in this list. For the verified studio Vokrii + Odin profile, the relevant plugin order from earlier to later is:

```text
Vokrii - Minimalistic Perks of Skyrim.esp   # only if Vokrii is installed
Odin - Vokrii Compatibility Patch.esp       # only if Odin and Vokrii are installed
Vokrii - Scrambled Bugs Compatibility.esp   # only if Vokrii is installed
Natura.esp
Natura - VR Compatibility.esp
```

This order is verified only for the Vokrii + Odin combination shown. The Vokrii Scrambled Bugs patch copies whole perk and spell records; do not make it blindly win against another Vokrii add-on or rebalance that edits the same records. Inspect those conflicts and use a combined patch when both changes must survive. `Natura - VR Compatibility.esp` must win all conflicts on the seven Natura records listed below. Natura and Vokrii do not otherwise require a particular order relative to one another.

After sorting, verify there are no missing-master warnings. Do not compact FormIDs, remove the ESL flag from Natura, or resave either upstream plugin as part of installation.

## Preflight

Perform these checks before loading a character:

- Vortex shows all components required by the chosen profile enabled, with no unresolved deployment or missing-master warning.
- `Natura.esp` and `Natura - VR Compatibility.esp` are present in Plugins and ordered as above. If Vokrii is installed, its Scrambled Bugs compatibility plugin is also present in the verified order.
- The deployed `Data\SKSE\Plugins\PoachedBugsVR.ini` contains both required `true` values. The staged Vortex copy should match it.
- The game reaches the main menu when launched through `sksevr_loader.exe`.
- In `Documents\My Games\Skyrim VR\SKSE`, the current-run logs for Poached Bugs VR and Skyrim VR ESL Support report successful loading and no fatal initialization error. Log filename capitalization can vary by release.
- Start a new disposable character, make a manual save, reload it, and make a second manual save before adding test spells. This is the baseline save.

## Console setup for the focused tests

FormID prefixes depend on the actual plugin order, especially for ESL-flagged plugins. The `04` prefixes in the record table are inspection-time identifiers, **not** IDs to type into the console.

Focus the desktop game mirror, open the console with the keyboard's tilde key, and resolve runtime IDs by name and type. Examples:

```text
help "Call Deer" 4 SPEL
help "Call Vale Deer" 4 SPEL
help "Aspect of Fury" 4 SPEL
help "Wildness" 4 SPEL
help "Antlers" 4 ARMO
```

Choose the result with the exact display name and requested record type, then use the runtime FormID shown by the game. The vanilla Skyrim VR console generally does not display EditorIDs; if a duplicate name makes the result ambiguous, verify the record in xEdit rather than guessing.

```text
player.addspell <runtime FormID>
player.additem <runtime FormID> 1
```

For the expensive master spell Wildness, a disposable test character may temporarily use `player.modav magicka 1000`. Record any console changes and do not carry this save into normal play.

## Seven-record test matrix

Run the rows in order from the unchanged baseline save. Make a manual save after row 3 and again after row 7, then reload each save once.

| # | Override | Focused procedure | Pass criteria |
| --- | --- | --- | --- |
| 1 | `NPC_ [04000952] NAT_CallAnimalDeerSummon` — Deer | Add `SPEL NAT_CallDeer` (“Call Deer”), cast it on clear navmesh, walk with it, enter combat, wait for its 60-second duration, then cast it again after a save/reload. | A named Deer appears at the target, follows and assists normally, expires normally, and can be summoned again. No missing model, frozen AI, save/load failure, or CTD occurs. |
| 2 | `NPC_ [04000953] NAT_CallAnimalDeerValeSummon` — Vale Deer | Repeat row 1 with `SPEL NAT_CallValeDeer` (“Call Vale Deer”). Use temporary Magicka only if required to cast the master spell. | A named Vale Deer appears, follows, assists, expires, and survives the same save/reload cycle without an unresolved-form symptom or CTD. |
| 3 | `ARMO [04000F82] NAT_AntlersCirclet` — Antlers | Add the Antlers armor, equip and unequip it, change cells, save, reload, and equip it again. Inspect both first-person/VR body presentation and an inventory or mirror view where practical. | The item can be equipped, unequipped, saved, and reloaded without a missing form or CTD. Appearance and equipment-slot behavior remain stable. The removed unresolved Survival keyword means this test does **not** promise Survival Mode warmth. |
| 4 | `MGEF [04000817] NAT_AspectofFuryFFSelf50` — Aspect of Fury effect | Add and select the lesser power `SPEL DAR_AspectofFury`. Outside combat, note `player.getav StaminaRateMult`, `player.getav WeaponSpeedMult`, and `player.getav LeftWeaponSpeedMult`; activate the power and query all three immediately and after 10 seconds. Also check Active Effects. | Stamina regeneration rises by 100 points (normally 100 to 200) for about 10 seconds and then returns to baseline. Active Effects describes stamina regeneration. Neither speed actor value changes. About 50 Magicka is consumed once. |
| 5 | `SPEL [0400081E] DAR_AspectofFury` — Aspect of Fury power | Drain the same amount of Stamina twice in the same out-of-combat location. Time one recovery without Fury and one while Fury is active. Record both speed actor values before, during, and after the effect. Make several physical swings with one-handed and two-handed weapons only as a VR smoke test. | Recovery during Fury is approximately twice the normal regeneration component. `WeaponSpeedMult` and `LeftWeaponSpeedMult` remain unchanged, no speed state is stuck after 10 seconds, and the power displays only the stamina effect plus its shared power helper. |
| 6 | `SPEL [04000BC7] NAT_Wildness` — Wildness spell | Bring one friendly follower or summon inside the 50-foot area and keep another ally outside it. Record the player and inside ally's `AttackDamageMult` and `WeaponSpeedMult` where console targeting permits, cast Wildness, then query again, inspect Active Effects, and have the inside ally make several otherwise comparable physical attacks. Wait for expiration, change cells, save, and reload. | Only eligible actors in range receive a 0.2 Attack Damage Mult increase (normally 1.0 to 1.2) for about 60 seconds; hostile and out-of-range actors do not. Physical damage is about 20% higher, attack animation speed and Weapon Speed Mult remain unchanged, and no modifier is stuck after expiration or reload. The static validator, rather than this runtime row, proves that the two original helper records remain in sequence. |
| 7 | `SCRL [04000C00] NAT_WildnessScroll` — Wildness scroll | Resolve the scroll with `help "Wildness" 4 SCRL`, add one copy with `player.additem <runtime FormID> 1`, and use it with the same inside/outside ally arrangement as row 6. Record inventory count and actor values before and after use, then wait for expiration and save/reload. | One scroll is consumed. It applies the same +20% physical-damage effect, 50-foot area, 60-second duration, and ally/non-hostile targeting as the spell. It applies no attack-speed effect, does not affect the outside ally or hostile actors, and leaves no stuck modifier after expiration or reload. Helper-record sequence is covered by static validation. |

Actor values modified by Peak Value Modifier effects do not necessarily add to another effect on the same actor value. If another mod supplies a larger Stamina Rate Mult or Attack Damage Mult effect, repeat rows 4–7 after temporarily removing that competing buff; otherwise a correct Natura effect may be hidden by the larger peak.

## Poached Bugs integration and conditional Vokrii regression

The seven rows above validate this plugin's records, but they do not by themselves prove that the runtime perk-entry setting is correct. First run a Natura-only smoke test with `perkEntryMultipleSpellsApplication = true` and `perkEntrySpellCasterFix = true`:

1. In a disposable save, use `help "Aspect of the Viper" 4 SPEL`, add the lesser-power result whose runtime FormID ends in `868` with `player.addspell <runtime FormID>`, activate it, and verify the Aspect is toggled on. Natura has another same-named ability spell ending in `E4E`; do not add that one directly. Confirm the record in xEdit if the console presentation is ambiguous.
2. Choose one durable humanoid target with no poison resistance and at least 10 Magicka; Viper's effect checks that Magicka threshold and damages 10 Magicka when it starts. Reload the baseline before every trial so that requirement is reset. With the Aspect off, land one normal hit from an unenchanted one-handed weapon, stop attacking, and record target Health immediately after the physical hit and again ten seconds later. This control measures health regeneration or other drift. Reload, toggle the Aspect on, repeat the same one-handed hit, and subtract the control drift from the post-hit Health change to isolate Viper's continuing poison damage. Repeat several times.
3. Reload the same baseline and repeat with an unenchanted two-handed weapon, still using normal rather than power attacks. Natura's Viper perk multiplies Viper's Bite by 1.5 when its caster has a two-handed weapon equipped. With correct caster ownership, the drift-corrected poison loss should rise from roughly 15 total Health over ten seconds to roughly 22.5 before the same difficulty and resistance multipliers. If the struck target is incorrectly treated as the caster, that player-equipment multiplier will not appear. Compare the ratio rather than raw totals, confirm the player never receives the poison, and repeat once after a cell change, save, and reload.

If Vokrii is installed, add a conditional coexistence regression. Resolve **Crater Maker** and **Spitting Cobra** with `help "Crater Maker" 4 PERK` and `help "Spitting Cobra" 4 PERK`, then add their exact results with `player.addperk <runtime FormID>`. Use this documented pair only if forward dagger power attacks register reliably with the current VR locomotion/control stack; otherwise record the limitation and choose another overlapping pair covered by the installed compatibility patch.

From a baseline save, use the same unenchanted dagger and target for at least ten single-hit trials with the perks absent and ten with them present, reloading the baseline between sets. Select the target in the console and record Health immediately before and after each hit; also record visible or active proc effects. This is a regression smoke test, not proof from one animation. The Natura proc and the one intended Vokrii result must be able to coexist, with no repeated evidence of a doubled Vokrii result or suppressed Natura proc.

Treat any of the following as a failed configuration: Viper's Bite never appears across repeated valid hits, its two-handed poison-only loss does not show the expected 1.5 ratio, the player receives its continuing poison instead of the struck target, only one mod's valid effect can ever fire, results consistently indicate a doubled Vokrii effect, or an effect remains stuck. Re-check the Poached INI and verified plugin conflicts before changing records.

## Acceptance gate

The build is ready for a longer playtest only after all of these are true:

- All seven rows pass twice from a new test character.
- The mandatory Natura/Poached smoke test passes. If Vokrii is installed, its conditional coexistence regression also passes with no observed missing or duplicate proc.
- Two manual save/reload cycles and one complete desktop exit/relaunch succeed.
- Poached Bugs VR and Skyrim VR ESL Support logs contain no initialization failure.
- A 30-minute mixed indoor/outdoor combat session completes without a new repeatable crash.

Until that gate is complete, describe the package as **built and statically validated, not playtested**.

## Reference pages

- [Natura 4.0.5](https://www.nexusmods.com/skyrimspecialedition/mods/77826)
- [Poached Bugs VR 0.6.0](https://www.nexusmods.com/skyrimspecialedition/mods/107053)
- [Poached Bugs VR settings and source](https://github.com/RafearTheModder/PoachedBugsVR)
- [Vokrii - Scrambled Bugs Compatibility 1.0.1](https://www.nexusmods.com/skyrimspecialedition/mods/52631)
- [Skyrim VR ESL Support 1.3.2](https://www.nexusmods.com/skyrimspecialedition/mods/106712)
- [VR Address Library for SKSEVR](https://www.nexusmods.com/skyrimspecialedition/mods/58101)
- [Engine Fixes VR](https://www.nexusmods.com/skyrimspecialedition/mods/62089)
- [Official SKSE downloads](https://skse.silverlock.org/)
