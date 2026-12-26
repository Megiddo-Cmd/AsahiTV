#!/usr/bin/env bash
# AsahiTV ISO build skeleton (Ubuntu live ISO + Shell + remote server).
# Run on an Ubuntu amd64 host with sudo. Produces asahitv.iso in ../out/.
# NOTE: this is a build script, not a verified bootable image by itself —
# run it and boot-test the result before distributing.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p out work
echo "[AsahiTV] 이 스크립트는 골격입니다. 실제 빌드 전에 패키지 목록/부트 설정을 검토하세요."
echo "[AsahiTV] TODO: debootstrap/lb config, shell 패키징(.deb), remote-server systemd 등록, GRUB 설정"
ls -R config installer rootfs-overlay 2>/dev/null || true
