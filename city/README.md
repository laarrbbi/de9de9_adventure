# De9De9 City

Nemla's open-city game: walk the streets of **Algiers, Oran, Constantine and
Béjaïa** as the full-body De9De9 mascot, drive, take De9De9 jobs
(deliveries, client rides, repairs), earn coins, and buy homes and better
cars. Built with Godot 4.7, landscape, for phones (Android first).

It is an original game in the open-city style: no stealing and no fighting.
The missions are De9De9 services, like in De9De9 Adventure.

## Modelled in Blender (0.4)

What the eye lands on first is now modelled in Blender and brought into the
game, instead of being drawn or built from boxes:

- **Building fronts.** `tools/blender/facade_kit.py` models every piece of
  a street front in 3D: French windows with their frames, glazing bars,
  handles and louvred shutters (open, half open, closed), arched windows
  with fanlights, modern windows, the Casbah's wooden grilles, shop fronts
  with shelves of goods behind the glass, roller shutters with their slats,
  panelled double doors, rusticated ground floors, cornices with dentils or
  brackets. It bakes them into one atlas: colour, normals, shading, depth
  and masks (`assets/textures/facade_albedo/detail/mask.png`). The facade
  shader paints each bay of each building from it, tints wall, joinery and
  shutters in the building's own colours, and uses the depth so windows sit
  back in their reveals as you walk past. At night the rooms and shops
  light up behind the real frames.
- **Leaves.** `tools/blender/foliage.py` models a date palm's frond leaflet
  by leaflet, a Washingtonia's pleated fan and a spray of broad leaves, and
  bakes them with their normals, so each leaflet catches the sun.
- **Nemla.** `tools/blender/nemla.py` builds the mascot as one soft fleece
  body (about 8,400 triangles, 22 bones): the big head with its antennae,
  the eyes, the smile, the De9De9 patch on the chest. It is animated in
  Blender: idle, walk, jog, run, jump, fall, land, wave, cheer, sit. In
  the game the walk, jog and run are mixed by speed so the feet keep to the
  ground, the antennae spring with the head, and Nemla cheers when a job
  is paid.
- **Cars.** `tools/blender/cars.py` models the small car, the saloon and
  taxi, the SUV, the sports car, the white and teal minibus and the tram
  with curved bodies, wheel arches, mirrors, door lines, lamps, rims and
  tyres (about 4,500 triangles each, the tram 7,900), and a light version
  of each for the hundreds of parked cars. The paint is a clear-coated
  metallic in any colour; head and tail lamps, the taxi's sign and the
  tram's windows light up at night; the wheels turn and steer.
- **People.** `tools/blender/people.py` builds men, women and elders on
  one skeleton, in twelve outfits (tracksuits, polo and jeans, jackets,
  shirts, djellabas, long dresses, coats and tunics with a hijab), with
  caps, bags and phones, and animates them: two walks, standing, talking,
  looking at a phone. Each person in the street gets their own height,
  build, skin, hair and clothes colours, walks in step with the ground,
  and those standing in groups talk to each other.

To rebuild them (Blender 4.0 or later with numpy, no display needed; a few
minutes each, the facades about 40 on four cores), then let Godot import
the results (`godot --headless --path city --import`):

```bash
blender -b -noaudio -P city/tools/blender/facade_kit.py   # add "-- preview" for a quick one
blender -b -noaudio -P city/tools/blender/foliage.py
blender -b -noaudio -P city/tools/blender/nemla.py
blender -b -noaudio -P city/tools/blender/cars.py
blender -b -noaudio -P city/tools/blender/people.py
python3 city/tools/import_settings.py
```

## The real cities (0.3)

The four cities are now the real ones, built from **OpenStreetMap** and real
elevation data by `tools/osm_city.py` into `assets/maps/<city>/`:

- **The real ground**: the hills of Algiers, Murdjadjo above Oran, the
  Rhumel gorge of Constantine, Gouraya over Béjaïa (SRTM heights, smoothed,
  with every street levelled from side to side).
