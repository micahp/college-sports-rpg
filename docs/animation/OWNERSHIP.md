# Court player bone ownership

Who writes which bones, in the order they run each frame. Built in
`scripts/court/court_actor.gd` (`setup()` adds the modifiers to the skeleton
in this order; `animate()` turns them on and off every frame).

Rows marked **measured** were traced with `tests/chain_trace.tscn`. The rest are
read from the code and still need a trace.

## Pipeline

| # | Layer | Bones it writes | When it runs | Overwritten later by |
|---|---|---|---|---|
| 1 | AnimationTree (`_build_tree`) | every bone (local poses). Gait clip; `guard` / `stance_arms` blends on the arm tracks (Idle / GuardHold); `carry` = DribbleRun arms; `upper` one-shot (Reach, Pass, Clap) on arm tracks; `swipe` one-shot on arms, legs, spine, neck, head; `shot` one-shot (jump shot, layup, jump) on everything | always | everything below |
| 2 | `crouch.gd` | UpperLeg, LowerLeg, Foot (both); Hips height | `amount > 0`: defensive stance at Idle/Backpedal, or `crouch_goal` | 3, 5 |
| 3 | `foot_floor.gd` (foot mode) | LeftFoot, RightFoot (lift only, at most 6 cm) | a foot is under the floor | 4 |
| 4 | `student_feet.gd` | Foot.L, Foot.R control bones (student rig only) | always on the student rig | 5 |
| 5 | `foot_floor.gd` (body mode) | Hips (raise at most 12 cm), Foot.L, Foot.R | the drawn shoe mesh is under the floor | none |
| 6 | `torso_posture.gd` | Spine (trunk lean over 6 degrees is compressed to 27%); Neck and Head (bounded locomotion gaze alignment) | Spine except verified action clips; Neck/Head fade out during action/swipe, with the clip handoff | 7 |
| 7 | `reach_lean.gd` | Spine (lean, twist), Neck | swipe load and recovery set lean and twist | none |
| 8 | `defender_stride_arms.gd` | LeftUpperArm, RightUpperArm | idle hands while walking or running forward | 9, 10, 12 |
| 9 | `TwoBoneIK3D` R, L | UpperArm, LowerArm (hand reaches the target) | influence = hand weight (`w_r`, `w_l`); target = `hand()` goal clamped to reach; pole = shoulder + `elbow_hint()` x 0.6 | 10, 12 |
| 10 | `arm_clearance.gd` | UpperArm, LowerArm (swings the elbow and forearm out of a torso ellipse; squeezes arms out wide). **Moves the hand.** | always, except the swipe chain and a shot contest (`skip_arms`) | 12 |
| 11 | `hand_aim.gd` R, L | Hand (rotation only: palm toward a point) | `palm_to()` weight, or the dribbling hand | 12 |
| 12 | `elbow_hinge.gd` | UpperArm, LowerArm, Hand. Keeps shoulder and wrist, **re-chooses the elbow swivel** by cost (shoulder twist over 85 degrees, arm behind the body, inside the torso, distance from the pose's elbow, last frame), then rebuilds the hinge, forearm twist and wrist limits. Then `palm_on()` contact, which swings the whole arm. | active through stance, swipe and recovery, off during the offensive jump shot. No swivel search with `rebound_grip` or `keep_swivel` | none |
| 13 | `pose_tap.gd` | none (reads) | always. Game code reads drawn hands, elbows and shoulders here; `get_bone_global_pose` between frames is the pose before layers 2-12 | none |

## Arm IK pole axis (rig foundation, 2026-11-20)

`TwoBoneIK3D` aims one local axis of the forearm bone at the pole. On the
campus student rig the elbow tip is the forearm's -Z (measured over every bent
elbow in the court clips); the code used +Z, the axis the forearm folds toward
(elbow_hinge's `front_of`, which is right). So every IK solve rolled the arm
about half a turn: hand and elbow in the right place, upper arm and forearm
twisted 150-170 deg from the clip. elbow_hinge was twisting them back, and
every handoff from IK to clip blended across that half turn: the 15-20 m/s
hand pop at dribble -> stance. Now `POLE_AXIS_STUDENT` (-Z). The handoffs also
keep the hinge active across guard transitions. Hand aim fades over CORRECTION_FADE and a
releasing IK keeps its last target and pole in the body's frame.

## Jump shot: source to drawn (tests/jumpshot_fidelity, 2026-11-20)

The CMU clip, the retargeted student clip, the AnimationTree output and the
drawn pose, at the same clip times, in the body's frame:

- Retarget: limbs exact (elbow, knee, shoulder elevation, palm direction,
  segment directions). The spine was wrong in every CMU clip: CMU's spine has
  three segments (its Spine and Neck sit on other joints), the student's four,
  split differently. Copying segment directions one for one put the recorded
  bend at the wrong joint; a later fix that aimed the top segment to put the
  neck on the recorded trunk line made it stand back up over a bent mid-back
  (chest out, shoulders back: an arch the user caught at the gather). Now the
  student's spine joints are laid along the recorded spine curve at the same
  length fractions, from where each spine leaves the pelvis
  (`MocapRetarget._spine_segment`), and the pelvis follows CMU's pelvis
  (rotation only). JumpShot, Layup, slides, backpedal and dribble: trunk pitch
  and roll within 1 deg of the recording, spine bend (upper half minus lower
  half) within 3 deg; on dev the bend was 17-41 deg off.
  Measure the trunk from the Spine bone, not the hip joints: CMU's hip joints
  sit 10 cm below and in front of its spine root, so pelvis tilt swings that
  line differently on the two rigs (it made the arch read as correct).
- AnimationTree: differs from the clip only in the one-shot's blend in
  (0.12 s) and out (0.2 s). The blend out replaces the last 0.2 s of the
  landing recovery with the gait pose.
- Modifiers: torso_posture was the only layer changing the trunk (gather lean
  19 -> 6 deg; it also hid part of the retarget's roll error). Now off for
  JumpShot. The arms: see clip_fidelity failures below.

## torso_posture audit (tests/trunk_lean_audit, 2026-11-20)

Worst trunk difference from the recording on the student rig, and what
torso_posture removes (mean / max deg):

| Clips | Retarget | Trunk vs recording | torso_posture removes | Verdict |
|---|---|---|---|---|
| DribbleRun, SlideL/R, Backpedal, JumpShot, Layup | ours (CMU) | within 1 deg, spine bend within 3 deg, after the spine fix | 0 to 24 / up to 37 | it damages these; only JumpShot is exempt so far |
| Idle, Walk, Clap, Reach | library, copied bone for bone | 14 deg too far forward, spine bend 16 deg off | 9-12 / 10-13 | genuinely folded: needs a retarget change (branch exp/library-retarget) |
| Jog, Sprint | library, copied bone for bone | 15 deg pitch and roll | 24-33 / 28-36 | genuinely folded |
| JogM, Run | engine import retarget | 11-13 deg | 7-10 / 9-12 | genuinely folded |
| SwipeCMU | ours, then rebuilt from Idle's trunk | 13-18 deg (by design) | 10 / 10 | inherits Idle's fold |

torso_posture cannot be retired until the folded clips are fixed at the
retarget: it is the only thing hiding them.

## Shooter arms during the jump shot (tests/clip_fidelity)

OWNERSHIP says the clip owns the arms on a shot. Four layers change them:
arm IK and hand_aim at the gather (frames 1-9: the dribble hand handing over,
past the 0.12 s blend), elbow_hinge on every frame (re-twists the upper arm and
forearm 6-47 deg while keeping the hand), arm_clearance on the landing (upper
arm up to 40 deg, a hand 37 cm off). Not fixed; clip_fidelity fails on them.

## Where layers compete

- **Elbow:** layers 8, 9, 10 and 12 all set it. Layer 12 runs last, so its
  swivel choice wins unless `keep_swivel` or `rebound_grip` is set.
- **Hand position:** layer 9 puts it on the goal; 10 moves it by turning the
  upper arm; 12's palm contact moves it again.
- **Spine:** 6 then 7 (7 is written to survive 6; the comment in `reach_lean.gd` says why).
- **Hips and feet:** 2, then 3, 4 and 5.
- **Arm length cap:** `court_actor._clamp_hand_target` keeps every hand goal
  within `arm_length`, which is 94% of the bone chain. That alone keeps every
  arm bent at least ~40 deg. Only the contest is allowed past it (112%, so
  the IK straightens the arm). Catches, passes and rebounds still have the cap.
- **Palm twist:** `hand_aim` (11) turns the palm, then `elbow_hinge` (12)
  re-splits the hand's twist between forearm and wrist and caps the forearm
  at 88 deg. With hand_aim's single shortest rotation and that cap, a raised
  contest palm was turned back out to the side by up to 37 deg or tipped to
  the sky. Contest only: hand_aim `twist_first` (twist about the forearm, then
  a small wrist bend) and the hinge moves excess twist into the shoulder
  (`keep_swivel`). The dribble hand and other actions still use the old path:
  turning it on for the dribble added pose pops in `court_runtime_qa`.
- **Facing vs aim:** `court_game.gd` sets facing (`lock_face`) and hand goals
  in separate code. They must use the same target.

## One owner per joint, by action

| Action | Hand | Elbow | Status |
|---|---|---|---|
| Shot contest | procedural arm raise (`court_game` contest block) driving the IK (9) target: starts from the drawn hands, swings each hand up around its shoulder (arc, elbow bent mid-swing), lead arm on the shooter's side, trail +0.08 s, after a 0.12 s reaction; top = straight arms over the shoulders past full reach; hands lean toward the ball after launch; down over 0.35 s from touchdown. Palms: hand_aim (11) twist-first toward the release point. | IK pole (9) eased from the elbow's own direction at the start to outward and slightly forward at the top (`contest_pole`); hinge only enforces limits (`keep_swivel`); clearance off; faces the shooter | **measured and gated** (contest_pose_check: top pose frames 40-66, no drop, lead arm leads, no snap, arms down after landing) |
| Jump-shot release (shooter's right wrist, from launch to the clip's end) | release motion via palm_to -> hand_aim (11), `court_game._pose_release`: snap to a palm-down gooseneck over 0.08 s, hold, hand back over the clip's last 0.3 s. The CMU clip has no hand motion (wrist 0 deg throughout). | clip (1) | measured (jumpshot_fidelity `R_wrist_bend`: -15 set, +60 follow-through) |
| Swipe | SwipeCMU (1), trunk (7), live palm contact (12) | hinge (12) limits the recorded pose. Wrist IK and arm clearance stay off | `swipe_pose_checks` |
| Rebound | IK (9) + palm contact (12) | IK pole (9); hinge `rebound_grip` (no swivel) | see `rebound-gather.md` |
| Dribble | clip arms (1), wrist IK (9), palm aim (11), hinge (12) places the active palm on the upper ball surface through contact. Blend over 8% of the cycle on each flight edge using the hand path during flight. Release with the old hand and receive with the new hand. | wrist IK pole, then bounded hinge | physique_gameplay checks palm gap and facing during contact |
| Catch, pass, screen, stance, calling for the ball | IK (9), then clearance (10) | IK pole, then clearance, then hinge swivel (12) | **still multiple owners**: next to fix |

### Legs and hips, by action

| Action | Legs and hips | Status |
|---|---|---|
| Defender jump (shot contest, layup block, pass pick-off) | CMU `JumpShot` clip (1) via `court_game._defender_jump` (start 0.55 s or 0.62 s, speed 1.2) | **measured** (2026-11-20, `tests/leg_trace` + contest_views) |

Do not use the library `Jump` clip (`Jump_Start`) on the court. It expects the
engine to lift the body. The court never does, so the feet tuck 0.5-0.66 m up
under hips that stay at standing height and the player looks like he sinks to
the floor. `tests/leg_trace.tscn` prints hip height, knee flex and foot height
after every modifier, per frame.

## Varsity athlete and jump shot

For the offensive JumpShot the animation graph owns the trunk, both arms
and hands from gather through landing. The sole wrist exception is the
existing right-hand release goal after launch. Arm IK, elbow reconstruction
and arm clearance relinquish the pose at the start of the action. The
defender uses the same jump legs with independently controlled contest
arms. Both fade out any previous crouch over SHOT_FADE_IN. The existing
foot controls and grounding limits remain in force.

The graph enters Idle at setup before taking a gait request. During braking
the active gait owns the last stride, including a defensive shuffle, until
the idle blend. This avoids inserting forward walking into a lateral stop.

For Look A on campus, the normalized skeleton plays UAL Idle, Walk,
Idle_Talking and interaction clips, plus CMU Run. UAL uses a different
neutral skull and shoe pitch on this skeleton. At load the private clip
copies rebase only Head and both Foot rotations by -29 degrees in rest
space. No run keys or shared animations are rewritten. Playback follows
distance after collision, with calibrated speeds of 0.98 and 3.32 m/s.
The court version binds the original mesh to the existing student rig,
including Foot.L/R shoe controls. It does not change court bone lengths.

### Reproduction

Use Godot at 60 fixed frames per second after importing. The campus test
writes a career save. Use a new data directory.

```sh
mkdir -p build
godot --headless --fixed-fps 60 res://tests/stride.tscn
godot --headless --fixed-fps 60 res://tests/court_runtime_qa.tscn -- debug
godot --headless --fixed-fps 60 res://tests/clip_fidelity.tscn
godot --fixed-fps 60 --write-movie build/shot.avi res://tests/shot_views.tscn -- movie front fixed
godot --fixed-fps 60 --write-movie build/play.avi res://tests/live_possession.tscn -- cut
XDG_DATA_HOME="$(mktemp -d)" godot --fixed-fps 60 --write-movie build/quad.avi res://tests/campus_run.tscn -- isolated
```

The stride check uses a low left ankle (below 14.5 cm) as a contact
proxy. It requires eight samples per gait, median absolute longitudinal
speed below 0.6 m/s, distinct walking and running speeds and a full stop.
The original controller failed at 3.4 m/s in both phases, with medians of
1.74 and 2.32 m/s. This measures straight travel, not pivot slip.


## Guard and steal playback

The defender rises out of the stance when contesting so crouch releases before takeoff. During a swipe the recorded action supplies the timing and recovery. The hinge limits out-of-plane correction when a target exceeds shoulder rotation. The selected palm approaches the live ball during the jab step. A winning roll can dislodge it only if the previous drawn palm was within 15 cm of its center and facing it within 60 degrees. Read that position before the next movement update. A moving dribble can still escape during the final 40 ms of the swing.

Run these scenes at fixed 60 fps with Godot Movie Maker. Both use normal controller actions. The game controls the defense, shot results, clock, and simulation of opposing possessions.

- `godot --fixed-fps 60 --write-movie build/extended.avi res://tests/extended.tscn -- sideline` follows eight live sequences. Omit `-- sideline` for the game camera.
- `godot --fixed-fps 60 --write-movie build/pressure.avi res://tests/pressure.tscn` holds the dribble after advancing. The default seed is 41. This scene never calls the steal routine or reassigns possession.

## Dribble and loose-ball recovery

- The varsity shoe and two lowest sock rings use the same foot bone. The shin takes over above the ankle. This closes the seam without changing the foot solver.
- CourtActor owns the dribbling wrist offset and the opposite arm's stride swing. The sampled path describes the palm. The wrist trails it and follows through during flight. Forward locomotion switches between Walk, JogM and Jog. The old intermediate Run clip remains available for calibration.
- CourtGame owns the ball after a strip. It retains incoming velocity and eases into the nearer hip pocket over 0.44 seconds. The leading palm and second palm get distinct targets and arrival times through the existing hinge. Rebounds keep their own catch path.
- The Yard inherits those same actor and ball paths. Its rules alternate checks after each attempt or turnover. Gym spectators are baked samples of the campus rigs with shader motion, separate from the ten live skeletons.

Run `godot --headless --fixed-fps 60 res://tests/pressure.tscn` for the seed 41 regression. The test requires at least ten contact samples, under 4.5 cm mean horizontal palm error, peak palm travel under 12 cm per frame during recovery, and at least three frames between arrivals. Against 1b06d1c, mean horizontal error fell from 7.4 to 1.6 cm, peak travel from 50.2 to 5.8 cm and arrivals separated by eight frames. This measures one strip, not every possible pickup.

Run `godot --headless --fixed-fps 60 res://tests/yard_duel.tscn` to play through the final score using input actions. Add `-- clip` for three possessions. Use `-- sideline two-trips` with extended.tscn for the gym excerpt.

In the swipe sweep, a running teammate asking for a pass could extend the upper arm 54 degrees behind the chest. The call target in CourtGame now sits lower and farther forward. Keep the 50 degree shoulder limit unchanged. Use `res://tests/swipe_pose_checks.tscn -- why` to distinguish this from faults in the guard's actual reach.

The 60 Hz runtime QA measures single-support toe travel separately from its pass threshold. At 3.9 m/s with the ball this improved from 2.14 to 0.21 m/s. At 5 m/s off the ball it worsened from 0.13 to 0.58 m/s. Faster off-ball plants remain a limitation.

Use `godot --headless --fixed-fps 60 res://tests/swipe_pose_checks.tscn -- seed=10 trace` to reproduce the timing check. The process probe can read last frame's skeleton with this frame's ball. At frames 7442 and 7443 in scenario index 15 the mixed sample reported 2.2 cm of penetration. The synchronized gap was 11.5 cm. Sample the contact reference and swipe time inside the final skeleton callback. The optional trace compares the old calculation to the synchronized gap. Contact and anatomical thresholds are unchanged.

## Physique and spine curvature

The Athletic and Muscular Eleven skins use identical skeletons, shoe and hand
binds, gameplay dimensions and animation library. Muscular restores the
original garment/limb cross sections; the corrected head remains shared.
`GameState.physique` persists the selection, with Athletic as the legacy-save
default. The selection applies to the custom Look A on campus and in the gym,
and to Eleven in The Yard. Other imported looks retain their own geometry.

Trace the drawn spine at the last modifier using
`godot --headless --fixed-fps 60 res://tests/physique_gameplay.tscn`
(and add `-- muscular` for the other model). The baseline on 1eefb5e had a
34.6-degree peak adjacent-segment pitch change across 335 non-action live
frames. At the 180th frame of a separate run trace the lower, middle and
upper spine segments pointed -19, 10 and 34 degrees in the final pose. The
whole-trunk upright correction did not remove this internal curve. The
first incorrect layer was the imported locomotion tracks.

`CourtPlayerModel._correct_folded_locomotion` now rebuilds Spine, Chest and
UpperChest rotation tracks for Idle, Walk, JogM, Run, Jog and Sprint on the
student's actual rest skeleton. It samples forward kinematics at 60 Hz,
aligns the rest curve with the clip's torso direction, preserves axial
rotation, and limits each segment's deviation to 14 degrees from that
aligned rest direction. The lower limbs, root motion and contact controls
are unchanged. These clips still own the same joints and blend through the
existing AnimationTree. The last-stage torso modifier retains its previous
ownership and bounds. Recorded basketball actions, including JumpShot,
SlideL/R, Backpedal and DribbleRun, are not recooked. Swipe adaptation and
the neutral upper overlays inherit the corrected Idle base.

Peak adjacent pitch change in the repeated gameplay fixture is 17.8 degrees
on both builds; it asserts at most 22 degrees (the previous build fails).
Both runs exercise the same controller actions, 5 m/s sprint, jogging,
dribbling, defensive lateral movement, retreat and shots. The comparison
camera alone is overridden to show the torso. Measured single support slide
at 5 m/s remains 0.58 m/s; the body shape does not change locomotion physics.
A runtime-only spine correction was rejected because it altered
clip-owned shot frames. The chosen clip preprocessing passes the existing
shot and contest gates. The physique selection test also checks old saves
and identical campus rest transforms.

## Athlete motion follow-up: 5 m/s contact and neck alignment

Baseline: `4c9dfec` (both Eleven physiques on the same rig); engine
Godot 4.8, fixed 60 Hz. The 5 m/s gait is `Jog`, not the unused `Sprint`
library clip. It already used StudentFeet's forward stride correction.
Do not add another shoe modifier. A speed sweep (4.8, 5.0, 5.08, 5.15,
5.20, 5.25, 5.30, 5.55, 5.75) found the best short-fixture compromise at
5.08 m/s; 5.15/5.20/5.25 introduced reversal hand pops. Changing contact
acquisition/release height did not help. The bounded existing shoe offset
is now 5.5 cm (previously 4.5); larger offsets reduce the proxy slip further
but risk visible separation from the shin and were rejected.

The final tap measures the shoe-control world position during single
support (low shoe near the standing floor, other raised). This is a proxy
for actual outsole contact, not a measurement of every outsole vertex.

| Fixture | Handoff | Candidate (both physiques on short fixture) |
|---|---:|---:|
| 5 m/s sprint, 2.5 s | 0.58 m/s | 0.40 m/s |
| 3.9 m/s dribble, 2.5 s | 0.62 m/s | 0.07 m/s |
| 5 m/s sprint, 10 s | 0.17 m/s | 0.13 m/s |
| 3.9 m/s dribble, 10 s | 0.45 m/s | 0.09 m/s |
| 4.7 m/s dribble, 10 s | 0.00 m/s | 0.00 m/s |

The short-gait samples only cover about 0.22 s / 0.23 s of single support.
Neither zero slip in a metric nor low average slip implies all contacts are
stationary. A long-run 180-degree reversal still crosses the existing
hand-pop threshold (about 14 m/s); lateral defense frequently has no valid
single-support samples. The 5 m/s result is not a full contact lock. On
integration dev 3104246, the older generic skin fixture measured 0.31 m/s
sprint and 1.76 m/s dribble; it is not an apples-to-apples physique comparison.

### Head/neck ownership

The stage trace shows the old trunk correction rotated the whole skull
away from upright: in the left defensive slide the raw head tilt was about
18 degrees median, post-posture about 30; in the 3.4 m/s jog the final
neck axis bent about 24 degrees from rest. The correction must occur in
the existing posture layer, not in a new modifier after the arm system.
`torso_posture.gd` now limits neck swing beyond 12 degrees from its rest axis
and head tilt beyond 10 degrees from upright, each bounded to a 30-degree
correction, keeping twist/gaze and bone lengths. `court_actor.gd` fades
alignment out during actions/swipes. It does not alter Hips or clip keys.
The sketch in the pipeline table is therefore updated: layer 6 writes
Spine, Neck, Head during locomotion; layer 7 may still own Neck during
the swipe. Head/neck are allowed only in the existing eight-frame
JumpShot blend-in handoff (same window as the spine, max 30 degrees),
never after it; this is explicitly checked in clip_fidelity.

In the 3.4 m/s jog the final median neck deviation is now 12 degrees
(from 23.7), in the left slide the final median head tilt is 10 degrees
(from 29.8), and backpedal head tilt is 10 degrees (from 37.3).
These are pose measures, not an anatomical or motion-capture ground truth.

### Reproduce

```sh
godot --headless --fixed-fps 60 res://tests/court_runtime_qa.tscn -- athletic stages motion-gate
godot --headless --fixed-fps 60 res://tests/court_runtime_qa.tscn -- muscular stages motion-gate
godot --headless --fixed-fps 60 res://tests/court_runtime_qa.tscn -- athletic long-support motion-gate stages
godot --headless --fixed-fps 60 res://tests/clip_fidelity.tscn -- athletic
godot --headless --fixed-fps 60 res://tests/clip_fidelity.tscn -- muscular
godot --fixed-fps 60 --write-movie build/athletic.avi res://tests/extended.tscn -- comparison replay res://tests/fixtures/physique_5v5_seed117.txt
godot --fixed-fps 60 --write-movie build/muscular.avi res://tests/extended.tscn -- comparison muscular replay res://tests/fixtures/physique_5v5_seed117.txt
```

The comparison seeds the gym before its initial positions are generated,
rather than after `_ready`. Both runs have ten live actors, 1,592 controller
frames, 596 live frames, identical input SHA-256
`dbc412f4d9c05d821104744300429575e207cd5d7cd5d617186aba81856039d7`,
identical logged phase/position/score events, 4.7 m/s peak ball-handler speed,
and 67–64 at the end, with two made threes. Only the user's skin changes.
This is genuine 5-on-5 offense and AI defense in the gym. The opposing
possessions remain simulated by design (PHASE_2); the gym does not allow
human-controlled defense. The Yard still supports human-controlled defense.
The comparison's spectator camera is capture-only. No court rules,
character geometry, project settings or assets were changed.

**Acceptance remains open:** judge movement in the rendered clips,
especially at full speed, pivots and the shoe/cuff seam. Do not merge
based on the movement gate alone. Larger ankle corrections or another IK
modifier are not justified without phase-specific sole/ankle evidence.
A better next experiment is a per-contact phase retiming or leg-chain
correction with a shoe-to-shin limit and actual sole support samples,
including a holdout set of cuts, stops and lateral steps.

### Rejected source swaps and close capture

A quick 10-second screening experiment replaced the Jog source with the
existing CMU Run and its speed/strike/ground offsets, and separately with
UAL Sprint at its authored 8.25 m/s speed (provisional Jog strike; not an
adoption-quality retarget). The respective 5 m/s support slip was 2.83 and
2.05 m/s, versus 0.13 m/s for calibrated Jog. The 3.9 m/s dribble slip
was 2.25 and 1.74 m/s, versus 0.09. Both fail the measured-contact gate.
Do not switch to the named Sprint clip just because the input is sprinting.

For a closer, unobscured spectator view, use the same recorded inputs with
`-- comparison close` (and `-- muscular` for the other physique).
`--quit-after 850` before the scene path captures the 14-second excerpt
covering the first two offensive actions. This only changes the test lens
and hides the HUD; it does not change live court simulation or inputs.

### Yard crossover and recovery benchmark

Run tests/physique_gameplay.tscn at fixed 60 fps, optionally with -- muscular
or -- clean for HUD-free capture. No new joint writers. CourtActor commits a
pending hand switch as the ball leaves contact. The two existing IK targets
trade weights during flight. Ball prediction uses the same lateral progress.
A locked defender selects footwork from relative travel even outside pressure
range. Keep the retreat through the plant and release Walk when already at
Jog speed. The pressure radius still controls stance arms.

Seed 335 acceptance checks: the first left transfer must bounce within 16 cm
of the body midline, a retreat over 1 m/s outside pressure with lateral speed
below 65% of retreat speed must backpedal, and forward recovery over 4 m/s
must jog. Require all three events. Prior build f5d8da2 failed at frame 246
(27.3 cm) and 432 (forward walk). Both physiques now measure 8.0 cm and no
mismatched recovery steps. These are local thresholds, not PS2 measurements.
The gym fixture now has 549 live frames and ends 67–66 for both physiques.
The second shot position changes by frame 815. Treat this as a gameplay
change pending review. Do not infer parity from test results.

External viewing targets: ESPN NBA 2K5 (youtube.com/watch?v=ZoROg5K3v5c&t=470s)
and NBA Live 2005 (youtube.com/watch?v=lleav7IRNVc&t=404s). Review the full
drive, change of hand, retreat and first recovery stride at normal speed.
The PS2 video streams could not be visually verified during this iteration.

### Elbow continuity in the Yard replay

Run `godot --headless --fixed-fps 60 tests/physique_gameplay.tscn` and repeat
with `-- muscular`. Seed 335 exercises a right hand drive and crossover,
layup, applause, defensive recovery, contest and left hand gather into a shot.
The test samples both arms after the last modifier evaluation of each tick,
including actions and dead balls. At a new possession the Yard teleports both
players. Keep the anatomical checks there and reset the frame difference.
The 25 degree flexion and 35 degree live shoulder rotation step limits are
regression thresholds at 60 Hz. BodyMetrics checks the separate joint limits.

- At tick 214 the wrist target used to pull the arm nearly straight before
  palm contact locked it. The higher catch and release leave elbow travel.
  The hand curve alone supplies follow-through. During flight the fading
  palm constraint follows this curve instead of chasing the departing ball.
- During the layup the hinge keeps the incoming elbow plane. The old second
  swivel search rolled the left upper arm 64 degrees at tick 289. The
  applause IK and palm orientation fade together at both ends of the clap.
- At tick 495 the contest pole drove the shoulder to its twist limit. An
  outward pole reduces the abrupt extension as the wrist rises overhead.
- At tick 715 the shooter lost the final dribble pose when IK switched off.
  The graph now holds six local rotations sampled by pose_tap under the
  existing JumpShot fade. The shot still owns the arms after the blend.
  When retargeting the release, transfer shooting-arm roll above 90 degrees
  to the forearm with paired inverse rotations at matching keys. This
  preserves the wrist path without a runtime modifier on the shooter.

The previous build df3c25a failed this replay with a 72.5 degree elbow step
and five shoulder violations. Both builds use the same controller inputs.
This does not measure the uniform or skin surface, nor every 5v5 interaction.
