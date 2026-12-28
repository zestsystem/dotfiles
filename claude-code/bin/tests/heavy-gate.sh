#!/usr/bin/env bash
# Tests for heavy-gate: admission, the lease's exclusivity and lifetime, nesting, exit and signal semantics, and the gauge.
set -uo pipefail
HG="$(cd "$(dirname "$0")/.." && pwd)/heavy-gate"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
export HEAVY_GATE_STATE_DIR="$TMP/state"
open_conf() { printf 'min_mem_free_pct=0\nmax_load_per_core=100000\nmin_disk_free_pct=0\nslots=1\n' > "$TMP/conf"; }
export HEAVY_GATE_CONF="$TMP/conf"; open_conf
export ON_MAC_TRIED=1 # the real on-mac stays out of these tests; the last ones use a stand-in
fail=0
ok() { echo "ok   $1"; }
bad() { echo "FAIL $1"; fail=1; }

out="$("$HG" run --label t1 -- true 2>&1)"; rc=$?
[[ $rc -eq 0 && "$out" == *"HEAVY_GATE=admitted slot=0 label=t1"* ]] && ok "admits and runs" || bad "admits and runs (rc=$rc: $out)"

"$HG" run -- bash -c 'exit 7' 2>/dev/null; rc=$?
[[ $rc -eq 7 ]] && ok "exit status passes through" || bad "exit status passes through (rc=$rc)"

"$HG" run --label holder -- sleep 3 2>/dev/null & holder=$!
sleep 0.7
out="$("$HG" run -- true 2>&1)"; rc=$?
[[ $rc -eq 75 && "$out" == *"HEAVY_GATE=gated reason=lease_busy"* && "$out" == *"holder"* ]] && ok "second run is gated while the lease is held" || bad "second run gated (rc=$rc: $out)"
"$HG" check 2>/dev/null; rc=$?
[[ $rc -eq 75 ]] && ok "check reports busy" || bad "check reports busy (rc=$rc)"
wait $holder
out="$("$HG" run -- true 2>&1)"; rc=$?
[[ $rc -eq 0 ]] && ok "lease frees when the holder exits" || bad "lease frees on exit (rc=$rc: $out)"

out="$("$HG" run --label outer -- "$HG" run --label inner -- true 2>&1)"; rc=$?
[[ $rc -eq 0 && "$out" == *"HEAVY_GATE=inherited slot=0"* ]] && ok "a nested run inherits the lease" || bad "nested run inherits (rc=$rc: $out)"

HEAVY_GATE_HELD="0:$(printf '%032x' 7)" "$HG" run -- true 2>"$TMP/forged"; rc=$?
grep -q "HEAVY_GATE=admitted" "$TMP/forged" && [[ $rc -eq 0 ]] && ok "a forged inherited token is ignored" || bad "forged token ignored (rc=$rc: $(cat "$TMP/forged"))"

"$HG" run -- sleep 30 2>/dev/null & victim=$!
sleep 0.7; kill -TERM $victim; wait $victim; rc=$?
[[ $rc -eq 143 ]] && ok "signals reach the command (143)" || bad "signal semantics (rc=$rc)"
out="$("$HG" run -- true 2>&1)"; rc=$?
[[ $rc -eq 0 ]] && ok "lease frees when the holder is killed" || bad "lease frees on kill (rc=$rc: $out)"

"$HG" run -- bash -c 'sleep 2 & exit 0' 2>/dev/null; rc=$?
out="$("$HG" run -- true 2>&1)"; rc2=$?
[[ $rc -eq 0 && $rc2 -eq 75 ]] && ok "a child that keeps running keeps the lease" || bad "child keeps lease (rc=$rc rc2=$rc2: $out)"
sleep 2.5
"$HG" run -- true 2>/dev/null && ok "and frees it when that child exits" || bad "lease frees after child exits"

printf 'min_mem_free_pct=0\nmax_load_per_core=100000\nmin_disk_free_pct=100\nslots=1\n' > "$TMP/conf"
out="$("$HG" run -- touch "$TMP/should-not-exist" 2>&1)"; rc=$?
[[ $rc -eq 75 && "$out" == *"reason=disk_"* && ! -e "$TMP/should-not-exist" ]] && ok "the gauge gates before the command starts" || bad "gauge gates (rc=$rc: $out)"

printf 'min_mem_free_pct=30\nmax_load_per_core=100000\nmin_disk_free_pct=0\nslots=1\n' > "$TMP/conf"
printf 'MemTotal:       1000 kB\nMemFree:         50 kB\nMemAvailable:    100 kB\n' > "$TMP/meminfo"
out="$(HEAVY_GATE_MEMINFO="$TMP/meminfo" "$HG" run -- true 2>&1)"; rc=$?
[[ $rc -eq 75 && "$out" == *"reason=memory_10pct_free_below_30"* ]] && ok "linux meminfo below threshold gates" || bad "meminfo gates (rc=$rc: $out)"
printf 'MemTotal:       1000 kB\nMemFree:         50 kB\nMemAvailable:    600 kB\n' > "$TMP/meminfo"
out="$(HEAVY_GATE_MEMINFO="$TMP/meminfo" "$HG" run -- true 2>&1)"; rc=$?
[[ $rc -eq 0 && "$out" != *"unavailable=memory"* ]] && ok "linux meminfo above threshold admits with memory measured" || bad "meminfo admits (rc=$rc: $out)"

printf 'max_load_per_core=abc\n' > "$TMP/conf"
"$HG" check >/dev/null 2>&1; rc=$?
[[ $rc -ne 0 && $rc -ne 75 ]] && ok "an invalid threshold is an error, not an admission" || bad "invalid threshold (rc=$rc)"
open_conf

