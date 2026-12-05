#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
mapfile -t SUPPORTED_VERSIONS < <(grep -E '^[0-9]+\.[0-9]+\.[0-9]+$' "${SCRIPT_DIR}/VERSION")
if [[ -n "${CMPUNLOCKER_DRIVER_VERSION:-}" ]]; then
    VERSION="${CMPUNLOCKER_DRIVER_VERSION}"
else
    # Only read DEFAULT_VERSION when no explicit override was given: under
    # set -e, a missing/empty DEFAULT_VERSION file would otherwise abort the
    # script here (silently, before die() even exists yet) regardless of
    # whether CMPUNLOCKER_DRIVER_VERSION was set.
    VERSION="$(grep -E '^[0-9]+\.[0-9]+\.[0-9]+$' "${SCRIPT_DIR}/DEFAULT_VERSION" 2>/dev/null | head -1 || true)"
fi
PATCH_DIR="${SCRIPT_DIR}/patches"
BUILD_ROOT="${CMPUNLOCKER_BUILD_DIR:-${SCRIPT_DIR}/.build}"
SRC_NAME="open-gpu-kernel-modules-${VERSION}"
SRC_DIR="${BUILD_ROOT}/${SRC_NAME}"
TARBALL="${BUILD_ROOT}/${SRC_NAME}.tar.gz"
TARBALL_URL="https://github.com/NVIDIA/open-gpu-kernel-modules/archive/refs/tags/${VERSION}.tar.gz"
KVER="$(uname -r)"
KSRC="/lib/modules/${KVER}/build"
INSTALL_MOD_DIR="/lib/modules/${KVER}/updates/cmpunlocker"

if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
    RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; CYAN='\033[0;36m'; NC='\033[0m'
else
    RED=""; GREEN=""; YELLOW=""; CYAN=""; NC=""
fi

info() { echo -e "${CYAN}[INFO]${NC}  $*"; }
ok()   { echo -e "${GREEN}[ OK ]${NC}  $*"; }
warn() { echo -e "${YELLOW}[WARN]${NC}  $*" >&2; }
die()  { echo -e "${RED}[FAIL]${NC}  $*" >&2; exit 1; }

version_supported() {
    local v="$1"
    local s
    for s in "${SUPPORTED_VERSIONS[@]}"; do
        [[ "${v}" == "${s}" ]] && return 0
    done
    return 1
}

[[ "${EUID}" -eq 0 ]] || die "Run as root: sudo ${SCRIPT_DIR}/build.sh"
[[ -n "${VERSION}" ]] || die "No driver version set (driver/DEFAULT_VERSION empty/missing and CMPUNLOCKER_DRIVER_VERSION unset)"
version_supported "${VERSION}" || die "Unsupported driver version '${VERSION}' (supported: ${SUPPORTED_VERSIONS[*]})"

mapfile -t KNOWN_BOOT_FAILURES < <(grep -E '^[0-9]+\.[0-9]+\.[0-9]+$' "${SCRIPT_DIR}/KNOWN_BOOT_FAILURES" 2>/dev/null || true)
known_boot_failure() {
    local v="$1" s
    for s in "${KNOWN_BOOT_FAILURES[@]:-}"; do
        [[ -n "${s}" && "${v}" == "${s}" ]] && return 0
    done
    return 1
}
if known_boot_failure "${VERSION}"; then
    if [[ "${CMPUNLOCKER_ALLOW_KNOWN_BOOT_FAILURE:-0}" == "1" ]]; then
        warn "${VERSION} is a known real-hardware GSP boot failure (see driver/KNOWN_BOOT_FAILURES); proceeding because CMPUNLOCKER_ALLOW_KNOWN_BOOT_FAILURE=1"
    else
        die "${VERSION} patch-applies and compiles, but real-hardware testing found it fails GSP Booter / GSP boot (see driver/KNOWN_BOOT_FAILURES for details). Refusing to build. Use CMPUNLOCKER_DRIVER_VERSION=<a version not in KNOWN_BOOT_FAILURES> instead, or set CMPUNLOCKER_ALLOW_KNOWN_BOOT_FAILURE=1 if you are intentionally re-testing this version."
    fi
fi

