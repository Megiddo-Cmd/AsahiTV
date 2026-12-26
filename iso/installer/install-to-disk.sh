#!/usr/bin/env bash
# AsahiTV Installer — deploy the live root filesystem to a target block device.
# WARNING: This script partitions and formats the target device. Run with sudo.
set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
  echo "[AsahiTV Installer] root 권한(sudo)으로 실행하세요." >&2
  exit 1
fi

TARGET_DEV="${1:-}"
if [[ -z "${TARGET_DEV}" || ! -b "${TARGET_DEV}" ]]; then
  echo "사용법: sudo $0 /dev/sdX (또는 /dev/nvme0n1)" >&2
  echo ""
  lsblk -d -o NAME,SIZE,MODEL,TYPE
  exit 1
fi

echo "================================================================"
echo "경고: ${TARGET_DEV} 의 모든 데이터가 영구적으로 삭제됩니다."
echo "================================================================"
read -r -p "계속하려면 YES 를 입력하세요: " CONFIRM
if [[ "${CONFIRM}" != "YES" ]]; then
  echo "설치가 취소되었습니다."
  exit 0
fi

PART_PREFIX="${TARGET_DEV}"
if [[ "${TARGET_DEV}" =~ (nvme|mmcblk) ]]; then
  PART_PREFIX="${TARGET_DEV}p"
fi
EFI_PART="${PART_PREFIX}1"
ROOT_PART="${PART_PREFIX}2"

echo "[1/5] 파티션 테이블 생성 (GPT: EFI 512MB + Root 나머지)..."
parted -s "${TARGET_DEV}" mklabel gpt
parted -s "${TARGET_DEV}" mkpart ESP fat32 1MiB 513MiB
parted -s "${TARGET_DEV}" set 1 esp on
parted -s "${TARGET_DEV}" mkpart primary ext4 513MiB 100%

echo "[2/5] 파일시스템 포맷..."
mkfs.vfat -F32 -n ASAHITV_EFI "${EFI_PART}"
mkfs.ext4 -F -L ASAHITV_ROOT "${ROOT_PART}"

MNT="/mnt/asahitv-install"
mkdir -p "${MNT}"
mount "${ROOT_PART}" "${MNT}"
mkdir -p "${MNT}/boot/efi"
mount "${EFI_PART}" "${MNT}/boot/efi"

trap 'umount -R "${MNT}" 2>/dev/null || true' EXIT

echo "[3/5] 라이브 시스템 복사..."
if [[ -d /rofs ]]; then
  cp -a /rofs/. "${MNT}/"
else
  rsync -aAX --exclude={"/dev/*","/proc/*","/sys/*","/tmp/*","/run/*","/mnt/*","/media/*","/lost+found","/cdrom/*"} / "${MNT}/"
fi

echo "[4/5] fstab 및 부트로더 설정..."
EFI_UUID="$(blkid -s UUID -o value "${EFI_PART}")"
ROOT_UUID="$(blkid -s UUID -o value "${ROOT_PART}")"
cat > "${MNT}/etc/fstab" <<EOF
UUID=${ROOT_UUID} /         ext4  errors=remount-ro 0 1
UUID=${EFI_UUID}  /boot/efi vfat  umask=0077        0 1
EOF

for dir in dev dev/pts proc sys run; do
  mount --bind "/${dir}" "${MNT}/${dir}"
done

chroot "${MNT}" grub-install --target=x86_64-efi --efi-directory=/boot/efi --bootloader-id=AsahiTV --recheck
chroot "${MNT}" update-grub

echo "[5/5] 완료!"
echo "재부팅 후 설치 미디어를 제거하면 AsahiTV로 부팅됩니다."
