extends RefCounted

const VOICES = {
	"King": [
		"I sat in judgment on a hen once. She laid an egg.",
		"By royal decree, the egg goes to whoever fed the hen.",
		"Some days I miss eating an apple with my sleeves up.",
		"My father heard petitions standing. Clever man.",
		"The bard left out my fall. I rather liked that verse.",
		"I know what bread costs. I ask the kitchen, too.",
		"No bow, please. I've just seen you straighten up.",
		"My seal's a stag. My first one was a thumbprint."
	],
	"Knight": [
		"I gave my word. I'd best remember to whom.",
		"My squire buckled me in so well I missed supper.",
		"A dent above the heart. That's where the shield held.",
		"I stand on the drafty side. My fellow's got a cough.",
		"The first time I rode to battle I sang the whole way.",
		"It's the quiet ride home I remember best.",
		"I owe a little girl a rematch with wooden swords.",
		"Aye, the flowers on my shield are by her hand."
	],
	"Archer": [
		"See the thread on my bow? Tells me where the wind is.",
		"I can split a reed. Can't thread a needle.",
		"A loose feather cost me the contest last spring.",
		"That was my tale till I met the lad who beat me.",
		"One eye shut for the mark. Both open for the road.",
		"The banners lie when the wind curls round a wall.",
		"My best shot pinned my own sleeve to a post.",
		"I make a poor roof for the robins. I sneeze."
	],
	"Smith": [
		"That little brass buckle? Under the anvil all along.",
		"My first sword bent. Fine hook for my apron now.",
		"A knight wants glory. His knees want better hinges.",
		"Hot iron looks just like cold iron near the end.",
		"I strike twice, my lad once. That's our tune.",
		"A crown? I'd line it with felt. Poor man's ears.",
		"See those nicks? Horses have opinions about shoes.",
		"Made a tiny helm for the squire's wooden horse."
	],
	"Guard": [
		"Easy there. Cart wheels get right up on the curb.",
		"One hen through, three hens back. Put that in a log.",
		"I know a local by the wave before I see a face.",
		"Last frost we took turns wearing the good gloves.",
		"Our password was soup till the cook called dinner.",
		"Clear of the hinges, please. I've lost a toe.",
		"That whistle means all's well. Mine comes out flat.",
		"The dog gets a nod too. He's on his rounds."
	],
	"Squire": [
		"Do I look taller if I hold my chin like this?",
		"I found my buckle! Well, the smith did.",
		"I can saddle a horse blindfolded. A wooden one.",
		"Sir let me hold the shield all through court.",
		"I dropped Sir's shield just once. On his foot.",
		"I know six ways to bow and one way to get back up.",
		"I polish the dents too. There's a story in each.",
		"I dreamt my boots fit. Woke up so cross."
	],
	"Bard": [
		"A mule, a fool, a sack of wool... I'm nearly there.",
		"The king fell off at dawn. It rhymes with swan.",
		"My best love song started as a list of cheeses.",
		"If you know the tune, have mercy. I've changed it.",
		"I stole that rhythm from a pair of smiths.",
		"Two taps and a third, like a shy knock at the door.",
		"Folk weep at my last verse. Sometimes with relief.",
		"I leave a beat for old Nan. She always sings late."
	],
	"Servant": [
		"See a folded napkin? Someone's coming back.",
		"The king likes his apples whole. I hide the knife.",
		"I could seat this court by the stains on the cloth.",
		"The quiet end of a feast is under the table.",
		"We passed a pie up eight flights once. Still warm.",
		"I've mended that banner with three shades of sunset.",
		"Grand speeches give me time to warm the plates.",
		"I turn the cracked cup to the wall. It's my cup."
	],
	"March watch": [
		"From bend to bend it's a song and half a biscuit.",
		"I swap news with the other watch halfway.",
		"By my third round the mule had turned into a dragon.",
		"Fresh ruts carry rain right down into my boots.",
		"My relief brings dry socks. I'd marry him for less.",
		"I count heads on the way out and back. Habit.",
		"A light on a far hill feels like company.",
		"I whistle at the bend so nobody jumps. Me included."
	],
	"Tower archer": [
		"Up here I know a man by the top of his hat.",
		"The wind brought me a page of someone's accounts.",
		"Whoever owes six cheeses, your secret's safe.",
		"Road dust hangs awhile after a wagon's gone.",
		"The ladder down feels longer in a crosswind.",
		"I watched a cloud go all the way home yesterday.",
		"My pie came up hot. Eight hands and not a bite gone.",
		"When the lamps come on I can count the households."
	],
	"Child": [
		"My stick's a sword at one end and a spoon at the other.",
		"We made the hen a judge. She sat on the evidence.",
		"I drew flowers on a real shield! One's a turnip.",
		"If I win again the knight has to wear daisies.",
		"I can run all the way home on one breath. Nearly.",
		"My tooth came out in an apple. I bit it back in.",
		"We're keeping a secret. It's got six legs.",
		"Don't step there! That's our whole sea."
	],
	"Traveler": [
		"At last, a road I haven't walked in circles.",
		"I asked three folk the way. Now I've four routes.",
		"The Red Stag smells just like my aunt's kitchen.",
		"My map has a butter stain where home should be.",
		"I carry two needles. One to find with my foot.",
		"You can tell a long road by how thin the songs get.",
		"A mule followed me for miles. We parted at a carrot.",
		"I sleep best when I can hear folk talking downstairs."
	],
	"Crofter": [
		"Three rows for us, one for whatever hops the fence.",
		"I tried scolding a rabbit. It washed its ears.",
		"Our little patch fed both houses through the frost.",
		"I plant the bent carrots at the edge for seed.",
		"A strip of flax buys the little ones new cuffs.",
		"My wife calls the biggest turnip her dowry.",
		"We've a hen that lays across the lane. Awkward.",
		"I mend the fence from both sides. It's only fair."
	],
	"Miller": [
		"Hear that low grumble? Stone's hungry for grain.",
		"My hair went white at fourteen. Washed right out.",
		"I tie my sacks with red. My sister knots hers blue.",
		"We traded loads by mistake and neither said a word.",
		"I can nap through a roar. Silence gets me running.",
		"A handful of grit will ruin a wedding cake.",
		"The mice pay their toll in little brown coins.",
		"I still weigh out a scoop the way my mother did."
	],
	"Warden": [
		"No walls here. We take turns losing sleep.",
		"I keep a list of whose roof leaks worst.",
		"When a roof gives way, we all turn out, rain or no.",
		"Every dog here knows me. One still wants proof.",
		"I settled a boundary once with a length of yarn.",
		"Sheep don't heed boundaries. Ask any crofter.",
		"A cottage gone dark early is worth a knock.",
		"All accounted for is my favorite bit of news."
	],
	"Villager": [
		"I learned to dance on the lid of a grain chest.",
		"Half the lane came out when the lid gave way.",
		"I know it's home when I smell wet thatch.",
		"We put out two bowls of milk. Same dog drinks both.",
		"Old Nan taught us that tune with a verse missing.",
		"I still hum the gap where her voice ought to be.",
		"We used to race sticks down the gutters after rain.",
		"My stick reached the sea, for all I know."
	],
	"Parent": [
		"I can hear a child thinking when it gets too quiet.",
		"I said one pet. They chose a beetle with eggs.",
		"There's a little wooden sword under my pillow.",
		"I'm told monsters won't eat a parent in wool socks.",
		"Two sleeves to mend and only one child in the coat.",
		"We measure height in notches on the door.",
		"I duck under that lintel now to make them feel tall.",
		"Some nights I'm asleep before the dragon shows up."
	],
	"Neighbor": [
		"I took back the bowl. It came home full again.",
		"Between us we've washed that bowl for eleven years.",
		"I don't pry. We share a very thin wall.",
		"Next door's learning the flute. So am I, by ear.",
		"I mind the little ones when the washing's out.",
		"They call me Auntie. Even the ones my age.",
		"Who told you about the lid? I was dancing too.",
		"I still have a splinter from the last verse."
	],
	"Farmer": [
		"Crush a head of wheat. Hear that? Time to cut.",
		"I sow by the feel of the dirt in my fist.",
		"Our scarecrow's got my good coat and a young family.",
		"A robin raised three chicks in my scarecrow's hat.",
		"A straight furrow's easy till your nose itches.",
		"Last harvest we finished by a sliver of moon.",
		"We left one sheaf standing for my old dad.",
		"Dad would cut wheat till the stars came out."
	],
	"Blacksmith": [
		"A good hinge never gets thanked. Listen to a bad one.",
		"I fixed the back gate. Ruined a perfectly good tune.",
		"Folks bring me heirloom blades wrapped up like babes.",
		"A sword gets oil. A plow gets left out in the rain.",
		"I stamp my nails with a little crow's foot.",
		"My daughter spots my work in other people's doors.",
		"That knuckle? Missed the nail. Got the other nail.",
		"Give me a bent axle over a broken heart any day."
	],
	"Merchant": [
		"A fair price leaves us both a little sore.",
		"I paid six cheeses for that hat. Five too many.",
		"My ledger blew away. Best day some folk ever had.",
		"I know who's courting by the yards of ribbon.",
		"Red sells first. Blue sells when red's gone.",
		"My best customer thinks I can't count past ten.",
		"I pay my reading tutor in pears. She counts them.",
		"I weigh the fruit before I tell you my troubles."
	],
	"Hunter": [
		"Look where the grass stands back up. Just there.",
		"A doe once followed me home on my own trail.",
		"I've seen deer lick the salt right off a pack.",
		"I tread on roots. Dry leaves talk too much.",
		"Half of hunting's sitting with your nose itching.",
		"My dog points at pies. Very steady about it.",
		"I saw a wolf limp once. Let that one be.",
		"I know a dozen bird calls. The birds know two of mine."
	],
	"Innkeeper": [
		"At the Red Stag we let the stew do the greeting.",
		"One bed creaks in tune with the back gate. Used to.",
		"The smith fixed the gate. Now it's a solo.",
		"I keep a stool by the fire for the last one in.",
		"An empty bowl's the only praise I trust.",
		"Nobody sings for supper twice. We feed them first.",
		"A mule put its head in and the whole room toasted it.",
		"I know a homesick face. I set it near the kitchen."
	],
	"Healer": [
		"Unclench your jaw a moment. There you are.",
		"I warm the spoon first. Makes a difference.",
		"The bravest knight I know faints at a splinter.",
		"A knight once held my hand while I got a tooth pulled.",
		"I ask where it hurts twice. Second time I listen.",
		"My neatest stitches are in a child's cloth rabbit.",
		"We gave it a scar to match its owner's knee.",
		"Sit with someone long enough and out comes the hurt."
	],
	"Witch": [
		"A pinch of moonlight, if the lid held tight.",
		"My shadow ran ahead once. Came back smelling of pie.",
		"Three knots for luck. A fourth to keep the bag shut.",
		"I gave the miller a charm against mice. It mews.",
		"Never tell a mirror anything you wouldn't repeat.",
		"My gran kept thunder in a pot with a chipped lip.",
		"When Gran stirred her thunder, the house shook.",
		"I read tea leaves. Yours say you were thirsty."
	],
	"Sorcerer": [
		"Strictly speaking, the hat was already on fire.",
		"My proof took seven pages. The error took one dot.",
		"Levitation is simple. Landing takes a chair.",
		"I taught a candle to recite the names of stars.",
		"My talking candle fell silent at the last star.",
		"A spell in the margin ate my place in the book.",
		"I keep two copies of myself in my dreams.",
		"I lost a debate to my reflection. Most instructive."
	]
}

