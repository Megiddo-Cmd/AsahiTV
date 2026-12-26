# ISO 빌드

`scripts/build-iso.sh`는 `debootstrap` + `chroot` + `mksquashfs` + `grub-mkrescue`로
Ubuntu 기반 AsahiTV 라이브 ISO(`asahitv-<suite>-<arch>.iso`)를 빌드합니다.

## 빌드 호스트 요구 사항 (Ubuntu amd64)

```bash
sudo apt-get update
sudo apt-get install -y \
  debootstrap squashfs-tools grub-pc-bin grub-efi-amd64-bin \
  xorriso mtools rsync
```

## 빌드 실행

```bash
# 설정·패키지 목록 사전 검증 (root 불필요)
./iso/scripts/build-iso.sh --dry-run

# 실제 ISO 빌드 (기본: Ubuntu noble amd64)
sudo ./iso/scripts/build-iso.sh --clean
```

결과 파일은 `iso/out/asahitv-noble-amd64.iso`에 생성됩니다.

## 구성 파일

- `config/packages.list`: 라이브 시스템에 설치되는 패키지 목록
- `config/grub.cfg`: BIOS/UEFI GRUB 부트 메뉴 (Live / Safe Graphics / Debug Shell)
- `rootfs-overlay/`: LightDM 자동 로그인, `asahitv.desktop` 자동 실행 오버레이
- `installer/install-to-disk.sh`: 라이브 환경에서 대상 디스크로 설치 (`/usr/local/sbin/asahitv-install`)

## QEMU 부팅 테스트

```bash
qemu-system-x86_64 -m 4096 -smp 2 -enable-kvm \
  -cdrom iso/out/asahitv-noble-amd64.iso
```

> 실제 배포 전 대상 하드웨어 또는 QEMU에서 부팅·리모컨 페어링·제어센터 동작을 검증하세요.
