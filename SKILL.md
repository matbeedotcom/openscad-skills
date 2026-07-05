---
name: render-openscad
description: Render OpenSCAD .scad files to STL, 3MF, OFF, AMF, CSG, DXF, SVG, PDF, or PNG using a real OpenSCAD backend, and verify SCAD mechanisms with deterministic motion/collision expectation tests. Use when Codex needs to install or locate OpenSCAD, prefer maintained nightly/snapshot builds, render SCAD files from a CLI, create cutaway/motion views, debug backend errors, verify generated CAD/image outputs, or test mechanical expectations such as travel limits, contacts, clearances, and storage envelopes.
---

# Render OpenSCAD

## Core Workflow

1. Locate a backend before editing or testing rendering code.
   - Prefer `openscad-nightly`, then `openscad`, then an explicit user-provided path.
   - If stable distro packages are old, prefer an official OpenSCAD nightly/snapshot.
   - If an AppImage cannot run because FUSE is unavailable, extract it with `--appimage-extract` and use the extracted `squashfs-root/AppRun`.
2. Verify the backend directly:
   - Run `<backend> --version`.
   - Run `<backend> --help` when adding wrapper flags; do not assume flags exist.
3. Render with OpenSCAD command-line exports:
   - Use `--export-format <format> -o <output> <input.scad>`.
   - Pass variables with repeated `-D name=value`.
   - For PNGs, use OpenSCAD camera/view options only after checking backend help.
4. Validate outputs:
   - Confirm each expected output exists and is non-empty.
   - For invalid SCAD, require a non-zero exit and preserve backend stderr in the caller-visible error.

## Include Paths

OpenSCAD nightly does not always expose an `-I` include flag. For wrapper CLIs, implement include/library directories by setting `OPENSCADPATH` for the backend process. Preserve any existing `OPENSCADPATH` by appending it after user-provided include paths.

## Backend Installation Notes

Use official OpenSCAD sources when possible:

- Linux distro package: `apt install openscad` is easy but may be stale.
- Nightly apt packages: OpenSCAD publishes OBS packages named `openscad-nightly` for supported Ubuntu/Debian releases.
- Snapshot AppImage: download from `https://files.openscad.org/snapshots/`, mark executable, and either run directly or extract if FUSE is unavailable.

Never treat installation as complete until a real fixture renders successfully.

## Helper Script

Use `scripts/find_openscad_backend.sh` to print a usable backend path and version. It checks explicit arguments, `OPENSCAD`, common PATH names, snapshot AppImages under `OPENSCAD_SNAPSHOT_DIR` or `${TMPDIR:-/tmp}/openscad-snapshot`, and the extracted AppImage path under `OPENSCAD_APPIMAGE_EXTRACT_DIR` or `${TMPDIR:-/tmp}/squashfs-root`.

```bash
scripts/find_openscad_backend.sh [/path/to/backend]
```

## Cutaway Views

When a user asks for cutaways, mechanisms, internal cavities, moving parts, or debugging views, define the cut direction explicitly. Do not use a generic cube and hope the camera reveals the useful side.

Use this convention in OpenSCAD models:

```scad
cutaway = false;          // false, true
cut_axis = "y";           // "x", "y", or "z"
cut_side = "positive";    // remove "positive" or "negative" half along cut_axis
cut_offset = 0;           // move the cut plane in mm from origin

module cutaway_remove_box(axis = cut_axis, side = cut_side, offset = cut_offset, size = 200) {
  s = size;
  if (axis == "x")
    translate(side == "positive" ? [offset, -s/2, -s/2] : [-s + offset, -s/2, -s/2]) cube([s, s, s]);
  else if (axis == "y")
    translate(side == "positive" ? [-s/2, offset, -s/2] : [-s/2, -s + offset, -s/2]) cube([s, s, s]);
  else
    translate(side == "positive" ? [-s/2, -s/2, offset] : [-s/2, -s/2, -s + offset]) cube([s, s, s]);
}

module cutaway_model() {
  difference() {
    assembled_model();
    if (cutaway) cutaway_remove_box();
  }
}
```

Cutaway rendering rules:

