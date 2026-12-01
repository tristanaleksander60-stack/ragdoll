--!strict
-- The autopsy card's funny cause of death (owner spec 3: 30+ winter and sled lines). Kid-friendly: no blood, no gore,
-- nobody really dies: the card is a cartoon "autopsy" of a ragdoll. %s = what it hit, when the line has one.

local SledLines = {}

SledLines.CAUSES = table.freeze({
	"Hugged a tree a little too hard",
	"Lost a staring contest with a snowman",
	"Tried to high-five a pine tree at full speed",
	"Forgot sleds do not have brakes. They do. You forgot them anyway",
	"Mistook the ice cliff for a shortcut",
	"Went sledding. The sled kept going. You did not",
	"Was overtaken by their own sled",
	"Discovered gravity, the hard way",
	"Tested whether snow is soft. It is not, at that speed",
	"Bowled a strike with their own skeleton",
	"Tried to deliver presents by air. No reindeer included",
	"Became one with the mountain",
	"Pulled off a triple flip and a quadruple landing",
	"Asked the cabin for directions. Through the wall",
	"Chased a snowflake off a cliff",
	"Was last seen yelling WHEEEE",
	"Mistook a ramp for a launchpad. It was a launchpad",
	"Took the scenic route. Vertically",
	"Ice, ice, baby. Mostly ice",
	"Challenged physics to a duel and lost",
	"Fell asleep at the steering rope",
	"Wanted to see the North Pole. Got close",
	"Sent their bones on separate holidays",
	"Tried the brake. It was a candy cane",
	"Got a little too excited about Christmas",
	"Rode a sled made of pure confidence",
	"Out-sledded the sled",
	"Left the sled and kept the speed",
	"Built a snowman. From the inside",
	"Did a flip for the camera. The camera was not ready",
	"Was gifted a cast for Christmas",
	"Practiced for the winter games. The wrong sport",
	"Found the only rock on the whole mountain",
	"Said 'watch this' before the jump",
	"Went downhill faster than their grades",
	"Took 'sending it' far too literally",
} :: { string })

-- Worst-injury words by how many bones the worst part lost.
function SledLines.severity(count: number): string
	if count >= 5 then
		return "SHATTERED"
	elseif count >= 3 then
		return "SMASHED"
	elseif count == 2 then
		return "BROKEN TWICE"
	end
	return "BROKEN"
end

function SledLines.cause(rng: Random): string
	return SledLines.CAUSES[rng:NextInteger(1, #SledLines.CAUSES)]
end

return SledLines
