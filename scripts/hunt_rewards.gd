extends RefCounted

const LEATHER := 311

static func drops(kind: String) -> Dictionary:
	match kind:
		"silex_mite": return {301:2,312:1}
		"chimejaw": return {302:1,306:1}
		"cow": return {352:1,LEATHER:randi_range(1,2)}
		"horse": return {LEATHER:2}
		"deer": return {LEATHER:1,312:1}
		"sheep","rabbit": return {LEATHER:1}
		"pig": return {354:1}
		"wolf","dog","coyote": return {312:1}
		"bear","alligator": return {LEATHER:2,312:1}
		"chicken": return {358:1}
		"robin": return {357:1}
		"skeleton":
			var bones:={312:2}
			if randf()<.18: bones[[562,566,567].pick_random()]=1
			return bones
		"bandit": return {'gold':randi_range(3,8),[562,565,566].pick_random():1}
		"zombie": return {312:1,301:1}
		"goblin": return {309:1}
		"orc": return {302:1,LEATHER:1}
		"troll": return {307:2}
		"dark_knight": return {302:2,303:1}
		"sorcerer","witch","necromancer": return {312:3,305:1}
		"giant_spider": return {312:2}
		"ghost": return {306:1}
		"slime": return {306:2}
		"dragon": return {304:1,303:2}
	return {}