[[ -d "${PATCH_DIR}" ]] || die "Missing patches directory: ${PATCH_DIR}"
[[ -d "${KSRC}" ]] || die "Kernel headers not found at ${KSRC}. Install linux-headers-${KVER} (or kernel-devel)."
command -v python3 &>/dev/null || die "python3 is required to apply the card memory profile"
python3 -c "import yaml" 2>/dev/null || die "python3 PyYAML is required to read common/constants.yaml (apt install python3-yaml)"
command -v sha256sum &>/dev/null || die "sha256sum is required"

detect_userspace_version() {
    local active version f
    local -a candidates=()

    # Prefer whatever ldconfig's cache currently maps libnvidia-ml.so.1 to --
    # a good signal of the active userspace version even when stale
    # libnvidia-ml.so.<version> files from a previous install are still
    # present on disk. Not a hard guarantee: the cache can be stale if
    # ldconfig hasn't been re-run since the last library change, or bypassed
    # at actual load time by LD_LIBRARY_PATH.
    if command -v ldconfig &>/dev/null; then
        active="$(ldconfig -p 2>/dev/null | awk '$1 == "libnvidia-ml.so.1" {print $NF; exit}')"
        if [[ -n "${active}" && -e "${active}" ]]; then
            version="$(basename "$(readlink -f "${active}")" | grep -oE '[0-9]+\.[0-9]+\.[0-9]+$' || true)"
            if [[ -n "${version}" ]]; then
                echo "${version}"
                return 0
            fi
        fi
    fi

    for f in /usr/lib/x86_64-linux-gnu/libnvidia-ml.so.[0-9]*.[0-9]*.[0-9]* /usr/lib64/libnvidia-ml.so.[0-9]*.[0-9]*.[0-9]*; do
        [[ -e "${f}" ]] && candidates+=("$(basename "${f}" | sed -E 's/^libnvidia-ml\.so\.//')")
    done
    (( ${#candidates[@]} == 0 )) && return 1

    if (( $(printf '%s\n' "${candidates[@]}" | sort -u | wc -l) > 1 )); then
        warn "Multiple distinct libnvidia-ml.so.<version> files found on disk (${candidates[*]}) and no ldconfig cache entry for libnvidia-ml.so.1; cannot tell which one is actually active."
        return 1
    fi

    echo "${candidates[0]}"
    return 0
}

USERSPACE_VERSION="$(detect_userspace_version || true)"
if [[ -z "${USERSPACE_VERSION}" ]]; then
    if [[ "${CMPUNLOCKER_ALLOW_VERSION_MISMATCH:-0}" == "1" ]]; then
        warn "Could not detect installed userspace NVIDIA driver version (no unambiguous libnvidia-ml.so.* found via ldconfig or on disk); proceeding without a module/userspace version-match check because CMPUNLOCKER_ALLOW_VERSION_MISMATCH=1."
    else
        die "Could not detect installed userspace NVIDIA driver version (no unambiguous libnvidia-ml.so.* found via ldconfig or on disk), so the module/userspace version-match check cannot run. NVIDIA requires the kernel module and userspace (libnvidia-ml, nvidia-smi) to be the exact same version, or attach will fail after load/reboot. Install userspace ${VERSION} and re-run, or set CMPUNLOCKER_ALLOW_VERSION_MISMATCH=1 only if you have manually verified the installed userspace version matches ${VERSION}."
    fi
elif [[ "${USERSPACE_VERSION}" != "${VERSION}" ]]; then
    if [[ "${CMPUNLOCKER_ALLOW_VERSION_MISMATCH:-0}" == "1" ]]; then
        warn "Kernel module version (${VERSION}) != installed userspace version (${USERSPACE_VERSION}); proceeding because CMPUNLOCKER_ALLOW_VERSION_MISMATCH=1"
    else
        die "Kernel module version (${VERSION}) != installed userspace driver version (${USERSPACE_VERSION}). NVIDIA requires the kernel module and userspace (libnvidia-ml, nvidia-smi) to be the exact same version, or attach will fail after load/reboot. Fix one of: install userspace ${VERSION} to match, or set CMPUNLOCKER_DRIVER_VERSION=${USERSPACE_VERSION} to match the installed userspace, or (only if intentional) CMPUNLOCKER_ALLOW_VERSION_MISMATCH=1 to override."
    fi
fi

info "Building against open-gpu-kernel-modules ${VERSION}"

PATCH_ORDER=(
    sec2-postbl-plm-ss-cfg.patch
    booter-verify.patch
    late-pma.patch
    bar0-pramin-clamp.patch
    ce-scrub-workarounds.patch
    persistent-sw-state.patch
    pcie-gen2.patch
    pcie-gen2-probe-retrain.patch
    name-string.patch
    bar1-resize-unlock.patch
    cmp-sku-mask.patch
    ecc-enable.patch
    ecc-fbpa-static.patch
    ecc-reporting.patch
)
PATCH_FILES=()
for name in "${PATCH_ORDER[@]}"; do
    p="${PATCH_DIR}/${name}"
    [[ -f "${p}" ]] || die "Missing patch: ${p}"
    PATCH_FILES+=("${p}")
done
PATCH_HASH="$(cat "${PATCH_FILES[@]}" | sha256sum | cut -d' ' -f1)"

PROFILE="${CMPUNLOCKER_CARD_PROFILE:-8gb}"
case "${PROFILE}" in
    8GB) PROFILE="8gb" ;;
    8GB80) PROFILE="8gb80" ;;
    10GB) PROFILE="10gb" ;;
    MIXED) PROFILE="mixed" ;;
