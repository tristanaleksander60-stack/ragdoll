# THROW DOWN (Roblox ragdoll fighting game; was Ragdoll Fights / Anatomy / Havoc until 7 Dec 2026)

Studio place "THROW DOWN", placeId 126037745825106, universe 10774775314. Branch `release`. Talk to the owner in **Danish, short and plain**.

## How every session runs
- **The owner types `/klar`** (or runs `/loop 1m /klar`). Read `docs/RUN.md` first: THE ORDER (top to bottom, only the NOW item until its DONE LIST is ticked), THE 6 RULES and the INBOX. Follow `.claude/commands/klar.md`. Never stop, never wait for the owner. After each item, the gate and one line "Klar: tryk Alt+P". The details for each item are in `docs/ANATOMY_PLAN.md`; the leader's reference pictures are in `art/reference/`. Old plans (`docs/RUN_ARCHIVE_29NOV.md`, OVERVIEW, NOW, V8/V9 plans) are history: grep them, never work from them.
- **Who fixes bugs:** the PC session owns every bug end to end (reproduce, measure, cause, fix, prove). A cloud session writes the owner's reports into RUN.md's INBOX and THE ORDER.
- **No patch stacking:** a new switch names what it replaces; replaced paths are deleted once proven. (V7 is OFF for good: the skin did not follow the bones; V7-2 was measured not worth it.)
- **The owner tests (29 Nov 2026):** Claude never starts Play. Build the whole item, check it without Play (compile in Edit, grep, read the diff against the references), push, and give one short Danish test list (what to press, what to see). The owner's screenshots are the captures. Details: RUN.md "THE WAY WE WORK".
- **Publishing:** the PC cannot save or publish (saving makes it live). After each finished item it passes the gate and writes "Klar: tryk Alt+P (vX)"; the owner publishes both places. **Never restart or shut down old servers.**
- **Cost:**
  - read only what you need (grep first);
  - small steps;
  - subagents only when the owner says so (he said so on 28 Nov for: the `quality-score` skill per item, `lihfolk-lookup`, parallel model work, and one `council` before the final message);
  - multi-agent workflows only on "ultracode".
  - Where `docs/MASTER_PROMPT.md` says otherwise, these owner orders win.
- **After each task:** commit and push `release`, update `docs/NOW.md` (done / left), and add one line to `docs/HISTORY.md` only if a future session needs it.

## Code
- **Synced into Studio** by Script Sync (when it is off, put the scripts in through the Studio MCP and check them by checksum):
  - `ServerScriptService/Server/` (systems in `Systems/`, tests in `Tests/`);
  - `ReplicatedStorage/ReplicatedStorage/Shared/`;
  - `StarterPlayerScripts/StarterPlayerScripts/Client/`.
- **Files:** `X.luau` = ModuleScript, `.server.luau` = Script, `.local.luau` = LocalScript. `--!strict`. Tuning numbers live in `Shared/Config`, new behaviour goes behind a Config switch, and the server decides.
- **Remotes:** every remote goes through `Net` with a validator and a rate limit.
- **Models:** imported models live only in the place file (ServerStorage `V3Assets`, `V3Packs`, `N7Assets`). Remind the owner to save the place. Malware pass on every Creator Store insert.
- **Roblox knowledge:** the LihFolk vault `C:\Users\tristan\LihFolk-Vault-V2` (grep `INDEX_SLIM.md` / `SYMPTOMS.md`, read the `tldr:start` blocks). Study what the big ragdoll games do (Hyper Realistic Ragdoll, Ragdoll Engine, Bloody Ragdoll Physics, Fling Things and People).

## Owner decisions (current)
- Purple blood on (`Config.BLOOD = "purple"`), severing off, toy gun names, kid-friendly tone. Maturity questionnaire: being redone (see NOW.md).
- Own lab per player (others hidden), shared plaza, friends by invite. GOD MODE free during the beta.
- No background music. No rewards for likes or favourites. No free-form text in the world. Nothing from TikTok LIVE is saved.
- Never: write to live DataStores beyond the game's own saving, force-push, publish a gate failure, or delete owner content without a backup.

## Money (live ids)
In `Shared/Shop.luau`, `Shared/Events.luau` and `Shared/Badges.luau`. GOD MODE pass 2093692966. The owner creates new products and passes on the Creator Hub and sends the ids.

## Where to look
- **History** of every system and decision: `docs/HISTORY.md` (grep it).
- **Release steps:** `docs/RELEASE.md`. Codes: `docs/CODES.md`. Physics: `docs/PHYSICS.md`. Store text: `STORE_TEXT.md`. Trailer: `docs/TRAILER.md`.