const ADULTS = {
	"play": [
		["Still throw a hoop like you used to?", "I can ring a post at ten paces.", "Good. My money's on the post."],
		["Those children have annexed my doorstep.", "Under whose flag?", "A pair of my own drawers."],
		["Remember racing down this lane?", "My knee does.", "I still say you won."],
		["Care for a game of stones?", "You keep the black ones up your sleeve.", "Then you pick a sleeve."],
		["They've picked me to play the giant.", "You do have the voice.", "It's the falling down I'm good at."],
	],
	"shopping": [
		["Did you price the blue cloth?", "By the yard or by the gasp?", "That dear? We'll turn the old coat."],
		["I bought the whole wheel of cheese.", "How'd you carry it?", "I didn't. You should've seen it take the bend."],
		["Why the cracked jug?", "Half price. It's for flowers.", "Dried flowers, I hope."],
		["The apples were a bargain till I got home.", "Worms?", "A bite out of each. My little helper."],
		["I traded our spare stool for a hen.", "And where does she lay?", "Where the stool used to be."],
	],
	"friends": [
		["Still got that old cloak of ours?", "Ours? I lent it to you!", "Oh good. I thought I'd lent it to you."],
		["I heard you singing last night.", "Sorry about that last note.", "I came out to join you. You'd gone."],
		["Nan knew me straight away.", "After all these years?", "Said I had the very same cowlick."],
		["I saved you the sunny seat.", "You like that one.", "Aye. Move over a bit."],
		["Did my letter reach you?", "I wore it thin at the folds.", "Then you know why I'm here."],
	],
	"meal": [
		["What's in the stew this time?", "I recognized a carrot.", "Did it give a name?"],
		["You left the heel again.", "I thought you liked it.", "I do. That's why I married the baker's kin."],
		["Smell that? Burnt onions.", "Takes me back to our wedding feast.", "You danced with the cook till they caught."],
		["Two spoons, one bowl?", "Like the old days.", "Mind your knuckles, then."],
		["I tried Nan's pie recipe.", "Did you let it cool?", "I can nod. Talking hurts."],
	],
	"work": [
		["Is that cart still pulling left?", "Only when it's loaded.", "So only when it's a cart."],
		["How's the new apprentice?", "First in, last out.", "Still can't work the latch?"],
		["I got the shutters hung at last.", "Do they meet in the middle?", "They wave across a little gap."],
		["How'd you shift that stone alone?", "I said it couldn't be done.", "Ah. Your brothers heard."],
		["I mended the bucket with beeswax.", "Holds water now?", "Cold water. An important distinction."],
	],
	"trouble": [
		["Hear what spooked the horses?", "A sheet blew off the line.", "So much for the ghost in my nightshirt."],
		["The latch was lifted from outside.", "Any tracks?", "One hoof in the butter. Case closed."],
		["I heard shouting by the bend.", "The cart went over. Everyone's safe.", "Good. I couldn't see past the crowd."],
		["Did you see the smoke last night?", "Wet wood. We checked twice.", "Glad someone did. I barely slept."],
		["They say a wolf got the hens.", "I saw the hens this morning.", "I'll tell Nan before it's a whole pack."],
	],
}