esac

CONSTANTS="${SCRIPT_DIR}/../common/constants.yaml"
[[ -r "${CONSTANTS}" ]] || die "Missing ${CONSTANTS}"
CONSTANTS_ENV="$(python3 "${SCRIPT_DIR}/../tools/read-constants.py" "${CONSTANTS}" "${PATCH_DIR}" "${SCRIPT_DIR}/build.sh" "${PROFILE}")" || die "common/constants.yaml rejected (see error above)"
eval "${CONSTANTS_ENV}"

BUILD_STAMP="${VERSION}:${KVER}:${PROFILE}:${PATCH_HASH}:$(sha256sum "${SCRIPT_DIR}/build.sh" | cut -d' ' -f1)"

if [[ "${CMPUNLOCKER_CHECK_ONLY:-0}" == "1" ]]; then
    ok "Preflight checks passed for open-gpu-kernel-modules ${VERSION} (profile ${PROFILE}); skipping download/build (CMPUNLOCKER_CHECK_ONLY=1)."
    exit 0
fi

mkdir -p "${BUILD_ROOT}"

if [[ ! -f "${TARBALL}" ]]; then
    info "Downloading open-gpu-kernel-modules ${VERSION}..."
    curl -L --fail -o "${TARBALL}.partial" "${TARBALL_URL}"
    mv "${TARBALL}.partial" "${TARBALL}"
    ok "Downloaded ${TARBALL}"
else
    ok "Using cached tarball ${TARBALL}"
fi

STAMP_FILE="${SRC_DIR}/.cmpunlocker-stamp"
if [[ -d "${SRC_DIR}" ]] && [[ "$(cat "${STAMP_FILE}" 2>/dev/null || true)" == "${BUILD_STAMP}" ]]; then
    SKIP_PREP=1
    ok "Source tree already extracted and patched for this exact build; reusing it"
else
    SKIP_PREP=0
    info "Extracting sources..."
    rm -rf "${SRC_DIR}"
    tar -xzf "${TARBALL}" -C "${BUILD_ROOT}"
    if [[ ! -d "${SRC_DIR}" ]]; then
        extracted="$(find "${BUILD_ROOT}" -maxdepth 1 -type d -name "${SRC_NAME}*" | head -1)"
        [[ -n "${extracted}" ]] || die "Extracted source tree not found"
        mv "${extracted}" "${SRC_DIR}"
    fi
    ok "Sources ready: ${SRC_DIR}"

    info "Applying unlock patches..."
    cd "${SRC_DIR}"
    for i in "${!PATCH_ORDER[@]}"; do
        info "  ${PATCH_ORDER[$i]}"
        patch -p1 < "${PATCH_FILES[$i]}"
    done
    ok "All patches applied"

    GSP_C="${SRC_DIR}/src/nvidia/src/kernel/gpu/gsp/kernel_gsp.c"
    [[ -f "${GSP_C}" ]] || die "Missing ${GSP_C} after patching"

    info "Applying memory profile ${PROFILE} (${UNLOCK_LABEL} geometry)..."
    if [[ "${SKIP_GEOMETRY_REWRITE}" -eq 1 ]]; then
        info "mixed profile: runtime device-id geometry (no build-time CFG1/LMR rewrite)"
    else
        python3 - "${GSP_C}" "${CFG1}" "${LMR}" "${FB_BYTES}" "${UNLOCK_LABEL}" <<'PY'
