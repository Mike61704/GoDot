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
    "save_safety": ("pause_save_failure:PAUSE_SAVE_FAILURE_OK healer_save:HEALER_SAVE_OK terrace_restore:TERRACE_RESTORE_OK "
                    "pause_settings:PAUSE_SETTINGS_OK economy_test:ECONOMY_OK ui_test:UI_OK", ""),
    "sea": ("sea_reef_test:SEA_REEF_OK sea_reef_dive:SEA_REEF_DIVE_OK sea_shark_test:SEA_SHARK_OK "
            "sea_shark_safety:SEA_SHARK_SAFETY_OK sea_fleet_coast:SEA_FLEET_COAST_OK sea_fleet_safety:SEA_FLEET_SAFETY_OK "
            "boat_resume:BOAT_RESUME_OK rowboat_test:ROWBOAT_OK port_town:PORT_TOWN_OK", "port_town"),
    "shires": ("shire_revision:SHIRE_REVISION_OK shire_crofts:SHIRE_CROFTS_OK shire_survey:SHIRE_SURVEY_OK "
               "shire_streets:SHIRE_STREETS_OK shire_streets_walk:SHIRE_STREETS_WALK_OK hearth_test:HEARTH_OK "
               "shire_fort:SHIRE_FORT_OK shire_fort_walk:SHIRE_FORT_WALK_OK shire_fort_live:SHIRE_FORT_LIVE_OK "
               "shire_city:SHIRE_CITY_OK shire_city_live:SHIRE_CITY_LIVE_OK shire_city_saves:SHIRE_CITY_SAVES_OK "
               "stone_walk:STONE_WALK_OK stone_sites:STONE_SITES_OK stone_legacy:STONE_LEGACY_OK settlement_variety:SETTLEMENT_VARIETY_OK", "stone_view"),
    "flight": ("terrace_grade:TERRACE_GRADE_OK terrace_restore:TERRACE_RESTORE_OK difficulty_play:DIFFICULTY_PLAY_OK difficulty_settings:DIFFICULTY_SETTINGS_OK", "terrace_view"),
    "terrace": ("terrace_grade:TERRACE_GRADE_OK terrace_restore:TERRACE_RESTORE_OK town_grade_test:GRADE_OK crown_wards_walk:CROWN_WARDS_WALK_OK shire_revision:SHIRE_REVISION_OK", "terrace_view"),
    "estate": ("estate_sites:ESTATE_SITES_OK estate_live:ESTATE_LIVE_OK estate_guards:ESTATE_GUARDS_OK estate_home:ESTATE_HOME_OK "
               "estate_bed:ESTATE_BED_OK estate_return:ESTATE_RETURN_OK home_spawn_test:HOME_SPAWN_OK chest_home:CHEST_HOME_OK "
               "crown_wards:CROWN_WARDS_OK crown_wards_infill:CROWN_WARDS_INFILL_OK crown_wards_walk:CROWN_WARDS_WALK_OK", "estate_bed"),
    "charter": ("estate_sites:ESTATE_SITES_OK estate_live:ESTATE_LIVE_OK estate_guards:ESTATE_GUARDS_OK estate_home:ESTATE_HOME_OK estate_bed:ESTATE_BED_OK "
                "charter_issuers:CHARTER_ISSUERS_OK charter_issuers_live:CHARTER_ISSUERS_LIVE_OK charter_trials:CHARTER_TRIALS_OK "
                "charter_trials_late:CHARTER_TRIALS_LATE_OK charter_trials_routes:CHARTER_TRIALS_ROUTES_OK "
                "charter_trials_ground:CHARTER_TRIALS_GROUND_OK charter_trials_sites:CHARTER_TRIALS_SITES_OK "
                "crown_wards:CROWN_WARDS_OK crown_wards_sites:CROWN_WARDS_SITES_OK crown_wards_infill:CROWN_WARDS_INFILL_OK "
                "crown_wards_legacy:CROWN_WARDS_LEGACY_OK crown_wards_walk:CROWN_WARDS_WALK_OK "
                "charter_offers:CHARTER_OFFERS_OK charter_waves:CHARTER_WAVES_OK draw_main_hand:DRAW_MAIN_HAND_OK "
                "charter_journal:CHARTER_JOURNAL_OK charter_relic:CHARTER_RELIC_OK charter_relic_icons:CHARTER_RELIC_ICONS_OK "
                "charter_relic_exclusive:CHARTER_RELIC_EXCLUSIVE_OK writ_arms:WRIT_ARMS_OK "
                "charter_sound:CHARTER_SOUND_OK charter_beasts:CHARTER_BEASTS_OK charter_beasts_field:CHARTER_BEASTS_FIELD_OK "
                "city_market518:CITY_MARKET518_OK city_market518_sites:CITY_MARKET518_SITES_OK "
                "writ_calendar:WRIT_CALENDAR_OK writ_signals:WRIT_SIGNALS_OK writ_bowyers:WRIT_BOWYERS_OK "
                "writ_journal:WRIT_JOURNAL_OK writ_routes:WRIT_ROUTES_OK call_horse:CALL_HORSE_OK "
                "arcana_bindings:ARCANA_BINDINGS_OK trail_audio:TRAIL_AUDIO_OK menu_test:MENU_OK", "draw_main_hand"),
    "journey": ("writ_journey:WRIT_JOURNEY_OK writ_journal:WRIT_JOURNAL_OK writ_relics:WRIT_RELICS_OK "
                "writ_alarms:WRIT_ALARMS_OK writ_voices:WRIT_VOICES_OK warden_frontier:WARDEN_FRONTIER_OK "
                "menu_test:MENU_OK craft_bulk:CRAFT_BULK_OK writ_family:WRIT_FAMILY_OK "
                "writ_bowyers:WRIT_BOWYERS_OK writ_collier:WRIT_COLLIER_OK writ_witness:WRIT_WITNESS_OK "
                "warden_trial:WARDEN_TRIAL_OK economy_test:ECONOMY_OK reward_fx_test:REWARD_OK",
                "writ_journey menu_review craft_input"),
    "voices": ("writ_alarms:WRIT_ALARMS_OK writ_voices:WRIT_VOICES_OK writ_residents:WRIT_RESIDENTS_OK "
               "writ_recordings:WRIT_RECORDINGS_OK writ_impacts:WRIT_IMPACTS_OK writ_house:WRIT_HOUSE_OK "
               "writ_sight:WRIT_SIGHT_OK writ_family:WRIT_FAMILY_OK writ_bowyers:WRIT_BOWYERS_OK "
               "writ_live:WRIT_LIVE_OK writ_recovery:WRIT_RECOVERY_OK writ_relics:WRIT_RELICS_OK "
               "writ_ledger:WRIT_LEDGER_OK writ_notices:WRIT_NOTICES_OK writ_bowl:WRIT_BOWL_OK "
               "court_voice_test:COURT_VOICE_OK street_conversations:STREET_CONVERSATIONS_OK talk57:TALK57_OK "
               "play_audio_test:PLAY_AUDIO_OK audio_world_test:AUDIO_WORLD_OK creature_audio_test:CREATURE_AUDIO_OK "
               "mage_hall_voice:MAGE_HALL_VOICE_OK path_test:PATH_OK social57_test:SOCIAL57_OK "
               "guard_encounters:GUARD_ENCOUNTERS warden_patterns:WARDEN_PATTERNS_OK castle_stable_test:CASTLE_STABLE_OK",
               "writ_voices writ_residents writ_sight writ_family writ_bowyers"),
    "stonework": ("stone_sites:STONE_SITES_OK stone_legacy:STONE_LEGACY_OK stone_walk:STONE_WALK_OK "
                  "stone_silk:STONE_SILK_OK stone_caves:STONE_CAVES_OK deep_caves_test:DEEP_CAVES_OK deep_caves_depth:DEEP_DEPTH_OK "
                  "vault_decay_test:VAULT_DECAY_SEEDS_OK old_mines_test:OLD_MINES_OK settlement_stairs:SETTLEMENT_STAIRS_OK "
                  "royal_keep_test:ROYAL_KEEP_OK shop_shift_test:SHOP_SHIFT_OK settlement_variety:SETTLEMENT_VARIETY_OK "
                  "king_roads_test:KING_ROADS_OK king_roads_survey:KING_ROADS_SURVEY_OK king_roads_ride:KING_ROADS_RIDE_OK "
                  "writ_sites:WRIT_SITES_OK writ_live:WRIT_LIVE_OK writ_vault:WRIT_VAULT_OK", "stone_view stone_caves"),
    "wardens": ("warden_patterns:WARDEN_PATTERNS_OK warden_siege:WARDEN_SIEGE_OK warden_pressure:WARDEN_PRESSURE_OK "
                "warden_cavern:WARDEN_CAVERN_OK warden_frontier:WARDEN_FRONTIER_OK enemy_tactics:ENEMY_TACTICS_OK "
                "spell_duel_test:SPELL_DUEL_OK guard_encounters:GUARD_ENCOUNTERS combat_balance:COMBAT_BALANCE_OK "
                "combat_feedback:COMBAT_FEEDBACK_OK frontier_combat:FRONTIER_COMBAT_OK skill_combat56:SKILL_COMBAT_OK "
                "threat_test:THREAT_OK progression513:PROGRESSION513_OK cave_encounters_test:CAVE_ENCOUNTERS_OK "
                "warden_trial:WARDEN_TRIAL_OK vault_cycle:VAULT_CYCLE_OK vault_run_test:VAULT_RUN_OK vault_play:VAULT_PLAY_OK "
                "writ_assize:WRIT_ASSIZE_OK writ_vault:WRIT_VAULT_OK hud_scale:HUD_SCALE_OK compass_play:COMPASS_PLAY_OK "
                "conjure_test:CONJURE_TEST wolf_friend_test:WOLF_FRIEND_OK", "warden_cavern warden_frontier"),
    "court": ("writ_calendar:WRIT_CALENDAR_OK writ_journal:WRIT_JOURNAL_OK writ_bowl:WRIT_BOWL_OK "
              "writ_notices:WRIT_NOTICES_OK writ_vigil:WRIT_VIGIL_OK writ_ledger:WRIT_LEDGER_OK "
              "writ_signals:WRIT_SIGNALS_OK writ_witness:WRIT_WITNESS_OK writ_assize:WRIT_ASSIZE_OK "
              "writ_court:WRIT_COURT_OK writ_court_alt:WRIT_COURT_OK dungeon_chart_test:DUNGEON_CHART_OK "
              "compass_play:COMPASS_PLAY_OK world_map_wayfarers:WORLD_MAP_WAYFARERS_OK "
              "world_map_controls:WORLD_MAP_CONTROLS_OK wayfinder_pad:WAYFINDER_PAD_OK",
              "writ_journal writ_bowl writ_notices writ_vigil writ_signals writ_witness writ_assize"),
    # Recheck every acquisition boundary alongside the equipped/drawn item.
    "relics": ("buyers516_catalog:BUYERS516_LOOT_OK buyers516_balance:BUYERS516_BALANCE_OK "
               "craft_audit513:CRAFT_AUDIT_OK workshop56:WORKSHOP56_OK ui_test:UI_OK "
               "writ_bowyers:WRIT_BOWYERS_OK writ_relics:WRIT_RELICS_OK writ_arms:WRIT_ARMS_OK",
               "writ_bowyers writ_relics writ_arms"),
    "writ": ("writ_live:WRIT_LIVE_OK writ_recovery:WRIT_RECOVERY_OK writ_sites:WRIT_SITES_OK "
             "writ_field:WRIT_FIELD_OK writ_house:WRIT_HOUSE_OK writ_family:WRIT_FAMILY_OK "
             "writ_bowyers:WRIT_BOWYERS_OK writ_vault:WRIT_VAULT_OK writ_interrupt:WRIT_INTERRUPT_OK "
             "hollow_sites:HOLLOW_SITES_OK writ_hollow:HOLLOW_ENTRY_OK writ_descent:WRIT_DESCENT_OK "
             "writ_collier:WRIT_COLLIER_OK writ_hollow_old:WRIT_HOLLOW_OLD_OK writ_bell:WRIT_BELL_OK "
             "writ_relics:WRIT_RELICS_OK writ_arms:WRIT_ARMS_OK",
             "writ_live writ_field writ_house writ_bowyers writ_descent writ_collier writ_relics writ_arms"),
    "highway": ("king_roads_options:KING_ROADS_OPTIONS_OK storage_stacks516:STORAGE_STACKS_OK inventory_sort:INVENTORY_SORT_OK horse_stairs:HORSE_STAIRS_OK highway_stops:HIGHWAY_STOPS_OK highway_market:HIGHWAY_MARKET_OK buyers516_test:BUYERS516_DISK_OK "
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
    "crafting": ("craft_bulk:CRAFT_BULK_OK recipes_test:RECIPES_OK craft_test:CRAFT_OK craft_groups_test:CRAFT_GROUPS_OK shelter_test:SHELTER_OK shelter_use:SHELTER_USE_OK kiln_test:KILN_OK kiln_world:KILN_WORLD_OK dismantle_test:DISMANTLE_OK constructor_test:CONSTRUCTOR_OK family_kit:FAMILY_KIT_OK roof_gables_test:ROOF_GABLES_OK eave_mount:EAVE_MOUNT_OK candle_mount:CANDLE_MOUNT_OK build_preview_test:BUILD_PREVIEW_OK window_fit_test:WINDOW_FIT_OK roof_edge_test:ROOF_EDGE_OK drop_input:DROP_INPUT_OK masonry522_test:MASONRY522_OK materials_test:MATERIALS_OK kiln_masonry:KILN_MASONRY_OK craft_menu522:CRAFT_MENU522_OK break_feedback_test:BREAK_FEEDBACK_OK shapes_test:SHAPES_OK architecture46_test:ARCH46_OK interiors47_test:INTERIORS47_OK nature48_test:NATURE48_OK adventure49_test:ADVENTURE49_OK homestead_test:HOMESTEAD_OK mechanisms_test:MECHANISMS_OK door_siege_test:DOOR_SIEGE_OK", "craft_review craft_input building_kit bastion_review"),
    "monsters": ("monsters_test:MONSTERS_OK", "monsters_review monsters_variants monsters_ruins"),
    "townsfolk": ("townsfolk_test:TOWNSFOLK_OK", "townsfolk_review townsfolk_variants townsfolk_market"),
    "fauna": ("fauna_test:FAUNA_OK", "fauna_review fauna_pasture"),
    # Script names and the actual success markers printed by each harness.
    "blocks": ("texture_test:TEXTURE_OK tile_edges:TILES_OK mesher_test:MESHER_OK frontier_test:FRONTIER_OK", "block_review frontier_review frontier_house fittings_review fittings_inn trades_review trades_mill trades_crops adventure_review adventure_hall adventure_grip castle_review castle_keep village_review village_square"),
    "tools": ("arm_test:ARM_OK grip_test:GRIP_OK torch_probe:TORCH_PROBE_OK inventory_test:INV_OK held_draw:HELD_DRAW_OK held_contact:HELD_CONTACT_OK icon56_audit:ICON56", "tool_catalog grip_capture"),
    "adventure": ("talk57:TALK57_OK town_lines57:TOWN_LINES57 social57_test:SOCIAL57_OK resident_poses57:RESIDENT_POSES57_OK magic57:MAGIC57_OK held_actions57:HELD_ACTIONS57_OK bard57:BARD57_OK magic_input56:MAGIC_INPUT56_OK held_tools56:HELD_TOOLS56_OK enemy_tactics:ENEMY_TACTICS_OK archery_input:ARCHERY_INPUT_OK creature_audio_test:CREATURE_AUDIO_OK player_magic_test:PLAYER_MAGIC_OK skill_combat56:SKILL_COMBAT_OK skill_paths_test:SKILL_PATHS_OK agendas_day:AGENDAS_DAY_OK workshop56:WORKSHOP56_OK workshop56_world:WORKSHOP56_WORLD_OK", ""),
    "mining": ("drop_gravity:DROP_GRAVITY_OK mining_probe:MINING_PROBE_RESULT mining_clock_test:HOLD_OK inventory_test:INV_OK", "mining_capture"),
    "watch": ("driver_startup:DRIVER_BOOT_OK guard_encounters:GUARD_ENCOUNTERS lighting571_test:LIGHTING571_OK light_options:LIGHT_OPTIONS_OK vault_candles_test:VAULT_CANDLES_OK", "rain_shelter water_rays"),
    "shops": ("shop_shift_test:SHOP_SHIFT_OK stag_shift_test:STAG_SHIFT_OK social_poses:SOCIAL_POSES_OK street_conversations:STREET_CONVERSATIONS_OK", ""),
    "character": ("character_test:CHARACTER_OK gear_test:GEAR_OK", "gear_review"),
    "economy": ("economy_test:ECONOMY_OK", "economy_review"),
    "realms": ("expedition55:EXPEDITION55_OK city55_test:CITY55_OK local_grade_test:LOCAL_GRADE_OK outlands55:OUTLANDS55_OK deep_vault_scene:VAULT_STAIRS_OK deep_vault_walk:VAULT_WALK_OK threat_test:THREAT_OK vault_run_test:VAULT_RUN_OK vault_play:VAULT_PLAY_OK vault_bridge:VAULT_BRIDGE_OK warden_trial:WARDEN_TRIAL_OK combat_balance:COMBAT_BALANCE_OK dungeon_chart_test:DUNGEON_CHART_OK vault_traversal_test:VAULT_TRAVERSAL_OK witch_1234:WITCH_1234_OK vault_decay_test:VAULT_DECAY_OK settlement_variety:SETTLEMENT_VARIETY_OK spell_duel_test:SPELL_DUEL_OK small_life:SMALL_LIFE_OK weapon_timing:WEAPON_TIMING_OK hunt_rewards_test:HUNT_REWARDS_OK sustenance_test:SUSTENANCE_OK frontier_combat:FRONTIER_COMBAT_OK village_step:VILLAGE_STEP_OK combat_feedback:COMBAT_FEEDBACK_OK audio_world_test:AUDIO_WORLD_OK court_voice_test:COURT_VOICE_OK town_grade_test:GRADE_OK watchtower_test:WATCHTOWER_OK yard_details_test:YARD_DETAILS_OK stair_finish_test:STAIR_FINISH_OK play_audio_test:PLAY_AUDIO_OK score_test:SCORE_OK head_glance_test:HEAD_GLANCE_OK settlement_test:SETTLEMENT_OK royal_keep_test:ROYAL_KEEP_OK house_kit_test:HOUSE_KIT_OK royal_beds_test:ROYAL_BEDS_OK mini_map_test:MINI_MAP_OK street_test:STREET_OK path_test:PATH_OK guild_test:GUILD_OK hearth_test:HEARTH_OK realms_test:REALMS_OK realms_boot:REALMBOOT_OK", "realms_review townscape_review capital_review stonewatch_review hearth_review guild_review motion_detail"),
    "world": ("water_flow_test:WATER_FLOW_OK water_flow_shore:WATER_FLOW_SHORE_OK worldgen_test:WORLDGEN_OK landscape_test:LANDSCAPE_OK landscape_stream:LANDSTREAM_OK ore_test:ORE_OK garden_test:GARDEN_OK mesher_test:MESHER_OK leaf_probe:LEAFSOLID_OK", "grove_capture landscape_map landscape_views"),
    "furnace": ("mixed_seam:SEAM_OK bloomery_jobs:BLOOMERY_JOBS_OK bloomery_panel:BLOOMERY_PANEL_OK bloomery_model:BLOOMERY_MODEL_OK workshop56:WORKSHOP56_OK workshop56_world:WORKSHOP56_WORLD_OK fire_sound_test:FIRE_SOUND_OK fire_world_test:FIRE_WORLD_OK open_flames_test:OPEN_FLAMES_OK candle_fx_test:CANDLE_FX_OK chest_store_test:CHEST_STORE_OK chest_panel_test:CHEST_PANEL_OK panel_scale_test:PANEL_SCALE_OK furnace_fx_test:FURNACE_FX_OK furnace_panel_test:FURNACE_PANEL_OK", ""),
    "sky": ("weather_test:WEATHER_OK fog_test:FOG_OK water_test:WATER_OK", "fog_capture"),
    "ui": ("world_map_test:WORLD_MAP_OK mixer_test:MIXER_OK action_audio_test:ACTION_AUDIO_OK menu_test:MENU_OK ui_test:UI_OK delete_world_test:DELETE_OK inventory_test:INV_OK", "menu_review compass_layout"),
    "input": ("pause_settings:PAUSE_SETTINGS_OK hud_scale:HUD_SCALE_OK mouse_look_test:LOOK_OK water_test:WATER_OK ui_test:UI_OK", ""),
}
CAPTURES = {
    "writ_journey": "writ517_journey writ517_gate writ517_paper",
    "writ_voices": "writ517_volunteer writ517_margin writ517_thanks",
    "writ_residents": "writ517_parent writ517_counter",
    "writ_sight": "writ517_small_hail writ517_watch_board",
    "writ_family": "writ517_snare",
    "stone_view": "stone_crofts stone_keeps",
    "stone_caves": "stone_silk",
    "warden_cavern": "writ517_cave_watch writ517_cave_bite",
    "warden_frontier": "writ517_orders writ517_opening writ517_phase2 writ517_phase3",
    "terrace_view": "webster",
    "estate_bed": "writ517_estate_bed",
    "port_town": "writ517_quay writ517_trader writ517_moored",
    "draw_main_hand": "writ517_main_draw writ517_main_held",
    "writ_journal": "writ517_itinerary writ517_itinerary_map writ517_chronicle",
    "writ_bowl": "writ517_potter",
    "writ_notices": "writ517_letter",
    "writ_vigil": "writ517_sapling writ517_vigil",
    "writ_signals": "writ517_signal writ517_cipher",
    "writ_witness": "writ517_kit",
    "writ_assize": "writ517_frontier writ517_judgment writ517_decree writ517_epilogue",
    "writ_live": "writ517_market writ517_tracking writ517_audience writ517_board_577 writ517_offer writ517_board_1920",
    "writ_field": "writ517_flag writ517_dig writ517_coffer",
    "writ_house": "writ517_nest writ517_spiders",
    "writ_bowyers": "writ517_scout writ517_captors writ517_siblings writ517_relic_draw",
    "writ_descent": "writ517_hollow_bell writ517_hollow_entry writ517_hollow_warning writ517_hollow_flame writ517_hollow_map writ517_hollow_press",
    "writ_collier": "writ517_giles",
    "writ_relics": "writ517_relic_offer writ517_relic_full writ517_relic_paid writ517_relic_helm",
    "writ_arms": "writ517_relic_kit writ517_relic_axe writ517_relic_blade_kit writ517_relic_blade",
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
        cmd += ["--max-fps" if name in ("pause_settings", "hud_scale", "inventory_sort", "horse_stairs", "candle_mount", "craft_bulk", "drop_gravity", "highway_market", "market516", "party_sheet_live", "wayfinder_pad", "world_map_wayfarers", "road_folk_test", "road_folk_generated", "wolf_pack_input", "wolf_pack_loot", "arcana_bindings", "bound_magic_test", "school_magic_test", "grimoire_test", "grimoire_live", "wolf_orders", "arcana_live", "pad_gameplay", "pad_menu", "mage_hall_voice", "mage_hall_test", "save_names_test", "save_names_guard", "guild_shop_test", "party_sheet_test", "conjure_test", "wolf_friend_test", "wolf_friend_input", "rpg_audio", "rest513", "drink512", "deep_caves_test", "wood_witch_test", "staff512", "predators_test", "horse_ride", "rowboat_test", "castle_stable_test", "trail_audio", "reward_fx_test", "mixed_seam", "small_life", "spell_duel_test", "warden_trial", "creature_audio_test", "archery_input", "enemy_tactics", "player_magic_test", "magic_input56", "skill_combat56", "drop_input", "held_actions57", "bard57", "talk57", "magic57", "street_conversations") else "--fixed-fps", "60", "--script", "res://tests/" + name + ".gd"]
        if name.startswith(("writ_", "charter_", "sea_fleet_")) or name in ("pause_save_failure", "healer_save", "sea_shark_test", "call_horse", "draw_main_hand", "estate_bed", "port_town", "warden_frontier", "warden_patterns", "warden_cavern"):
            cmd[cmd.index("--fixed-fps")] = "--max-fps"
        if visual:
            cmd += ["--windowed", "--resolution", "1280x720"]
            if silent:
                cmd += ["--audio-driver", "Dummy"]
        if name in ("estate_live", "estate_sites", "estate_home"):
            cmd += ["--", "--wards"]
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
            if name in ('pause_save_failure', 'healer_save', 'difficulty_play', 'difficulty_settings', 'touch_settings_test', 'arcana_bindings', 'call_horse', 'pause_settings', 'hud_scale'):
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
            marker = {"rain_shelter":"RAIN_SHELTER_OK", "water_rays":"WATER_RAYS_OK", "ore_light_render":"ORE_LIGHT failures=0",
                      "port_town":"PORT_TOWN_OK", "estate_bed":"ESTATE_BED_OK", "draw_main_hand":"DRAW_MAIN_HAND_OK", "writ_journey":"WRIT_JOURNEY_OK", "craft_input":"CRAFT_INPUT_OK"}.get(name, "")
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
