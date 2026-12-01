--!strict
-- "Today's Hill" (owner spec 4: Dagens bakke): the course's variant and its random seed follow the UTC day, so every
-- server rides the same hill all day and the daily board compares like with like.

local SledCourse = {}

export type Variant = {
	id: string,
	name: string,
	text: string,
	ice: number, -- 0-1: share of the course that is ice
	ramps: number, -- x the normal ramps
	trees: number, -- x the normal trees
	cliffs: number, -- drops across the whole course
	snowmen: number, -- x the normal snowmen
	canes: boolean?, -- candy cane slalom poles (Christmas)
}

SledCourse.VARIANTS = table.freeze({
	{ id = "Classic", name = "Classic Run", text = "A bit of everything", ice = 0.15, ramps = 1, trees = 1, cliffs = 2, snowmen = 1 },
	{ id = "Icy", name = "Icy Express", text = "Half the hill is ice. Good luck steering", ice = 0.5, ramps = 1, trees = 0.8, cliffs = 2, snowmen = 1 },
	{ id = "Ramps", name = "Ramp Rodeo", text = "Twice the ramps, twice the air", ice = 0.1, ramps = 2, trees = 0.8, cliffs = 2, snowmen = 0.8 },
	{ id = "Forest", name = "Forest Frenzy", text = "So. Many. Trees", ice = 0.1, ramps = 0.8, trees = 2, cliffs = 1, snowmen = 1 },
	{ id = "Cliffs", name = "Cliffhanger", text = "Four big drops", ice = 0.2, ramps = 1, trees = 1, cliffs = 4, snowmen = 0.8 },
	{ id = "Snowmen", name = "Snowman Army", text = "They are everywhere", ice = 0.15, ramps = 1, trees = 0.8, cliffs = 2, snowmen = 3 },
	{ id = "Canes", name = "Candy Cane Lane", text = "A Christmas slalom", ice = 0.2, ramps = 1, trees = 1, cliffs = 2, snowmen = 1, canes = true },
} :: { Variant })

-- The UTC day number (days since 1970).
function SledCourse.dayIndex(t: number?): number
	return math.floor((t or os.time()) / 86400)
end

-- "20261201" for the board's DataStore name.
function SledCourse.dayKey(t: number?): string
	return os.date("!%Y%m%d", t or os.time())
end

function SledCourse.variantFor(day: number): Variant
	return SledCourse.VARIANTS[(day % #SledCourse.VARIANTS) + 1]
end

return SledCourse