import pathlib, re, sys
path, cfg1, lmr, fb, label = sys.argv[1:6]
text = pathlib.Path(path).read_text()

# What sec2-postbl-plm-ss-cfg.patch hardcodes for the 8GB branch. The
# dual-device-ID runtime branch below is only equivalent to a build-time
# rewrite when the requested profile's values match these exactly -- e.g.
# the "lmrprobe" profile keeps cfg1/fb_bytes at the 8GB defaults but forces
# a different lmr, so it must NOT take this skip path.
PATCHED_8GB_CFG1 = 0x02779000
PATCHED_8GB_LMR = 0x0000020B
PATCHED_8GB_FB = 0x1000000000
if (
    "SEC2_POSTBL_TIMING_CMP_170HX_8GB_PCI_DEVICE_ID" in text
    and "SEC2_POSTBL_TIMING_CMP_170HX_10GB_PCI_DEVICE_ID" in text
    and "0x02779000U" in text
    and "0x02669000U" in text
    and "0x0000001000000000ULL" in text
    and "0x0000000A00000000ULL" in text
    and int(cfg1, 16) == PATCHED_8GB_CFG1
    and int(lmr, 16) == PATCHED_8GB_LMR
    and int(fb, 16) == PATCHED_8GB_FB
):
    print(f"runtime device-id geometry (profile metadata={label})")
    raise SystemExit(0)

# cfg1Value/lmrValue are declared separately from the if/else branch that
# assigns them (dual-geometry refactor); the 8GB-branch assignment is the
# first "cfg1Value = 0x...U;" / "lmrValue = 0x...U;" pair in the file (the
# else/10GB branch's assignment is left untouched).
text2, n12 = re.subn(
    r"(cfg1Value = )0x[0-9A-Fa-f]+(U;(?:[^\n]*\n)*?\s*lmrValue\s*=\s*)0x[0-9A-Fa-f]+(U;)",
    rf"\g<1>{cfg1}\g<2>{lmr}\g<3>",
    text,
    count=1,
)
# targetFbBytes is a ternary on devId; only the 8GB (true) arm is rewritten.
text2, n3 = re.subn(
    r"(targetFbBytes = \(devId == SEC2_POSTBL_TIMING_CMP_170HX_8GB_PCI_DEVICE_ID\)\s*\n\s*\? )0x[0-9A-Fa-f]+(ULL)",
    rf"\g<1>{fb}\g<2>",
    text2,
    count=1,
)
if n12 != 1 or n3 != 1:
    raise SystemExit(
        f"geometry rewrite failed (cfg1+lmr={n12} fb={n3}); check kernel_gsp.c markers"
    )
pathlib.Path(path).write_text(text2)
print(f"cfg1={cfg1} lmr={lmr} fb={fb} ({label})")
PY
    fi
    ok "Memory profile ${PROFILE}: unlock_geometry=${UNLOCK_LABEL}"

    printf '%s\n' "${BUILD_STAMP}" > "${STAMP_FILE}"
fi

cd "${SRC_DIR}"
mkdir -p "${INSTALL_MOD_DIR}"
printf '%s\n' "${VERSION}" > "${INSTALL_MOD_DIR}/driver_version"
printf '%s\n' "${PROFILE}" > "${INSTALL_MOD_DIR}/card_profile"
printf '%s\n' "${UNLOCK_LABEL}" > "${INSTALL_MOD_DIR}/unlock_geometry"
if [[ -n "${CMPUNLOCKER_GPU_INVENTORY:-}" ]]; then
    printf '%s\n' "${CMPUNLOCKER_GPU_INVENTORY}" > "${INSTALL_MOD_DIR}/gpu_inventory"
    ok "Wrote gpu_inventory ($(echo "${CMPUNLOCKER_GPU_INVENTORY}" | grep -c . || true) GPU(s))"
else
    : > "${INSTALL_MOD_DIR}/gpu_inventory"
fi

info "Building modules for kernel ${KVER}..."
find . -name "*.sh" -exec chmod +x {} + 2>/dev/null || true
if [[ "${SKIP_PREP}" -eq 0 ]]; then
    rm -rf src/nvidia/_out src/nvidia-modeset/_out kernel-open/conftest 2>/dev/null || true
