#!/usr/bin/env bash
# Stubbed tests for ublue-bootc-compat. No host mutation and no root needed.
set -euo pipefail

REPO=$(cd "$(dirname "$0")/.." && pwd)
HELPER="$REPO/system_files/shared/usr/bin/ublue-bootc-compat"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
PATH_DIR="$TMP/bin"

mkdir -p "$PATH_DIR" "$TMP/no-bootc" "$TMP/no-rpm" "$TMP/tools"
for tool in bash jq sed grep cat; do
    ln -s "$(command -v "$tool")" "$TMP/tools/$tool"
done

cat >"$PATH_DIR/systemd-detect-virt" <<'EOF'
#!/usr/bin/env bash
[[ ${FAKE_CONTAINER:-0} == 1 ]]
EOF

cat >"$PATH_DIR/sudo" <<'EOF'
#!/usr/bin/env bash
exec "$@"
EOF

cat >"$PATH_DIR/bootc" <<'EOF'
#!/usr/bin/env bash
case "$1" in
    status)
        if [[ ${FAKE_BOOTC_FAIL:-0} == 1 ]]; then
            echo "ERROR: This command requires root privileges" >&2
            exit 1
        fi
        [[ -n ${FAKE_BOOTC_PREFIX:-} ]] && printf '%s\n' "$FAKE_BOOTC_PREFIX"
        cat "$FAKE_BOOTC_STATUS"
        ;;
    upgrade)
        echo bootc-upgrade >>"$FAKE_CALLS"
        ;;
esac
EOF

cat >"$PATH_DIR/rpm-ostree" <<'EOF'
#!/usr/bin/env bash
case "$1" in
    status)
        if [[ ${FAKE_RPM_SIGNED:-0} == 1 ]]; then
            echo "ostree-image-signed:docker://ghcr.io/ublue-os/aurora:stable"
        else
            echo "ostree-image:docker://ghcr.io/ublue-os/aurora:stable"
        fi
        ;;
    upgrade)
        echo rpm-upgrade >>"$FAKE_CALLS"
        ;;
esac
EOF

