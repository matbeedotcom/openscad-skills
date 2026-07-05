# render-openscad

A practical skill for rendering OpenSCAD models with a real backend and validating mechanism behavior with deterministic expectation checks.

This skill helps you:
- Find a working OpenSCAD backend (nightly preferred).
- Render `.scad` files to common output formats.
- Generate cutaway/motion views for mechanism debugging.
- Verify expected movement, contact, and collision constraints.

## Repository Layout

- `SKILL.md`: Complete guidance, conventions, and acceptance criteria.
- `scripts/find_openscad_backend.sh`: Finds a usable OpenSCAD backend and prints its version.
- `scripts/render_cutaway_matrix.sh`: Renders standard cutaway directions to compare internal visibility.
- `agents/openai.yaml`: Agent configuration for this skill environment.

## Quick Start

### 1) Find an OpenSCAD backend

```bash
./scripts/find_openscad_backend.sh
# or provide a specific binary/AppRun path
./scripts/find_openscad_backend.sh /path/to/openscad
```

Backend preference order:
1. `openscad-nightly`
2. `openscad`
3. Explicit path you pass in

### 2) Render a model

```bash
OPENSCAD_BIN="$(./scripts/find_openscad_backend.sh | head -n1 | awk '{print $1}')"
"$OPENSCAD_BIN" --export-format stl -o out/model.stl cad/model.scad
"$OPENSCAD_BIN" --export-format png -o out/model.png cad/model.scad
```

Recommended CLI pattern:
- Use `--export-format <format> -o <output> <input.scad>`.
- Pass variables with repeated `-D name=value`.
- Check `--help` for backend-specific camera/view options before PNG tuning.

## Cutaway Rendering

When a model supports these parameters:
- `cutaway`
- `cut_axis`
- `cut_side`
- `cut_offset`

Generate a comparison matrix first:

```bash
./scripts/render_cutaway_matrix.sh cad/model.scad /path/to/openscad out/cutaways
```

This makes wrong-side cuts obvious and helps pick the most informative internal view.

## Mechanical Expectation Testing

For mechanism validation, use deterministic expectations rather than claiming physical simulation.

Typical checks include:
- Travel reaches intended range.
- Forbidden intersections remain empty.
- Required contacts appear at expected states.
- Moving groups remain coupled across sampled travel.

Prefer a checked-in manifest (`.expect.json` or `.expect.yaml`) near the model for repeatable regression checks.

## Backend Installation Notes

- Distro package: `apt install openscad` (easy, sometimes stale)
- Nightly package: prefer official `openscad-nightly` where available
- Snapshot AppImage: use official snapshots from OpenSCAD; if FUSE is unavailable, extract and run `squashfs-root/AppRun`

## Output Validation Checklist

After each render/test run:
- Confirm expected output files exist.
- Confirm outputs are non-empty.
- For intentionally invalid SCAD, confirm non-zero exit and surfaced stderr.

## Source of Truth

Read `SKILL.md` for full workflow details, edge cases, and acceptance checks.