- **Every real street**, painted on the ground from the map (asphalt, kerbs,
  worn centre lines, stone setts in the old quarters and on pedestrian
  streets, steps on the Casbah's stairs), with its real name shown in the
  HUD and on the minimap, which is the city's own map.
- **Every real building footprint** (15,000 in Algiers) raised with the
  facade kit in its city's style; where the map has streets but no
  buildings (much of Oran's centre), blocks are built as such towns are: a
  row of buildings round each block, a courtyard inside. Windows and shop
  fronts get their depth in the shader (parallax), so a whole district is
  one draw; balconies, railings, shutters, awnings and air conditioners are
  real geometry built only for the streets around the camera.
- **The real coast**, quays and jetties, the sea; bridges on their real
  spans (Sidi M'Cid is 166 m long, 111 m above the Rhumel).
- **Landmarks at their real spots**, rebuilt in detail (`mason.gd`,
  `monuments_*.gd`): the Grande Poste with its red gallery and green tower
  at night, Maqam Echahid in green, white and red, Djamaa El Djazair across
  the bay, Notre-Dame d'Afrique, El Aurassi, a stepped Casbah alley; Oran's
  Hôtel de Ville, its theatre, Santa Cruz, the towers, a record shop;
  Constantine's bridges, the Emir Abdelkader mosque, the Monument aux
  morts; Béjaïa's Bab El Bahr and the Cap Carbon lighthouse.
- **Street life**: traffic and people follow the real streets and stay
  around Nemla; thousands of parked cars along the kerbs; palms on the real
  boulevards, their trunks wrapped in green, white and red lights on the
  seafronts; Algerian flags over the shops; at night the nearest street
  lamps really light the walls.

A city without a map in `assets/maps` is still built by hand from
`scripts/world/cities.gd` (the old grid).

### Rebuilding the maps

```bash
curl -L -o /tmp/osm/algeria.osm.pbf https://huggingface.co/datasets/NoeFlandre/osm-geofabrik-raw-pbf-extracts/resolve/main/algeria-latest.osm.pbf
python3 city/tools/osm_city.py /tmp/osm            # all four; needs osmium-tool, numpy, opencv, shapely, mapbox_earcut
python3 city/tools/import_settings.py              # then let Godot import
python3 city/tools/osm_preview.py alger /tmp/alger.png   # a picture of a map, to check it
```

Where each city's map is centred, its styles, landmarks, places, stations
and homes are in `tools/osm_cities.py`.

## The story (0.3)

"The Night of Lights": Nemla arrives in Algiers with 500 coins and a dream,
and lights up the monuments of four cities, one delivery and one repair at
a time. Five chapters, 31 steps (`scripts/rules/story_data.gd`), with Lina,
Khalti Zohra, Ammi Saïd, Yacine, Cheikh Hamid and Nesrine. The pink light
shows where to go; the phone's Story tab shows the chapter and "Call Lina"
repeats the hint; the train to the next city opens as the story goes.

## The real look (0.2)

The city aims at the look of a real Mediterranean city, on a phone:

- **Vulkan "Mobile" renderer**, AgX tone mapping, bloom, haze that takes the
  sky's colour with distance, soft sun shadows.
- **Photographed skies** (Poly Haven), one for each moment of the day,
  faded into each other and turned so their glow sits where the game's sun
  is; the sun and moon themselves are drawn by the game
  (`scripts/world/sky.gd`, `sky.gdshader`).
- **Photo materials** (Poly Haven, colour + normal + AO/roughness maps) for
  asphalt, pavements, kerbs, plazas, plaster, stone, roofs, sand, rock and
  grass, laid in world space (`surface.gdshader`).
- **Buildings with real depth** (`facades.gd`, `building.gdshader`): close
  by, piers, sills and lintels give every window its recess and shadow;
  wrought-iron balconies, louvered shutters open, half-open or swung out,
  air conditioners, satellite dishes, awnings; far away the same facade is
  painted by the shader (both use one hash, so they agree on every window).
  Shops with French and Arabic signs, roller shutters and lit windows at
  night. Each city has its style: white and blue in Algiers, cream with
  green shutters and arched windows in Oran, stone in Constantine, white
  with red roofs in Béjaïa. Algiers' seafront has real arcades you can walk
  under.
- **Palms and trees** (`plants.gd`): Canary date palms and Washingtonias
  with leaves that sway; cast-iron street lamps (`props.gd`); a sea that
  reflects the sky; cars with shaped bodies, glossy paint and glass; Nemla
  and people in soft fabric.
- **Kept light for phones**: repeated things are MultiMeshes cut into
  160 m cells (what is off screen is skipped); facade details only within
  170 m; palms switch to a light version beyond 140 m; lamps beyond 230 m
  are not drawn. About 0.4–0.7 million triangles per frame in the busiest
  views. Needs a phone with Vulkan (most phones from 2018 on), 64-bit.

## What's in it

- **Nemla in 3D, full body**, like the mascot costume: walks, runs, jumps,
  gets in and out of the car. Third-person camera; drag to look around.
- **Four cities** built from data (`scripts/world/cities.gd`):
  - **Alger**: the white waterfront with its arcades, palms and the seafront
    railing lit green, white and red; the Grande Poste on its plaza; Maqam
    Echahid on its hill (lit green and red at night); Djamaa El Djazair and
    its minaret; the Casbah on the hill; El Aurassi; Notre-Dame d'Afrique;
    the port.
  - **Oran**: cream buildings with balconies, the front de mer high above
    the sea, the Hôtel de Ville and the Place du 1er Novembre, the tram,
    the towers, Santa Cruz on Murdjadjo.
  - **Constantine**: two plateaus over the Rhumel gorge, the Sidi M'Cid
    suspension bridge and the Sidi Rached arches (drive across them), the
    Emir Abdelkader Mosque.
  - **Béjaïa**: white houses with red roofs under Gouraya, the port, Bab El
    Bahr, the beach, and the Cap Carbon lighthouse.
- **Life in the streets**: cars, yellow taxis and minibuses with Algerian
  plates (wilaya 16, 31, 25, 06), the tram in Oran, people walking or
  standing in groups.
- **Day and night**: one game hour is a real minute. At night windows,
  shops, lamps and monuments light up.
- **De9De9 jobs** from the phone: pick up, then deliver; faster pays more,
  late still pays half. Repairs need you to hold Fix at the client's.
- **Homes** (green light): buy, sleep and save; the train there becomes
  free, and jobs in that city pay 10% more. **Cars** from the phone.
  **The train** between cities from each station (teal light), once the
  story has opened the city.
- **A story** in five chapters (see below).

## The story

Nemla arrives in Algiers with 500 coins and one dream: that everybody in
Algeria knocks on De9De9's door. To prove it, Lina (who built the app, and
guides Nemla by phone) plans **the Night of Lights**: on one night the
monuments of four cities light up in green, white and red, every lamp
delivered and fixed by De9De9. Five chapters, 31 steps:

1. **Alger, "Knock knock"**: Khalti Zohra's pastries for Ammi Saïd at the
   Grande Poste, his old car, a first client, the lamps of the front de mer
   railing, and Maqam Echahid at night.
2. **Oran, "El Bahia"**: Yacine, the fast-talking courier in white and
   green: his parcel for le disquaire, a ride along the sea to the towers,
   the lions of the Hôtel de Ville, the palm garlands, sunset at Santa Cruz.
3. **Constantine, "The city of bridges"**: Cheikh Hamid's copper lamps
   across the gorge, the lights of Sidi Rached, the students' filters, a
   ride to the Emir Abdelkader mosque.
4. **Béjaïa, "The lighthouse"**: Nesrine and the great lamp of Cap Carbon,
   Yemma Gouraya, the beam over the beach at night.
5. **Alger, "The Night of Lights"**: the last deliveries, everybody up to
   Maqam Echahid, and the lights.

The **pink light** (and the pink dot on the minimap) is the story's place;
the objective is in the banner at the top (under the job's when a job is
under way: a story step is not a job, both go on side by side). The
**Story** tab of the phone shows the chapter, the objective and the
progress, and **Call Lina** gives a hint. Oran, Constantine and Béjaïa are
**locked** for the train until the story opens them. A night step needs
the night: wait there, or press **Wait**. After the last step free play
goes on.

The story is data: `scripts/rules/story_data.gd` (who speaks, chapters,
steps and their lines), played by the rules in `scripts/rules/story.gd`.
Steps name places by their id in `cities.gd`, never by coordinates; if a
city has built something on a place, the marker stands at the nearest free
spot beside it.

## Controls

On a phone: the stick on the left moves (push it all the way to run), drag
on the right to look around, and the round buttons on the right: Get in /
Get out, the action (Fix, Train, Buy home, Sleep), Jump, and the De9De9 app.
On a computer: WASD or arrows, Shift to run, Space to jump, E for the car,
F for the action, P for the phone, drag the mouse to look.

## Run, test, build

Open `city/project.godot` in Godot 4.7 and press F5.

```bash
GODOT=/path/to/godot city/tests/run.sh
```

runs the rule tests (jobs, pay, cars, homes, the train, the save, and the
story: every step and line, and the whole story played with the rules).

```bash
xvfb-run godot --path city --resolution 1266x585 -s res://tests/play.gd -- /tmp/play
```

plays through it in free play (walk, drive, a whole delivery, night, every
city), checks it, and saves screenshots. `tests/aerial.gd` takes views of
each city.

```bash
xvfb-run godot --path city --resolution 1266x585 -s res://tests/story_play.gd -- /tmp/story
godot --headless --path city -s res://tests/story_play.gd -- /tmp/story full
```

plays the first steps of the story in the real game with screenshots (the
title card, dialogues, the marker and objective, the phone); with `full`
it plays the story to its end, with or without a display.

The Android app is exported like De9De9 Adventure's (see
`../godot/README.md`): `godot --headless --path city --export-release
"Android" build/de9de9-city.apk`, with your own signing key for the store.

## Where things are

| Path | What |
|---|---|
| `scripts/rules/` | Jobs, pay, cars, homes, the train, the save, the story (no 3D, tested) |
| `scripts/rules/story_data.gd` | The story: characters, chapters, steps, every line |
| `scripts/story_runner.gd` | The story in the 3D game: its marker, objective, dialogues, title cards |
| `scripts/game.gd` | The game (autoload `Game`): the save and every player action |
| `scripts/main.gd` | The 3D game: the city, Nemla, the car, the job markers, the buttons |
| `scripts/world/` | The building kit, the sky and night, the city builder, the cities, the landmarks, traffic |
| `scripts/actors/` | Nemla, the car, the camera, and the models of cars, the tram and people (all from Blender) |
| `scripts/ui/` | The HUD, touch controls, the minimap, the phone, the dialogue box, the chapter title card |
| `scripts/world/real_city.gd` | Builds a city from its real map; `near_details.gd`, `street_life.gd`, `street_lights.gd` keep details, traffic and lamp light around Nemla |
| `scripts/world/ground.gdshader`, `shell.gdshader`, `facade.gdshaderinc` | The painted ground; the baked buildings; the facade paint shared with the box buildings |
| `scripts/world/mason.gd`, `monuments_*.gd` | The detailed monuments |
| `scripts/rules/story.gd`, `story_data.gd`, `scripts/story_runner.gd`, `scripts/ui/dialogue.gd` | The story: rules, text, and how it shows in the game |
| `tools/osm_city.py`, `osm_cities.py`, `osm_preview.py` | Real maps from OpenStreetMap |
| `tools/make_textures.py` | Draws the older painted textures (Grande Poste front, arcades, logo) |
| `tools/fetch_assets.py` | Downloads the CC0 photo textures and skies from Poly Haven |
| `tools/prepare_assets.py` | Takes the sun out of the skies, saves them light for phones, writes `sky_photos.gd`; copies the materials |
| `tools/make_details.py` | Draws the shop signs (French and Arabic), shutters, ironwork, AC units, awnings, doors |
| `tools/make_plants.py` | Draws the palms' bark (the leaves now come from Blender) |
| `tools/blender/facade_kit.py` | Models windows, shutters, doors, shop fronts and cornices in Blender and bakes the facade atlas |
| `tools/blender/foliage.py` | Models palm fronds, fans and tree leaves in Blender and bakes them |
| `tools/blender/nemla.py`, `scripts/actors/nemla_model.gd` | Nemla: the model, rig and animations built in Blender (`assets/models/nemla.glb`), and how the game plays them |
| `tools/blender/people.py`, `scripts/actors/people.gd` | The people of the streets: bodies, outfits and animations (`assets/models/people.glb`), and how each one is dressed and moved |
| `tools/blender/cars.py`, `scripts/actors/car_models.gd` | The cars, the minibus and the tram (`assets/models/*.glb`), and how the game paints them, lights them and gives them plates |
| `tests/nemla_view.gd`, `people_view.gd`, `cars_view.gd` | Take pictures of Nemla, of the people and of the cars, and measure how much feet slide |
| `tools/import_settings.py` | Godot import settings for all 3D textures (mipmaps, phone compression) |

## Credits

Photo textures and skies: [Poly Haven](https://polyhaven.com) (CC0), in
`assets/real/`. The cities' maps (`assets/maps/`): © OpenStreetMap
contributors, [ODbL](https://www.openstreetmap.org/copyright); elevation
from Mapzen terrain tiles (SRTM and others) on AWS Open Data. Everything
else is drawn by the tools above or built in code.

To add a city: describe it in `cities.gd` (grid, coast, hills, landmarks,
places, markers), add its plate code and name, and its landmarks to
`landmarks.gd` if it has new ones.
