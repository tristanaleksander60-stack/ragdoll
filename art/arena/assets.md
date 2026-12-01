# Arena assets (found by ChatGPT for the owner, 1 Dec 2026; NOT yet checked in Studio)

The build session must, for each one:
1. Insert it into `ServerStorage/ArenaAssets` (`insert_asset`).
2. Run the malware pass: list every Script/LocalScript/ModuleScript and **delete them all** (props need no scripts); check for `require(<number>)`, `getfenv`, `loadstring`, `HttpService` and hidden parts far away.
3. Check the size and triangles.
4. **Remind the owner to save the place.**

If an asset fails, take the next option from the list, or build that prop from parts.

## Models: top picks (alternatives in brackets)
| # | What | Id | Note |
|---|---|---|---|
| 1 | Chain-link fence | 13980331095 (10121570693, 6182599270) | no ratings: check it |
| 2 | Park bench | 5708639035 (6032696211) | 238 tris |
| 3 | Basketball hoop | 10050968063 (508001447) | 628 tris |
| 4 | Christmas tree | 67187806 (Roblox, safe) | 8406615413 has a script for its colour lights: delete the script and light it ourselves |
| 5 | Brownstone facade | 1278960416 | 94 %: the main backdrop |
| 6 | Street lamp | 11146095708 (383275076) | |
| 7 | Trash can | 9732471425 (16370815905); fire hydrant 107841669646544 | the hydrant has 1 script: delete it |
| 8 | Snow pile | 15752751234 | 187 tris |
| 9 | Low-poly cars | 5461597755 | 12.6k tris for the pack: use 2-3 cars at most |
| 10 | Bus stop | 8690810714 (4987899016) | |
| 11 | Christmas lights | 8298628067 | 2637915568 has 15 scripts: avoid it |
| 12 | Boxing ring (THE PIT, v1.1) | 10180381437 | **135 scripts: high risk**; insert only in v1.1, strip every script, or build the ring from parts |
| 13 | Punching bag | 4501933551 (546156533) | the lesson yard |
| 14 | Gold belt | none found | build it from parts (a gold band with a plate), or use the ChatGPT art as a decal |

## Sounds: audition each in Studio (public? does it play?); a private or blocked sound is replaced by one from the Roblox library
| Use | Id(s) |
|---|---|
| Punch hits (rotate) | 110024396934410, 132504023010884, 83401611475510 |
| Heavy hit / kick | 137499859855978 |
| Slam | 9119060148 (Pro Sound Effects, safe) |
| Whoosh | 137081214744553 |
| Bone crack | 91341802902079 ("meme": check it is not too loud or odd; it must be cartoon, not gory) |
| KO bell | 6810760581 |
| Crowd | 7755719721, 9114015257 (Pro Sound Effects) |
| Parry | 74202692221570 |
| Cash | 6787582810 |
| UI click / pop | 113397864512278, 6042053626, 112418678933929 |

## Animations
- 72490332630186 "Combat Animations R15" (@f0xhd09): **uncertain**: Roblox only lets an experience play animations owned by the experience owner (or Roblox).
- **Test:** insert it, load one of its Animation ids on a rig in Play by the owner. If it does not play in our game: use our own KeyframeSequences (ARENA_PLAN v3, point 2), which the owner saves to Roblox.

## The art (ChatGPT, one sheet image)
- The owner's sheet holds every picture we need: 3 thumbnails, the icon, the 5 badges, 6 gloves, 4 KO FX, the frames, the round button and 8 HUD icons, plus titles and text.
- **It must be cut out:** ask ChatGPT for each as **its own file** (a PNG with a transparent background, the sizes in the prompt).
- Save them here as `thumb_a/b/c.png`, `icon.png`, `badge_schooled.png`, `badge_outcold.png`, `badge_finish.png`, `badge_onfire.png`, `badge_belt.png`, `glove_tape/red/ice/gold/xray/candy.png`, `kofx_stars/bones/flatline/bell.png`, `frame_film.png`, `card_common/rare/epic/legendary.png`, `btn_round.png`, `hud_shop/bag/daily/party/pit/fist/camera/gear.png`.
- The build session uploads them (`upload_image`) and puts them in the UI.

## Store text (ChatGPT's, ready)
- **Title:** "RAGDOLL FIGHTS 🦴 [🎄 XMAS]"
- **Event titles:** "CHRISTMAS UPDATE", "RANKED: COMING SOON", "XMAS REWARDS WEEK", "WINTER ON THE BLOCK", "??? SUNDAY TEASER"
- **Fix in its controls text:** our slam is Q on PC (not E: E is kick) and Y on the pad; dodge is Space / A; elbow R / X; kick E / B.
