extends RefCounted
## The menu already shows the material and name. Describe the cut or use.

const CoreNotes = preload("res://scripts/craft_notes_core.gd")
const SHAPE_PAIRS := [
	"Turn stairs around an outside corner with one raised quarter.",
	"Join two flights in a recess with an L-shaped upper tread.",
	"Fill the top half of a block for a ceiling or high landing.",
	"Span a doorway with a horizontal beam banded at both ends.",
	"Frame a porch with a vertical post wider at the top and base.",
	"Run eight stepped rows up a straight roof slope.",
	"Join two slopes along a raised outside corner.",
	"Join two slopes in the inward fold of an L-shaped roof.",
	"Cap the peak where two opposite roof slopes meet.",
]

const ARCHITECTURE := [
	"Climb one block on four full-width treads.",
	"Lay a half-height floor or a low step across a path.",
	"Divide rooms with a wall thinner than a full block.",
	"Set a square post at a wall end or beside an opening.",
]

const ROOF := [
	"Lay six courses up a straight roof slope.",
	"Join two slopes along a raised outside corner.",
	"Join two slopes in the inward fold of an L-shaped roof.",
	"Cap the peak where two opposite roof slopes meet.",
	"Mount on a wall for an overhang or start a roof with a gentler slope.",
]

const MASONRY := [
	"Climb one block on four full-width steps.",
	"Fill the lower half of a block for a low step or raised floor.",
	"Fill the upper half of a block for a ceiling or high landing.",
	"Turn stairs into a recess with L-shaped upper treads.",
	"Wrap a flight around an outside corner with narrowing square steps.",
	"Divide a room with a narrow wall and a wider cap.",
	"Frame an opening with a square shaft, flared base and stepped cap.",
	"Top a doorway with a stepped arch and a projecting keystone.",
	"Cover a straight roof pitch with six overlapping courses.",
	"Edge a wall with a quarter-block band of six raised teeth.",
]

