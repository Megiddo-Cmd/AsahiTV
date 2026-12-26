#!/usr/bin/env bash
# AsahiTV Ubuntu Live ISO Builder
# Run on an Ubuntu amd64 host with sudo:
#   sudo ./iso/scripts/build-iso.sh [--suite noble] [--arch amd64] [--dry-run] [--clean]
#
# Output:
#   iso/out/asahitv-<suite>-<arch>.iso
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ISO_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="$(cd "${ISO_DIR}/.." && pwd)"

SUITE="${ASAHITV_SUITE:-noble}"
ARCH="${ASAHITV_ARCH:-amd64}"
MIRROR="${ASAHITV_MIRROR:-http://archive.ubuntu.com/ubuntu}"
HOSTNAME_VAL="${ASAHITV_HOSTNAME:-asahitv}"
LIVE_USER="${ASAHITV_USER:-asahitv}"
OUTPUT_ISO=""
DRY_RUN=0
DO_CLEAN=0

usage() {
  cat <<EOF
사용법: sudo $0 [옵션]

옵션:
  --suite <name>     Ubuntu 코드명 (기본: ${SUITE})
  --arch <arch>      타깃 아키텍처 (기본: ${ARCH})
  --mirror <url>     APT 미러 URL (기본: ${MIRROR})
  --output <path>    출력 ISO 경로 (기본: iso/out/asahitv-<suite>-<arch>.iso)
  --dry-run          실제 빌드 없이 설정·패키지·의존성만 검증
  --clean            이전 작업 디렉터리(iso/work) 정리 후 시작
  -h, --help         도움말 출력
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --suite) SUITE="$2"; shift 2 ;;
    --arch) ARCH="$2"; shift 2 ;;
    --mirror) MIRROR="$2"; shift 2 ;;
    --output) OUTPUT_ISO="$2"; shift 2 ;;
    --dry-run) DRY_RUN=1; shift ;;
    --clean) DO_CLEAN=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "[AsahiTV] 알 수 없는 옵션: $1" >&2; usage; exit 1 ;;
  esac
done

WORK_DIR="${ISO_DIR}/work"
OUT_DIR="${ISO_DIR}/out"
CHROOT_DIR="${WORK_DIR}/chroot"
IMAGE_DIR="${WORK_DIR}/image"
PACKAGES_FILE="${ISO_DIR}/config/packages.list"
GRUB_CFG="${ISO_DIR}/config/grub.cfg"
OVERLAY_DIR="${ISO_DIR}/rootfs-overlay"
INSTALLER_SCRIPT="${ISO_DIR}/installer/install-to-disk.sh"
OUTPUT_ISO="${OUTPUT_ISO:-${OUT_DIR}/asahitv-${SUITE}-${ARCH}.iso}"

read_packages() {
  grep -vE '^\s*(#|$)' "${PACKAGES_FILE}" | tr '\n' ' '
}

