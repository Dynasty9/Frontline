# Rooms behind the windows

`rooms.jpg` holds the 16 rooms seen through house and shop windows, by day (top half) and at night with their lamps
lit (bottom half). Each was painted with an image model (Seedream 5.5, through Higgsfield) over a render of the
same room from `tools/rooms/bake_rooms.gd`, so it keeps that render's camera, walls and furniture, which the glass
shader's interior mapping depends on. The night pictures are edits of the day ones. `tools/rooms/photo_atlas.py`
packs them and matches their brightness to what the shader expects; the 1168x880 source pictures are kept outside
Git. Made for this project; covered by the project's licence.