chmod +x "$PATH_DIR"/*

for stub in systemd-detect-virt sudo rpm-ostree; do
    ln -s "$PATH_DIR/$stub" "$TMP/no-bootc/$stub"
done
for stub in systemd-detect-virt sudo bootc; do
    ln -s "$PATH_DIR/$stub" "$TMP/no-rpm/$stub"
done
mkdir -p "$TMP/no-tools"
for stub in systemd-detect-virt sudo; do
    ln -s "$PATH_DIR/$stub" "$TMP/no-tools/$stub"
done

cat >"$TMP/composefs" <<'EOF'
root=UUID=test composefs=1 ostree=/ostree
EOF
cat >"$TMP/ostree" <<'EOF'
root=UUID=test ostree=/ostree
EOF
cat >"$TMP/not-booted" <<'EOF'
root=UUID=test
EOF

cat >"$TMP/status-compatible.json" <<'EOF'
{"status":{"booted":{"incompatible":false,"image":{"image":{"signature":"containerPolicy"}}},"staged":null}}
EOF
cat >"$TMP/status-incompatible.json" <<'EOF'
{"status":{"booted":{"incompatible":true,"image":{"image":{"signature":"containerPolicy"}}},"staged":null}}
EOF
cat >"$TMP/status-unsigned.json" <<'EOF'
{"status":{"booted":{"incompatible":false,"image":{"image":{"signature":"insecure"}}},"staged":null}}
EOF

FAILURES=0
check() {
    local name="$1" expected="$2" actual="$3"
    if [[ "$actual" == "$expected" ]]; then
        printf 'ok   %s\n' "$name"
    else
        printf 'FAIL %s: expected %q, got %q\n' "$name" "$expected" "$actual"
        FAILURES=$((FAILURES + 1))
    fi
}

run_cmd() {
    local dir="$1"
    shift
    set +e
    output=$(PATH="$dir:$TMP/tools" "$HELPER" "$@" 2>"$TMP/stderr")
    rc=$?
    set -e
}

reset() {
    export UBLUE_BOOTC_CMDLINE_FILE="$TMP/composefs"
    export FAKE_BOOTC_STATUS="$TMP/status-compatible.json"
    export FAKE_CALLS="$TMP/calls"
    export FAKE_CONTAINER=0 FAKE_BOOTC_FAIL=0 FAKE_RPM_SIGNED=0
    export FAKE_BOOTC_PREFIX=
    : >"$FAKE_CALLS"
}

reset
run_cmd "$PATH_DIR" can-bootc
check 'composefs with compatible bootc selects bootc' 'bootc' "$output"
check 'can-bootc exits 0' '0' "$rc"

run_cmd "$PATH_DIR" upgrade
check 'bootc upgrade uses bootc' 'bootc-upgrade' "$(cat "$FAKE_CALLS")"
check 'upgrade exits 0' '0' "$rc"

reset
export UBLUE_BOOTC_CMDLINE_FILE="$TMP/ostree"
export FAKE_BOOTC_STATUS="$TMP/status-incompatible.json"
run_cmd "$PATH_DIR" can-bootc
check 'incompatible ostree deployment selects rpm-ostree' 'rpm-ostree' "$output"
run_cmd "$PATH_DIR" upgrade
check 'incompatible ostree deployment upgrades with rpm-ostree' 'rpm-upgrade' "$(cat "$FAKE_CALLS")"

reset
export UBLUE_BOOTC_CMDLINE_FILE="$TMP/ostree"
run_cmd "$TMP/no-bootc" can-bootc
check 'ostree without bootc selects rpm-ostree' 'rpm-ostree' "$output"

reset
export UBLUE_BOOTC_CMDLINE_FILE="$TMP/ostree"
export FAKE_BOOTC_STATUS="$TMP/status-incompatible.json"
run_cmd "$TMP/no-rpm" can-bootc
check 'incompatible ostree without rpm-ostree is unavailable' 'unavailable' "$output"
check 'unavailable backend exits 1' '1' "$rc"
check 'unavailable backend warns' '1' "$(grep -c 'No usable system backend' "$TMP/stderr" || true)"

reset
export FAKE_BOOTC_STATUS="$TMP/status-incompatible.json"
run_cmd "$PATH_DIR" can-bootc
check 'composefs never falls back to rpm-ostree' 'unavailable' "$output"
check 'composefs without bootc exits 1' '1' "$rc"

reset
export FAKE_CONTAINER=1
run_cmd "$PATH_DIR" can-bootc
check 'container has no updatable host' 'unavailable' "$output"

reset
export UBLUE_BOOTC_CMDLINE_FILE="$TMP/not-booted"
run_cmd "$PATH_DIR" can-bootc
check 'unbooted host has no backend' 'unavailable' "$output"

reset
run_cmd "$PATH_DIR" signature
check 'containerPolicy is signed' 'signed' "$output"

reset
export FAKE_BOOTC_STATUS="$TMP/status-unsigned.json"
run_cmd "$PATH_DIR" signature
check 'insecure signature is unsigned' 'unsigned' "$output"

reset
export FAKE_RPM_SIGNED=1
run_cmd "$TMP/no-bootc" signature
check 'rpm-ostree fallback reports signed' 'signed' "$output"

reset
run_cmd "$TMP/no-tools" signature
check 'no status source reports unknown' 'unknown' "$output"
check 'unknown signature does not fail' '0' "$rc"

reset
export FAKE_BOOTC_PREFIX='mount: (hint) your fstab has been modified'
run_cmd "$PATH_DIR" status
check 'status strips a mount hint from stdout' 'false' "$(printf '%s' "$output" | jq -r '.status.booted.incompatible')"

if (( FAILURES )); then
    printf '%d test(s) failed\n' "$FAILURES" >&2
    exit 1
fi
printf 'All ublue-bootc-compat tests passed.\n'
