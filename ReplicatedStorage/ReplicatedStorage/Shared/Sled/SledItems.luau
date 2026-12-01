--!strict
-- What Ragdoll Sled Crash sells and gives (owner spec 4-6). Fair: everything for Robux is cosmetic or a time-saver;
-- speed only comes from coins earned by riding (bones broken, finishes).
-- Ids 0 = not created on the Creator Hub yet: the owner creates them and sends the ids. Until then Studio grants the
-- thing on the button (a test), and live servers hide the button.

local SledItems = {}

export type Tier = { id: string, name: string, price: number, speed: number, grip: number, push: number, color: Color3, text: string }

-- Faster, wilder sleds for coins (speed: added to MAX_SPEED; grip: x the snow grip, less = wilder).
SledItems.TIERS = table.freeze({
	{ id = "Wood", name = "Wooden Sled", price = 0, speed = 0, grip = 1.0, push = 0, color = Color3.fromRGB(150, 100, 60), text = "Steady and safe(ish)" },
	{ id = "Racer", name = "Racer", price = 150, speed = 12, grip = 0.95, push = 3, color = Color3.fromRGB(220, 60, 50), text = "+12 top speed" },
	{ id = "Rocket", name = "Rocket Sled", price = 600, speed = 25, grip = 0.85, push = 6, color = Color3.fromRGB(60, 120, 230), text = "+25 top speed, a bit slippy" },
	{ id = "Wild", name = "Wild Thing", price = 1800, speed = 42, grip = 0.7, push = 10, color = Color3.fromRGB(250, 200, 40), text = "+42 top speed, barely steerable" },
} :: { Tier })

SledItems.tierById = {} :: { [string]: Tier }
for _, t in SledItems.TIERS do
	SledItems.tierById[t.id] = t
end

-- Skeleton skins: the colour of the X-ray bones in the autopsy (and the rider's glow while riding).
export type Skin = { id: string, name: string, bone: Color3, glow: Color3, pass: string? }
SledItems.SKINS = table.freeze({
	{ id = "Classic", name = "Classic", bone = Color3.fromRGB(235, 240, 255), glow = Color3.fromRGB(120, 200, 255) },
	{ id = "Gold", name = "Gold", bone = Color3.fromRGB(255, 205, 60), glow = Color3.fromRGB(255, 170, 30), pass = "GoldPass" },
	{ id = "Crystal", name = "Crystal", bone = Color3.fromRGB(170, 240, 255), glow = Color3.fromRGB(140, 255, 255), pass = "CrystalPass" },
	{ id = "Xmas", name = "Christmas", bone = Color3.fromRGB(240, 70, 70), glow = Color3.fromRGB(60, 220, 110), pass = "XmasPass" },
} :: { Skin })
SledItems.skinById = {} :: { [string]: Skin }
for _, s in SledItems.SKINS do
	SledItems.skinById[s.id] = s
end

-- Sled looks (cosmetic only: a colour and a material over the tier's sled).
export type Look = { id: string, name: string, color: Color3, material: Enum.Material, pass: string? }
SledItems.LOOKS = table.freeze({
	{ id = "Plain", name = "Tier colour", color = Color3.new(), material = Enum.Material.Wood },
	{ id = "Gold", name = "Gold Sled", color = Color3.fromRGB(255, 200, 50), material = Enum.Material.Foil, pass = "GoldPass" },
	{ id = "Crystal", name = "Crystal Sled", color = Color3.fromRGB(160, 230, 255), material = Enum.Material.Glass, pass = "CrystalPass" },
	{ id = "Candy", name = "Candy Cane Sled", color = Color3.fromRGB(230, 40, 50), material = Enum.Material.SmoothPlastic, pass = "XmasPass" },
	{ id = "Ginger", name = "Gingerbread Sled", color = Color3.fromRGB(170, 100, 50), material = Enum.Material.Sand },
	{ id = "Frost", name = "Frost Sled", color = Color3.fromRGB(220, 245, 255), material = Enum.Material.Ice },
	{ id = "Holly", name = "Holly Sled", color = Color3.fromRGB(40, 140, 70), material = Enum.Material.SmoothPlastic },
} :: { Look })
SledItems.lookById = {} :: { [string]: Look }
for _, l in SledItems.LOOKS do
	SledItems.lookById[l.id] = l
end

-- Game passes (cosmetic): each gives a sled look and a skeleton skin.
export type Pass = { key: string, id: number, name: string, price: number, gives: string }
SledItems.PASSES = table.freeze({
	{ key = "GoldPass", id = 0, name = "Gold Pack", price = 199, gives = "Gold Sled + Gold Skeleton" },
	{ key = "CrystalPass", id = 0, name = "Crystal Pack", price = 249, gives = "Crystal Sled + Crystal Skeleton" },
	{ key = "XmasPass", id = 0, name = "Christmas Pack", price = 149, gives = "Candy Cane Sled + Christmas Skeleton" },
} :: { Pass })

-- Developer products (consumable, through Purchases' one ProcessReceipt: idempotent by purchase id).
export type Product = { key: string, id: number, name: string, price: number, text: string }
SledItems.PRODUCTS = table.freeze({
	{ key = "SledHospital", id = 0, name = "Hospital", price = 15, text = "Instant heal: back on a sled at the top now" },
	{ key = "SledReplayFx", id = 0, name = "Replay FX x10", price = 49, text = "Fireworks, rainbow bones and confetti in your next 10 autopsies" },
} :: { Product })

-- The advent calendar (Christmas layer): one door a UTC day 1-24 December, a cosmetic each (a look, a skin, coins).
export type Door = { look: string?, skin: string?, coins: number?, fx: number?, text: string }
SledItems.ADVENT = table.freeze({
	{ coins = 50, text = "50 coins" },
	{ look = "Ginger", text = "Gingerbread Sled" },
	{ coins = 75, text = "75 coins" },
	{ fx = 2, text = "2 Replay FX" },
	{ coins = 75, text = "75 coins" },
	{ look = "Frost", text = "Frost Sled" },
	{ coins = 100, text = "100 coins" },
	{ fx = 2, text = "2 Replay FX" },
	{ coins = 100, text = "100 coins" },
	{ look = "Holly", text = "Holly Sled" },
	{ coins = 100, text = "100 coins" },
	{ fx = 3, text = "3 Replay FX" },
	{ coins = 125, text = "125 coins" },
	{ coins = 125, text = "125 coins" },
	{ fx = 3, text = "3 Replay FX" },
	{ coins = 150, text = "150 coins" },
	{ coins = 150, text = "150 coins" },
	{ fx = 3, text = "3 Replay FX" },
	{ coins = 150, text = "150 coins" },
	{ coins = 200, text = "200 coins" },
	{ fx = 5, text = "5 Replay FX" },
	{ coins = 200, text = "200 coins" },
	{ coins = 250, text = "250 coins" },
	{ skin = "Xmas", look = "Candy", coins = 300, text = "CHRISTMAS EVE: Christmas Skeleton, Candy Cane Sled and 300 coins" },
} :: { Door })

return SledItems
