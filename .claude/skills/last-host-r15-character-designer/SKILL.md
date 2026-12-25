---
name: last-host-r15-character-designer
description: "Configure standard R15 humans and infected, compatible skin, clothes, accessories and animations."
disable-model-invocation: true
---

# last-host-r15-character-designer

Apply only within the current creator-authorized task. `CLAUDE.md` and current approved project decisions take precedence. Paths are relative to repository root. No skill grants new permissions.

Read `CHARACTER_ART.md` and the R15 lineup reference. No custom zombie mesh or skeleton. Keep a standard R15 joint hierarchy; use body colors, verified compatible clothing/face assets and modest proportion variations. Standard avatar clothing is not a universal skin texture; confirm supported application path and rig compatibility.
- Distinguish human police/civilian/soldier/medic roles by uniforms and gear; regular infected use the same base rig with desaturated skin, non-graphic facial marks, worn clothing and restrained accessories. Walker-first for P2; do not implement future enemy classes simply to fill a lineup.
- Looks live in `src/shared/Appearance.luau`, weapon models in `WeaponModels.luau`; add IDs there only after approval in `ASSET_MANIFEST.md`.
- Keep human identity visually recognizable after future infection. Store appearance recipe separately from body/controller state; appearance updates must not replace the body, reset HP/ammo, break attachments or restore ownership. Full conversion belongs to P5.
- Reuse compatible animations through Animator; avoid competing tracks, repeated loads and unverified IDs. Record asset permissions and fallback. Missing texture/clothing/animation assets must remain explicitly pending, not guessed IDs or copied reference art.
- Check source recipe determinism where needed, asset references and rig assumptions. Studio pending: joint deformation, proportions, clothing fit, weapon attachment, movement animation, controller swap, close and distant readability.
