#!/usr/bin/env bash
# Regenerates the fabrication outputs for one hardware revision from the
# KiCad sources, into build/<rev>/. These are the files attached to the
# revision's GitHub release; none of them are committed.
#
# Usage: scripts/export-outputs.sh <rev>        e.g. scripts/export-outputs.sh rev-a
#
# Needs kicad-cli from KiCad 9 (the board is saved by KiCad 9). Without a
# local KiCad, run it in the official image from the repo root:
#   docker run --rm -u "$(id -u):$(id -g)" -v "$PWD:/w" -w /w \
#     kicad/kicad:9.0 scripts/export-outputs.sh rev-a
# The interactive BOM is added only if generate_interactive_bom (the
# InteractiveHtmlBom plugin) is on PATH.
set -euo pipefail

rev="${1:?usage: $0 <rev>}"
root="$(cd "$(dirname "$0")/.." && pwd)"
out="$root/build/$rev"
work="$out/tmp"
name="peak-$rev"
pcb="$root/peak.kicad_pcb"
sch="$root/peak.kicad_sch"

kicad-cli version
rm -rf "$out"
mkdir -p "$work/gerbers" "$work/assembly"

# Gerbers with the plot settings saved in the board, plus drill files and
# drill maps: everything a fab needs to make the bare board.
kicad-cli pcb export gerbers --board-plot-params -o "$work/gerbers" "$pcb"
kicad-cli pcb export drill --excellon-separate-th --generate-map \
  --map-format gerberx2 -o "$work/gerbers" "$pcb"
(cd "$work/gerbers" && zip -q -X "$out/$name-gerbers.zip" ./*)

# Production: the gerbers plus the BOM and the placement file for assembly.
kicad-cli sch export bom -o "$work/assembly/$name-bom.csv" "$sch"
kicad-cli pcb export pos --format csv --units mm --side both \
  -o "$work/assembly/$name-positions.csv" "$pcb"
cp "$work"/gerbers/* "$work/assembly/"
(cd "$work/assembly" && zip -q -X "$out/$name-production.zip" ./*)

kicad-cli sch export pdf -o "$out/$name-schematic.pdf" "$sch"
kicad-cli pcb export step --subst-models -f -o "$out/$name.step" "$pcb"

if command -v generate_interactive_bom >/dev/null; then
  generate_interactive_bom --no-browser --dest-dir "$work/ibom" \
    --name-format "$name-ibom" "$pcb"
  cp "$work/ibom/$name-ibom.html" "$out/"
else
  echo "generate_interactive_bom not found; skipping the interactive BOM" >&2
fi

rm -rf "$work"
ls -l "$out"