- Render at least two opposing sides first: `cut_axis="x", cut_side="positive"` and `cut_axis="x", cut_side="negative"`, or the equivalent for the model's meaningful axis.
- Choose the final side by visual inspection: it must expose the internal feature being discussed, such as the spring, guide rails, stops, magnet pocket, or captured plunger.
- If the model is radially symmetric, prefer cutting away the positive Y half and use a camera that looks slightly from negative Y so the exposed interior faces the viewer.
- If the model has a front, label it in comments and define cutaway views relative to that front.
- Avoid cutting exactly through thin guide ribs, small pins, or screw bosses unless that is the point of the view; use `cut_offset` to expose adjacent cavities cleanly.
- Generate a PNG contact sheet or matrix before claiming the cutaway is correct. The correct cutaway is the one that visually proves the mechanism, not merely the one that compiles.

Use `scripts/render_cutaway_matrix.sh` when the model supports `cutaway`, `cut_axis`, `cut_side`, and `cut_offset` parameters. It renders six standard directions to make wrong-side cuts obvious.

```bash
scripts/render_cutaway_matrix.sh model.scad /path/to/openscad out/
```

## Mechanical Expect Tests

Use Python expect tests for SCAD mechanisms when a user asks whether a design moves, compresses, stops, captures, clears, or collides as intended. Treat force/load cases as expectations unless a real physics engine is explicitly used. For example, `force=[0,0,-1]` means the mechanism should resolve into the constrained response described by the test, not that OpenSCAD simulates dynamics.

Require mechanical SCAD files to expose these parameters and debug parts where practical:

```scad
part = "assembly";      // named printable part, assembly, motion, sentinel, etc.
travel = 0;             // mechanism travel in mm
cutaway = false;
cut_axis = "x";
cut_side = "positive";
cut_offset = 0;
```

For mechanisms with moving and fixed bodies, require an explicit mechanism contract. Prefer a checked-in JSON or YAML expectation manifest when the project needs repeatable regression tests. The contract may also live in the Python expect suite or comments next to the SCAD parameters for small one-off checks, but it must name:

- Degrees of freedom: axis, travel/range, rotation, or other driven parameter.
- Moving groups: parts that must transform together, such as `["motor_mount", "coupler", "lead_screw"]`.
- Fixed groups: parts that must not follow the moving parameter, such as `["base", "frame", "receiver"]`.
- Allowed contacts: intentional interfaces such as a screw passing through a threaded receiver, a slide runner inside a guide, or a plunger touching a stop.
- Forbidden contacts: any fixed-vs-moving, moving-vs-moving, or swept-volume intersections that would bind, resist travel, crush a part, or make assembly impossible.

Require SCAD models to expose full, uncut sentinel/debug parts for these contracts when practical:

```scad
part = "fixed_solid";                       // all fixed printable/rigid geometry
part = "moving_solid";                      // all geometry driven by travel
part = "moving_keepout";                    // moving body plus required clearance
part = "swept_keepout";                     // union/hull of moving_keepout across valid travel
part = "allowed_contact";                   // intentional contact/engagement regions
part = "expect_forbidden_fixed_moving";     // fixed_solid intersection moving_keepout at travel
part = "expect_forbidden_fixed_sweep";      // fixed_solid intersection swept_keepout, minus allowed contact
part = "expect_coupled_motion";             // marker geometry proving coupled bodies share travel
```

Use coupled-motion expectations to catch LLM-generated functional mistakes where one body moves but a dependent body is accidentally fixed. For example, if a lead screw advances/retracts with a servo sled, the motor mount, coupler, and lead screw should all belong to the same moving group. A fixed mount around that screw path should fail `expect_forbidden_fixed_sweep`; a mount that does not share the screw travel should fail `expect_coupled_motion`.

### Expectation Manifests

Use a project-local expectation manifest when mechanism behavior should survive LLM regeneration or CAD refactors. Prefer JSON for zero-dependency Python runners; YAML is acceptable when the repo already has a YAML parser or the runner clearly documents the dependency. Keep the manifest close to the SCAD model, such as `cad/<model>.expect.json`, `cad/<model>.expect.yaml`, or `tests/cad/<model>.expect.json`.

A manifest runner should:

- Load the manifest and validate required fields before calling OpenSCAD.
- Generate wrapper `.scad` files for each expectation instead of editing the source model.
- Pass sampled parameters with `-D` or inline wrapper constants.
- Export sentinels as STL/CSG and classify expected-empty vs expected-nonempty geometry.
- Render optional PNG motion frames from the same samples.
- Write `report.json` and `report.md` with backend version, sample values, commands, sentinel paths, and pass/fail results.
- Return non-zero if any required expectation fails.

Minimal JSON manifest:

```json
{
  "schema": "openscad-expect/v1",
  "source": "cad/sts3215_altaz_tilt_drive.scad",
  "parameters": {
    "travel": { "samples": [0, 8.5, 16, 25.5, 34], "unit": "mm" }
  },
  "bodies": {
    "fixed_base": "base_part()",
    "fixed_receiver": "fixed_thread_receiver_ghost()",
    "motor_mount": "sled_part(travel)",
    "coupler": "coupler_part(travel)",
    "lead_screw": "lead_screw_ghost(travel, 1)"
  },
  "moving_groups": [
    {
      "name": "motor_screw_sled",
      "parameter": "travel",
      "axis": [1, 0, 0],
      "members": ["motor_mount", "coupler", "lead_screw"],
      "expect_same_delta": true
    }
  ],
  "allowed_contacts": [
    {
      "name": "screw_through_receiver",
      "a": "lead_screw",
      "b": "fixed_receiver",
      "expect": "nonempty"
    }
  ],
  "expectations": [
    {
      "name": "base_vs_lead_screw",
      "type": "intersection",
      "a": "fixed_base",
      "b": "lead_screw",
      "expect": "empty",
      "note": "Fixed base must not occupy the moving lead-screw path."
    },
    {
      "name": "moving_mount_vs_fixed_receiver",
      "type": "intersection",
      "a": "fixed_receiver",
      "b": ["motor_mount", "coupler"],
      "expect": "empty",
      "note": "Moving mount and coupler must clear the fixed threaded receiver."
    }
  ],
  "renders": [
    {
      "name": "motion",
      "part": "motion",
      "format": "png",
      "samples": [{ "travel": 0 }, { "travel": 34 }]
    }
  ]
}
```

Equivalent YAML shape:

```yaml
schema: openscad-expect/v1
source: cad/sts3215_altaz_tilt_drive.scad
parameters:
  travel:
    samples: [0, 8.5, 16, 25.5, 34]
    unit: mm
bodies:
  fixed_base: base_part()
  fixed_receiver: fixed_thread_receiver_ghost()
  motor_mount: sled_part(travel)
  coupler: coupler_part(travel)
  lead_screw: lead_screw_ghost(travel, 1)
moving_groups:
  - name: motor_screw_sled
    parameter: travel
    axis: [1, 0, 0]
    members: [motor_mount, coupler, lead_screw]
    expect_same_delta: true
allowed_contacts:
  - name: screw_through_receiver
    a: lead_screw
    b: fixed_receiver
    expect: nonempty
expectations:
  - name: base_vs_lead_screw
    type: intersection
    a: fixed_base
    b: lead_screw
    expect: empty
    note: Fixed base must not occupy the moving lead-screw path.
  - name: moving_mount_vs_fixed_receiver
    type: intersection
    a: fixed_receiver
    b: [motor_mount, coupler]
    expect: empty
    note: Moving mount and coupler must clear the fixed threaded receiver.
renders:
  - name: motion
    part: motion
    format: png
    samples:
      - { travel: 0 }
      - { travel: 34 }
```

For each `type: intersection` expectation, the runner should generate wrapper geometry like:

```scad
use <cad/sts3215_altaz_tilt_drive.scad>
travel = 16;
intersection() {
  base_part();
  lead_screw_ghost(travel, 1);
}
```

For coupled-motion expectations, prefer one of these approaches:

- Export small marker bodies for each member and compare their measured deltas across samples.
- Echo model functions such as `servo_x(travel)`, `sled_x(travel)`, and `screw_center_x(travel)` and assert constant relative offsets.
- Export full moving-group keepouts at each sample and compare bounding-box deltas if the model lacks helper functions.

Example Python API for a manifest-backed runner:

