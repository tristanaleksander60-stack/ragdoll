# ANATOMY PLAN: Ragdoll Anatomy up to the level of the big games (owner 29 Nov)

The owner, 29 Nov: "We get dislike after dislike. Our ragdoll looks like the Michelin man; they must look like the very big games. We must have gore on again, the 4 limbs. A deep plan for how we pull Ragdoll Anatomy all the way up, on every parameter."

Reference (the owner's screenshot): **Superpower Ragdoll Physics**, 79 %, 10.2K active, **Maturity: Mild**, a blood drop in its title. Its look is the CLASSIC Roblox blocky grey body with a smirking face, rendered glossy on the store page.

This plan comes FIRST in RUN.md NEXT WORK. The klar.md rules apply: no stopping, no circles, captures, quality-score 9+, and the Alt+P line every 3-5 items.

---

## 0. The decision on gore (read before anything is built)

Roblox's content maturity rules (Creator Hub "Content maturity"; check the current page and `lihfolk-lookup` before building, they change):

| What | Label | Who can play |
|---|---|---|
| Heavy UNREALISTIC blood (not realistic red: purple, cartoon), repeated mild violence | **Mild** | everyone 9+ (our players now) |
| LIGHT realistic (red) blood, moderate violence | **Moderate** | 13+ |
| Dismemberment, severing, decapitation, mutilation, heavy realistic blood | **Restricted** | ONLY age-verified 18+ |

**So severing the 4 limbs = Restricted = 18+ with ID only.** Almost all our players are kids on phones; a Restricted game loses them and its ads. This is the owner's call, so the plan builds all three levels behind ONE switch:

```
GORE_LEVEL = "mild_heavy" | "moderate" | "restricted"
```

- **Default `mild_heavy` (cloud's recommendation; it keeps every player):**
  - LOTS of blood, in an unrealistic colour (purple, as now; or another bright non-red if the owner wants);
  - big sprays, pools, splats on walls and floors, trails when dragged, wet limbs;
  - holes, bruises, broken limbs that hang wrong;
  - no severing, no meat.
- **`moderate`:**
  - red realistic blood, but light;
  - the rest as mild_heavy;
  - 13+ only.
- **`restricted`:**
  - the 4 limbs and the head can come off (the old SEVERING path, rebuilt on the new body);
  - heavy red blood;
  - 18+ ID-verified only. Only if the owner writes "restricted".

The maturity questionnaire must match the level that goes live (owner step in the final message).

---

## 1. The body: from "Michelin man" to the genre's look (the biggest change)

**Cause of the look:** the v6 SmoothBody is a round, thick skinned mesh (SMOOTH_BODY_V6). The big ragdoll games (Ragdoll Engine, Hyper Realistic Ragdoll, Bloody Ragdoll Physics, Fling Things and People, Superpower Ragdoll Physics) use the CLASSIC Roblox blocky body: separate box parts, R15 (upper and lower arm and leg, hands, feet, two torso parts) or R6, grey, with a Roblox face.

**Why the blocky body fixes more than the look:**
- **The drawn body IS the physics body.** The v6 skin is drawn 0.4-0.5 studs off the physics parts. That one fact caused a whole family of bugs that came back again and again: holes off the skin, plasters poking through, bandages in the air, phones and newspapers out of the hand, X-ray bones off, heads off the neck when walking. On the blocky body there is no drawn layer, so all of those go away for good.
- **Phones get much faster.** No skinned mesh to drive every frame (SmoothBody `drive()`, PHONE_SKIN_TRIM, FAR_RATE and the like all go). The heaviest per-frame client cost is gone.
- **Gore is simple and proven:** decals and parts on box parts.

**Build (`BLOCKY_BODY`, it replaces SMOOTH_BODY / SMOOTH_BODY_V6; no patch stacking):**
1. **The body:**
   - Roblox's classic R15 blocky shape (Roblox's own Block body parts, or plain parts at the R15 Blocky sizes), light grey.
   - A Roblox face decal from the catalogue. One face set; the existing FACE_LIFE expressions are mapped to faces.
   - Optional per-body shirt colours later.
   - Keep the joints and constraints ActiveRagdoll already uses (BallSocket, AnimationConstraints).
2. **Every attachment directly on the parts** (holes, plasters, bandages, bruises, props in the hand, X-ray bones). Delete the stick/drive path and the drawn-axis maths once proven (RUN.md 4.3).
3. **X-ray:** the glass shell becomes a slightly bigger transparent copy of each box part with a blue edge; the chalk bones inside are the same meshes, now centred in the parts.
4. **Measure:**
   - phone FPS (A06 profile, 9 and 18 bodies) before and after;
   - the client script time.
5. **Captures:**
   - the store-page angle: a hero shot like the owner's screenshot;
   - walking, standing, a hit, KO, CPR, X-ray, plaster, bandage, a phone in the hand;
   - quality-score 9+ against the screenshot's look.
6. **Turn off and delete:** SmoothBody v6 and its assets once BLOCKY_BODY is proven (keep a backup of the v6 asset ids in HISTORY.md).

---

## 2. Gore (at the chosen GORE_LEVEL, default mild_heavy)

1. **Per hit, by weapon class** (Bones.CLASS already has the classes):
   - a spray from the entry point along the round (pistol small, shotgun wide, sniper a long jet);
   - an exit spray where it goes through;
   - a splat decal on the surface behind (wall, floor, car), up to N per body, pooled.
2. **Holes:** the entry hole on the part where it hit, with a wet rim. A drip that runs DOWN the part with gravity (the part's down, live).
3. **Pools:**
   - a KO'd body grows a pool under the torso over 6-10 s (a flat decal that scales);
   - a dragged body leaves a smear trail;
   - pools fade after 60 s; at most 6 on a phone.
4. **Wet limbs:** a part hit 3+ times gets a darker, glossy "soaked" look (colour plus material).
5. **Blood loss:** VitalsService blood already exists. Low blood = pale face, slow, stumbling, then a collapse.
6. **Broken limbs (all levels):**
   - at BROKEN the joint's limits open past normal, so the limb bends the wrong way and dangles;
   - the body holds it with the other hand (Mood);
   - a broken leg = limping or crawling.
7. **Only at `restricted`:** the 4 limbs and the head can come off after enough damage to that joint. The part flies off with a spray, and a stump decal appears on both sides. (The old SEVERING code, moved to the blocky parts.)
8. **Phones:** a particle budget (sprays at half count); decals pooled; nothing per-frame in Lua.

---

## 3. Anatomy (the name of the game)

1. **Bones under the skin, every one:**
   - limbs (done: chalk, glass pieces, glow after 3 shots);
   - torso (TORSO_CHALK step 1 done; step 2: separate ribs, sternum, collarbones, shoulder blades, vertebrae, pelvis halves; each with its own integrity);
   - skull, jaw.
2. **The HIT CARD in X-ray on PC** (the phone stays clean): the bone name and its stage, e.g. "Left femur: SHATTERED".
3. **Organs (Mild-safe, cartoon):**
   - in X-ray a simple heart, lungs and stomach glow in the chest;
   - a hit there changes the reaction: heart = instant KO, lungs = coughing and slow, stomach = doubled over.
4. **"Anatomy" moments the store page can show:**
   - the X-ray freeze-frame on a KO (0.4 s slow motion with the skeleton showing and the broken bone flashing);
   - a "BONES BROKEN: 7/206" counter per body.

---

## 4. Feel (how the big games feel)

1. **Animated until hit, physical after** (ActiveRagdoll does this):
   - light hits stagger (one step back, a hand to the spot);
   - heavy hits go limp at once;
   - falls with protective arms out (Euphoria style);
   - writhing on the ground when hurt but not KO.
2. **Every hit is felt:**
   - a sound by the surface and the bone (crack, crunch);
   - a 30-60 ms hit-stop on heavy hits;
   - a small camera kick;
   - the gore from section 2.
3. **Get-ups** in 2-3 ways (push-up, roll, using a wall) and failed get-ups when a leg is broken.
4. **Grab, carry and throw** with weight; the blocky body flops better.

---

## 5. Store page and the first 60 seconds (where the dislikes come from)

1. **Icon and 3 thumbnails in the genre's style:**
   - the glossy 3D render of OUR new blocky body, as in the owner's screenshot;
   - one hook each: X-ray bones breaking / the blood spray / a flying KO;
   - the prompts in `docs/CTR_PROMPTS.md`, updated to the blocky body and the GORE_LEVEL look.
   - The owner makes them and tests them with Roblox's thumbnail experiments.
2. **Title:** "Ragdoll Anatomy" plus one emoji (the game has blood now: a blood drop like the reference; at mild_heavy it is unrealistic blood, which is allowed).
3. **Description:** ONE hook line first ("Break every bone. See it in X-ray."), then 4 short lines. Only what is live.
4. **The first 60 s on a phone** (RUN.md NEXT WORK 1b):
   - a body walks up, SHOOT pulses, the first tap hits with a spray and a crack;
   - the X-ray flash on the first KO;
   - the next goal within 2 s of it.

---

## 6. Order for the PC (each a batch: build, capture, score 9+, then the Alt+P line)

1. **A. BLOCKY_BODY** (section 1), with the phone FPS before and after. The biggest change: everything else is built on it.
2. **B. GORE_LEVEL mild_heavy** (section 2, items 1-6 and 8).
3. **C. The first 60 s** (section 5.4, RUN.md NEXT WORK 1b) on the new body.
4. **D. Feel** (section 4).
5. **E. Anatomy** (section 3).
6. **F. Store page texts and the new CTR prompts** (section 5.1-5.3). The owner makes the images.
7. **G. Only on the owner's word:** `moderate` or `restricted` (section 2.7) plus the questionnaire.

**Measure after each live build** (tools/SessionReport, per build and device):
- the like ratio (the owner pastes it);
- the share of phones that leave within 60 s;
- the median minutes;
- FPS p5 on phones.

Write the numbers in RUN.md and pick the next batch by the biggest loss.