const CHILDREN = {
	"play": [
		["You can't tag a ghost!", "I died too. Tag!", "Oh. Then let's haunt the same house."],
		["My castle's got a moat.", "That's my footprint.", "Take your foot out. You're sinking my ships!"],
		["One, two, three, ten!", "You missed all my hiding time!", "Fine. Four, five... stop giggling."],
		["You're the dragon this turn.", "I've lost my roar.", "You can be an egg till it comes back."],
		["Last one there's a turnip!", "What does the first one get?", "To pick the turnip!"],
	],
	"shopping": [
		["I've got a penny and a button.", "The red button?", "Not THAT button. That's for a horse."],
		["Which apple would you pick?", "The one with two bumps.", "Good. That's the one I can reach."],
		["They gave me a scrap of blue cloth!", "For a doll?", "For a sea. My boats are getting dusty."],
		["Can we buy half a pie?", "We've only got a quarter.", "Then we'll ask for the middle."],
		["I swapped a marble for this feather.", "That was my marble!", "I know. I got you a feather."],
	],
	"friends": [
		["You're still my best friend.", "Even after the frog?", "The frog's a very close second."],
		["I made up a secret knock.", "How does it go?", "Come to my door. I'll be inside."],
		["Why'd you wait for me?", "So you wouldn't walk alone.", "I'll walk you back after."],
		["You told my secret!", "I only told the beetle.", "You know how many children she's got?"],
		["I saved your place in the mud.", "That's a very big space.", "I didn't know which boots you'd wear."],
	],
	"meal": [
		["My bread's got a tunnel.", "Mine's got a cave.", "Let's meet in the middle with butter."],
		["Bet I can fit six berries in my mouth.", "You said that yesterday.", "These are smaller. And I'm older."],
		["You got more crust!", "I'll trade it for your peas.", "Wait. Why do you want my peas?"],
		["My soup's got a face.", "Give it a carrot nose.", "I did. It keeps diving."],
		["I ate around the bad bit.", "The whole middle's still there.", "That's where the onions live."],
	],
	"work": [
		["I got to feed the hens!", "How many eggs did you get?", "One and a very sore thumb."],
		["I'm in charge of pairing socks.", "That one's twice as big.", "It's the other one's mum."],
		["I swept the steps all by myself.", "Even the top one?", "Oh. I started at the bottom."],
		["They let me turn the churn.", "Did you make butter?", "Mostly I made my arms hurt."],
		["I'm learning my letters in flour.", "Show me the first one.", "I can't. It's bread now."],
	],
	"trouble": [
		["I think I broke the sky.", "How?", "I yelled and it thundered back."],
		["Your sleeve's torn!", "It caught on a thorn.", "Mine too. Let's say it's a fashion."],
		["I heard claws under the bed.", "Was it scary?", "Till the claws started snoring."],
		["Do you think they saw us?", "Nan waved.", "She waves at birds too. Walk like a bird."],
		["I lost my lucky stone.", "Look in your other shoe.", "Oh! I thought I'd grown a toe."],
	],
}

