extends RefCounted
## Automatic popups still come from the level. These are optional reviews and
## contextual prompts, keyed by stable IDs rather than chapter positions.
const REVIEW := {
	"forest_001":["fold_goal"], "forest_002":["crease"],
	"forest_003":["colors","overlap","layers"],
	"forest_009":["vine","clip"], "forest_010":["helper","vine","clip"],
	"ocean_002":["vortex_stay"], "ocean_005":["vortex","split"],
	"ocean_008":["wave","split"], "ocean_009":["helper","wave","split"],
	"ocean_010":["vortex","reef","cutwall"],
	"sky_005":["stop","incoming"], "sky_006":["storm","incoming"],
	"sky_010":["ride","wheel_range"],
}
const REMINDERS := {
	"sky_005":"遇到断崖，整张纸会提前停下。",
	"sky_006":"落在碎纸雷云上的那一格会消失。",
}
# Skin -> advanced guide and first encounter. Discovery stays independent of
# the read flags for automatic lessons.
const ADVANCED := {
	"fold_goal":["crease","forest_002"],
	"vortex":["vortex_stay","ocean_002"],
	"crab":["cutwall","ocean_004"],
	"wave":["reef","ocean_007"],
	"star":["distant","sky_002"],
	"gust":["stop","sky_005"],
	"wheel":["wheel_range","sky_008"],
	"carrier":["ride","sky_009"],
}


static func review_ids(level: Dictionary) -> Array:
	var ids: Array = level.get("tutorial_ids", [])
	return REVIEW.get(level.id, []) if ids.is_empty() else ids


static func hidden_start(state: Dictionary, hint: Dictionary) -> bool:
	if not hint.has("cell"):
		return false
	var stack: Array = state.stacks[hint.cell]
	return stack.size() > 1 and stack.back() != hint.paper
