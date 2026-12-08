#!/usr/bin/env bash
# End-to-end test of an archforge ISO with QEMU (UEFI/OVMF).
#
#   ./scripts/test-qemu.sh out/archforge-*.iso
#
# 1. Boot the ISO with the systemd credential "archforge.config" so the live
#    system runs an unattended install onto a blank virtual disk, then powers off.
# 2. Boot the installed disk; the self-test service prints its results to the
#    serial console, and a screenshot of the display is saved.
#
# Requirements (Ubuntu): qemu-system-x86 ovmf socat
# Logs / screenshot go to $WORK (default ./work/qemu).
set -euo pipefail

ISO=${1:?usage: $0 path/to/archforge.iso}
SRC=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
WORK=${WORK:-$SRC/work/qemu}
DISK_SIZE=${DISK_SIZE:-40G}
MEM=${MEM:-4096}
CPUS=${CPUS:-$(nproc)}
INSTALL_TIMEOUT=${INSTALL_TIMEOUT:-5400}
BOOT_TIMEOUT=${BOOT_TIMEOUT:-600}
TEST_PASSWORD=${TEST_PASSWORD:-archforge}
# Mirror country for the install (empty = keep the live ISO's reflector result,
# which suits CI runners outside Japan)
MIRROR_COUNTRY=${MIRROR_COUNTRY:-}

log() { printf '\n==> %s\n' "$*"; }
die() { printf 'error: %s\n' "$*" >&2; exit 1; }

first_existing() { local f; for f in "$@"; do [[ -f $f ]] && { echo "$f"; return 0; }; done; return 1; }

OVMF_CODE=${OVMF_CODE:-$(first_existing \
    /usr/share/OVMF/OVMF_CODE_4M.fd \
    /usr/share/OVMF/OVMF_CODE.fd \
    /usr/share/edk2/x64/OVMF_CODE.4m.fd \
    /usr/share/edk2-ovmf/x64/OVMF_CODE.fd)} || die "OVMF_CODE not found (install ovmf)"
OVMF_VARS_TEMPLATE=${OVMF_VARS_TEMPLATE:-$(first_existing \
    /usr/share/OVMF/OVMF_VARS_4M.fd \
    /usr/share/OVMF/OVMF_VARS.fd \
    /usr/share/edk2/x64/OVMF_VARS.4m.fd \
    /usr/share/edk2-ovmf/x64/OVMF_VARS.fd)} || die "OVMF_VARS not found (install ovmf)"

if [[ -w /dev/kvm ]]; then
    ACCEL=(-accel kvm -cpu host)
else
    echo "warning: /dev/kvm not available, falling back to TCG (very slow)" >&2
    ACCEL=(-accel tcg -cpu max)
fi

rm -rf "$WORK"
mkdir -p "$WORK"
DISK=$WORK/disk.raw
VARS=$WORK/OVMF_VARS.fd
MON=$WORK/monitor.sock
cp "$OVMF_VARS_TEMPLATE" "$VARS"
truncate -s "$DISK_SIZE" "$DISK"   # sparse raw image

# shellcheck disable=SC2054  # commas are part of QEMU option values
qemu_common=(
    -machine q35 "${ACCEL[@]}" -m "$MEM" -smp "$CPUS"
    -drive if=pflash,format=raw,readonly=on,file="$OVMF_CODE"
    -drive if=pflash,format=raw,file="$VARS"
    -drive file="$DISK",if=virtio,format=raw
    -nic user,model=virtio-net-pci
    -vga std -display none
    -monitor unix:"$MON",server,nowait
)

monitor() { command -v socat >/dev/null && printf '%s\n' "$*" | socat - UNIX-CONNECT:"$MON" >/dev/null 2>&1 || true; }

# ---------------------------------------------------------------- install
log "Phase 1: unattended install (timeout ${INSTALL_TIMEOUT}s)"
cat > "$WORK/archforge.config" <<EOF
AF_DISK=/dev/vda
AF_USER_PASSWORD=$TEST_PASSWORD
AF_SWAP_SIZE=1G
AF_SERIAL_CONSOLE=1
AF_SELFTEST=1
AF_POWEROFF=1
AF_MIRROR_COUNTRY="$MIRROR_COUNTRY"
EOF
cred=$(base64 -w0 "$WORK/archforge.config")

timeout --foreground "$INSTALL_TIMEOUT" qemu-system-x86_64 "${qemu_common[@]}" \
    -cdrom "$ISO" \
    -smbios "type=11,value=io.systemd.credential.binary:archforge.config=$cred" \
    -serial file:"$WORK/install.log" \
    -no-reboot \
    || die "install VM failed or timed out (see $WORK/install.log)"

grep -q 'ARCHFORGE-INSTALL: OK' "$WORK/install.log" \
    || { tail -n 50 "$WORK/install.log"; die "install did not succeed (see $WORK/install.log)"; }
echo "install OK"
if grep -q 'ARCHFORGE-INSTALL: AUR-FAILED' "$WORK/install.log"; then
    echo "warning: some AUR packages could not be installed:"
    grep -a 'ARCHFORGE-INSTALL: AUR-FAILED' "$WORK/install.log" | tr -d '\r' | sed 's/^/  /'
    if [[ -n ${GITHUB_ACTIONS:-} ]]; then
        echo "::warning::AUR packages failed to install: $(grep -a 'AUR-FAILED' "$WORK/install.log" | awk '{print $3}' | tr -d '\r' | paste -sd' ')"
    fi
fi

# ---------------------------------------------------------------- first boot
log "Phase 2: boot installed system (timeout ${BOOT_TIMEOUT}s)"
qemu-system-x86_64 "${qemu_common[@]}" -serial file:"$WORK/boot.log" &
qpid=$!
trap 'kill $qpid 2>/dev/null || true' EXIT

deadline=$((SECONDS + BOOT_TIMEOUT))
until grep -q 'ARCHFORGE-SELFTEST: RESULT=' "$WORK/boot.log" 2>/dev/null; do
    kill -0 "$qpid" 2>/dev/null || die "VM exited before self test finished (see $WORK/boot.log)"
    ((SECONDS < deadline)) || { monitor "screendump $WORK/screen-timeout.ppm"; die "self test timed out (see $WORK/boot.log)"; }
    sleep 5
done

sleep 5   # let the greeter finish drawing
monitor "screendump $WORK/screen.png -f png"
monitor "quit"
wait "$qpid" 2>/dev/null || true
trap - EXIT

grep 'ARCHFORGE-SELFTEST:' "$WORK/boot.log" | tr -d '\r'
grep -q 'ARCHFORGE-SELFTEST: RESULT=PASS' "$WORK/boot.log" || die "self test failed"
log "PASS  (logs and screenshot in $WORK)"
