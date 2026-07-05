#!/usr/bin/env bash
set -euo pipefail

candidates=()
snapshot_dir=${OPENSCAD_SNAPSHOT_DIR:-${TMPDIR:-/tmp}/openscad-snapshot}
extract_dir=${OPENSCAD_APPIMAGE_EXTRACT_DIR:-${TMPDIR:-/tmp}/squashfs-root}

if [[ $# -gt 0 && -n "${1:-}" ]]; then
  candidates+=("$1")
fi
if [[ -n "${OPENSCAD:-}" ]]; then
  candidates+=("$OPENSCAD")
fi

for name in openscad-nightly openscad; do
  if command -v "$name" >/dev/null 2>&1; then
    candidates+=("$(command -v "$name")")
  fi
done

for candidate in "$snapshot_dir"/OpenSCAD-*.AppImage; do
  if [[ -x "$candidate" ]]; then
    candidates+=("$candidate")
  fi
done

candidates+=("$extract_dir/AppRun")

for candidate in "${candidates[@]}"; do
  if [[ -x "$candidate" ]]; then
    if version=$("$candidate" --version 2>&1); then
      printf '%s
%s
' "$candidate" "$version"
      exit 0
    fi
  fi
done

cat >&2 <<'EOF'
No usable OpenSCAD backend found.
Install openscad-nightly, install openscad, set OPENSCAD=/path/to/backend, place a snapshot AppImage under OPENSCAD_SNAPSHOT_DIR or ${TMPDIR:-/tmp}/openscad-snapshot, or extract an OpenSCAD AppImage to OPENSCAD_APPIMAGE_EXTRACT_DIR or ${TMPDIR:-/tmp}/squashfs-root.
EOF
exit 1
