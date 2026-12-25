#!/bin/sh
# Elaborates the generic synchronisers with quartus_map (Quartus Prime Lite, Cyclone IV E).
# Usage: QUARTUS_MAP=/path/to/quartus_map tests/quartus/run.sh
set -eu

here=$(cd "$(dirname "$0")" && pwd)
rtl=$here/../../rtl
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

cd "$work"
cat > top.qsf <<QSF
set_global_assignment -name FAMILY "Cyclone IV E"
set_global_assignment -name DEVICE EP4CE6E22C8
set_global_assignment -name TOP_LEVEL_ENTITY top
set_global_assignment -name VERILOG_FILE $here/top.v
set_global_assignment -name VERILOG_FILE $rtl/baseip/generic/mu_dbsync.v
set_global_assignment -name VERILOG_FILE $rtl/baseip/generic/mu_dsync.v
set_global_assignment -name SEARCH_PATH $rtl
set_global_assignment -name VERILOG_MACRO SYNTHESIS=1
QSF
echo "PROJECT_REVISION = top" > top.qpf

"${QUARTUS_MAP:-quartus_map}" top
