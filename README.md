# brink.

A quiet, precise 3D rolling game. Guide a frosted resin sphere along curved
ivory paths suspended over a misty blue void, through twelve handcrafted
levels, from a first gentle stretch to a final choreographed ascent.

Built with Godot 4 for the web (WebGL 2, single-threaded).

![brink. gameplay](docs/media/brink.gif)

**[Play in your browser →](https://play-brink.vercel.app)**

## Screenshots

| | |
| --- | --- |
| ![Title screen](docs/media/title.png) | ![Level 2, the curve](docs/media/the-curve.png) |
| ![Level 8, rotation](docs/media/rotation.png) | ![Level 12, the brink](docs/media/the-brink.png) |
| ![Level 6, spiral](docs/media/spiral.png) | ![Level complete](docs/media/complete.png) |

A one-minute gameplay recording with sound: [docs/media/brink-gameplay.mp4](docs/media/brink-gameplay.mp4).

brink. is also on itch.io: [maqqz.itch.io/brink](https://maqqz.itch.io/brink).

## Controls

| Action | Keys | Touch |
| --- | --- | --- |
| Roll | W A S D or arrow keys (gamepad left stick) | Put a thumb down anywhere and drag |
| Brake | Space or Shift | Let go, or drag back |
| Restart level | R | Pause, then restart |
| Pause | Esc or P | "pause", top right |

Directions are camera-relative: "forward" is always along the path ahead.
On phones, play in landscape.

## Features

- **Rolling physics.** The ball is a real rigid body driven by torque, with a
  small, bounded amount of assistance so it stays predictable on narrow paths.
  Grip changes on polished and rough stone. See [docs/TUNING.md](docs/TUNING.md).
- **Twelve levels.** first steps, the curve, narrow, descent, islands, spiral,
  motion, rotation, friction, elevation, precision, the brink. They add sliding
  platforms, quarter-turning discs, lifts, low-friction stone and narrow beams
  as you go.
- **Procedural architecture.** Paths are centripetal Catmull-Rom splines,
  resampled by arc length into beveled stone strips. Collision is built from
  the same triangles you see, so edges are exactly where they look. Arches,
  aqueducts and columns are modelled procedurally in Blender
  ([tools/blender_kit.py](tools/blender_kit.py); source in
  `assets/blender/brink_kit.blend`).
- **Atmosphere.** Layered height mist and drifting cloud cards, a back-lit key
  light with soft shadows, restrained warm inlay lines along path edges, and
  stone that fades into the void below.
- **Camera.** Follows the authored route rather than the ball's spin, pulls in
  when a path above would block the view, and dissolves stone that brushes the
  lens.
- **Checkpoints and falls.** Falling is calm, not punishing: the view drifts,
  mist closes in, and the ball re-forms at the last checkpoint.
- **Sound.** Every sound and the ambient score are synthesized from scratch
  ([tools/gen_audio.py](tools/gen_audio.py)): rolling layers per surface, wind
  while falling, chimes, and a slow pad-and-bell loop.
- **Menus and saves.** Title screen over a slowly orbiting level, level select
  with best times, settings (volume, quality, ball colour, timer, fullscreen),
  pause menu. Progress and settings are saved locally.
- **Touch controls.** A floating thumb-stick appears wherever you touch, with
  analogue strength and a small dead zone. Phones and tablets get larger
  interface text, touch hints and medium quality by default.
- **Quality presets.** High, medium and low adjust shadows, MSAA, mist detail
  and glow for slower machines.

## Technology

- Godot 4.8, GDScript, Compatibility renderer (OpenGL 3.3 / WebGL 2)
- Jolt Physics at 60 Hz with physics interpolation
- Blender 5 (Python, bmesh) for the architecture kit, exported as glTF
- Python + NumPy for the synthesized audio and noise textures; `oggenc` for
  Vorbis encoding

## Run locally

1. Install [Godot 4.8](https://godotengine.org/download) (standard build).
2. Clone the repository and open `project.godot` in Godot, then press **F5**.

Or from a terminal:

```bash
godot --path .
```

### Automated playthrough

An autopilot drives the ball through every level using the same input
interface as a player, proving each level is completable:

```bash
godot --headless --fixed-fps 60 -- --test
```

Add `--level=N` to test one level. It prints a pass/fail table with times and
falls, and exits non-zero on failure.

## Web export

Install the Godot 4.8 export templates (Editor → Manage Export Templates), then:

```bash
tools/export_web.sh
```

This writes `build/web/` (with `index.html`) and `build/brink-web.zip`, which
is ready to upload to itch.io as an HTML5 game. To try the build locally:

```bash
python3 -m http.server 8060 --directory build/web
```

Then open http://localhost:8060. The build is single-threaded, so it needs
no special cross-origin headers. Appending `?args=fps` shows a frame-time
overlay; `?args=quality=low` or `?args=noshadow` help diagnose slow machines.

To publish, deploy the folder as a static site and push it to itch.io:

```bash
vercel deploy build/web --prod --project brink
butler push build/web maqqz/brink:html5 --userversion 1.1.0
```

## Regenerating assets

```bash
blender --background --python tools/blender_kit.py   # architecture kit → assets/models
python3 tools/gen_audio.py                          # sounds and music → assets/audio
python3 tools/gen_textures.py                       # noise textures → assets/textures
```

The Python tools need NumPy (and SciPy and Pillow for textures).

## Project layout

```
levels/        one script per level, composed from LevelBase builders
scripts/       ball, camera, route, movers, rotators, goal, checkpoints, UI
shaders/       stone, resin ball, sky, mist, halo, veil and other effects
assets/        fonts, generated audio, textures, glTF models, Blender source
tools/         asset generators and the web export script
web/           custom HTML shell for the web build
docs/          tuning notes and media
```

## Credits and licences

- Design, code, levels and audio: maqs
- [Godot Engine](https://godotengine.org): MIT License
- [Outfit](https://github.com/Outfitio/Outfit-Fonts) typeface: SIL Open Font
  License 1.1 (`assets/fonts/OFL.txt`)
- Architecture modelled procedurally in [Blender](https://www.blender.org)
- All sound and music synthesized for this game

The game's code and original assets are released under the MIT License. See [LICENSE](LICENSE).
