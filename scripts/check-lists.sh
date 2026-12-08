#!/usr/bin/env bash
# Static checks of the package, AUR and service lists, without building an ISO.
# Must run as root in a disposable archlinux container:
#
#   docker run --rm -v "$PWD":/src:ro archlinux:latest /src/scripts/check-lists.sh
#
# Checks:
#   - packages/*.txt: every entry (package or group) exists and the whole set
#     resolves with pacman (multilib enabled), like pacstrap would
#   - aur/*.txt:      every package exists in the AUR (out-of-date is a warning)
#   - services/*.txt: every unit is shipped by one of the packages to install
# Errors and warnings are printed as GitHub Actions annotations.
set -euo pipefail

SRC=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
errors=0

read_list() { sed -e 's/#.*//' "$@" | tr -s ' \t' '\n' | sed '/^$/d'; }
log()  { printf '\n==> %s\n' "$*"; }
err()  { printf '::error::%s\n' "$*"; errors=$((errors + 1)); }
warn() { printf '::warning::%s\n' "$*"; }

shopt -s nullglob
pkg_lists=("$SRC"/packages/*.txt)
aur_lists=("$SRC"/aur/*.txt)
svc_lists=("$SRC"/services/*.txt)

log "Preparing pacman"
pacman-key --init >/dev/null 2>&1
pacman-key --populate archlinux >/dev/null 2>&1
pacman -Sy --noconfirm --needed jq >/dev/null
conf=/tmp/check-pacman.conf
db=/tmp/check-db
cp /etc/pacman.conf "$conf"
sed -i '/^#\[multilib\]/,/^#Include/ s/^#//' "$conf"
mkdir -p "$db"
pm=(pacman --config "$conf" --dbpath "$db")
"${pm[@]}" -Sy >/dev/null
"${pm[@]}" -Fy >/dev/null

# ------------------------------------------------------------ official
log "Official packages (${pkg_lists[*]##*/})"
mapfile -t pkgs < <(read_list "${pkg_lists[@]}")
closure=()
if out=$("${pm[@]}" -Sp --print-format '%n' --noconfirm "${pkgs[@]}" 2>&1); then
    mapfile -t closure < <(grep -E '^[a-z0-9@._+-]+$' <<<"$out")
    printf '  -> %d entries resolve to %d packages\n' "${#pkgs[@]}" "${#closure[@]}"
else
    err "packages/*.txt does not resolve: $(grep -E '^error' <<<"$out" | paste -sd' ')"
fi

# ------------------------------------------------------------ AUR
mapfile -t aur < <(read_list "${aur_lists[@]}")
if ((${#aur[@]})); then
    log "AUR packages (${#aur[@]})"
    # URL-encode the names (a '+' as in "memtest86+" would otherwise become a space)
    args=()
    for p in "${aur[@]}"; do args+=(--data-urlencode "arg[]=$p"); done
    info=$(curl -fsS --get "${args[@]}" https://aur.archlinux.org/rpc/v5/info)
    for p in "${aur[@]}"; do
        r=$(jq -c --arg n "$p" '.results[] | select(.Name == $n)' <<<"$info")
        if [[ -z $r ]]; then
            err "AUR package not found: $p"
            continue
        fi
        if [[ $(jq -r '.OutOfDate // empty' <<<"$r") ]]; then
            warn "AUR package flagged out-of-date: $p"
        fi
        if [[ $(jq -r '.Maintainer // empty' <<<"$r") == "" ]]; then
            warn "AUR package is orphaned: $p"
        fi
    done
fi

# ------------------------------------------------------------ services
log "Services (${svc_lists[*]##*/})"
declare -A in_closure=()
for p in "${closure[@]}"; do in_closure[$p]=1; done
mapfile -t units < <(read_list "${svc_lists[@]}")
for u in "${units[@]}"; do
    found=0
    while read -r owner; do
        [[ -n $owner ]] || continue
        if [[ -n ${in_closure[${owner#*/}]:-} ]]; then found=1; break; fi
    done < <("${pm[@]}" -Fq "/usr/lib/systemd/system/$u" 2>/dev/null || true)
    if ((found)); then
        printf '  -> %s ok\n' "$u"
    elif ((${#aur[@]})); then
        warn "$u is not shipped by any official package in the list (an AUR package may provide it)"
    else
        err "$u is not shipped by any package in the list"
    fi
done

log "Result"
if ((errors)); then
    echo "$errors error(s)"
    exit 1
fi
echo "OK"
