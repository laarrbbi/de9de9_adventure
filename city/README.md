# De9De9 City

Nemla's open-city game: walk the streets of **Algiers, Oran, Constantine and
Béjaïa** as the full-body De9De9 mascot, drive, take De9De9 jobs
(deliveries, client rides, repairs), earn coins, and buy homes and better
cars. Built with Godot 4.7, landscape, for phones (Android first).

It is an original game in the open-city style: no stealing and no fighting.
The missions are De9De9 services, like in De9De9 Adventure.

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
  **The train** between cities from each station (teal light).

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

runs the rule tests (jobs, pay, cars, homes, the train, the save).

```bash
xvfb-run godot --path city --resolution 1266x585 -s res://tests/play.gd -- /tmp/play
```

plays through it (walk, drive, a whole delivery, night, every city), checks
it, and saves screenshots. `tests/aerial.gd` takes views of each city.

The Android app is exported like De9De9 Adventure's (see
`../godot/README.md`): `godot --headless --path city --export-release
"Android" build/de9de9-city.apk`, with your own signing key for the store.

## Where things are

| Path | What |
|---|---|
| `scripts/rules/` | Jobs, pay, cars, homes, the train, the save (no 3D, tested) |
| `scripts/game.gd` | The game (autoload `Game`): the save and every player action |
| `scripts/main.gd` | The 3D game: the city, Nemla, the car, the job markers, the buttons |
| `scripts/world/` | The building kit, the sky and night, the city builder, the cities, the landmarks, traffic |
| `scripts/actors/` | Nemla, the car, the camera, and the models of cars, the tram and people |
| `scripts/ui/` | The HUD, touch controls, the minimap, the phone |
| `tools/make_textures.py` | Draws the facades, shop fronts (French and Arabic signs), the Grande Poste and the ground |

To add a city: describe it in `cities.gd` (grid, coast, hills, landmarks,
places, markers), add its plate code and name, and its landmarks to
`landmarks.gd` if it has new ones.