```python
import os

suite = OpenscadExpectSuite.from_manifest("cad/sts3215_altaz_tilt_drive.expect.json")
result = suite.run(
  openscad=os.environ.get("OPENSCAD", "openscad"),
  out_dir="renders/expect/sts3215_altaz_tilt_drive",
)
assert result.ok
```

For deterministic load-case renders, add a `simulation` block to the same manifest instead of hard-coding physics parameters in the runner:

```json
{
  "schema": "openscad-expect/v1",
  "source": "cad/spring_latch.scad",
  "parameters": {
    "travel": { "samples": [0, 1, 2, 3, 4, 5, 6], "unit": "mm" }
  },
  "simulation": {
    "type": "linear_spring_damper",
    "parameter": "travel",
    "axis": [0, 0, -1],
    "duration_s": 0.5,
    "fps": 12,
    "force_n": 8,
    "stroke_mm": 6,
    "spring_constant_n_per_mm": 12,
    "damping_n_s_per_mm": 0.8,
    "clamp_to_stroke": true
  },
  "expectations": [
    {
      "name": "pre_stop_clearance",
      "type": "sentinel_part",
      "part": "expect_forbidden_collision",
      "expect": "empty",
      "samples": "simulation"
    },
    {
      "name": "full_travel_stop_contact",
      "type": "sentinel_part",
      "part": "expect_stop_contact",
      "expect": "nonempty",
      "at": { "travel": 6 }
    }
  ]
}
```

Recommended debug parts:

- `part="motion"`: rest/compressed comparison.
- `part="motion_cutaway"`: one travel state with the selected cutaway.
- `part="clearance_debug"`: exaggerated/colored guide, shaft, spring, storage, and capture clearances.
- `part="expect_forbidden_collision"`: must be empty during valid travel.
- `part="expect_forbidden_fixed_sweep"`: must be empty for the full moving keepout swept through valid travel, except allowed contacts.
- `part="expect_coupled_motion"`: must classify dependent bodies as sharing the same transform across sampled travel.
- `part="expect_stop_contact"`: must be non-empty at full travel.
- `part="expect_overtravel_block"`: must be non-empty beyond valid travel.

For an expect suite, prefer a Python API that exports SCAD parts/sentinels through OpenSCAD, classifies empty vs non-empty sentinel geometry, renders frame sweeps, validates coupled transforms, and writes JSON/Markdown reports. Read failures as mechanical facts: missing expected contact, unexpected collision, fixed geometry inside a moving swept volume, dependent bodies not moving together, XY drift, overtravel not blocked, spring compression invalid, or storage envelope exceeded.

Do not claim a mechanism works from one assembly render. Require a motion sweep, a useful cutaway view, and collision/contact sentinels.

## Deterministic Physics Renders

The physics capability in this skill is a deterministic geometry verifier, not a general physics engine. OpenSCAD only renders parameterized geometry; the simulation harness is responsible for converting a declared load case into a sequence of `travel` values, exporting those states, and checking sentinel geometry at each sampled state. If the repo does not already provide such a harness, create a small project-local Python expect runner rather than implying the skill ships a complete simulator.

What this can verify:

- One-axis constrained motion such as plungers, slides, spring buttons, detents, telescoping parts, and travel-limited carriages.
- Whether an input force is strong enough to reach a required travel under a declared linear spring and damping model.
- Whether travel clamps at the intended hard stop and does not numerically pass through it.
- Whether forbidden collision sentinels stay empty before the stop.
- Whether stop/contact/overtravel sentinels become non-empty at the expected travel.
- Whether a moving part remains inside a declared storage or clearance envelope through the sampled stroke.
- Whether a visible cutaway animation matches the full-model sentinel results.

What this cannot prove:

- Full rigid-body dynamics, rotation under torque, inertia coupling between multiple bodies, friction, backlash, wear, fatigue, deformation, buckling, thermal behavior, vibration, impact bounce, or real material failure.
- Manufacturability, print tolerance, layer adhesion, or support risk by itself. Use the `assess-printability` skill for printability diagnostics.
- True contact from zero-thickness tangent faces. Contact sentinels should use explicit positive-volume overlap, tolerances, or marker geometry so STL/CSG export can classify them reliably.
- Safety-critical load ratings. Treat results as design evidence for a declared model, not as certified engineering analysis.

