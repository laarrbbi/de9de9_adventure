# De9De9 City

Nemla's open-city game: walk the streets of **Algiers, Oran, Constantine and
Béjaïa** as the full-body De9De9 mascot, drive, take De9De9 jobs
(deliveries, client rides, repairs), earn coins, and buy homes and better
cars. Built with Godot 4.7, landscape, for phones (Android first).

It is an original game in the open-city style: no stealing and no fighting.
The missions are De9De9 services, like in De9De9 Adventure.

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
| `scripts/actors/` | Nemla, the car, the camera, and the models of cars, the tram and people |
| `scripts/ui/` | The HUD, touch controls, the minimap, the phone, the dialogue box, the chapter title card |
| `tools/make_textures.py` | Draws the older painted textures (Grande Poste front, arcades, logo) |
| `tools/fetch_assets.py` | Downloads the CC0 photo textures and skies from Poly Haven |
| `tools/prepare_assets.py` | Takes the sun out of the skies, saves them light for phones, writes `sky_photos.gd`; copies the materials |
| `tools/make_details.py` | Draws the shop signs (French and Arabic), shutters, ironwork, AC units, awnings, doors |
| `tools/make_plants.py` | Draws palm fronds, fans and bark, and the leaves of trees |
| `tools/import_settings.py` | Godot import settings for all 3D textures (mipmaps, phone compression) |

## Credits

Photo textures and skies: [Poly Haven](https://polyhaven.com) (CC0), in
`assets/real/`. Everything else is drawn by the tools above or built in code.

To add a city: describe it in `cities.gd` (grid, coast, hills, landmarks,
places, markers), add its plate code and name, and its landmarks to
`landmarks.gd` if it has new ones.
