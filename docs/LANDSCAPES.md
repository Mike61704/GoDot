# The Frontier • fresh worlds

This branch starts new worlds under user://saves/realms_v1/seed_<number>. Old user://saves files are left alone. No conversion is intended. The art checkpoint is draft #49, following #41–48. Resume the paused art queue with crypts, ruins, traps, treasure, prison cells, nests, portals, altars, statues and dragon lairs after the landscape pass.

## Terrain

The streaming grid continues in positive and negative X and Z. Each region is 256 × 256 columns with 256 vertical cells, Y0–255. Sea level is 88. Index a cell as y + (x << 8) + (z << 16). A raw region uses 16 MiB for blocks plus one byte each for height and biome per column. The compressed map payload includes the biome layer when header byte 31 is set. Keep the heightmap and top layer in sync when editing.

WorldGen.landscape(x,z) returns elevation and biome after _setup(seed). Continental elevation, moisture, temperature, uplift, erosion and river channels are sampled in global coordinates. Eleven terrain classes cover sea, coast, river, meadow, woodland, pine forest, marsh, dunes, mesa, foothills and alpine rock. Rivers are terrain cuts filled to sea level. They do not simulate downstream flow. The spawn valley favors accessible meadow. F3 shows the current biome. The map uses elevation shading, including pale peaks. High ground in play uses rock.

Ore attempts favor coal and iron. Diamond veins start at Y2–30, gold at Y8–56, iron at Y12–98 and coal at Y26–142. Caves leave a protected surface crust. Entrances and hand-authored dungeons are future work.

## Future settlements

Use settlement_candidate(x,z,32,3) to scout a 65 × 65 area on an eight-block grid. Verify every cell against live water, trees, edits and nearby structures before placing anything. Reserve larger plots for castles. The survey counts candidate meadow sites only. No settlements or actors spawn yet.

## Review

Run python tools/verify.py world blocks tools sky ui --visual. Inspect landscape_map.png and landscape_views.png. The map samples seed 1337 every four blocks. The voxel views use the real column mesher with a fixed review camera and fog. World X/Z centers are 128/128, -640/384, 896/384 and -1408/-1920. Run tests/save_test.gd separately for negative coordinates and deliberately malformed save cases.

The initial view distance is 192 blocks. Existing explicit settings and the unlimited option remain available. Finite streaming follows the player by chunk with a two-chunk retention margin. Full-height regions use four times the original voxel storage. Check memory and frame times on longer journeys before release.