const NOTES := {
	718: "Finish a roof edge with flat boards over two short joists.",  # Oak Eaves
	719: "Fill the triangle under a roof peak with stepped oak boards.",  # Oak Gable Cap
	720: "Leave a narrow vertical slit in a thick stone wall.",  # Arrow Loop
	721: "Snap straight slate to the outside wall just below the roof.",  # Slate Eaves

	730: "Build a round stone lookout with a spiral stair inside.",  # Round Watchtower
	731: "Climb four blocks in one turn around a central post.",  # Spiral Stair
	732: "Mount a planter on the wall below a window.",  # Flower Box
	733: "Frame a window with red drapes mounted on the wall.",  # Crimson Curtains
	734: "Light a room with a flickering fire beneath a broad mantel.",  # Stone Fireplace
	735: "Hang a warm light under a beam to keep the floor clear.",  # Hanging Lantern

	844: "Mark a wall bay with crossed diagonal beams.",  # Saltire Half Timber
	845: "Frame a diamond in the middle of a plaster wall.",  # Lozenge Half Timber
	846: "Divide a facade with closely spaced vertical timbers.",  # Close Stud Wall
	847: "Run a herringbone pattern of braces along an upper story.",  # Herringbone Timber
	848: "Center a gable wall on a single upright timber.",  # Crown Post Panel
	849: "Spread angled braces like a fan across a wall bay.",  # Fan Brace Panel
	850: "Repeat peaked braces along a timber facade.",  # Chevron Half Timber
	851: "Break up a tall wall with ladder-like crossbars.",  # Ladder Frame Panel
	852: "Join opposing triangles at the center of a timber bay.",  # Hourglass Timber
	853: "Set a quartered diamond above an entrance.",  # Sunwheel Timber
	854: "Fill a timber frame with brick instead of plaster.",  # Brick Nogging
	855: "Add a woven panel to a cottage wall.",  # Wattle Panel

	856: "Top a gateway with a round arch.",  # Norman Arch
	857: "Finish a tall chapel opening with a pointed arch.",  # Lancet Arch
	858: "Narrow the top corners of a square opening.",  # Shouldered Arch
	859: "Frame a doorway with a curve that turns inward at the base.",  # Horseshoe Arch
	860: "Span a hall entrance with a low, pointed arch.",  # Tudor Arch
	861: "Frame a shrine opening with a pale limestone arch.",  # Trefoil Arch
	862: "Give an arch a curved, pointed crest.",  # Ogee Arch
	863: "Step the sides of a stone opening inward near the top.",  # Corbel Arch
	864: "Fit a shallow curved arch above a low opening.",  # Segmental Arch
	865: "Repeat pairs of arches along a cloister.",  # Double Arcade

	866: "Fit a four-pane window on a sill or beneath a lintel.",  # Mullion Window
	867: "Set a round iron ring over amber panes beneath a beam.",  # Amber Bullseye
	868: "Hang twin pointed panes beneath a chapel lintel.",  # Abbey Twin Lights
	869: "Frame deep blue panes with a pale pointed arch.",  # Sapphire Lancet
	870: "Fill a window with an open iron grid instead of glass.",  # Iron Grille
	871: "Fit horizontal wooden slats below a bell tower beam.",  # Bell Loft Louvers
	872: "Set nine small panes in a timber window frame.",  # Cottage Casement
	873: "Hang fan-shaped amber panes above a doorway.",  # Sunburst Fanlight
	874: "Add a four-lobed window beneath a stone lintel.",  # Quatrefoil Window
	875: "Fit a cross-shaped slit beneath a battlement.",  # Crosslet Loop

	876: "Frame a roof with a single post down the center.",  # King Post Truss
	877: "Frame a wide roof bay with paired upright posts.",  # Queen Post Truss
	878: "Finish a hall roof with short beams projecting inward.",  # Hammerbeam Truss
	879: "Cross angled beams above the center of a hall.",  # Scissor Truss
	880: "Frame a cottage roof with two timbers that meet at the peak.",  # Cruck Frame
	881: "Brace an open wall bay with an X of timbers.",  # Cross Braced Bay
	882: "Frame the upper corners of a bay with short diagonal braces.",  # Knee Brace Bay
	883: "Set a projecting brace beneath a balcony edge.",  # Gallery Bracket

	884: "Line a wooden gallery with a row of shaped spindles.",  # Turned Elm Rail
	885: "Edge a cloister walk with a low stone railing.",  # Cloister Balustrade
	886: "Top a courtyard fence with a row of pointed metal tips.",  # Spearhead Railing
	887: "Divide garden beds with an open diamond lattice.",  # Diamond Trellis
	888: "Mark pasture edges with horizontal wooden rails.",  # Split Rail
	889: "Finish a castle wall with a raised parapet.",  # Lombard Parapet
	890: "Border a yard with six close-set upright boards.",  # Shingled Paling
	891: "Separate garden plots with a woven fence panel.",  # Woven Hurdle

	892: "Crown a tower corner with an ornamented stone point.",  # Crocketed Pinnacle
	893: "Finish a turret with a bulb-shaped roof ornament.",  # Onion Finial
	894: "Top a chimney stack with a narrow brick outlet.",  # Brick Chimney Pot
	895: "Set a slatted vent along the roofline.",  # Louvred Roof Vent
	896: "Top a dovecote with a small roof and bird openings.",  # Dovecote Crown
	897: "Mark a tower or gate with a raised basket of flames.",  # Beacon Cresset
	898: "Finish a roof peak with a lily-shaped ornament.",  # Fleur Finial
	899: "Build a stair-step outline at the end of a pitched roof.",  # Stepped Gable End

	900: "Show blue plates on shelves above a kitchen cupboard.",  # Cobalt Plate Dresser
	901: "Set a thick chopping block and cleaver beside the kitchen door.",  # Butcher Block
	902: "Give a bakery a long trough for dough beside the oven.",  # Kneading Trough
	903: "Set a churn with an upright dasher in a dairy corner.",  # Butter Dasher
	904: "Display a hand mill beside grain sacks in a bakery.",  # Hand Quern
	905: "Frame a bakery display with a brick oven, not a cooking station.",  # Brick Bread Oven
	906: "Stand a hanging soup pot on three legs by the hearth.",  # Soup Kettle Tripod
	907: "Add a copper pan with fish to a kitchen display.",  # Copper Fish Pan
	908: "Keep a row of blades on display near the butcher block.",  # Kitchen Knife Stand
	909: "Set out a small salt bowl and spoon for a feast.",  # Salt Cellar and Spoon
	910: "Fill a bakery stall with a basket of loaves.",  # Harvest Loaf Basket
	911: "Pair a board of cheese with a tasting cask.",  # Cheese Tasting Board
	912: "Set a pail of apples beneath an orchard tree.",  # Apple Picking Pail
	913: "Place a pot of honey beside the bread basket.",  # Honey Crock
	914: "Hang garlic from a freestanding rack in the pantry.",  # Garlic Drying Tree
	915: "Line a produce stall with bins of cabbage.",  # Cabbage Bin
	916: "Group sacks of roots in a cellar corner.",  # Root Cellar Sacks
	917: "Raise a berry tart above the rest of a pastry display.",  # Berry Tart Stand
	918: "Lay out chopped herbs on a kitchen work surface.",  # Herb Chopping Slab
	919: "Fill a narrow pantry gap with rows of small drawers.",  # Spice Drawer Tower

	920: "Divide an inn into a serving area and a taproom.",  # Taproom Counter
	921: "Set a tasting barrel behind the bar or in a wine cellar.",  # Cellar Tasting Cask
	922: "Line a cellar wall with bottles in a wooden rack.",  # Wine Bottle Rack
	923: "Set out a round tray of mugs for a tavern crowd.",  # Tankard Round
	924: "Display a drinking horn on its wooden supports.",  # Mead Horn Cradle
	925: "Mark a gambling table with a dice cup and stakes.",  # Dice Cup and Stakes
	926: "Lay out a board game for a quiet tavern corner.",  # Morris Game Board
	927: "Display rows of room keys behind the inn counter.",  # Inn Key Board
	928: "Mark a bard's corner with a stringed lute.",  # Minstrel Lute
	929: "Stand a triangular harp beside the fireplace.",  # Hearth Harp
	930: "Set a drum beside the stage at a fair.",  # Festival Drum
	931: "Line the tavern wall with a high-backed bench.",  # Tavern Settle
	932: "Tuck a low woven seat beside the bar.",  # Rush Seat Stool
	933: "Make a roast bird the centerpiece of a feast.",  # Roast Goose Platter
	934: "Set a candlelit table at the head of a great hall.",  # Banquet High Table
	935: "Group three flickering candles on one branched stand.",  # Three Arm Candlestick
	936: "Put a short set of steps beside a tall bookcase.",  # Library Step Stool
	937: "Stand a chalkboard menu by the taproom entrance.",  # Alewife Chalk Menu
	938: "Display a jar of eggs among the snacks at the bar.",  # Pickled Egg Jar
	939: "Finish an inn counter with a small service bell.",  # Inn Bell

	940: "Press {use} to set your home here. Sleep at night until dawn.",  # Curtained Tester Bed
	941: "Place a small cradle on curved runners beside a bed.",  # Rocking Cradle
	942: "Line a bedroom wall with a cupboard for household linens.",  # Linen Press
	943: "Display folded blankets across upright ladder rungs.",  # Blanket Ladder
	944: "Set a framed mirror in a dressing corner.",  # Dressing Glass
	945: "Store 24 stacks in this footlocker and set your home here.",  # Slipper Chest
	946: "Stand a pegged coat rack near the entry.",  # Peg Rail Coat Tree
	947: "Set a deep wooden tub behind a privacy screen.",  # Bathing Tub
	948: "Pair a water pitcher and basin in a guest room.",  # Ewer Washstand
	949: "Make a wash corner with a scrubbing board and pail.",  # Washboard Pail
	950: "Stand a drying rack beside the wash tub.",  # Laundry Horse
	951: "Leave a broom and dustpan beside the kitchen door.",  # Birch Broom and Pan
	952: "Set a small load of firewood beside the hearth.",  # Log Scuttle
	953: "Display long fire tools beside a fireplace.",  # Fireplace Irons
	954: "Put a low screen in front of an open hearth.",  # Ember Guard
	955: "Furnish a nursery with a toy horse on curved runners.",  # Carved Rocking Horse
	956: "Add a miniature house to a child's room.",  # Nursery Dollhouse
	957: "Set a basket of sewing supplies beside a chair.",  # Sewing Hamper
	958: "Add a low patchwork cushion to a sitting room.",  # Patchwork Pouffe
	959: "Divide a sleeping or bathing area with a folding partition.",  # Folding Privacy Screen

	960: "Show five bolts of cloth side by side at a market stall.",  # Mercer Bolt Stand
	961: "Display a torso on a stand in a tailor's shop.",  # Tailor Dress Form
	962: "Raise a hat above a shop counter on a narrow stand.",  # Hatter Perch
	963: "Show a foot-shaped shoe mold on a cobbler's bench.",  # Cobbler Last
	964: "Mark a merchant's counter with a pair of balance pans.",  # Counting Balance
	965: "Lay out coins for a money changer's display.",  # Money Changer Tray
	966: "Set a beaded counting frame beside a merchant's scales.",  # Counting Frame
	967: "Show off gems against a velvet lining.",  # Jeweler Velvet Case
	968: "Group scent bottles on a round shop display.",  # Perfume Carousel
	969: "Line an apothecary wall with small open compartments.",  # Apothecary Pigeonholes
	970: "Display a still in an alchemist's workshop.",  # Distillation Alembic
	971: "Place a vat of dye beside a cloth display.",  # Dye Vat
	972: "Set paired wool combs beside a spinning wheel.",  # Wool Carding Paddles
	973: "Show needlework stretched across a round frame.",  # Embroidery Hoop
	974: "Stand bundles of rushes in a chandler's workshop.",  # Rushlight Maker
	975: "Display hanging poultry at a butcher's stall.",  # Poultry Market Rail
	976: "Set out a chilled fish display at the market.",  # Fishmonger Ice Box
	977: "Show rows of dipped candles on a workshop rack.",  # Tallow Dip Rack
	978: "Fill a sweet stall with cones of sugared nuts.",  # Candied Nut Cones
	979: "Arrange flower displays at several heights.",  # Florist Tiered Display

	980: "Make a candlelit writing corner in a library.",  # Scribe Writing Desk
	981: "Display a scroll case near a scribe's desk.",  # Scroll Cylinder
	982: "Lay out a cartographer's workspace in a study.",  # Mapmaking Table
	983: "Show an open prayer book with decorated pages.",  # Illuminated Psalter
	984: "Stand a framed sandglass on a scholar's desk.",  # Hourglass Cage
	985: "Display a brass star chart in an observatory.",  # Brass Star Dial
	986: "Leave a stack of sealed letters at a courier's desk.",  # Sealed Letter Bundle
	987: "Fit out a bindery with a screw press for books.",  # Bookbinding Screw Press
	988: "Raise a manuscript on a stand for a reading hall.",  # Manuscript Lectern
	989: "Set up an artist's corner with an upright canvas stand.",  # Painting Easel
	990: "Lay out paint colors beside an easel.",  # Pigment Palette
	991: "Place a prayer bench facing the altar.",  # Chapel Kneeler
	992: "Arrange candles on three rising tiers at a shrine.",  # Votive Candle Steps
	993: "Give a chapel a small shrine for sacred relics.",  # Reliquary Shrine
	994: "Mark a herald's position with a narrow flag.",  # Herald Pennant
	995: "Set a bird perch in a falconer's yard.",  # Falcon Perch
	996: "Add a round barred cage to a garden room.",  # Songbird Cage
	997: "Stand a packed travel frame near an inn entrance.",  # Travel Pack Frame
	998: "Mark a pilgrim stop with a rack of walking staffs.",  # Pilgrim Staff Stand
	999: "Set a low scraper outside a muddy entryway.",  # Doorstep Boot Scraper

	1000: "Set a tall yellow bloom behind shorter garden flowers.",  # Sunflower
	1001: "Edge a path with six white flowers with gold centers.",  # Oxeye Daisies
	1002: "Scatter bright red flowers with dark centers through grass.",  # Scarlet Poppies
	1003: "Carpet a woodland path with drooping blue bells.",  # Bluebell Drift
	1004: "Line a back border with tall spikes of pink bells.",  # Foxglove Spires
	1005: "Repeat low purple flower spikes along a herb garden path.",  # Wild Lavender
	1006: "Brighten a spring border with three yellow trumpet blooms.",  # Golden Daffodils
	1007: "Place purple blooms on the bank beside a pond.",  # Marsh Iris
	1008: "Add tall blue flower spikes behind a low border.",  # Wild Lupine
	1009: "Break up marsh grass with tufts of white seed heads.",  # Cotton Grass
	1010: "Fill a shady corner with spreading fern fronds.",  # Sword Fern
	1011: "Edge a woodland path with curled young fern shoots.",  # Fiddleheads
	1012: "Set a rosette of pointed leaves among desert rocks.",  # Silver Agave
	1013: "Group paddle-shaped cactus stems along a dry trail.",  # Prickly Pear
	1014: "Dot a sandy garden with round spiny cacti.",  # Spiny Barrel Cactus
	1015: "Fill gaps beneath trees with low patches of sorrel.",  # Wood Sorrel
	1016: "Set six spotted red mushroom caps in a small ring.",  # Fly Agaric Ring
	1017: "Cluster mushrooms around the base of a tree.",  # Honey Fungus
	1018: "Use morels in mushroom stew or place a patch under trees.",  # Morel Patch
	1019: "Add a fan of golden mushrooms to the forest floor.",  # Chanterelle Fans

	1020: "Give a village green a broad canopy and a thick trunk.",  # Ancient Oak
	1021: "Line a lane with slim white trunks marked by dark bark.",  # Silver Birch
	1022: "Let drooping branches frame a pond bank.",  # Weeping Willow
	1023: "Add a crown of orange and red leaves to a woodland edge.",  # Autumn Maple
	1024: "Line a garden walk with pink blossom canopies.",  # Blossoming Cherry
	1025: "Start an orchard row with a small apple tree.",  # Cider Apple Tree
	1026: "Add yellow fruit to a low green orchard canopy.",  # Lemon Tree
	1027: "Set a berry-laden tree beside a cottage gate.",  # Rowan Tree
	1028: "Line a drive with tall narrow crowns.",  # Lombardy Poplar
	1029: "Spread a flat canopy over a dry hillside.",  # Flat Top Acacia
	1030: "Group tall tiers of dark green branches on a mountain slope.",  # Mountain Spruce
	1031: "Mix blue-green boughs into a stand of spruce.",  # Blue Fir
	1032: "Mark a forest trail with a tall, thick-trunked evergreen.",  # Redwood
	1033: "Angle a leaning pine toward the edge of a cliff.",  # Windswept Pine
	1034: "Frame an oasis with long fronds and hanging dates.",  # Date Palm
	1035: "Mark a storm-damaged grove with a bare broken trunk.",  # Lightning Snag
	1036: "Fill a low hedge with shoots from cut hazel.",  # Coppiced Hazel
	1037: "Set a cut stump with shelf mushrooms beside a forest path.",  # Bracket Fungus Stump
	1038: "Lay a hollow trunk across a woodland clearing.",  # Hollow Fallen Log
	1039: "Screen a garden edge with a clump of jointed green stems.",  # Bamboo Stand

	1040: "Break up a green hillside with moss-covered boulders.",  # Mossy Granite
	1041: "Mark a pass with a tall stone split down the middle.",  # Split Monolith
	1042: "Line a volcanic cliff with upright stone columns.",  # Basalt Pipes
	1043: "Scatter flat rock fragments at the foot of a slope.",  # Slate Scree
	1044: "Frame a desert trail with a natural arch of stone.",  # Sandstone Arch
	1045: "Give a canyon a narrow rock spire with a broad cap.",  # Wind Carved Hoodoo
	1046: "Edge a stream with a patch of small rounded stones.",  # River Pebbles
	1047: "Mark a trail fork with a balanced stack of stones.",  # Balanced Cairn
	1048: "Cluster sharp limestone spires at a cave mouth.",  # Limestone Needles
	1049: "Lay out a ring of stones in a clearing.",  # Stone Fairy Ring
	1050: "Show purple crystals inside a split rock.",  # Amethyst Geode
	1051: "Fan pale crystal points out from a cave floor.",  # Quartz Fan
	1052: "Mark a mine entrance with copper-colored rock, not ore.",  # Copper Outcrop
	1053: "Add a yellow mineral deposit to a volcanic landscape.",  # Sulfur Vent
	1054: "Set a jagged shard of ice in a snowy pass.",  # Glacial Shard

	1055: "Join plots into rows of golden grain with fine bristles.",  # Barley Plot
	1056: "Tile a field with pale grains hanging from slender stems.",  # Oat Patch
	1057: "Line a field with tall stalks bearing yellow ears.",  # Sweetcorn Row
	1058: "Lay out low rice shoots on wet-looking soil.",  # Rice Paddy
	1059: "Fill a grain field with upright russet seed heads.",  # Millet Stand
	1060: "Use with beetroot in vegetable stew or lay out a purple crop row.",  # Red Cabbage Bed
	1061: "Edge a kitchen garden with four leafy green rosettes.",  # Butter Lettuce
	1062: "Pair with red cabbage for vegetable stew or display rows of beets.",  # Beetroot Row
	1063: "Line a garden bed with white bulbs and thin green shoots.",  # Spring Onions
	1064: "Run rows of upright leek leaves along a vegetable bed.",  # Leek Furrow
	1065: "Fill a harvest garden with low vines and orange pumpkins.",  # Pumpkin Patch
	1066: "Trail striped melons along the edge of a field.",  # Striped Melon Vine
	1067: "Set a low mound of berries at the front of a garden.",  # Strawberry Mound
	1068: "Add height to a kitchen garden with staked tomatoes.",  # Tomato Stakes
	1069: "Run bean vines up supports along a garden edge.",  # Climbing Beans
	1070: "Make a vineyard row with grapes trained over a frame.",  # Grape Arbor
	1071: "Border a brewery yard with hops on tall poles.",  # Hop Poles
	1072: "Add bright peppers to rows of leafy vegetables.",  # Pepper Plants
	1073: "Break up a green garden bed with purple fruit.",  # Eggplant Bed
	1074: "Set flowering potato plants along a cottage path.",  # Potato Blossoms

	1075: "Mark the center of a field with a straw watchman.",  # Field Scarecrow
	1076: "Stand a picking ladder beside a fruit tree.",  # Orchard Ladder
	1077: "Set a toothed soil rake beside a ploughed field.",  # Tine Harrow
	1078: "Display a hand-guided plough at the end of a furrow.",  # Walking Plough
	1079: "Park a seed drill beside straight rows of grain.",  # Seed Drill
	1080: "Pair a fruit press with apple pails in an orchard yard.",  # Cider Press
	1081: "Display a grain sieve beside the threshing floor.",  # Winnowing Sieve
	1082: "Set a rack of flails beside harvested grain.",  # Threshing Flail Stand
	1083: "Place a compost enclosure at the edge of a vegetable patch.",  # Compost Bin
	1084: "Set a woven hive among orchard trees.",  # Bee Skep
	1085: "Hang herbs on a frame beside a kitchen garden.",  # Herb Drying Frame
	1086: "Set a water collector beside a cottage or garden shed.",  # Rain Catcher
	1087: "Park a single-wheel barrow beside a garden path.",  # Garden Wheelbarrow
	1088: "Set a copper can beside a row of seedlings.",  # Copper Watering Can
	1089: "Park a heavy stone cylinder at the edge of a field.",  # Stone Field Roller

	1090: "Line a pond bank with tall brown seed spikes.",  # Cattail Bank
	1091: "Group reed stems with tufted tops along a riverbank.",  # Papyrus Clump
	1092: "Float flowering leaves on the surface of a pond.",  # Flowering Lily Pads
	1093: "Place a pink bloom directly on water.",  # Pink Lotus
	1094: "Cover patches of water with small floating leaves.",  # Floating Duckweed
	1095: "Lay a piece of weathered wood along the shore.",  # River Driftwood
	1096: "Display a woven fish trap on the riverbank.",  # Reed Fish Trap
	1097: "Stretch a net between poles on a fishing beach.",  # Net Drying Poles
	1098: "Mark the end of a dock with a rope-wrapped post.",  # Rope Mooring Post
	1099: "Place a raft of bundled reeds on water as scenery.",  # Rush Bundle Raft

	1100: "Mark a knight's shrine with a sword set in rock.",  # Oathblade in Stone
	1101: "Display intersecting metal rings in a wizard's observatory.",  # Starfall Orrery
	1102: "Set a nest of wyvern eggs on a high ledge.",  # Wyvern Egg Nest
	1103: "Stand a framed mirror in a sorcerer's chamber.",  # Sorcerer Mirror
	1104: "Add a flower of crystals to a cavern garden.",  # Crystal Bloom
	1105: "Frame a magical gateway with runes; it does not teleport.",  # Rune Portal
	1106: "Furnish a spell study with a raised book stand.",  # Enchanter Lectern
	1107: "Set a six-string harp in a moonlit shrine.",  # Moon Harp
	1108: "Disguise a toothy sculpture as a chest; no storage.",  # Mimic Coffer
	1109: "Crown a pedestal with a red and gold bird spreading its wings.",  # Phoenix Perch

	1110: "Center a shrine on a sun emblem flanked by flickering candles.",  # Sunburst Altar
	1111: "Place an offering basin in a shrine by the sea.",  # Tidal Offering Pool
	1112: "Mark a pilgrim road with a bell suspended between posts.",  # Pilgrim Bell
	1113: "Set a crescent emblem at the end of a shrine path.",  # Crescent Shrine
	1114: "Give a sacred grove a tree on a low plinth.",  # Spirit Tree
	1115: "Line four stone steps with rows of votive candles.",  # Votive Stair
	1116: "Place a winged relic case behind an altar.",  # Winged Reliquary
	1117: "Mark a roadside stop with a candlelit chapel.",  # Wayside Chapel
	1118: "Set a lotus-shaped basin near a temple entrance.",  # Lotus Font
	1119: "Mark a burial ground with a carved upright monument.",  # Ancestor Totem

	1120: "Line a ruined hall with broken columns.",  # Fractured Colonnade
	1121: "Scatter a toppled column cap among temple ruins.",  # Fallen Capital
	1122: "Frame a ruined entrance with a thorn-covered arch.",  # Thorned Arch
	1123: "Make a giant stone face emerge from the ground.",  # Buried Titan Head
	1124: "Lead into a ruin with six uneven, broken steps.",  # Rubble Stairway
	1125: "Leave an ivy-framed window standing in a ruined wall.",  # Ivy Window Ruin
	1126: "Carry a raised stone channel over a pair of arches.",  # Lost Aqueduct
	1127: "Give a ruined courtyard a stone dial, not a working clock.",  # Ancient Sundial
	1128: "Mark an old boundary with a cracked carved stone.",  # Split Runestone
	1129: "Lay a patterned floor remnant in a ruined courtyard.",  # Sunken Mosaic

	1130: "Furnish a dungeon with a barred cage for scenery.",  # Prison Cage
	1131: "Cover a pit with a spiked grate; the spikes deal no damage.",  # Spiked Pit Grate
	1132: "Set a wooden restraint frame in a prison yard.",  # Dungeon Stocks
	1133: "Give a crypt a red seat with a tall, spiked back.",  # Bone Throne
	1134: "Place a stone coffin at the center of a crypt.",  # Crypt Sarcophagus
	1135: "Mark a tomb with skulls and two flickering candles.",  # Skull Cairn
	1136: "Set a chain hoist beside a gate as a fixed display.",  # Chain Winch
	1137: "Fit a round barred drain at the edge of a canal.",  # Sewer Outfall
	1138: "Frame a corridor with a fixed blade; it does not swing.",  # Pendulum Trap
	1139: "Add a decorative lock to a vault entrance.",  # Vault Lock

	1140: "Arch giant ribs over the floor of a dragon's lair.",  # Dragon Ribcage
	1141: "Cluster spider eggs in the corner of a cave.",  # Spider Egg Clutch
	1142: "Circle a cavern clearing with oversized mushroom caps.",  # Giant Mushroom Ring
	1143: "Block a goblin camp approach with a rough barricade.",  # Goblin Barricade
	1144: "Mark a ritual site with five flickering candles.",  # Necromancer Circle
	1145: "Display piles of coins in a vault; no loot to collect.",  # Treasure Hoard
	1146: "Park a mine cart at the mouth of a tunnel.",  # Dwarf Mine Skip
	1147: "Cluster pointed rock spires on a cave floor.",  # Stalagmite Cluster
	1148: "Face a carved idol down a passage; it fires no darts.",  # Poison Dart Idol
	1149: "Float a candlelit ferry on water as a fixed landmark.",  # Underworld Ferry

	1150: "Pitch a ranger's shelter at the edge of a camp.",  # Ranger Tent
	1151: "Set up a spit over flickering flames for camp scenery.",  # Roasting Spit
	1152: "Press {use} to set your respawn point at camp. Sleep at night.",  # Scout Bedroll
	1153: "Show a pot over a campfire; use a furnace to cook.",  # Trail Cookpot
	1154: "Stand a hide on a drying frame at a hunter's camp.",  # Hide Stretcher
	1155: "Stack logs in a low frame beside a campfire.",  # Firewood Cradle
	1156: "Lay out a route map at the center of an expedition camp.",  # Expedition Map Table
	1157: "Face a red and white bullseye down an archery lane.",  # Archery Target
	1158: "Set a signal horn at a lookout post.",  # Watch Horn
	1159: "Stretch a sling bed between two freestanding posts.",  # Field Hammock
	1160: "Set a pair of pack baskets beside a caravan.",  # Pack Panniers
	1161: "Mark a hilltop with a tall, open signal fire.",  # Signal Beacon
	1162: "Stretch a line of washing across a camp.",  # Camp Wash Line
	1163: "Set a small folding seat by the fire.",  # Folding Camp Stool
	1164: "Hang supplies from a three-legged camp stand.",  # Provision Tripod

	1165: "Display a ship's anchor on the quay.",  # Harbor Anchor
	1166: "Stand a spoked wheel at the helm of a model ship.",  # Helmsman Wheel
	1167: "Stack fishing gear on the quay around a crab trap.",  # Crab Pot
	1168: "Set a rope drum near a berth on the dock.",  # Mooring Capstan
	1169: "Stretch a fishing net on a frame by the pier.",  # Fishing Net Frame
	1170: "Float a marker on water to outline a harbor channel.",  # Sea Buoy
	1171: "Display a pearl inside an open shell.",  # Pearl Oyster
	1172: "Group branching coral in a coastal display.",  # Coral Garden
	1173: "Mark a loading berth with a dockside crane.",  # Harbor Crane
	1174: "Display a salvaged ship carving in a harbor yard.",  # Salvaged Figurehead
	1175: "Line up a boarding ramp with the end of a pier.",  # Dock Gangway
	1176: "Set a telescope at a coastal lookout as scenery.",  # Mariner Spyglass
	1177: "Stand long fishing spears in a dockside rack.",  # Harpoon Stand
	1178: "Display fish drying on a shore rack.",  # Fish Drying Rack
	1179: "Mark the coast with a red and white striped tower.",  # Reef Lighthouse

	1180: "Set a skiff on water with room under the whole hull; it stays put.",  # River Skiff
	1181: "Float a striped sail beside a pier; the boat stays in place.",  # Striped Sailboat
	1182: "Lay seven logs side by side on water as a stationary raft.",  # Timber Raft
	1183: "Display a royal chair on long carrying poles.",  # Royal Sedan Chair
	1184: "Park a low ore sled beside a mine entrance.",  # Ore Sledge
	1185: "Aim a siege engine over the ramparts; it does not fire.",  # Siege Ballista
	1186: "Park a courier's chariot beside a stable.",  # Courier Chariot
	1187: "Leave a spare wagon wheel at a caravan stop.",  # Caravan Wheel
	1188: "Leave water under the entire hull of this stationary cabin boat.",  # Canal Barge
	1189: "Display a balloon with a flickering burner; it stays grounded.",  # Sky Balloon
}


static func describe(id: int, touch := false) -> String:
	# builder_shapes pairs materials; architecture46 groups six materials
	# per form, then five roof forms per covering. masonry522 repeats ten cuts.
	if id >= 700 and id <= 717:
		return SHAPE_PAIRS[(id - 700) >> 1]
	if id >= 800 and id <= 823:
		return ARCHITECTURE[floori((id - 800) / 6.0)]
	if id >= 824 and id <= 843:
		return ROOF[(id - 824) % 5]
	if id >= 1200 and id <= 1279:
		return MASONRY[id % 10]
	return CoreNotes.format_control(NOTES.get(id, ""), touch)
