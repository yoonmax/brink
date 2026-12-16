# Ball tuning

The ball is a `RigidBody3D` (radius 0.5 m, mass 1 kg) rolling under real
physics (Jolt, 60 Hz, gravity 13 m/s²). Input is turned into **torque**, so the
ball genuinely rolls and grips through friction. A small, bounded amount of
assistance keeps it predictable. All values live in `scripts/ball.gd`.

| Parameter | Value | What it does |
| --- | --- | --- |
| `torque_strength` | 7.2 N·m | Torque at full input, about `ground_normal × direction`. |
| `assist_force` | 4.2 N | Central force along the input, so starts feel crisp rather than sluggish. |
| `max_speed` | 9.5 m/s | Soft cap: drive fades out (√ curve) as speed approaches it. |
| `drift_damping` | 1.35 | Removes sideways drift relative to the intended direction, only while steering. |
| `coast_angular_damp` | 0.32 | Rolling resistance while steering. |
| `idle_angular_damp` | 1.05 | No input: a smooth, predictable slow-down. Rises to 4.0 below 0.25 m/s so the ball settles instead of creeping. |
| `brake_angular_damp` | 3.2 | Space / Shift: deliberate braking plus a small counter-force. |
| `air_control` | 2.2 N | A little steering while airborne, enough to correct but not to fly. |
| Low-speed boost | up to +35 % | Below 3 m/s, so turning from rest feels responsive. |
| Hard cap | 16 m/s (soft), 20 m/s (clamp) | Slopes can't produce absurd speeds, and a solver hiccup can't launch the ball. |

## Surfaces

Surfaces scale grip and add drag; they are tagged on the collision body
(`meta "surface"`) and read by a ground probe each physics frame.

| Surface | Friction | Behaviour |
| --- | --- | --- |
| stone | 1.0 | Default. |
| polished | 0.06 | Low grip, with assistance scaled to 22 %: the ball keeps its momentum and turns wide. |
| rough | 1.0 + drag | Extra rolling drag and damping: slow, sure-footed. |

## Moving platforms

Movers and rotators report their surface velocity (`velocity_at`). The ball
computes all control relative to the platform it stands on, so it rides
platforms naturally instead of being dragged off them.

## Camera

The camera does not chase the ball's spin. Its heading follows the authored
route (with lookahead), damped. Input is camera-relative, so "forward" always
means "along the path ahead".

## Verifying a change

After changing any of these values, run the autopilot over every level:

```bash
godot --headless --fixed-fps 60 -- --test
```

The autopilot drives the ball only through the same input interface as a
player, so a pass means every level is still completable with the new tuning.
Then play levels 3 (narrow), 9 (friction) and 11 (precision) by hand: they are
the most sensitive to grip and damping.