printf 'min_mem_free_pct=0\nmax_load_per_core=100000\nmin_disk_free_pct=0\nslots=2\n' > "$TMP/conf"
"$HG" run -- sleep 2 2>/dev/null & a=$!; sleep 0.5
"$HG" run -- true 2>/dev/null; rc=$?
[[ $rc -eq 0 ]] && ok "two slots admit a second run" || bad "two slots (rc=$rc)"
wait $a

# Runs that start together: 40% free, floor 30, 6 held back per young run, so one more fits beside the first and a third doesn't.
printf 'min_mem_free_pct=30\nmax_load_per_core=100000\nmin_disk_free_pct=0\nslots=4\nstart_reserve_pct=6\nstart_reserve_secs=3\n' > "$TMP/conf"
printf 'MemTotal:       1000 kB\nMemFree:         50 kB\nMemAvailable:    400 kB\n' > "$TMP/meminfo"
export HEAVY_GATE_MEMINFO="$TMP/meminfo"
for i in 1 2 3 4; do "$HG" run --label "burst$i" -- sleep 6 2>"$TMP/burst$i" & done
sleep 1.5
admitted=$(cat "$TMP"/burst? | grep -c "HEAVY_GATE=admitted"); held=$(cat "$TMP"/burst? | grep -c "reserved_for_starting_runs")
[[ $admitted -eq 2 && $held -eq 2 ]] && ok "a burst admits only what fits once each start is counted" || bad "burst (admitted=$admitted held=$held)"
"$HG" check 2>"$TMP/check"; rc=$?
[[ $rc -eq 75 ]] && grep -q "reserved_for_starting_runs" "$TMP/check" && ok "check counts starting runs too" || bad "check counts starting runs (rc=$rc)"
sleep 2.5
"$HG" run -- true 2>/dev/null; rc=$?
[[ $rc -eq 0 ]] && ok "the reservation ends while those runs still hold their leases" || bad "reservation ends (rc=$rc)"
wait
unset HEAVY_GATE_MEMINFO; open_conf

if [[ -w /proc/self/oom_score_adj ]]; then
    adj="$("$HG" run -- bash -c 'cat /proc/self/oom_score_adj' 2>/dev/null)"; mine="$(cat /proc/self/oom_score_adj)"
    [[ $adj -eq 800 && $mine -lt 800 ]] && ok "the command is stopped before its caller when memory runs out" || bad "oom_score_adj (command=$adj caller=$mine)"
fi

mkdir -p "$TMP/bin"
printf '#!/usr/bin/env bash\necho "$*" > "%s/offered"; exit "${THERE:-0}"\n' "$TMP" > "$TMP/bin/on-mac"; chmod +x "$TMP/bin/on-mac"
offer() { rm -f "$TMP/offered"; env -u ON_MAC_TRIED PATH="$TMP/bin:$PATH" "$@" 2>/dev/null; }
printf 'min_mem_free_pct=0\nmax_load_per_core=100000\nmin_disk_free_pct=100\nslots=1\n' > "$TMP/conf"
offer "$HG" run --label "a b" -- echo "c d"; rc=$?
[[ $rc -eq 0 && "$(cat "$TMP/offered")" == "--spill --label a b -- echo c d" ]] && ok "a gated run that passes on the other machine passes" || bad "gated run offered (rc=$rc)"
for there in 1 2 127; do THERE=$there offer "$HG" run -- true; rc=$?; [[ $rc -eq 75 ]] && ok "exit $there from on-mac stays gated" || bad "exit $there from on-mac (rc=$rc)"; done
printf '#!/no/such/node\n' > "$TMP/bin/broken"; mkdir -p "$TMP/bin2"; cp "$TMP/bin/broken" "$TMP/bin2/on-mac"; chmod +x "$TMP/bin2/on-mac"
env -u ON_MAC_TRIED PATH="$TMP/bin2:$PATH" "$HG" run -- true 2>/dev/null; rc=$?
[[ $rc -eq 75 ]] && ok "an on-mac that can't start stays gated" || bad "broken on-mac (rc=$rc)"
mkdir -p "$TMP/bin3"; printf '#!/usr/bin/env bash\ntrap "echo yes > %s/told; exit 130" TERM\nsleep 20 & wait\n' "$TMP" > "$TMP/bin3/on-mac"; chmod +x "$TMP/bin3/on-mac"
env -u ON_MAC_TRIED PATH="$TMP/bin3:$PATH" "$HG" run -- true 2>/dev/null & p=$!; sleep 1; kill -TERM $p; wait $p; rc=$?
[[ $rc -eq 143 && -e "$TMP/told" ]] && ok "a stop reaches the other machine" || bad "stop reaches on-mac (rc=$rc)"
offer "$HG" check; rc=$?
[[ $rc -eq 75 && ! -e "$TMP/offered" ]] && ok "check never offers" || bad "check never offers (rc=$rc)"
rm -f "$TMP/offered"; PATH="$TMP/bin:$PATH" "$HG" run -- true 2>/dev/null; rc=$?
[[ $rc -eq 75 && ! -e "$TMP/offered" ]] && ok "on-mac's own fallback isn't offered again" || bad "no second offer (rc=$rc)"
open_conf
offer "$HG" run -- true; rc=$?
[[ $rc -eq 0 && ! -e "$TMP/offered" ]] && ok "a run with room stays here" || bad "a run with room stays here (rc=$rc)"

exit $fail
