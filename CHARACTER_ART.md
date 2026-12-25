# LAST HOST — R15 character and infected visual specification
v1.1 · Pre-production. Creator confirmed ordinary R15 zombie models and skin differentiation; visual variants below are original proposals for implementation.

## 1. Rig policy and what “skin” means
Use standard Roblox R15 base rigs, with consistent rig structure, standard joints/attachments, humanoid-compatible movement and shared animation sets. Do not create custom zombie meshes, custom skeletons, or require an external 3D character modeling workflow. Humans also use compatible R15. A skin is an appearance configuration: body colors, approved face/body texture where technically supported by the chosen R15 body, clothing (classic shirt/pants where suitable), limited compatible accessories and approved scale variations. A Roblox texture cannot be assumed to map onto every body package. Verify UV/template compatibility, permissions and how the selected rig applies clothing/face assets. For base rig without compatible custom skin texture, use body colors and classic clothing plus simple approved face assets; record any required manual asset upload or inspection. No invented asset IDs or assumed access to private animations. Do not copy the reference game's outfits or faces. `visual_references/05_r15_lineup.png` is a flat schematic of proposed appearance, not a mesh or skin texture.

Keep body identity, health, ammo, equipment, infection and current physical state tied to the actual server-authoritative body throughout possession. Appearance is presentation, not an ownership mechanism. Use an appearance ID and variation seed rather than randomizing every transfer. Never change HumanoidDescription/reapply the whole character during a possession transaction merely to recolor it. If an appearance operation would replace parts, invalidate joints or alter state, isolate it from transfer and test explicitly. Infection conversion is a once-only server transition; retain recognizable outfit, body ID and permitted physical state according to infection rules, including original role. No duplicate NPC, uncontrolled respawn or silent conversion of a player-controlled host. Keep collision sizes consistent unless an approved variant genuinely needs different navigation/hit validation.

## 2. Human role silhouettes
Each role is distinguishable by silhouette, outfit and gear even if viewed from behind. Natural skin tone diversity for humans; do not equate any real ethnicity or disability with infection. Use fictional non-branded uniforms. Prototype first: police, soldier and civilian (proposed; P1 may use fewer). The original host class stats remain in the master handoff and are draft balance, not visual rules.

| Role | Clothing palette / silhouette | Distinguishing elements | Infected adaptation |
|---|---|---|---|
| Civilian | Muted gray, cream, denim, burgundy, olive street wear | Basic jacket, shirt, trousers, light shoes; occasional backpack | Same outfit shape, faded colors, dirt, asymmetric distress |
| Police | #34475B navy + #B7BFC3 trim | Utility belt, dark pants, fictional badge/shoulder patch | Dull navy, damaged sleeve, recognizable patch silhouette |
| Soldier | #5B6551 olive + #827C62 utility | Tactical vest, boots, optional helmet, pouch | Stained olive, faded vest; gear still identifies origin |
| Medic | #B5BCB4 off-white/gray + muted teal | Medical satchel or armband with fictional symbol | Off-white fabric discoloration, satchel, no blood-heavy detail |
| Sniper | #59625A gray-green | Compact hood/cap, lean clothing, long weapon when equipped | Same hood/vest silhouette; fast enemy variant only if mapping approved |
| Heavy soldier | #41484A dark gray + olive | Larger armor shape, reinforced shoulders and boots | Recognizable armor; rare Brute candidate only after P5/expansion balance |

Avoid accessory clutter: proposed 0–2 visible accessories for ordinary crowds, 1–3 where role demands; prefer clothing details over layered geometry. Hats/vests/hair should not obscure cyan outline or face identity. Make decorative accessories massless/non-colliding as appropriate, no unexpected ray blockers. Weapon attachments/visibility and ownership remain server validated and compatible with R15.

## 3. Infected archetypes
| Type | Primary visual concept | Movement signature | Appearance details | Scope |
|---|---|---|---|---|
| Walker | Ordinary recognizable person with infected skin | Uneven shamble, slight head tilt, readable wind-up | Ash/olive skin, dull eyes, faded outfit, occasional dirt patch | P2 first enemy; multiple outfit colors if permitted |
| Runner | Same R15, lean/forward silhouette | Quick strides, abrupt but telegraphed acceleration | Pale desaturated skin, darker facial/neck mottling, lighter clothing | P5 planned; no custom mesh |
| Brute | R15 heavier silhouette, armor/utility accents | Deliberate heavy steps, broad telegraphed swing | Broader approved proportions or bulky clothing, muted gray-green skin | P5 planned; check scale, door clearance and hitboxes |
| Screamer | Distinct upper-body pose and face contrast | Head/torso recoil, readable wind-up and call | Pale gray skin, dark collar/facial shading; optional torn service uniform | P5 planned; audio cue beats geometry |
| Patient Zero | Proposed distinctive modified R15, not a new model | Clear boss phase posture and attack telegraphs | Unique approved outfit/skin palette, restrained accent, silhouette | P5; no custom mesh without creator approval |

Do not use blood-soaked bodies, exposed organs or graphic wounds; use stylized discoloration, dirt, worn fabric, subtle cracks/patches and non-graphic infection marks. No real-person faces or branded clothing. Distinguish type via multiple cues (movement, shape, gear, sound), not color alone. Brute scale proposal only: test modest scale changes with actual R15 body and animation; if unsupported use clothing silhouette and posture, not custom geometry or misleading hitbox. Boss must not depend on expensive bespoke model.