Good use cases:

- "Will this spring latch compress far enough under this expected load?"
- "Does the slider hit the stop before it collides with the housing?"
- "Is the captured plunger still retained at full travel and slight overtravel?"
- "Can we render a motion sweep that visually matches the collision/contact checks?"
- "Did my refactor change the mechanism envelope, stops, or sentinel outcomes?"

Poor use cases:

- "Will this survive a drop test?"
- "What force will break this part?"
- "Does this gear train behave dynamically?"
- "Will this printed spring last 10,000 cycles?"
- "Can OpenSCAD discover collisions without explicit sentinel parts?"

For renderable mechanism tests, add a deterministic physics time-step render to each expect case. This is still a constrained verifier: it integrates the declared input force, moving axis, spring constant, damping, and stroke into a sequence of `travel` values, renders every step through OpenSCAD, clamps hard-stop travel, and reuses sentinel geometry to check pre-stop clearance and final contact.

Use an intentionally simple model unless the repo already has a better one:

- State: `travel_mm` and `velocity_mm_s`.
- Inputs: `force_n`, `axis`, `stroke_mm`, `spring_constant_n_per_mm`, `rest_travel_mm`, optional `preload_n`, and `damping_n_s_per_mm`.
- Step: semi-implicit Euler is sufficient for deterministic expectation tests when the time step is fixed and reported.
- Clamp: bound travel to `[0, stroke_mm]`; when travel hits a hard stop, zero velocity into the blocked direction.
- Sample: run sentinel exports on full geometry at every frame or at least at rest, pre-stop, stop, and overtravel attempts.
- Units: keep SCAD dimensions in mm, force in newtons, spring constants in N/mm, and damping in N*s/mm; write these units into the report.

Recommended Python shape:

```python
case.render_physics(
  duration_s=0.5,
  fps=12,
  force_n=8,
  axis=[0, 0, -1],
  stroke_mm=6,
  spring_constant_n_per_mm=12,
  damping_n_s_per_mm=0.8,
  part="motion_cutaway",
)
```

Keep cutaway rendering separate from physical verification. Render frames may use `part="motion_cutaway"` and `cutaway=true` so the internal mechanism is visible, but sentinel/contact/collision exports must use the full uncut model. Add or expect a check such as `physics_constraints_use_full_model` before trusting a cutaway animation.

Expected physics outputs:

- `renders/expect/<case>/physics/frames/*.png`: time-step renders.
- `renders/expect/<case>/physics/sentinels/*.stl`: sentinel checks sampled from simulated travel.
- `renders/expect/<case>/physics/timeline.json`: time, travel, velocity, and frame paths.
- `renders/expect/<case>/physics/report.md`: declared model, units, sampled states, sentinel results, and pass/fail summary.

The timeline should include enough data to reproduce the run: `time_s`, `dt_s`, `travel_mm`, `velocity_mm_s`, `force_n`, `axis`, clamp state, rendered part, frame path, and sentinel paths/results for that sample.

Read physics-render failures as evidence about the deterministic load case: force too weak to reach expected compression, travel not clamped to stroke, collision before stop, missing stop contact at max travel, or missing render/timeline artifacts.

Report shortfalls plainly. A good final answer says "the deterministic spring/load expectation passes for this declared one-axis case" rather than "the mechanism is physically validated."

## Rust Wrapper Pattern

For Rust CLIs wrapping OpenSCAD:

- Keep process construction in testable library code.
- Unit-test argument validation and output path planning without OpenSCAD.
- Integration-test command construction with a fake backend.
- Keep real OpenSCAD tests available behind an environment variable such as `OPENSCAD=/path/to/backend`.
- For multiple inputs or formats, run one OpenSCAD process per output for simple error reporting.

## Acceptance Checks

A completed OpenSCAD rendering task should report:

- Backend path and version used.
- Exact command shape or CLI invocation used.
- Expectation manifest path and schema version, when JSON/YAML expectations were used.
- Output files and byte sizes.
- Test commands run, including real-backend tests when available.
- For mechanism physics work, the declared load model, timeline/report paths, sentinel pass/fail results, and any simulation shortfalls.
