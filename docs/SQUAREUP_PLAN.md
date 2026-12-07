# Fight feel like SQUARE UP (plan, 7 Dec 2026)

**Status 7 Dec:** the owner said "GO, start med A". Part A (RAG2, HIT2, SLAM2) is built and in Studio; every changed file compiles and matches by hash. The owner tested A and said "start med B".

**Part B (KO2, FINISH2)** is built and in Studio; compiles, hashes equal, NOT play-tested. The KO picture is Client/Arena/ArenaKoLook, the KO camera ArenaSlamCam.knocked / foot / finished. One stomp finishes; a player who mashes is up after 1.8 s, one who does not after 3 s, a bot after 4 s; a bot waits 1.8 s before it stomps a player. Closed eyes work only on faces that can move (FaceControls), not on the bots' painted faces. The grain is Roblox's own rbxasset noise picture. The owner went on to C without reporting a fault in B.

**Part C (REPLAY, sound, phones)** is built and in Studio; compiles, hashes equal, NOT play-tested. In Edit, on a temporary figure, the replay copy's limbs and hair landed exactly where they were recorded; the cameras, the colours and the phone speed have not been seen. Client/Arena/ArenaReplay: about 3.3 s after the finish, new body at 3.7 s (T.REPLAY_RESPAWN) or on a tap (intent SkipReplay, ArenaCombat.skipReplay). Sound: ArenaFx.muffle and the `dry` sounds (heart, deep hits), made from sounds the game already had. Phones: 20 recordings a second, copies without shadows or physics, no blur under 40 fps. Not made: the cash that flies in their replay. The goal of at most 2 fps lost is not measured yet.

What part A does differently from the plan below:
- The knees and elbows were fine: the rigs' own sockets have correct limits and friction. The likely cause of the stiff body is that a knocked-out body kept its joints' turning strength (AnimationConstraint MaxTorque 3000). It is now T.RAG_TONE (0). Read from the docs, not proven by a physics test.
- Bodies stay server-owned. Client ownership (smoother on phones) was not done: too risky without a Play test.
- Torso weight and ground friction are unchanged; the hit-stop is the one that was there.
- Never run workspace:StepPhysics in this Studio: the call timed out and Studio came back with a new id.

Owner: "Alt gameplay skal opgraderes, vi skal have nøjagtig samme physics som SQUARE UP. Gå i dybden med KO og Finish, Slør osv."

## Where the numbers come from
- Read frame by frame from one public gameplay video (youtube XvanHIO_LU8, 720p, third-party player) and the owner's three screenshots. Times are +-0.07 to 0.15 s.
- Their code, damage numbers, joint settings and network setup cannot be seen. Those are our own choices, tuned until the picture matches.
- Our own code, art and sounds. None of their assets.
- The wiki (squareup.wiki) is fan-made: yellow bar = guard, green = stamina, a knocked down player is finished with a stomp. It has no physics numbers.

