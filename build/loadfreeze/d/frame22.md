# The 22% frame and two other 0.45-0.5 s load frames (TD2: PR 616, Tracy)

These are top-down main-thread call trees from `TD2/game.tracy`. The full trees, with every zone over 2 ms, are in
`TD2/trees.md`. Tracy inflates GDScript time 1.5-3x, so read the ms as proportions.

## 22% loaded (28.17 s, 746 ms): one structure, the militia depot

The scenery-merge frame is **a single structure's model**: the depot. `structure_view.gd:657 _process` ->
`_prime_next` (structure_view.gd:688/419) -> `set_view_active` -> `structure.gd:439 _build_model` -> `structure.gd:7903`.
It is a district or block merge, not decor, roads or water. FL_DEBUG_LOAD agrees: "model: structure depot" is about
1.1 s for 2 builds.

| ms (Tracy) | what |
|---|---|
| **651** | the depot's `_build_model` |
| 409 | `structure.gd:8378 compound` -> `building_depot.gd:496 compound` |
| 327 | `building_depot.gd:512/523 _front`, the militia's wall towards the battle: sandbag runs (`bag_run(bags, 8, layout)`) with oil drums between them |
| 85 + 78 + 64 | three front runs, each `k.part` (building_depot.gd:543) -> `building_kit.gd:136 part` -> `mats.gd:2104 part` -> `_append` (mats.gd:1978) -> `_flat` (mats.gd:1997/1219) -> `_arrays` (mats.gd:1227/1842). Each run reads its mesh's arrays back and calls `stored_normal` (mats.gd:1888) per vertex: 67,845 tiny calls in the first run alone (50 of its 85 ms), plus 33 ms in `_arrays` itself |
| 54 + 40 | the two side returns (`k.part`, building_depot.gd:551), same path |
| 31 | `command_post` (building_depot.gd:106): dish, sandbags |
| 14 / 12 / 10 / 10 | `_entry` / `_yard` / `_power` / `container` |
| 119 | `structure.gd:8532 commit` -> `mats.gd:2115 commit` -> `_emit` (mats.gd:689): `_shadow_proxy` -> `shadow_proxy_node` 52 ms (44 in it), `_emit_group` -> `add_surface_from_arrays` 36 ms + `_lods_of` 12 ms, other groups 19 ms |
| 118 | `structure.gd:8543 distant_later` -> `model_lod.gd:38`: `bake_groups_later` -> `mats.gd:1029/1076 _distant_arrays` 84 ms (75 self) + `_bake_key` 14 ms; `distance_lod_parts` -> `_collect` 19 ms |

The rest of the frame: `world.gd:2541 _build_ent` 45 ms (591 entities), `light_probes.gd:368 _lay` 15 ms,
`decor.gd:605` 14 ms.

So about half of the frame is the depot's sandbag wall going through `_flat`/`stored_normal` per vertex, about a sixth
is its commit (shadow proxy and surfaces), and about a sixth is its distant LOD. The bag runs are rebuilt and read
back for every run. Caching a bag run's flattened arrays by its (bags, layout) key, or building the depot over several
frames, would take most of this frame away. In D1 the same frame was 963 ms plain, and in M2 (main) 971 ms.

## 0% (23.72 s, 453 ms): the ground's scenery ring, in one breath

`world.gd:704 _view_breath` -> `atmosphere.gd:153 setup` -> `_build_ground` (atmosphere.gd:167/830):

- 323 ms in `_ground_ring` (atmosphere.gd:846/2863): about 900 calls of `_scenery_patch` (atmosphere.gd:2878),
  0.35 ms on average and 1.4 ms at most, so many small patches in one frame rather than one big one.
- 115 ms of `_build_ground`'s own time (atmosphere.gd:830).
- 6 ms in `cloud_shadow.gd:68 make`.

The view piece is "ground: material, ring" (about 255 ms plain). Spreading the ring's patches over frames, a few
dozen a frame, would split it.

## 20% (27.17 s, 515 ms): ground done -> water view, carving, roads

`world.gd:2451 _process` -> `_load_tick` -> `_load_tick_steps` (world.gd:2487) -> `_ground_done` (world.gd:2515/2703),
433 ms of the frame:

- 282 ms in **`_water_view`** (world.gd:2727/2149) -> `build_water` (world.gd:2152 -> atmosphere.gd:2921):
  - 175 ms in `water_view.gd:225 build`:
    - 71 ms `_settings_changed` -> `_lay_tiles` (water_view.gd:387): `_add_surface` (water_view.gd:474) 34 ms, about 29,500 small calls 15 ms, 17 ms self
    - 37 ms `caustics.gd:29 build`: create_from_image 10 ms, generate_mipmaps 8 ms, 17 ms self
    - 28 ms `_make_textures` -> `_sea_waves` -> `sea_layers` (water_view.gd:327)
    - 18 ms `_make_patches` (water_view.gd:992)
    - 13 ms `_set_river_flow` -> `flow_image` (water_view.gd:550)
    - 5 ms create_from_image, 4 ms `_make_deform`
  - 82 ms `atmosphere.gd:2946 survey` -> `air_layers.gd:202/203` -> `weather_grid.gd:117 survey`: about 45,000
    small calls (`ground_y` 28 ms, `_targets` 12 ms) and 35 ms self.
  - 18 ms `riprap_view.gd:57 build`; 5 ms create_from_image.
- 108 ms in **`show_carved`** (world.gd:2718 -> water.gd:594): 100 ms self, `set_data` 8 ms.
- 43 ms in **`_rebuild_roads`** (world.gd:2726/2853): `paint_roads` (terrain.gd:629) 29 ms, `road_mesh` ->
  `add_surface_from_arrays` (atmosphere.gd:3206/3209) 13 ms.
- Then 9 ms of the soldier's clip fitting (`prepare` -> `_retarget`), as PR 616 meant, and 65 ms of frame self time.

`_ground_done` runs water view, carving and roads back to back in one load step. Splitting them into separate steps
(water view, then show_carved, then roads, then the weather survey) would turn the 0.5 s frame into four of about
0.1-0.2 s.
