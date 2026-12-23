"""Check VoxelCraft's staged snapshot. Never stage, commit, push or edit a save."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "work" / "quality"
ROUTES = {
    "highway": ("king_roads_options:KING_ROADS_OPTIONS_OK storage_stacks516:STORAGE_STACKS_OK highway_stops:HIGHWAY_STOPS_OK highway_market:HIGHWAY_MARKET_OK buyers516_test:BUYERS516_DISK_OK "
                "buyers516_catalog:BUYERS516_LOOT_OK buyers516_balance:BUYERS516_BALANCE_OK market516:MARKET516_OK party_wander:PARTY_WANDER_OK "
                "highway_signs_test:HIGHWAY_SIGNS_OK highway_signs_generated:HIGHWAY_SIGNS_GENERATED_OK "
                "highway_stairs_test:HIGHWAY_STAIRS_OK highway_stairs_travel:HIGHWAY_STAIRS_TRAVEL_OK "
                "wayside_huts_test:WAYSIDE_HUTS_SURVEY_OK wayside_huts_walk:WAYSIDE_HUTS_WALK_OK", "economy_review"),
    "wayfarers": ("wayfinder:WAYFINDER_OK travel_atlas_test:TRAVEL_ATLAS_OK travel_atlas_stream:TRAVEL_ATLAS_STREAM_OK "
                  "king_roads_test:KING_ROADS_OK king_roads_survey:KING_ROADS_SURVEY_OK king_roads_ride:KING_ROADS_RIDE_OK "
                  "road_folk_test:ROAD_FOLK_OK road_folk_generated:ROAD_FOLK_GENERATED_OK compass_wayfarers:COMPASS_WAYFARERS_OK "
                  "compass_play:COMPASS_PLAY_OK world_map_wayfarers:WORLD_MAP_WAYFARERS_OK world_map_controls:WORLD_MAP_CONTROLS_OK wayfinder_pad:WAYFINDER_PAD_OK "
                  "horse_ride:HORSE_TRAINING_OK party_sheet_live:PARTY_SHEET_LIVE_OK party_field:PARTY_FIELD_OK wolf_pack_loot:WOLF_PACK_LOOT_OK", "compass_layout"),
    "arcana": ("arcana_rules:ARCANA_RULES_OK arcana_live:ARCANA_LIVE_OK party_aggro:PARTY_AGGRO_OK party_field:PARTY_FIELD_OK wolf_orders:WOLF_ORDERS_OK "
               "arcana_bindings:ARCANA_BINDINGS_OK grimoire_test:GRIMOIRE_OK grimoire_live:GRIMOIRE_LIVE_OK mage_hall_stairs:MAGE_HALL_STAIRS_OK "
               "bound_magic_test:BOUND_MAGIC_OK school_magic_test:SCHOOL_MAGIC_TEST "
               "wolf_pack_store:WOLF_PACK_STORE_OK wolf_pack_loot:WOLF_PACK_LOOT_OK wolf_pack_input:WOLF_PACK_INPUT_OK", ""),
    "oath": ("oath_input:OATH_INPUT_OK horse_resume:HORSE_RESUME_OK unmounted_resume:UNMOUNTED_RESUME_OK rpg_audio:RPG_AUDIO_OK rest513:REST513_OK pad_gameplay:PAD_GAMEPLAY_OK pad_menu:PAD_MENU_OK "
             "wolf_friend_test:WOLF_FRIEND_OK wolf_friend_input:WOLF_INPUT_OK progression513:PROGRESSION513_OK conjure_test:CONJURE_TEST "
             "guild_shop_test:GUILD_SHOP_OK mage_hall_test:MAGE_HALL_OK mage_hall_voice:MAGE_HALL_VOICE_OK party_sheet_test:PARTY_SHEET_OK "
             "save_names_test:SAVE_NAMES_OK save_names_guard:SAVE_NAMES_GUARD_OK craft_audit513:CRAFT_AUDIT_OK prop_use_test:PROP_USE_OK", ""),
    "trails": ("hard_rock:HARD_ROCK_OK trail_audio:TRAIL_AUDIO_OK horse_ride:HORSE_TRAINING_OK rowboat_test:ROWBOAT_OK boat_resume:BOAT_RESUME_OK castle_stable_test:CASTLE_STABLE_OK travel_catalog:TRAVEL_CATALOG_OK "
               "furnace_reuse:FURNACE_REUSE_OK drink512:DRINK512_OK deep_caves_test:DEEP_CAVES_OK deep_caves_depth:DEEP_DEPTH_OK staff512:STAFF512_OK "
               "surface_foes:SURFACE_FOES_OK human_footwork:HUMAN_FOOTWORK_OK wood_witch_test:WOOD_WITCH_PASSAGE_OK predators_test:PREDATORS_OK predators_spawn:PREDATORS_SPAWN_OK chest_home:CHEST_HOME_OK home_spawn_test:HOME_SPAWN_OK", ""),
    "depths": ("belt_lantern:BELT_LANTERN_OK cave_encounters_test:CAVE_ENCOUNTERS_OK creature_audio_test:CREATURE_AUDIO_OK minecart:MINECART_SURVIVAL_OK minecart_mesh:MINECART_MESH_OK old_mines_test:OLD_MINES_OK old_mines_play:OLD_MINES_PLAY_OK reward_fx_test:REWARD_OK settlement_stairs:SETTLEMENT_STAIRS_OK talents:TALENTS_OK talents_play:TALENTS_PLAY_OK vault_cycle:VAULT_CYCLE_OK vault_cycle_map:VAULT_CYCLE_MAP_OK", ""),
    "tiers": ("weapon_progression:WEAPON_PROGRESSION_OK craft_notes_core_test:CRAFT_NOTES_CORE_OK craft_notes_build_test:CRAFT_NOTES_BUILD_OK craft_benefits:CRAFT_BENEFITS_OK weapon_timing:WEAPON_TIMING_OK combat_balance:COMBAT_BALANCE_OK witch_1234:WITCH_1234_OK", ""),
    "mobile": ("mobile_boot:MOBILE_BOOT_OK touch_jump:TOUCH_JUMP_OK touch_controls_test:TOUCH_CONTROLS_OK mobile_inventory:MOBILE_INVENTORY_OK touch_settings_test:TOUCH_SETTINGS_OK", "fold_play"),
    "slate": ("fish_gables:FISH_GABLES_OK roof_snap_test:ROOF_SNAP_OK mesher_test:MESHER_OK ore_test:ORE_OK", "ore_light_render"),
    "crafting": ("recipes_test:RECIPES_OK craft_test:CRAFT_OK craft_groups_test:CRAFT_GROUPS_OK shelter_test:SHELTER_OK shelter_use:SHELTER_USE_OK kiln_test:KILN_OK kiln_world:KILN_WORLD_OK dismantle_test:DISMANTLE_OK constructor_test:CONSTRUCTOR_OK family_kit:FAMILY_KIT_OK roof_gables_test:ROOF_GABLES_OK eave_mount:EAVE_MOUNT_OK build_preview_test:BUILD_PREVIEW_OK window_fit_test:WINDOW_FIT_OK roof_edge_test:ROOF_EDGE_OK drop_input:DROP_INPUT_OK masonry522_test:MASONRY522_OK materials_test:MATERIALS_OK kiln_masonry:KILN_MASONRY_OK craft_menu522:CRAFT_MENU522_OK break_feedback_test:BREAK_FEEDBACK_OK shapes_test:SHAPES_OK architecture46_test:ARCH46_OK interiors47_test:INTERIORS47_OK nature48_test:NATURE48_OK adventure49_test:ADVENTURE49_OK homestead_test:HOMESTEAD_OK mechanisms_test:MECHANISMS_OK door_siege_test:DOOR_SIEGE_OK", "craft_review craft_input building_kit bastion_review"),
    "monsters": ("monsters_test:MONSTERS_OK", "monsters_review monsters_variants monsters_ruins"),
    "townsfolk": ("townsfolk_test:TOWNSFOLK_OK", "townsfolk_review townsfolk_variants townsfolk_market"),
    "fauna": ("fauna_test:FAUNA_OK", "fauna_review fauna_pasture"),
    # Script names and the actual success markers printed by each harness.
    "blocks": ("texture_test:TEXTURE_OK tile_edges:TILES_OK mesher_test:MESHER_OK frontier_test:FRONTIER_OK", "block_review frontier_review frontier_house fittings_review fittings_inn trades_review trades_mill trades_crops adventure_review adventure_hall adventure_grip castle_review castle_keep village_review village_square"),
    "tools": ("arm_test:ARM_OK grip_test:GRIP_OK torch_probe:TORCH_PROBE_OK inventory_test:INV_OK held_draw:HELD_DRAW_OK held_contact:HELD_CONTACT_OK icon56_audit:ICON56", "tool_catalog grip_capture"),
    "adventure": ("talk57:TALK57_OK town_lines57:TOWN_LINES57 social57_test:SOCIAL57_OK resident_poses57:RESIDENT_POSES57_OK magic57:MAGIC57_OK held_actions57:HELD_ACTIONS57_OK bard57:BARD57_OK magic_input56:MAGIC_INPUT56_OK held_tools56:HELD_TOOLS56_OK enemy_tactics:ENEMY_TACTICS_OK archery_input:ARCHERY_INPUT_OK creature_audio_test:CREATURE_AUDIO_OK player_magic_test:PLAYER_MAGIC_OK skill_combat56:SKILL_COMBAT_OK skill_paths_test:SKILL_PATHS_OK agendas_day:AGENDAS_DAY_OK workshop56:WORKSHOP56_OK workshop56_world:WORKSHOP56_WORLD_OK", ""),
    "mining": ("mining_probe:MINING_PROBE_RESULT mining_clock_test:HOLD_OK inventory_test:INV_OK", "mining_capture"),
    "watch": ("driver_startup:DRIVER_BOOT_OK guard_encounters:GUARD_ENCOUNTERS lighting571_test:LIGHTING571_OK light_options:LIGHT_OPTIONS_OK vault_candles_test:VAULT_CANDLES_OK", "rain_shelter water_rays"),
    "shops": ("shop_shift_test:SHOP_SHIFT_OK stag_shift_test:STAG_SHIFT_OK social_poses:SOCIAL_POSES_OK street_conversations:STREET_CONVERSATIONS_OK", ""),
    "character": ("character_test:CHARACTER_OK gear_test:GEAR_OK", "gear_review"),
    "economy": ("economy_test:ECONOMY_OK", "economy_review"),
    "realms": ("expedition55:EXPEDITION55_OK city55_test:CITY55_OK local_grade_test:LOCAL_GRADE_OK outlands55:OUTLANDS55_OK deep_vault_scene:VAULT_STAIRS_OK deep_vault_walk:VAULT_WALK_OK threat_test:THREAT_OK vault_run_test:VAULT_RUN_OK vault_play:VAULT_PLAY_OK vault_bridge:VAULT_BRIDGE_OK warden_trial:WARDEN_TRIAL_OK combat_balance:COMBAT_BALANCE_OK dungeon_chart_test:DUNGEON_CHART_OK vault_traversal_test:VAULT_TRAVERSAL_OK witch_1234:WITCH_1234_OK vault_decay_test:VAULT_DECAY_OK settlement_variety:SETTLEMENT_VARIETY_OK spell_duel_test:SPELL_DUEL_OK small_life:SMALL_LIFE_OK weapon_timing:WEAPON_TIMING_OK hunt_rewards_test:HUNT_REWARDS_OK sustenance_test:SUSTENANCE_OK frontier_combat:FRONTIER_COMBAT_OK village_step:VILLAGE_STEP_OK combat_feedback:COMBAT_FEEDBACK_OK audio_world_test:AUDIO_WORLD_OK court_voice_test:COURT_VOICE_OK town_grade_test:GRADE_OK watchtower_test:WATCHTOWER_OK yard_details_test:YARD_DETAILS_OK stair_finish_test:STAIR_FINISH_OK play_audio_test:PLAY_AUDIO_OK score_test:SCORE_OK head_glance_test:HEAD_GLANCE_OK settlement_test:SETTLEMENT_OK royal_keep_test:ROYAL_KEEP_OK house_kit_test:HOUSE_KIT_OK royal_beds_test:ROYAL_BEDS_OK mini_map_test:MINI_MAP_OK street_test:STREET_OK path_test:PATH_OK guild_test:GUILD_OK hearth_test:HEARTH_OK realms_test:REALMS_OK realms_boot:REALMBOOT_OK", "realms_review townscape_review capital_review stonewatch_review hearth_review guild_review motion_detail"),
    "world": ("water_flow_test:WATER_FLOW_OK water_flow_shore:WATER_FLOW_SHORE_OK worldgen_test:WORLDGEN_OK landscape_test:LANDSCAPE_OK landscape_stream:LANDSTREAM_OK ore_test:ORE_OK garden_test:GARDEN_OK mesher_test:MESHER_OK leaf_probe:LEAFSOLID_OK", "grove_capture landscape_map landscape_views"),
    "furnace": ("mixed_seam:SEAM_OK bloomery_jobs:BLOOMERY_JOBS_OK bloomery_panel:BLOOMERY_PANEL_OK bloomery_model:BLOOMERY_MODEL_OK workshop56:WORKSHOP56_OK workshop56_world:WORKSHOP56_WORLD_OK fire_sound_test:FIRE_SOUND_OK fire_world_test:FIRE_WORLD_OK open_flames_test:OPEN_FLAMES_OK candle_fx_test:CANDLE_FX_OK chest_store_test:CHEST_STORE_OK chest_panel_test:CHEST_PANEL_OK panel_scale_test:PANEL_SCALE_OK furnace_fx_test:FURNACE_FX_OK furnace_panel_test:FURNACE_PANEL_OK", ""),
    "sky": ("weather_test:WEATHER_OK fog_test:FOG_OK water_test:WATER_OK", "fog_capture"),
    "ui": ("world_map_test:WORLD_MAP_OK mixer_test:MIXER_OK action_audio_test:ACTION_AUDIO_OK menu_test:MENU_OK ui_test:UI_OK delete_world_test:DELETE_OK inventory_test:INV_OK", "menu_review compass_layout"),
    "input": ("mouse_look_test:LOOK_OK water_test:WATER_OK ui_test:UI_OK", ""),
}
CAPTURES = {
    "fold_play": "fold_cover fold_inner fold_portrait",
    "ore_light_render": "ore_light_render",
    "rain_shelter": "rain_shelter",
    "water_rays": "water_rays_before water_rays_after",
    "bastion_review": "bastion", "motion_detail":"motion_detail",
    "compass_layout": "compass_review", "building_kit": "kit_review",
    "craft_review": "craft_review craft_review_denied craft_review_filter",
    "craft_input": "craft_input lantern_check",
    "gear_review": "gear_577 gear_1280 gear_1920",
    "economy_review": "economy",
    "guild_review": "guild",
    "hearth_review": "hearth",
    "realms_review": "realms", "townscape_review": "townscape", "capital_review": "capital", "stonewatch_review": "stonewatch",
    "landscape_map": "landscape_map", "landscape_views": "landscape_views",
    "monsters_review": "monsters", "monsters_variants": "monsters_variants", "monsters_ruins": "monsters_ruins",
    "townsfolk_review": "townsfolk", "townsfolk_variants": "townsfolk_variants", "townsfolk_market": "townsfolk_market",
    "fauna_review": "fauna", "fauna_pasture": "fauna_pasture",
    "village_review": "village", "village_square": "village_square",
    "castle_review": "castle", "castle_keep": "castle_keep",
    "adventure_review": "adventure", "adventure_hall": "adventure_hall", "adventure_grip": "adventure_grip",
    "trades_review": "trades", "trades_mill": "trades_mill", "trades_crops": "trades_crops",
    "fittings_review": "fittings", "fittings_inn": "fittings_inn",
    "frontier_review": "frontier", "frontier_house": "frontier_house",
    "block_review": "block_review", "tool_catalog": "tool_catalog",
    "grip_capture": "grip_00 grip_17", "mining_capture": "mining",
    "grove_capture": "grove", "fog_capture": "fog_sun fog_dawn fog_night fog_rain",
    "menu_review": "ui_title ui_worlds ui_graphics ui_audio ui_keys ui_inventory ui_creative ui_expansion",
}


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT, text=True).strip()


def engine():
    if os.environ.get("GODOT"):
        return Path(os.environ["GODOT"]).resolve(strict=True)
    base = Path.home() / "Tools" / "Godot"
    for suffix in ("_mono_win64", "_win64"):
        name = "Godot_v4.7.2-stable" + suffix
        path = base / name / (name + "_console.exe")
        if path.is_file():
            return path
    if shutil.which("godot"):
        return Path(shutil.which("godot"))
    raise RuntimeError("Set GODOT to the Godot 4.7.2 console executable.")


def inspect_log(text, marker, importing=False):
    # This PC's Mono editor emits these diagnostics during import even on
    # clean main. Surface each explicitly. Never discount gameplay errors.
    known = (".NET Sdk not found. The required version is '10.0.15'.",
             'EditorSettings not instantiated yet when getting setting "export/android/shutdown_adb_on_exit".',
             "Cannot represent 0x9E3779B97F4A7C15 as a 64-bit signed integer, since the value is too large.",
             "Cannot represent 0xC2B2AE3D27D4EB4F as a 64-bit signed integer, since the value is too large.")
    success = ""
    for line in text.splitlines():
        line = line.strip()
        if importing and line.startswith("ERROR: ") and line[7:] in known:
            print("BASELINE", line)
            continue
        if re.search(r"(^|\s)(ERROR:|FAIL:|[A-Z_]+_FAIL\b|[A-Z_]+_FAILED\b)", line):
            raise RuntimeError(line[:300])
        if marker and (line == marker or line.startswith(marker + " ")):
            success = line
    if marker and not success:
        raise RuntimeError("missing " + marker)
    return success


def run(exe, project, report, name, marker="", visual=False, silent=False):
    log = report / (name + ".log")
    cmd = [str(exe), "--path", str(project), "--log-file", str(report / (name + ".engine.log"))]
    if not visual:
        cmd.append("--headless")
    if name == "import":
        cmd.append("--import")
    else:
        cmd += ["--max-fps" if name in ("highway_market", "market516", "party_sheet_live", "wayfinder_pad", "world_map_wayfarers", "road_folk_test", "road_folk_generated", "wolf_pack_input", "wolf_pack_loot", "arcana_bindings", "bound_magic_test", "school_magic_test", "grimoire_test", "grimoire_live", "wolf_orders", "arcana_live", "pad_gameplay", "pad_menu", "mage_hall_voice", "mage_hall_test", "save_names_test", "save_names_guard", "guild_shop_test", "party_sheet_test", "conjure_test", "wolf_friend_test", "wolf_friend_input", "rpg_audio", "rest513", "drink512", "deep_caves_test", "wood_witch_test", "staff512", "predators_test", "horse_ride", "rowboat_test", "castle_stable_test", "trail_audio", "reward_fx_test", "mixed_seam", "small_life", "spell_duel_test", "warden_trial", "creature_audio_test", "archery_input", "enemy_tactics", "player_magic_test", "magic_input56", "skill_combat56", "drop_input", "held_actions57", "bard57", "talk57", "magic57", "street_conversations") else "--fixed-fps", "60", "--script", "res://tests/" + name + ".gd"]
        if visual:
            cmd += ["--windowed", "--resolution", "1280x720"]
            if silent:
                cmd += ["--audio-driver", "Dummy"]
        if name in ("fold_play", "touch_controls_test", "touch_settings_test", "mobile_inventory"):
            if name == "fold_play":
                marker = "FOLD_PLAY_OK"
            cmd[cmd.index("--fixed-fps")] = "--max-fps"
            cmd += ["--rendering-method", "mobile", "--", "--touch"]
    print("RUN", name, flush=True)
    with log.open("wb") as f:
        result = subprocess.run(cmd, cwd=project, stdin=subprocess.DEVNULL, stdout=f, stderr=subprocess.STDOUT,
                                timeout=600 if name == "import" else 240,
                                env={k:v for k,v in os.environ.items() if k != "GRIP_FRAMES"})
    text = log.read_text(encoding="utf-8", errors="replace")
    if result.returncode:
        raise RuntimeError(f"{name} exited {result.returncode}. See {log}")
    line = inspect_log(text, marker, name == "import")
    if line:
        print(line[:180])
    if visual:
        for stem in CAPTURES[name].split():
            path = project / "artifacts" / (stem + ".png")
            if "CAPTURE_OK res://artifacts/" + path.name not in text or not path.is_file():
                raise RuntimeError("Missing capture " + path.name)
            with path.open("rb") as f:
                if f.read(8) != b"\x89PNG\r\n\x1a\n" or path.stat().st_size < 1024:
                    raise RuntimeError("Invalid capture " + path.name)
            shutil.copyfile(path, report / path.name)
            print("REVIEW", report / path.name)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("routes", nargs="+", choices=[*ROUTES, "all"])
    parser.add_argument("--visual", action="store_true", help="Render fresh PNGs for human or vision review")
    parser.add_argument("--check", action="store_true", help="Check that the same staged files passed this exact run")
    parser.add_argument("--silent-captures", action="store_true", help="Visual checks without an audio output device; not listening QA")
    args = parser.parse_args()
    routes = sorted(ROUTES if "all" in args.routes else set(args.routes))
    tests = dict.fromkeys(t for r in routes for t in ROUTES[r][0].split())
    captures = dict.fromkeys(c for r in routes for c in ROUTES[r][1].split()) if args.visual else {}
    branch = git("branch", "--show-current")
    if not branch.startswith("dev/"):
        raise RuntimeError("Use a dev/<task> branch. Leave main for approved merges.")
    subprocess.run(["git","diff","--cached","--check"], cwd=ROOT, check=True)
    tree = git("write-tree")
    key = {"branch": branch, "tree": tree, "routes": routes, "visual": args.visual,
           "silent_captures": args.silent_captures, "runner": hashlib.sha256(Path(__file__).read_bytes()).hexdigest()}
    receipt = OUT / "last-pass.json"
    if args.check:
        if not receipt.exists() or json.loads(receipt.read_text())["key"] != key:
            raise RuntimeError("No matching pass. Rerun without --check.")
        print("STAGED_OK", tree)
        return
    exe = engine()
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / ".gdignore").touch()
    receipt.unlink(missing_ok=True)
    report = Path(tempfile.mkdtemp(prefix="run-", dir=OUT))
    print("STAGED TREE", tree, "\nLOGS", report, flush=True)
    with tempfile.TemporaryDirectory(dir=OUT, prefix="snapshot-") as temp:
        project = Path(temp)
        git("checkout-index", "--all", "--prefix=" + project.as_posix() + "/")
        if git("write-tree") != tree:
            raise RuntimeError("Index changed during checkout")
        # Godot's user:// otherwise points at the player's real settings and worlds.
        override = project / "override.cfg"
        if override.exists():
            raise RuntimeError("Unexpected override.cfg in staged project")
        override.write_text('[application]\nconfig/name="VoxelCraftQA-' + report.name + '"\nconfig/use_custom_user_dir=false\n')
        (project / "work").mkdir(exist_ok=True)
        (project / "work" / ".gdignore").touch()
        run(exe, project, report, "import")
        for spec in tests:
            name, marker = spec.split(":")
            marker = {"TORCH_PROBE_OK":"TORCH_PROBE OK",
                      "MINING_PROBE_RESULT":"MINING_PROBE_RESULT ok=true"}.get(marker, marker)
            if name in ('touch_settings_test', 'arcana_bindings'):
                # Remap and touch fixtures require separate, empty preference directories.
                original = override.read_text()
                override.write_text(original.replace(report.name, report.name + '-' + name))
                try:
                    run(exe, project, report, name, marker)
                finally:
                    override.write_text(original)
            else:
                run(exe, project, report, name, marker)
        for name in captures:
            for stem in CAPTURES[name].split():
                (project / "artifacts" / (stem + ".png")).unlink(missing_ok=True)
            marker = {"rain_shelter":"RAIN_SHELTER_OK", "water_rays":"WATER_RAYS_OK", "ore_light_render":"ORE_LIGHT failures=0"}.get(name, "")
            run(exe, project, report, name, marker=marker, visual=True, silent=args.silent_captures)
    if git("write-tree") != tree:
        raise RuntimeError("Index changed during verification")
    receipt.write_text(json.dumps({"key":key, "logs":str(report)}, indent=2))
    print("VERIFY_OK", tree, f"tests={len(tests)} captures={len(captures)}")


if __name__ == "__main__":
    try:
        main()
    except (OSError, RuntimeError, subprocess.SubprocessError) as exc:
        sys.exit("VERIFY_FAIL " + str(exc))