const CHILD_FIRST = {
	"play": [
		["Can I be king till supper?", "What's your first law?", "Supper's at midnight."],
		["Will you count while we hide?", "Slow or quick?", "Slow till I've got my boots on."],
		["Can I borrow your shadow?", "What for?", "Our dragon needs wings."],
		["Do giants ever get tired?", "Even giants need a sit down.", "Good. You can be the mountain now."],
		["Can the dog be on my side?", "Does he know the rules?", "He made most of them."],
	],
	"shopping": [
		["Can I pay with a tooth?", "Is it yours?", "I can prove where it used to go."],
		["How much is a whole stall?", "More than you've saved.", "What about just the striped bit on top?"],
		["Can I carry the eggs?", "Both hands this time.", "I was waving goodbye!"],
		["Why do they weigh the cheese?", "So we pay for what we get.", "Do we pay for the holes too?"],
		["Could I choose the ribbon?", "Something that'll show up in the dark.", "Then we need a strip of moon."],
	],
	"friends": [
		["Were you ever little?", "I used to hide in a flour sack.", "Did you know the miller then?"],
		["May I bring a friend to supper?", "Will I need another chair?", "Just a leaf with some holes in it."],
		["How long does being cross last?", "Sometimes till someone says sorry.", "Will you practice with me?"],
		["Did you have a secret friend?", "A little voice down the well.", "I know that one! Knows my name too."],
		["Can a best friend be older?", "Of course. How much older?", "About as old as you."],
	],
	"meal": [
		["Do carrots see in the dark?", "What makes you ask?", "I don't want them watching me eat."],
		["Can I have the last bit of bread?", "Are you still hungry?", "My pocket's hungry for tomorrow."],
		["Why do we blow on soup?", "To cool it down.", "I've been doing that to my mittens!"],
		["Is this the same stew as yesterday?", "It's had a night to think.", "It's still mostly thinking about onions."],
		["How do you get honey off your elbows?", "How did it get there?", "I fell asleep at breakfast."],
	],
	"work": [
		["Am I big enough to help?", "Can you sort the big apples out?", "By size or by how loud they crunch?"],
		["Did I fold the sheets right?", "What made that lump?", "I thought the dog got out."],
		["Why do you hum when you work?", "Makes the time go faster.", "Try the quick bit from the mule song."],
		["Can I be the one who counts?", "Do you know what comes after ten?", "Off come the boots!"],
		["I filled the wood basket twice.", "Where's the first lot?", "Holding up the second lot."],
	],
	"trouble": [
		["Am I in trouble for the muddy floor?", "Did you wipe your boots?", "Yes. That's how the mud got there."],
		["What if the thunder comes back?", "Count with me till it passes.", "Can we start now?"],
		["Will my tooth grow back by supper?", "Give it a little longer.", "I'll chew on the other side till then."],
		["I didn't mean to scare the hens.", "What did you mean to do?", "Teach them to fly south."],
		["Did the wolf come very close?", "No, love. Far across the fields.", "It sounded right beside my ear."],
	],
}

