# First-person tools for VoxelCraft

## Prompt for Qwen

Create an upright voxel tool as a static GLB. Keep the shaft straight along +Y, with the butt at the bottom and the shaft centered on X=0, Z=0. Put the head across X, with the striking end toward -X. The viewer looks down -Z. Apply transforms before export. Leave the hand, animation, camera and lighting out of the model. Use embedded textures and materials. Match the existing iron pickaxe proportions where practical. Keep the shaft about 8% of total height thick at the grip.

## Install a model

1. Give the inventory item a name and the category "tool" or "weapon". Keep its inventory icon.
2. Save the file under assets/models using the item name in snake case. For example, Iron Axe uses assets/models/iron_axe.glb. Reimport in Godot and rebuild the game.
3. The shared rig fits the model to 0.42 units tall. Its grip sits 18% of the way up from the bottom. To override the grip position, add an empty child node named Grip at the center of the closed fist on the shaft. Only its position is used. Confirm it survives GLB import.
4. For a different filename or size, set props.held_scene and/or props.held_height in the item JSON. Example fields inside props follow.

    "held_scene": "res://assets/models/hammer.glb",
    "held_height": 0.42

All tools share the motion in scripts/arm_view.gd. A missing model falls back to the inventory icon. The grip remains fixed through the swing. Head shapes and lengths vary, so check tip placement in the game. The visual arc does not change mining reach, speed or damage.

## Included models

The game loads 21 models from assets/models. The original iron pickaxe is preserved. The other 20 are standalone GLBs with explicit materials and a Grip marker. The bow uses a centered grip. The remaining tools have a lower grip.

Running python tools/forge_tools.py rebuilds those 20 files and overwrites their current contents. Skip the generator when replacing a tool with a custom GLB. A new model only needs to follow the naming and orientation rules above.

## Verification

Run the Godot editor executable with --headless --script res://tests/grip_test.gd from the project folder. The test checks every tool and weapon over 35 poses, then verifies the missing-model fallback and torch. For a visual check use --resolution 960x540 --script res://tests/grip_capture.gd without headless mode. The capture saves the iron pickaxe at rest and at contact in artifacts/.
