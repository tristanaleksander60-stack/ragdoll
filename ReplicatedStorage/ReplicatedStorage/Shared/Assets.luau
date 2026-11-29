--!strict
-- Uploaded image assets. Sources live in art/ (faces drawn by tools/make_faces.py).
-- To re-upload: render, copy art/faces to the PC, serve the folder on localhost and pass the URLs
-- to the Studio upload tool (it only accepts http URLs).

-- (BLOCKY_BODY, ANATOMY_PLAN A3, 29 Nov: our own faces in the classic flat Roblox style, black oval eyes and a simple
-- mouth (art/faces/classic/make_faces.py); every mood maps onto one of the 8. No pupils, no talking mouths.)
local Config = require(script.Parent:WaitForChild("Config"))
-- (score round 4: re-uploaded 1.33x bigger; 00e: bolder strokes, bigger eyes)
local CLASSIC = {
	Smirk = "rbxassetid://95724124680923",
	Smile = "rbxassetid://137677157625288",
	Worried = "rbxassetid://98963189809098",
	Scared = "rbxassetid://73295724880870",
	Angry = "rbxassetid://137160320286146",
	Hurt = "rbxassetid://80830867159111",
	KO = "rbxassetid://114944681417676",
	Dizzy = "rbxassetid://126977223312031",
}
local CLASSIC_MOOD = {
	Neutral = "Smile", Blink = "Smile", -- (00i: the smirk's two dots and a short line read as a skull at a distance; the classic smile)
	 Ouch = "Hurt", Dizzy = "Dizzy", Scared = "Scared", Grumpy = "Angry",
	Worried = "Worried", Pain = "Hurt", Angry = "Angry", Sad = "Worried", Relieved = "Smile", Scared2 = "Scared",
	Dead = "KO", LookC = "Smirk", LookL = "Smirk", LookR = "Smirk", LookU = "Smirk", LookD = "Smirk",
	TalkA = "Smirk", TalkB = "Smirk", Smile = "Smile",
}
-- (RUN item 2 round 2, BODY_LEADER: both blind reviewers: "a big cartoon face; theirs is small and plain: thin brows,
-- small eyes, a short flat mouth". The thin set (art/faces/thin/make_thin.py), drawn on the full canvas; the resting face
-- is the leader's smirk.)
if (Config :: any).BODY_LEADER then
	CLASSIC.Smirk = "rbxassetid://92320793106423" -- (round 8: stern, brows about 15 degrees toward the middle: round 4 steep read angry, round 5 level read bored) (round 5 bored: 88278585677192) -- (round 5: both reviewers: the steep V read angry; theirs is bored-deadpan, level brows with a slight slant) (round 4 grumpy: 78224810777788) -- (round 4: both reviewers: theirs is grumpy-deadpan, near black, angled frowning brows, bigger) (round 3 deadpan: 133130627222687) -- (round 3: the leader's resting face is deadpan: narrow eyes, flat brows, a short straight mouth, dark grey)
	CLASSIC.Smile = "rbxassetid://123034215539646"
	CLASSIC.Worried = "rbxassetid://91610481664502"
	CLASSIC.Scared = "rbxassetid://74947700105141"
	CLASSIC.Angry = "rbxassetid://134356951767027"
	CLASSIC.Hurt = "rbxassetid://128477047905097"
	CLASSIC.KO = "rbxassetid://82015528183554"
	CLASSIC.Dizzy = "rbxassetid://90813264253317"
	CLASSIC_MOOD.Neutral = "Smirk"
	CLASSIC_MOOD.Blink = "Smirk"
	-- (round 4: the leader's bodies keep the grumpy-deadpan face at rest; only pain, KO, fear and anger change it)
	CLASSIC_MOOD.Smile = "Smirk"
	CLASSIC_MOOD.Relieved = "Smirk"
	-- (round 7: the persona moods (Worried, Sad) showed in the captures; the leader's bodies wear one face at rest)
	CLASSIC_MOOD.Worried = "Smirk"
	CLASSIC_MOOD.Sad = "Smirk"
end
local Assets = {
	Faces = table.freeze({
		Neutral = "rbxassetid://94304467307380",
		Blink = "rbxassetid://106424863891837",
		Ouch = "rbxassetid://93327759701699",
		Dizzy = "rbxassetid://116714927219944",
		Scared = "rbxassetid://93327759701699",
		Grumpy = "rbxassetid://93327759701699",
		-- Row 6 v2 faces (art/faces/v2/make_faces.py, uploaded 27 Nov 2026; used when Config.FACES_V2)
		Worried = "rbxassetid://95929452710060",
		Pain = "rbxassetid://102622313169575",
		Angry = "rbxassetid://121696937425779",
		Sad = "rbxassetid://135206502475366",
		Relieved = "rbxassetid://138591514421512",
		Scared2 = "rbxassetid://118189111711299",
		Dead = "rbxassetid://134087864855769",
		-- R2 FACE_LIFE (art/faces/v2/make_faces.py, uploaded 27 Nov 2026): the calm face looking 5 ways and 2 talking mouths
		LookC = "rbxassetid://131844453958684",
		LookL = "rbxassetid://124634763543763",
		LookR = "rbxassetid://127639019628462",
		LookU = "rbxassetid://120127549569949",
		LookD = "rbxassetid://131108078621848",
		TalkA = "rbxassetid://87513677847275",
		TalkB = "rbxassetid://98281556368606",
	}),
	Star = "rbxassetid://138586015540643",
	Recenter = "rbxassetid://74920012383888",
	Broom = "rbxassetid://76870017362943",
}
if (Config :: any).BLOCKY_BODY then
	local faces = {}
	for mood, face in CLASSIC_MOOD do
		faces[mood] = CLASSIC[face]
	end
	Assets.Faces = table.freeze(faces)
end
return table.freeze(Assets)