const ADULT_FIRST = {
	"play": [
		["Is that line the edge of the sea?", "Yes. You're up to your knees.", "Oh dear. Best roll up my trousers."],
		["Who's guarding your castle?", "A beetle in a shiny coat.", "Then I'll wait till he's done eating."],
		["Why are you hopping on one leg?", "The other one's asleep.", "Softly, then. Don't wake it."],
		["Am I allowed across your bridge?", "Toll's a funny face.", "Can you give change for two?"],
		["Who's winning the race?", "We haven't picked a finish yet.", "That explains the third lap."],
	],
	"shopping": [
		["What happened to your penny?", "I bought a whistle.", "And there goes my quiet afternoon."],
		["Which loaf did you pick?", "That one looks like a rabbit.", "So it does. We'll start with the ears."],
		["Can you remember the list?", "Salt, thread and... a pony?", "Nice try. It was soap."],
		["How many apples in a dozen?", "Eleven if I carry them.", "I'll carry them."],
		["What's that behind your back?", "It's a present. Close your eyes.", "They're shut. Shall I hold out my hands?"],
	],
	"friends": [
		["Did you make up with your friend?", "We split my apple.", "That's a good sort of peace treaty."],
		["Why the second pair of mittens?", "My friend forgot hers.", "I wondered where mine had got to."],
		["Who's your new friend?", "The one with flour on his nose.", "That narrows it down to the whole mill."],
		["What did Nan teach you today?", "The rude verse.", "Ah. I was about your age too."],
		["Who drew us holding hands?", "I did. I ran out of fingers.", "You've got my nose just right."],
	],
	"meal": [
		["Why are your carrots under the bowl?", "They're keeping warm.", "How kind. Tuck them back in the stew."],
		["Did you leave a slice for me?", "A very thin one.", "I can see daylight through it."],
		["Where's your spoon gone?", "It's somewhere in the stew.", "Thick enough to plow today, isn't it?"],
		["What do you think of the pie?", "I think it needs another taste.", "A very careful judge, I see."],
		["Are you saving that crust?", "The dog asked nicely.", "He has very polite eyes."],
	],
	"work": [
		["How did the sweeping go?", "I got all the dust in one place.", "I see. My left boot."],
		["Can you tell these sacks apart?", "Red knot here, blue knot there.", "Good. That's more than we managed."],
		["How many pegs are left?", "One for each finger.", "Just enough for the sheets, then."],
		["Who stacked the small sticks?", "Me! I made a little house.", "We'll save that one till last."],
		["Did you collect the eggs?", "One hen wouldn't get up.", "She's earned a lie-in."],
	],
	"trouble": [
		["Where'd you get that scrape?", "I fell off a dragon.", "Ah. The one shaped like a bench?"],
		["What woke you up last night?", "Something rattled at the window.", "That old branch scares me too."],
		["What happened to the jug?", "It slipped. I tried to catch it.", "Leave the bits to me. Shoes on, now."],
		["Where's the other mitten?", "I used it to rescue a frog.", "Well, at least one of you was warm."],
		["Why so quiet all of a sudden?", "I think I lost my way.", "Stay by me. We'll walk back together."],
	],
}

static func lines(role: String) -> Array:
	return VOICES.get(role, VOICES["Villager"]).duplicate()

static func exchange(first: String, second: String, topic: String, roll: int) -> Array:
	# Each scene is A/B/A. Swapping speakers would give a child the adult's reply.
	var bank: Dictionary
	if first == "Child":
		bank = CHILDREN if second == "Child" else CHILD_FIRST
	else:
		bank = ADULT_FIRST if second == "Child" else ADULTS
	var choices: Array = bank.get(topic, bank["friends"])
	return choices[posmod(roll, choices.size())].duplicate()