## Their KO by slam, then the finish (video 632.6-640.5 s, the victim's screen)
| Time from the grab | What happens |
|---|---|
| 0.00 | Grab. The camera cuts at once from first person to a low third-person shot. The attacker's screen does the same (92.6 s) |
| 0.0-0.85 | Lifted over the head and thrown down; the attacker goes down with the body to one knee |
| 0.85 | Impact: black and white, very high contrast, film grain, dark edges, white sparks; about 0.3 s |
| 1.15 | One or two frames in full colour, then the colour drains in about 0.2 s to warm grey with soft brown-red edges |
| 1.1-1.7 | Camera straight over the body: flat on the back, arms out, eyes closed, cracks under it. HP bar gone, cash stays |
| 1.7-2.0 | The camera sinks to a low shot along the ground |
| 2.0 | The finish lands: black and white again, about 0.15 s. One finishing hit is seen, about 1.15 s after the KO |
| 2.15 | REPLAY: cut to a side camera, HUD off, a small red REC sign. Starts strongly blurred, sharp after about 0.35 s. Cash flies |
| 2.5-3.25 | The whole slam again at about normal speed |
| 3.25-4.0 | At the impact the camera jumps close and time almost stops; the hurt body part glows yellow |
| 4.0-4.65 | The body falls loose, the foot comes |
| 4.65 | White flash (1-2 frames), then a frozen black and white still with the hurt part in yellow; about 0.65 s |
| 5.35-5.8 | Back over the body from above, grey (the owner's screenshot) |
| 5.8-7.7 | Up to the map, two steps over it, down to the spawn |

## Other measurements
- Drop kick (87.3 s): dark edges about 0.3 s; the victim falls close to where they stood, lies about 1.6 s, stands at about 2.5 s. The attacker can hit the lying body.
- Knocked down and not finished (649.4-651.6 s): third person at once, camera over the body, about 1.8 s down, about 0.3 s to rise, first HUD back at 2.2 s.
- A hit taken: warm red edges for a moment, orange star sparks, the head snaps.
- Punches in a string: about 0.3-0.4 s apart.

## Ours today
- (before part A) Ragdoll (ArenaCombat 552-690): the joints keep their full turning strength when the body is down, server-owned (choppy on a phone), every part gets the same speed, and after 1 s a body that sits is snapped flat with PivotTo.
- KO launch 16-40 studs/s + 6-14 up: the body flies; theirs drops.
- The KO look: -0.4 saturation and FOV -10 for 0.6 s. Down: full grey, eyelids and blur for 2.3 s (ArenaEyes). No freeze, no grain, no replay.
- Finish: 3 stomps, up to 5 s + hold. Slam: hold 0.25 s. StompCam: side shot 0.7/1.5 s, first person only.
- The map camera after a death (ArenaRespawnCam, 2.0 s) already matches theirs.

## The work (each step its own switch in ArenaTuning, the old path deleted once the owner approves)
1. **RAG2, the body:** hinges for knees and elbows (one way only), tighter neck, hips and shoulders, joint friction, heavier torso, more ground friction, no self-tangling. The hit pushes the part it hit, the rest follows. The snap to flat goes; a soft turn settles the body on its back. Player bodies are simulated by their own client, bot bodies by the nearest fighter; the server keeps the state, checks the distance and takes it back on cheating or lag.
2. **HIT2, the hits:** KO speeds down to a drop, shorter pushes, head and chest snap to the hit side, hit-stop 0.05-0.10 s, star sparks, warm red edges when hit, dark edges 0.3 s on a drop kick. Drop kick = a real 1.6 s knockdown where the body can be hit.
3. **SLAM2:** 0.85 s from grab to ground, over the head, the attacker lands on one knee, low third-person camera for both.
4. **KO2, the picture:** impact frame, colour flash, warm grey, soft brown-red edges, camera over the body, closed eyes. Replaces ArenaEyes, OutGrey and the KO tint, so never two effects at once.
5. **FINISH2:** one stomp finishes (was 3), can come at once; knocked down and not finished = up again after about 2 s by mashing.
6. **REPLAY:** the client keeps the last 3 s of the two fighters (20-30 poses a second, only during a fight) and plays them on two local copies: blur in, side camera, close-up nearly stopped at the impact, hurt part in yellow (ours: the bone from the Bone Cam), white flash, black and white still, body from above, then the map camera. Tap to skip. The finished player sees it; the attacker keeps playing with a short 0.15 s impact frame. A red dot instead of the word REC (no-text order).
7. **Sound:** a deep hit, the sound muffled while you are down, whoosh into the replay, heartbeat. Licensed Creator Store sounds only.
8. **Phones:** grain is one tiled picture, blur only 0.35 s, replay copies without shadows and accessories' physics; low-end phones get the replay without blur. Goal: no more than 2 fps lost, measured in the owner's Play.

## Order and tests
A = 1+2+3 (the body and the hits), owner tests. B = 4+5 (KO and finish), owner tests. C = 6+7+8 (replay, sound, phones), owner tests.

## Follows SQUARE UP instead of earlier owner orders (once GO is given)
- The black eyelids (2 Dec) go. Three stomps (2 Dec) become one. No text on the screen (7 Dec) stays.

## Cannot be measured from the video
Damage per hit, how long you lie after a KO nobody finishes, the attacker's screen at a finish. A 30 s recording from the owner of each closes it; without it our own numbers stay.
