extends RefCounted
## Automatic popups still come from the level. These are optional reviews and
## contextual prompts, keyed by stable IDs rather than chapter positions.
const REVIEW := {
	"forest_001":["fold_goal"], "forest_002":["crease"],
	"forest_003":["colors","overlap","layers"],
	"forest_009":["vine","clip"], "forest_010":["helper","vine","clip"],
	"ocean_002":["vortex_stay"], "ocean_005":["vortex","split"],
	"ocean_008":["wave","split"], "ocean_009":["incoming","helper","split"],
	"ocean_010":["vortex","reef","cutwall"],
	"sky_005":["stop","incoming"], "sky_006":["storm","gust"],
	"sky_010":["ride","wheel_range"],
}
const REMINDERS := {
	"ocean_002":"新纸片入水时，水中的其他纸片也会一起转。",
	"ocean_009":"纸张能接力推动，留意水道里的缺口。",
	"sky_005":"青纸靠上断崖时，橙纸还会继续走。",
	"sky_006":"先借风还是先用雷云？留意橙纸的落点。",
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
