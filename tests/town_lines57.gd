extends SceneTree

const Roles = [
	"King", "Knight", "Archer", "Smith", "Guard", "Squire", "Bard", "Servant",
	"March watch", "Tower archer", "Child", "Traveler", "Crofter", "Miller", "Warden",
	"Villager", "Parent", "Neighbor", "Farmer", "Blacksmith", "Merchant", "Hunter",
	"Innkeeper", "Healer", "Witch", "Sorcerer",
]
const SOURCE = "res://scripts/town_lines57.gd"

func _initialize() -> void:
	if not ResourceLoader.exists(SOURCE):
		push_error("Town dialogue missing")
		quit(1)
		return
	var book = load(SOURCE)
	var seen := {}
	for role in Roles:
		var speech: Array = book.lines(role)
		assert(speech.size() >= 8, role)
		for line in speech:
			assert(short_line(line) and not seen.has(line), role + ": " + str(line))
			seen[line] = true
	assert(book.lines("Unknown") == book.lines("Villager"))
	if not book.has_method("exchange"):
		push_error("No overheard conversations")
		quit(1)
		return
	var scenes := {}
	for topic in ["play", "shopping", "friends", "meal", "work", "trouble"]:
		for pair in [["Smith", "Guard"], ["Child", "Child"], ["Child", "Parent"], ["Parent", "Child"]]:
			for roll in range(5):
				var turns: Array = book.exchange(pair[0], pair[1], topic, roll)
				assert(turns.size() == 3 and not scenes.has(turns[0]), str(turns))
				for turn in turns:
					assert(short_line(turn), str(turn))
				assert(book.exchange(pair[0], pair[1], topic, roll) == turns)
				scenes[turns[0]] = true
			assert(book.exchange(pair[0], pair[1], topic, -1).size() == 3)
	assert(book.exchange("Child", "Parent", "meal", 0)[0] == "Do carrots see in the dark?")
	assert(book.exchange("Parent", "Child", "meal", 0)[0] == "Why are your carrots under the bowl?")
	assert(book.exchange("Child", "Child", "play", 0)[0] == "You can't tag a ghost!")
	print("TOWN_LINES57 exchanges=", scenes.size())
	print("TOWN_LINES57 roles=", Roles.size(), " unique=", seen.size())
	quit()

func short_line(line) -> bool:
	return line is String and not line.strip_edges().is_empty() and line.length() <= 62 and "\n" not in line
