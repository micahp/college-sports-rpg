# Athlete motion handoff — 2026-12-23

- Branch: `feat/athlete-motion` (do not merge to `dev`).
- Tested motion candidate: `f04b0c3c6a3c03969221a5b98361b20d5c5cc925`.
- Both physique selections and both courts retained. No geometry, assets, rules,
  campus movement or normal game camera changed.
- Both physique short motion gates pass 25/25, and shot fidelity passes with
  the existing eight-frame bounded head/neck handoff. The Yard gameplay trace
  reaches 5 m/s and measures 17.93 degrees max adjacent spine curvature in
  both builds. The three-possession gym replay has 10 live actors and
  identical 1,592 action frames, phase transitions, positions, score 67–64.
- See `docs/animation/OWNERSHIP.md` for baseline/candidate metrics, the
  rejected rate, contact-height, and alternative-source experiments,
  detailed ownership, and reproduction commands.
- Still open: the short 5 m/s contact proxy measures 0.40 m/s slip (down from
  0.58); ten-second test is 0.13 (down from 0.17), but the long test flags
  a borderline hand pop on the 180-degree reversal. Lateral single-support
  coverage is insufficient. Need true outsole/contact phase analysis;
  do not increase shoe-only compensation until the cuff/ankle relationship
  is verified, and do not add another modifier to paper over the issue.
- The gym simulates opponent possessions per PHASE_2, so true user defense
  is available in The Yard, not in gym 5v5. Videos: wide gym comparison,
  HUD-free close excerpt, outdoor defense and prior-commit movement.
  The user should review visual acceptance before integration.
- Godot 4.8 Linux desktop software-rendering run, 60 fixed FPS. Mobile/web
  and manual gamepad acceptance remain untested.

---

## Archived prior handoff (historical; superseded by above)

# Phase 2 court handoff

- Repo/worktree: C:\Users\micah\OneDrive\Desktop\Workspace\college-sports-rpg\gp-animctl, branch feat/court-mocap-retarget.
- Latest commit: f18a1fa "Fix movement lab model toggle and floor probe". Prior relevant commits: c755a07 defender hand/lab work, 9dbb2c4 shoe correction.
- Live URL: https://genuine-slip-calls-albuquerque.trycloudflare.com/index.html?movementlab
- Current deployment was exported from this worktree and copied to both build/web folders. Last check confirmed public index.html and index.pck match export SHA-256.
- CMU Subject 102 clips 22-29 were downloaded and built as assets/court/defense_102_XX.glb. build.py has --defense-takes mode and a "full" cut option. Swipe Lab has a link to Movement Lab. Movement Lab selects all clips and has a campus student checkbox, stock Quaternius option, camera orbit/zoom, speed control, plus a FootFloor body-mode probe.
- User reports campus model's feet below floor and toggle appears ineffective. Earlier in this turn local code was corrected to instantiate actual Quaternius model on toggle and add FootFloor body-mode modifier, then commit and deploy. However no rendered after-deploy visual comparison was completed, so verify toggle visibly changes silhouette and floor contact at slide start/mid/end.
- Main unresolved issue: student FBX mesh has white/gray shorts/thigh wedges during defensive slide. No vertex-weight repair made. Need diagnose mesh deformation against skeleton pose, identify vertices/weights and likely bone fit. Source is assets/court/students/Male_Casual.fbx, mounted/scaled under HumanArmature. Skeleton modifiers include Crouch, FootFloor, StudentFeet, TorsoPosture, ReachLean, arm IK, ArmClearance, HandAim, ElbowHinge. Compare same CMU 102_24/25/27/28 animations on campus vs Quaternius model, disabling modifiers one by one. Determine if geometry itself clips or weights.
- Other local changes in tree are unrelated/pre-existing and must not be committed accidentally: court_audio.gd, court_actor.gd, court_game.gd, swipe_lab.gd, title.gd, pause_menu.tscn, tests/swipe_clip.gd, tools/court_assets/build.py, generated GLB/import artifacts, and numerous Godot .import metadata updates. User specifically asked not to lose ongoing work; review before staging.
- Recent test: Godot headless Movement Lab loads with no script parse errors but reports resource leaks on exit. A previous headless audit passed wrist-jump checks, but no skinning/floor visual QA after model toggle patch.