check_host_deps() {
  local missing=()
  for cmd in debootstrap mksquashfs grub-mkrescue xorriso rsync; do
    if ! command -v "${cmd}" >/dev/null 2>&1; then
      missing+=("${cmd}")
    fi
  done
  if [[ ${#missing[@]} -gt 0 ]]; then
    echo "[AsahiTV] 누락된 빌드 호스트 도구: ${missing[*]}" >&2
    echo "설치 명령: sudo apt-get install -y debootstrap squashfs-tools grub-pc-bin grub-efi-amd64-bin xorriso mtools rsync" >&2
    return 1
  fi
}

cleanup_mounts() {
  if [[ -d "${CHROOT_DIR}" ]]; then
    for dir in dev/pts dev proc sys run; do
      if mountpoint -q "${CHROOT_DIR}/${dir}" 2>/dev/null; then
        umount -lf "${CHROOT_DIR}/${dir}" || true
      fi
    done
  fi
}

trap cleanup_mounts EXIT

if [[ ! -f "${PACKAGES_FILE}" ]]; then
  echo "[AsahiTV] 패키지 목록을 찾을 수 없습니다: ${PACKAGES_FILE}" >&2
  exit 1
fi
if [[ ! -f "${GRUB_CFG}" ]]; then
  echo "[AsahiTV] GRUB 설정을 찾을 수 없습니다: ${GRUB_CFG}" >&2
  exit 1
fi

PACKAGES="$(read_packages)"

echo "[AsahiTV] ISO 빌드 설정"
echo "  Suite   : ${SUITE}"
echo "  Arch    : ${ARCH}"
echo "  Mirror  : ${MIRROR}"
echo "  Output  : ${OUTPUT_ISO}"
echo "  WorkDir : ${WORK_DIR}"
echo "  Packages: $(echo "${PACKAGES}" | wc -w)개"

if [[ "${DRY_RUN}" -eq 1 ]]; then
  echo "[AsahiTV] --dry-run 모드: 설정 검증 완료"
  echo "  Overlay : ${OVERLAY_DIR}"
  echo "  Shell   : ${REPO_ROOT}/shell"
  echo "  Remote  : ${REPO_ROOT}/remote-server"
  echo "  Package : ${REPO_ROOT}/packaging"
  check_host_deps || echo "[AsahiTV] 참고: 현재 환경에서는 위 호스트 도구를 설치한 뒤 Ubuntu에서 실행하세요."
  exit 0
fi

if [[ "${EUID}" -ne 0 ]]; then
  echo "[AsahiTV] 실제 ISO 빌드는 root 권한(sudo)으로 실행해야 합니다." >&2
  exit 1
fi

check_host_deps

if [[ "${DO_CLEAN}" -eq 1 && -d "${WORK_DIR}" ]]; then
  echo "[AsahiTV] 이전 작업 디렉터리 정리 중..."
  cleanup_mounts
  rm -rf "${WORK_DIR}"
fi

mkdir -p "${OUT_DIR}" "${WORK_DIR}" "${IMAGE_DIR}/casper" "${IMAGE_DIR}/boot/grub"

# 1. Bootstrap Ubuntu base filesystem
if [[ ! -f "${CHROOT_DIR}/etc/os-release" ]]; then
  echo "[1/7] debootstrap 실행 (${SUITE}, ${ARCH})..."
  debootstrap --arch="${ARCH}" --variant=minbase "${SUITE}" "${CHROOT_DIR}" "${MIRROR}"
else
  echo "[1/7] 기존 chroot 재사용 (${CHROOT_DIR})"
fi

# Configure APT sources inside chroot
cat > "${CHROOT_DIR}/etc/apt/sources.list" <<EOF
deb ${MIRROR} ${SUITE} main restricted universe multiverse
deb ${MIRROR} ${SUITE}-updates main restricted universe multiverse
deb ${MIRROR} ${SUITE}-security main restricted universe multiverse
EOF

echo "${HOSTNAME_VAL}" > "${CHROOT_DIR}/etc/hostname"
cp /etc/resolv.conf "${CHROOT_DIR}/etc/resolv.conf"

for dir in dev dev/pts proc sys run; do
  mkdir -p "${CHROOT_DIR}/${dir}"
  mount --bind "/${dir}" "${CHROOT_DIR}/${dir}"
done

# 2. Install packages inside chroot
echo "[2/7] 패키지 설치 중..."
chroot "${CHROOT_DIR}" /usr/bin/env DEBIAN_FRONTEND=noninteractive bash -euo pipefail -c "
  apt-get update
  apt-get install -y --no-install-recommends ${PACKAGES}
  apt-get clean
"

# 3. Copy AsahiTV source, packaging, and overlay
echo "[3/7] AsahiTV 소스 및 오버레이 복사 중..."
mkdir -p "${CHROOT_DIR}/opt/asahitv"
rsync -a --exclude='build' --exclude='__pycache__' "${REPO_ROOT}/shell" "${CHROOT_DIR}/opt/asahitv/"
rsync -a --exclude='__pycache__' --exclude='.pytest_cache' "${REPO_ROOT}/remote-server" "${CHROOT_DIR}/opt/asahitv/"
rsync -a "${REPO_ROOT}/packaging" "${CHROOT_DIR}/opt/asahitv/"

if [[ -d "${OVERLAY_DIR}" ]]; then
  cp -a "${OVERLAY_DIR}/." "${CHROOT_DIR}/"
fi

# Install PAM, udev rules, systemd service, desktop entry, and installer script
install -Dm644 "${REPO_ROOT}/packaging/asahitv-shell.pam" "${CHROOT_DIR}/etc/pam.d/asahitv-shell"
install -Dm644 "${REPO_ROOT}/packaging/99-asahitv.rules" "${CHROOT_DIR}/etc/udev/rules.d/99-asahitv.rules"
install -Dm644 "${REPO_ROOT}/packaging/asahitv-remote.service" "${CHROOT_DIR}/etc/systemd/system/asahitv-remote.service"
install -Dm644 "${REPO_ROOT}/packaging/asahitv.desktop" "${CHROOT_DIR}/usr/share/applications/asahitv.desktop"
if [[ -f "${INSTALLER_SCRIPT}" ]]; then
  install -Dm755 "${INSTALLER_SCRIPT}" "${CHROOT_DIR}/usr/local/sbin/asahitv-install"
fi

# 4. Build AsahiTV Shell inside chroot
echo "[4/7] AsahiTV Shell (Qt 6 / C++) 빌드 중..."
chroot "${CHROOT_DIR}" bash -euo pipefail -c "
  cmake -S /opt/asahitv/shell -B /opt/asahitv/shell/build -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr/local
  cmake --build /opt/asahitv/shell/build -j\"\$(nproc)\"
  cmake --install /opt/asahitv/shell/build
  rm -rf /opt/asahitv/shell/build
"

# 5. Create live user, enable services, clean temp files
echo "[5/7] 사용자 및 서비스 구성 중..."
chroot "${CHROOT_DIR}" bash -euo pipefail -c "
  if ! id -u '${LIVE_USER}' >/dev/null 2>&1; then
    useradd -m -s /bin/bash -G sudo,audio,video,input,netdev,bluetooth '${LIVE_USER}'
    passwd -d '${LIVE_USER}'
  fi
  mkdir -p '/home/${LIVE_USER}/.config/autostart'
  cp -a /etc/skel/. '/home/${LIVE_USER}/' || true
  chown -R '${LIVE_USER}:${LIVE_USER}' '/home/${LIVE_USER}'

  systemctl enable NetworkManager.service || true
  systemctl enable bluetooth.service || true
  systemctl enable lightdm.service || true
  systemctl enable asahitv-remote.service || true

  update-initramfs -u -k all || true
  rm -rf /tmp/* /var/tmp/* /var/lib/apt/lists/*
"

# 6. Build squashfs & copy kernel/initrd
echo "[6/7] SquashFS 이미지 생성 및 커널 복사 중..."
VMLINUZ="$(find "${CHROOT_DIR}/boot" -maxdepth 1 -name 'vmlinuz-*' | sort -V | tail -n1)"
INITRD="$(find "${CHROOT_DIR}/boot" -maxdepth 1 -name 'initrd.img-*' | sort -V | tail -n1)"
if [[ -z "${VMLINUZ}" || -z "${INITRD}" ]]; then
  echo "[AsahiTV] chroot/boot 에서 vmlinuz 또는 initrd.img 를 찾지 못했습니다." >&2
  exit 1
fi
cp "${VMLINUZ}" "${IMAGE_DIR}/casper/vmlinuz"
cp "${INITRD}" "${IMAGE_DIR}/casper/initrd"
cp "${GRUB_CFG}" "${IMAGE_DIR}/boot/grub/grub.cfg"

cleanup_mounts

rm -f "${IMAGE_DIR}/casper/filesystem.squashfs"
mksquashfs "${CHROOT_DIR}" "${IMAGE_DIR}/casper/filesystem.squashfs" \
  -comp xz -b 1M -e boot/vmlinuz-* -e boot/initrd.img-*

# Generate manifest & filesystem.size for casper
printf '%s\n' "$(du -sx --block-size=1 "${CHROOT_DIR}" | cut -f1)" > "${IMAGE_DIR}/casper/filesystem.size"
touch "${IMAGE_DIR}/ubuntu"

# 7. Generate hybrid BIOS + UEFI ISO
echo "[7/7] 부팅 가능한 ISO 생성 중 -> ${OUTPUT_ISO}"
grub-mkrescue \
  --output="${OUTPUT_ISO}" \
  --volid="ASAHITV_LIVE" \
  "${IMAGE_DIR}"

echo "[AsahiTV] ISO 빌드 완료: ${OUTPUT_ISO}"
ls -lh "${OUTPUT_ISO}"
