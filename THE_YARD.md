# The Yard

Choose **After Practice · The Yard** on the title screen for a standalone run.
On desktop, `godot --path . -- yard keyboard` opens the game with keyboard hints.
Move with WASD or the arrows, hold Shift to sprint, call a pick with C, pass
with F, and hold then release Space in the gold band to shoot. Esc pauses.

In a career, visit Rec Center Court 1 on days 1–6 in the afternoon or evening.
Choose **The Yard · Play 5-on-5** with at least 30 energy. Finish and continue
to see the actual score and your line. The run costs one block and 20 energy,
adds six basketball skill and three athleticism, and adds one coach interest
plus two more for a win. Quick pickup remains available.

Gold trails Navy by two with 48 seconds left. The existing court engine plays
your offensive possessions and simulates the other team's trips. King’s
football line is story context. This slice adds no football gameplay.

## Reproduce

Run from the project root after importing. The movie driver sends actions
on physics ticks and seeds the court RNG. It does not set shot outcomes.
Use an empty data directory for the career test because choices autosave.

```sh
mkdir -p build
godot --headless --import
XDG_DATA_HOME="$(mktemp -d)" godot --headless --fixed-fps 60 res://tests/yard_flow.tscn -- isolated
godot --fixed-fps 30 --write-movie build/yard.avi res://tests/yard_play.tscn -- long keyboard
godot --fixed-fps 60 res://tests/shot_views.tscn -- release tag=league views=game,front
godot --fixed-fps 60 res://tests/shot_views.tscn -- yard release tag=yard views=game,front
```

The uniform pattern uses the Male_Casual bind-space mesh and its material
names. It keeps the student skeleton, skin weights and existing CMU motion
pipeline. Recheck the fit if the FBX changes. The league venue is unchanged.
