# Plan: længere session time (fra kl. 20, 1 Dec 2026)

Mål: median spilletid fra 1,8 min til 5+ min, og 5 min+ fra 22 % til 40 %+, før der købes ads igen.

## Hvad tallene siger (401 besøg, v0.84.1, 1 Dec)
- 13 % går inden 30 s, 31 % inden 60 s. Median 1,8 min. Kun 22 % bliver 5 min eller mere.
- **44 % går lige efter de første KO's** (cirka 80 s inde). Halvdelen gør det med guidens mål-linje på skærmen. Det er det største hul.
- **17 % rammer aldrig noget**, selv efter 10–17 skud.
- Dem der bliver, har prøvet 2+ lab-maskiner. Dem der går, har prøvet 1.
- Fps, butik og load er ikke årsagen.
- **Kerneårsag:** med ALL_OPEN er alt åbent fra start. Efter et minut er der intet at tjene, intet næste mål og ingen grund til at blive. De store ragdoll-spil holder på spillerne med en timer-gave, et rangsystem og en ny ting hvert minut.

## Regler for kørslen (billigst muligt)
- Én session, ingen subagents og ingen workflows.
- Grep før read. Læs hver fil én gang og lav få, store edits.
- Alt nyt sidder bag en Config-switch.
- Push til Studio via ScriptEditorService: replace, så loadstring, så længde-tjek. En `[==[`-blok må ikke starte med et linjeskift (Luau dropper det).
- Commit kun egne hunks: Config har andres ændringer, så brug HEAD-kopi plus `git update-index --cacheinfo`.
- **Live-data:** én baggrunds-læsning (`task.spawn` + `_G`), højst 300 nøgler, og ét tjek efter cirka 90 s. Ingen poll-løkker. Det sparer mest limit.

## Rækkefølge (størst effekt pr. pris først)

### 0. Måling (5 min)
Læs v0.91.1-besøg én gang og tæl to ting:
- `screen = "objective:<trin>"`: hvilket guide-trin folk går fra.
- `used["Refused:<grund>"]`: hvorfor skud afvises.

Brug svaret i trin 3 og 4. Kommer der ingen v0.91.1-data, så spring over.

### 1. Gave-timer (størst effekt, lille pris)
En synlig nedtælling "FREE GIFT in 1:59" i HUD'en. Gaver efter **2, 5, 10, 15 og 25 min** spilletid i samme besøg. Det er det mest gennemprøvede greb for session time på Roblox.
- Først: grep om det findes (gave-knap, daily chest, FREE_ULTRA_AFTER, "Play 15 minutes to unlock the Mechanical Arms"). Genbrug det, der er.
- Gaver: kun kosmetisk eller sjovt, ingen pay-to-win. ULTRA i 3 min, et event gratis, en hat eller trail, BOLTS, og de mekaniske arme ved 15 min (det står allerede i spilbeskrivelsen).
- Serveren tæller tiden (spilletid fra join). Klienten viser kun.
- Pillen er stor og tydelig på telefon og må ikke dække skudknappen.

### 2. Rang efter KO's (progression uden at låse våben)
En rang-titel over hovedet og i HUD'en, fx "Rookie → Bruiser → Wrecker → Legend".
- Hvert niveau giver noget synligt: en hat, en trail eller en farve på ragdolls.
- HUD'en viser "12/25 KOs til WRECKER".
- KO's tælles allerede (Takedowns). Rangen gemmes i profilen. Data må aldrig overskrives, kun læses og lægges til.
- Det giver et mål hvert 1–2 minut og erstatter det, ALL_OPEN fjernede.

### 3. Dødt punkt efter første KO
Lige efter første KO, dér hvor 44 % går, viser guiden én ting, der er sjov med det samme og ligger tæt på spawn (brug trin 0's svar).
- Ingen gå-mål langt væk.
- Gør hvert trin muligt på under 15 s fra spawn.
- Første trin efter KO: "THROW a ragdoll into the PRESS / CANNON" med en pil. Maskiner tæt på spawn ud fra OwnerMapPlan-koordinaterne.
- Lab-overraskelsen (LAB_SURPRISES) første gang efter 60 s, ikke 80–110 s.

### 4. Ingen træffere (17 %)
Ud fra trin 0's grunde:
- **"TooFar":** lad den første håndfuld skud nå længere for nye spillere.
- **Ingen afvisninger:** skuddene rammer intet. Hæv touch-sigtehjælpen (ASSIST_PHONE) for nye spillere i de første 60 s, og sørg for 2 ragdolls i synsfeltet fra spawn (FRONT_WAIT findes).

### 5. Gate og aflevering
- Kompilér alle ændrede scripts i Edit og tjek længder. Ingen Play og ingen save.
- Commit og push `release`.
- Kort dansk testliste og "Klar: tryk Alt+P (vX)".
- Mål igen 2–3 timer efter udgivelsen (trin 0-metoden) før ads.

## Ikke nu (dyrt eller uden data)
Kælk-spillet (SLED_CRASH) er slået fra. Ombygning af kortet. Nye våben. Flere butiks-ting.
