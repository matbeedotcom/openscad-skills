#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 3 ]]; then
  cat >&2 <<'EOF'
usage: render_cutaway_matrix.sh MODEL.scad OPENSCAD_BACKEND OUTPUT_DIR [extra openscad args...]

The SCAD model must support these parameters:
  cutaway=true
  cut_axis="x"|"y"|"z"
  cut_side="positive"|"negative"
  cut_offset=<number>
EOF
  exit 2
fi

model=$1
backend=$2
out_dir=$3
shift 3
mkdir -p "$out_dir"

if [[ ! -f "$model" ]]; then
  echo "model not found: $model" >&2
  exit 1
fi
if [[ ! -x "$backend" ]]; then
  echo "backend is not executable: $backend" >&2
  exit 1
fi

for axis in x y z; do
  for side in positive negative; do
    out="$out_dir/cutaway_${axis}_${side}.png"
    "$backend" --export-format png -o "$out" \
      -D 'cutaway=true' \
      -D "cut_axis=\"$axis\"" \
      -D "cut_side=\"$side\"" \
      -D 'cut_offset=0' \
      "$@" \
      "$model"
    if [[ ! -s "$out" ]]; then
      echo "cutaway render is empty: $out" >&2
      exit 1
    fi
    printf '%s\n' "$out"
  done
done