## 4. Skin and clothing recipe
Palette for infected discoloration (authoring swatches, adjust in Studio): ash olive #9AA18B, cool gray #9CA8A9, dull beige #B0AA91, muted gray-brown #817F70, desaturated moss #7D8976. Add small darker shading accents #646C63 and eye accent #C5C8B4. Maintain diversity and readable face contrast; avoid global green tint. No glowing neon eyes on every Walker; reserve special emphasis for genuinely distinct threats if later approved.

A variant has stable `AppearanceId`, role origin, archetype, body color palette, compatible clothing IDs (or local source paths before upload), face/skin choice, approved accessories, optional scale configuration, animation set, source/licensing record and fallback. Example P2 draft IDs `WALKER_CIV_A`, `WALKER_CIV_B`, `WALKER_POLICE_A` are symbolic, not actual asset IDs. Variation selection is seeded on spawn or conversion; do not re-randomize on stream-in or possession. For each variant inspect torso/back, sleeves, leg seams, face and silhouette at gameplay camera distance. Distressed clothing should look like the original role, with controlled localized wear rather than uniformly dirty noise. Prefer a small curated set reused across crowds. Full target 5–8 skin/facial variants, 10–15 civilian outfits, 5–8 service uniforms, 3–4 damage variants, 3 severity appearances, 3 body proportion sets, 8–12 accessories (all provisional; not P2 content quotas). Do not generate/export Roblox template textures without checking permitted template/UV and upload workflow. Use original source art or properly licensed assets only.

## 5. Infection appearance and continuity (P5, not P0–P2 except state field)
| Infection state (master draft) | Appearance | Player feedback |
|---|---|---|
| 0–24% | Original outfit and skin | Ordinary status |
| 25–49% | Optional slight desaturation/dirt | Clear status, no heavy blur |
| 50–74% | Subtle fatigue and visible muted marks | Stamina warning |
| 75–99% | Stronger non-graphic discoloration, tired posture | Critical infection + escape/treatment cue |
| 100% | Converted infected variant based on origin | Once-only conversion; explicit emergency rules |

Do not assume a material effect alone changes gameplay state. Server decides status, clients display it; possession does not reset infection or reroll appearance. If current R15 customization is not supported, preserve role identity through outfit/color fallback and record needed manual work. Future infected mapping, boss role, severity balance remain provisional. No new custom mesh required for shelter conversion.

## 6. Animation plan
R15-compatible animation set with sensible transitions: idle, walk, run, turn, aim, fire, reload, interact, melee, stagger, fall/death (stylized), and optional host-specific ability. Walker: slow weight shift, irregular shamble with stable root, short telegraph before attack. Runner: lean and fast steps, readable wind-up. Brute: wide stance and clear slow wind-up/recovery. Screamer: readable head/arm pose and audio before call. Human AI uses shared locomotion/weapon presentation; possession changes controller not rig or outfit. Avoid conflicting tracks and stale AI callbacks, root-motion-driven unintended teleport, per-frame animation polling or expensive ragdolls. Gameplay timing and hit confirmation remain server-authoritative; animation markers can trigger local presentation, not grant unvalidated damage. Use accessible compatible animations or default placeholders in cloud; document missing IDs/ownership/permissions. Actual blending, foot sliding, reload alignment, attack readability and network replication require Studio review. Do not claim animation quality from static asset existence.

### Implemented in P2-VISUAL-01 (unverified in Studio)
`src/shared/Appearance.luau` holds 17 looks, separate from class statistics. A look has an `AppearanceId`, class, original role, colors, worn pieces, posture and an empty slot for approved clothing and face IDs. The body keeps its ID as an attribute through possession, waiting and death.

| Class | Looks | Recognizable by |
|---|---|---|
| Police officer | 2 | Navy uniform, belt with holster and radio, shoulder patches; cap or tactical vest |
| Soldier | 2 | Olive uniform, helmet, vest with pouches; one with a backpack |
| Civilian | 4 | Varied jackets, hair, skin tones and shoes; one with a cap |
| Walker | 9 | Gray-green or pale skin, sunken eyes and mouth, torn and stained clothing, head tilt and stoop: 6 civilians, 1 officer, 1 soldier, 1 medic |

- Pieces are native parts welded to R15 limbs. They have no weight, collision or hits, and give no armor.
- Every human look names the infected look it would become (`infectedLook`). Nothing uses it yet; infection stays in P5.
- **Not final quality:** these are layered native parts, not textured clothing or designed faces. They need approved clothing, face and hair assets, and a check in Studio of fit and joints. Head pieces assume a visible head of 1.2 studs.

`src/shared/WeaponModels.luau` holds the pistol (8 parts), assault rifle (12) and shotgun (10). There is still no two-handed grip or hold pose.

## 7. P2 acceptance and manual tests
- Three role/appearance samples if feasible, at least two visually distinct Walker outfits; skin and clothing clearly differentiate without new meshes; fallback marked if assets unavailable.
- Compare player and AI view from front/back and at third-person distance; ensure outline/targeting not obscured by accessories.
- Verify every transfer retains rig, body identity, existing physical state, equipment, appearance, no clone; former host resumes AI only once. Verify emergency transfer separately.
- Verify actual collisions, animation/grip, hitboxes, door navigation, silhouette visibility and mobile readability. Measure active Humanoids, animation tracks, accessory count and texture/mesh memory. R15 alone is not proof of performance.
- No new art asset is approved in this bundle. Record permission, source, asset IDs, variations and test evidence in `ASSET_MANIFEST.md` when acquired.
