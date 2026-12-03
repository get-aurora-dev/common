#!/usr/bin/env bash
# Focused stubbed tests for ublue-bootc-incompatible and ublue-kargs.
# No root and no host mutation: every external tool is stubbed on a temporary PATH.
set -uo pipefail

REPO=$(cd "$(dirname "$0")/.." && pwd)
BIN="$REPO/system_files/shared/usr/bin"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
STUBS="$TMP/bin" NO_BOOTC="$TMP/no-bootc" NO_RPM="$TMP/no-rpm"
mkdir -p "$STUBS" "$NO_BOOTC" "$NO_RPM"

for tool in bash jq sed grep cat; do
    ln -s "$(command -v "$tool")" "$STUBS/$tool"
done

cat >"$STUBS/sudo" <<'EOF'
#!/usr/bin/env bash
exec "$@"
EOF
cat >"$STUBS/bootc" <<'EOF'
#!/usr/bin/env bash
case "${1:-}" in
    status)
        [[ -n ${FAKE_BOOTC_PREFIX:-} ]] && printf '%s\n' "$FAKE_BOOTC_PREFIX"
        cat "$FAKE_BOOTC_STATUS"
        ;;
    loader-entries)
        if [[ ${2:-} == set-options-for-source && ${3:-} == --help ]]; then
            [[ ${FAKE_BOOTC_KARGS:-0} == 1 ]]
        else
            printf 'bootc %s\n' "$*" >>"$FAKE_CALLS"
        fi
        ;;
esac
EOF
cat >"$STUBS/rpm-ostree" <<'EOF'
#!/usr/bin/env bash
[[ ${1:-} == kargs ]] && printf 'rpm-ostree %s\n' "$*" >>"$FAKE_CALLS"
EOF
cat >"$STUBS/systemd-detect-virt" <<'EOF'
#!/usr/bin/env bash
[[ ${FAKE_CONTAINER:-0} == 1 ]]
EOF
chmod +x "$STUBS/sudo" "$STUBS/bootc" "$STUBS/rpm-ostree" "$STUBS/systemd-detect-virt"

for stub in sudo rpm-ostree systemd-detect-virt bash jq sed grep cat; do
    ln -s "$STUBS/$stub" "$NO_BOOTC/$stub"
done
for stub in sudo bootc systemd-detect-virt bash jq sed grep cat; do
    ln -s "$STUBS/$stub" "$NO_RPM/$stub"
done

PASS=0 FAIL=0
ok() { printf 'ok %s\n' "$1"; PASS=$((PASS + 1)); }
bad() { printf 'FAIL %s: %s\n' "$1" "$2"; FAIL=$((FAIL + 1)); }
eq() { if [[ $2 == "$3" ]]; then ok "$1"; else bad "$1" "expected '$2', got '$3'"; fi; }
contains() { if grep -qF -- "$2" "$3"; then ok "$1"; else bad "$1" "missing '$2'"; fi; }

status="$TMP/status.json" cmdline="$TMP/cmdline" calls="$TMP/calls" err="$TMP/err"
printf 'root=test quiet\n' >"$cmdline"
: >"$calls"

incompat() {
    PATH="$1" FAKE_BOOTC_STATUS="$status" UBLUE_BOOTC_CMDLINE_FILE="$cmdline" \
        bash "$BIN/ublue-bootc-incompatible"
}
kargs() {
    local dir="$1"; shift
    PATH="$dir" UBLUE_CMDLINE_FILE="$cmdline" FAKE_CALLS="$calls" \
        bash "$BIN/ublue-kargs" "$@"
}

printf '%s\n' '{"status":{"booted":{"incompatible":false},"staged":null}}' >"$status"
out=$(incompat "$STUBS" 2>"$err"); eq "compatible is false" "false" "$out"

printf '%s\n' '{"status":{"booted":{"incompatible":false},"staged":{"incompatible":true}}}' >"$status"
out=$(incompat "$STUBS" 2>"$err"); eq "staged incompatible is true" "true" "$out"

printf '%s\n' '{"status":{"booted":{"incompatible":true},"staged":null}}' >"$status"
out=$(incompat "$STUBS" 2>"$err"); eq "booted incompatible is true" "true" "$out"

printf '%s\n' '{"status":{"booted":{"incompatible":false}}}' >"$status"
out=$(FAKE_BOOTC_PREFIX='mount: /sysroot: warning' incompat "$STUBS" 2>"$err")
eq "mount hint stripped" "false" "$out"

for bad_status in '{"status":null}' 'not json'; do
    printf '%s\n' "$bad_status" >"$status"
    out=$(incompat "$STUBS" 2>"$err"); rc=$?
    eq "bad status has no stdout: $bad_status" "" "$out"
    if (( rc == 1 )) && grep -q WARNING "$err"; then ok "bad status exits 1 with warning: $bad_status"; else bad "bad status exits 1 with warning: $bad_status" "rc=$rc"; fi
done

out=$(kargs "$STUBS" get); eq "kargs get reads cmdline" "root=test quiet" "$out"

: >"$calls"
FAKE_BOOTC_KARGS=1 kargs "$STUBS" set aurora-framework module_blacklist=hid_sensor_hub >/dev/null
contains "set uses bootc" "bootc loader-entries set-options-for-source --source aurora-framework --options module_blacklist=hid_sensor_hub" "$calls"

: >"$calls"
kargs "$NO_BOOTC" set aurora-eac foo=1 bar=2 >/dev/null
contains "set falls back to rpm-ostree" "rpm-ostree kargs --append-if-missing=foo=1 --append-if-missing=bar=2" "$calls"

: >"$calls"
kargs "$STUBS" remove nomodeset >/dev/null
contains "remove uses rpm-ostree" "rpm-ostree kargs --delete-if-present=nomodeset" "$calls"

kargs "$NO_RPM" remove nomodeset >/dev/null 2>"$err"; rc=$?
if (( rc == 1 )) && grep -q "cannot remove" "$err"; then ok "remove fails without rpm-ostree"; else bad "remove fails without rpm-ostree" "rc=$rc"; fi

: >"$calls"
out=$(FAKE_BOOTC_KARGS=1 kargs "$STUBS" hint '--append-if-missing=iommu.passthrough=0')
eq "hint prefers bootc" 'sudo bootc loader-entries set-options-for-source --source aurora-eac --options "iommu.passthrough=0"' "$out"

out=$(kargs "$NO_BOOTC" hint '--append-if-missing=iommu.passthrough=0')
eq "hint falls back to rpm-ostree" "rpm-ostree kargs --append-if-missing=iommu.passthrough=0" "$out"

out=$(kargs "$STUBS" hint '--delete=iommu=pt')
eq "delete hint uses rpm-ostree" "rpm-ostree kargs --delete=iommu=pt" "$out"

out=$(kargs "$NO_RPM" hint '--delete=iommu=pt')
eq "delete hint without rpm-ostree" "Remove iommu=pt from the image; bootc cannot remove kargs owned by another source." "$out"

if [[ -s $calls ]]; then bad "hint never runs a command" "calls file not empty"; else ok "hint never runs a command"; fi

kargs "$STUBS" set >/dev/null 2>&1; rc=$?
if (( rc == 2 )); then ok "set misuse exits 2"; else bad "set misuse exits 2" "rc=$rc"; fi

printf '%d passed, %d failed\n' "$PASS" "$FAIL"
(( FAIL == 0 ))