else
    info "Reusing prior build output — incremental rebuild"
fi

JOBS="$(nproc)"
CC_CMD="gcc"
if command -v ccache &>/dev/null; then
    CC_CMD="ccache gcc"
    info "ccache detected — compiler output will be cached for faster rebuilds"
fi
make -j"${JOBS}" modules SYSSRC="${KSRC}" CC="${CC_CMD}"
ok "Modules built"
if command -v ccache &>/dev/null; then
    ccache -s 2>/dev/null | sed 's/^/  /' || true
fi
info "Installing modules to ${INSTALL_MOD_DIR}..."
mkdir -p "${INSTALL_MOD_DIR}"

mapfile -t KO_FILES < <(find "${SRC_DIR}" -type f \( \
    -name 'nvidia.ko' -o -name 'nvidia-modeset.ko' -o -name 'nvidia-uvm.ko' \
    -o -name 'nvidia-drm.ko' -o -name 'nvidia-peermem.ko' \) \
    ! -path '*/conftest/*' | sort -u)
[[ ${#KO_FILES[@]} -gt 0 ]] || die "No built nvidia*.ko found"

for ko in "${KO_FILES[@]}"; do
    base="$(basename "${ko}")"
    install -m 0644 "${ko}" "${INSTALL_MOD_DIR}/${base}"
    ok "Installed ${base}"
done

depmod -a "${KVER}"
ok "depmod complete"
rebuild_initramfs() {
    if command -v update-initramfs &>/dev/null; then
        info "Rebuilding initramfs (update-initramfs)..."
        update-initramfs -u -k "${KVER}"
        ok "initramfs rebuilt"
        return 0
    fi
    if command -v dracut &>/dev/null; then
        info "Rebuilding initramfs (dracut)..."
        dracut --force --kver "${KVER}"
        ok "initramfs rebuilt"
        return 0
    fi
    if command -v mkinitcpio &>/dev/null; then
        info "Rebuilding initramfs (mkinitcpio)..."
        mkinitcpio -P
        ok "initramfs rebuilt"
        return 0
    fi
    warn "No initramfs tool found — rebuild manually before rebooting"
    return 1
}

rebuild_initramfs || true
resolved="$(modprobe -n -v nvidia 2>/dev/null | awk '/insmod/ {print $2; exit}' || true)"
if [[ -n "${resolved}" ]]; then
    info "modprobe will load: ${resolved}"
    if [[ "${resolved}" != *"/updates/cmpunlocker/"* ]]; then
        warn "Resolved nvidia.ko is not under updates/cmpunlocker/"
    fi
fi
info "Attempting to unload NVIDIA modules..."
systemctl stop nvidia-persistenced 2>/dev/null || true
systemctl stop nvidia-fabricmanager 2>/dev/null || true
reload_ok=0
if grep -q '^nvidia' /proc/modules; then
    for mod in nvidia_drm nvidia_uvm nvidia_modeset nvidia; do
        modprobe -r "${mod}" 2>/dev/null || true
    done
    sleep 1
fi

if ! grep -q '^nvidia ' /proc/modules; then
    if modprobe nvidia && modprobe nvidia-modeset; then
        modprobe nvidia-uvm 2>/dev/null || true
        modprobe nvidia-drm 2>/dev/null || true
        reload_ok=1
        ok "Patched NVIDIA modules loaded"
        running_src="$(cat /sys/module/nvidia/srcversion 2>/dev/null || true)"
        patched_src="$(modinfo -F srcversion "${INSTALL_MOD_DIR}/nvidia.ko" 2>/dev/null || true)"
        if [[ -n "${running_src}" && -n "${patched_src}" && "${running_src}" != "${patched_src}" ]]; then
            warn "Loaded nvidia srcversion (${running_src}) != patched (${patched_src})"
            reload_ok=0
        fi
    else
        warn "modprobe failed"
    fi
else
    warn "Could not unload nvidia modules"
fi
echo ""
if [[ "${reload_ok}" -eq 1 ]]; then
    ok "Build and install finished. Verify with: nvidia-smi"
    info "If memory shows stock size, do cold reboot."
else
    warn "Modules installed but running driver is still stock."
    info "Perform cold reboot: shutdown -h now"
fi
echo ""
