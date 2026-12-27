# HANDOFF: Galaxy S10+ Ubuntu (USB KVM / NAS)

다른 에이전트가 같은 PC, 같은 계정에서 이어받기 위한 문서. 작성: 2026-12-28.
설치 방법과 기능표는 [README.md](README.md)에 있고, 여기에는 README에 없는 것만 적는다.

## 1. 한눈에

- **폰:** SM-G975N (한국, `beyond2lte`, Exynos 9820, 512GB, 8GB). 볼륨 키는 수리 완료.
- **목표:** 항상 전원에 꽂아 둔 USB KVM / NAS. PD 허브로 충전 + USB 시리얼·HID, UVC 캡처, 기가비트 LAN, USB 3, DP 출력. 폰 화면에서는 GNOME + 화면 키보드.
- **최신 릴리스:** [`s10plus-v3`](https://github.com/bmk-keyeast/linux-beyond1lte/releases/tag/s10plus-v3) (커밋 `c5399b7e`). v2 이하는 쓰지 않는다(블루투스 주소 서비스가 끝나지 않음).
- **실제 폰에서는 한 번도 부팅하지 않았다.** 자동 검사와 QEMU만 통과했다.
- **멈춘 곳:** 사용자가 언락 방법을 물었고 순서를 안내했다. 언락했는지는 답을 받지 못했다.

### 다음에 할 일
1. 사용자에게 묻는다: OEM 잠금 해제 메뉴가 보이는가, 언락이 끝났는가, 그 뒤에 무엇을 설치했는가.
2. 언락이 끝났으면 다운로드 모드 화면 사진을 받는다. `KG STATE: Prenormal`이면 아직 설치하지 않는다.
3. README의 순서대로 `desktop-modified`를 설치하게 돕는다. Odin 조작은 사용자가 한다.
4. 첫 부팅 뒤 5절의 표를 채우고, 결과를 README의 상태 표에 반영한다.

폰이 부팅되기 전에 기능을 더 넣는 것은 권하지 않는다. 확인하지 못한 변경만 늘어난다.

## 2. 저장소

| 브랜치 | 내용 |
|---|---|
| `s10plus` | **작업 브랜치.** 커널 소스는 없고 빌드 스크립트, 패치, rootfs 파일만 있다 |
| `s10plus-login` | QEMU 부팅·로그인 시험(4절). 릴리스에 들어가지 않는다 |
| `s10-kvm` | 예전 S10/S10+ 작업(7.2.13). 중단했지만 **아직 기본 브랜치**라서 GitHub 첫 화면에는 예전 README가 보인다 |
| `main` | 포크 원본 |

```bash
git clone -b s10plus --single-branch https://github.com/bmk-keyeast/linux-beyond1lte.git
```

예전 세션의 클론은 임시 폴더에 있어 언제든 사라질 수 있으니 새로 받는다.

| 파일 | 역할 |
|---|---|
| `versions` | 커널(omnipha)과 U-Boot(chiffathefox)의 고정 커밋 |
| `build-kernel.sh` | `KERNEL=verified`(패치 없음) 또는 `modified`(`patches/` 적용) |
| `patches/0001` | PD 허브에 호스트 역할 요청, `charge_behaviour` |
| `patches/0002`~`0006` | USB 3·허브, DP alt mode, DP 출력, 센서 허브, DTS. pulpoff의 S10e 코드(`afb7f3a2ae`)를 옮긴 것 |
| `build-rootfs.sh`, `rootfs/` | Ubuntu 24.04 이미지와 S10+ 전용 서비스. arm64 호스트와 root 필요 |
| `build-uboot.sh`, `uboot/exynos-mobile.env` | U-Boot, 부팅 명령, 볼륨 아래 메뉴 |
| `verify-image.sh`, `verify-boot.sh` | 릴리스 전 검사. 실패하면 릴리스되지 않는다 |

### 부팅 순서
S-Boot → `boot`의 U-Boot(검증을 끈 빈 `vbmeta` 포함) → `userdata`(ext4)의 `/boot/s10/Image`와 dtb → `booti` → **initramfs 없이** 루트 마운트. 그래서 UFS, ext4, 화면 등은 모듈이 아니라 커널에 내장해야 한다. `build-kernel.sh`가 이를 검사한다.

omnipha의 실기 확인은 UEFI + initramfs 부팅이었다. 우리와 같은 U-Boot 커밋이지만 `booti` 경로는 이 S10+ 커널로 확인된 적이 없다.

## 3. 빌드와 릴리스

- `s10plus`에 푸시하면 `build.yml`이 돈다. `*.md`만 바꾼 푸시는 돌지 않는다. 자동 빌드를 막으려면 커밋 메시지에 `[skip ci]`를 넣는다.
- 순서: kernel·uboot → rootfs 4종 → 검사 → 릴리스 **초안**. 커널은 약 20분이고 `build-kernel.sh`, `versions`, `patches/`가 그대로면 캐시를 쓴다.
- 새 버전을 낼 때: `build.yml`의 `TAG`와 `RELEASE.md`를 고치고 푸시한다 → 4절의 시험을 통과시킨다 → `gh release edit <태그> --draft=false`.
- **`TAG`를 올리지 않고 푸시하면 공개된 v3 파일을 덮어쓴다**(`--clobber`). 코드를 고치기 전에 `TAG`부터 바꾼다.
- 사용자는 2026-12-25에 다른 프로젝트(gta4xl)에서 무거운 빌드를 Actions 대신 로컬 서버에서 하라고 했다. 이 저장소에도 적용할지는 빌드 전에 확인한다. 서버는 x86이라 커널은 교차 빌드할 수 있지만 `build-rootfs.sh`는 그대로 돌지 않는다. 이 저장소를 서버에서 빌드해 본 적은 없다.
- 느린 노트북에서는 커널을 빌드하지 않는다.

## 4. QEMU 시험 (`s10plus-login`)

릴리스 이미지와 커널을 바꾸지 않고 `virt` 보드에서 부팅한다. UFS 대신 460GB USB 디스크를 쓰고, vendor·recovery에는 모조 펌웨어를 넣는다. 로그인은 키와 클릭을 보내서 한다.

다시 쓰려면 `.github/workflows/qemu.yml`에서:
- `gh run download 51601688747 -n rootfs-...`의 번호를 새 빌드의 run ID로 바꾼다. 빌드 중에 시작해도 기다린다.
- 지금 matrix에는 서버 두 개만 남아 있다. 데스크톱은 `{ de: desktop, kernel: modified, how: click }`, `{ de: desktop, kernel: verified, how: key }`를 넣는다.
- 시험용 모듈(`pci-host-generic`, `bochs`)은 run 51520802146의 artifact이고 **2027-03-24에 만료**된다. 그 뒤나 커널을 바꾼 뒤에는 커밋 `bacaf45`에 있는 `modules` 작업으로 다시 만든다.

v3 결과:

| 확인 | 결과 |
|---|---|
| 첫 부팅 펌웨어 복사와 재시작, 루트 확장, USB LAN, USB 시리얼 | 4종 모두 통과 |
| GNOME 로그인, 비밀번호 강제 변경, 화면 키보드 표시, 키링 | 데스크톱 2종 통과 |
| Docker·Samba·NFS를 **설치한 뒤** 동작, 정상 종료 | 서버 2종 통과 |

VM에서 `s10-bt-addr` 실패와 `degraded` 상태는 블루투스 장치가 없어서 나오는 정상 결과다. UFS, 폰 화면, 터치, GPU, Wi-Fi, 충전, USB PHY, DP, 센서, U-Boot의 실기 동작은 이 시험으로 알 수 없다.

## 5. 첫 실기 부팅에서 확인할 것

| 기능 | 확인 방법 | 예상 |
|---|---|---|
| U-Boot와 화면 | 볼륨 아래로 메뉴, 이어서 GNOME 화면 | 높음 |
| 커널, 용량 | `uname -r`, `df -h /` | 높음 |
| 펌웨어 복사 | `journalctl -b -1 -u s10-firstboot` | 높음. 모조 파일로만 시험함 |
| 터치, GPU, Wi-Fi | 직접 사용, `glxinfo -B`(mesa-utils)에 panfrost | 높음. omnipha가 S10+에서 확인 |
| Wi-Fi 복구 | `systemctl status beyond2lte-wifi-watchdog` | 같은 칩의 S10에서 약 1.5일에 두 번 멈춘 기록이 있음 |
| 블루투스 주소 | `bluetoothctl show`가 `43:75:B1:00:1F:AC`가 **아니어야** 함 | 모름. 주소 변경은 실기에서만 확인 가능 |
| USB 3 | `lsusb -t`에 5000M | 불확실. S10+에서는 480M까지만 확인됨 |
| DP | 모니터 연결. 소리는 원래 나오지 않음 | 불확실. S10e에서만 확인 |
| 센서 | `cat /sys/bus/iio/devices/*/name` | 반반 |
| 충전 상한 | `systemctl status s10-charge-limit`, 80%에서 멈추는지 | 모름. 이 저장소에서 만든 기능이고 `modified`에서만 동작 |

### 안 될 때
- 화면이 안 나오면 U-Boot 메뉴의 `Ubuntu, previous kernel`(verified)로 켠다. 이걸로 나오면 `patches/`(0001~0006) 쪽을 의심한다.
- 로그는 메뉴의 `Last kernel log`(ramoops)를 **먼저** 본다. 순정 리커버리나 TWRP가 시작하면 지워진다.
- PC의 USB에 꽂으면 시리얼 포트(CDC-ACM)로 로그인할 수 있다.
- 되돌리기는 Odin으로 순정 BL, AP, CP, CSC 플래시.

## 6. PC에 있는 파일

| 위치 | 내용 |
|---|---|
| `%USERPROFILE%\Downloads\S10plus-Ubuntu\v3` | U-Boot, `desktop-modified`(압축 푼 것 포함), `desktop-verified`. SHA256과 Odin MD5 확인함 |
| `%USERPROFILE%\Downloads\*_G975N*.zip` | 순정 펌웨어 `HXJ2`(BL, AP, CP, CSC). 복구에 필요하고 사용자 파일이므로 **지우지 않는다** |

- Odin은 `Downloads`와 바탕화면에서 찾지 못했다. 설치 전에 사용자에게 확인한다.
- C 드라이브는 거의 차 있다(8.9GB 남음). 압축을 더 풀기 전에 용량을 본다.
- 로컬 서버와 SMB 저장소의 주소는 이 공개 저장소에 적지 않는다. Claude 메모리의 `reference-smb-ssdraid-scratch`와 `feedback-builds-on-local-server`에 있다.

## 7. 사용자가 정한 것

- 답변은 항상 한국어로.
- 이미지는 `verified`와 `modified` 두 가지를 유지한다.
- LTE는 필요 없다. 소프트웨어 렌더링은 싫어한다(GPU 가속 필수).
- 루트 예약 용량은 작게, 충전 상한은 켠다.
- 비밀번호는 에이전트가 입력하지 않는다. 필요하면 사용자가 직접 한다.
- 커밋에는 개인 이메일 대신 저장소의 기존 noreply 주소를 쓴다: `git log -1 --format=%ae`.
- 태블릿(TB710FU, gta4xl)은 별개 프로젝트이니 건드리지 않는다. 연결된 기기가 S10+인지 먼저 확인한다.

## 8. 이미 알아낸 함정

- **`btmgmt`는 표준 입력이 `/dev/null`이면 끝나지 않는다.** systemd 서비스가 그렇다. 그래서 `s10-bt-addr`는 관리 소켓을 직접 쓴다. `btmgmt`로 되돌리지 않는다.
- 컨테이너(nspawn)에서는 블루투스 소켓을 만들 수 없다. `verify-image.sh`가 `s10-bt-addr` 실패를 예외로 두는 이유다.
- 센서 펌웨어는 순정 리커버리에서 꺼낸다. **TWRP를 먼저 설치하면 센서가 동작하지 않는다.** 리커버리에 펌웨어가 없으면 빈 `/usr/lib/firmware/brcm/bcm4775-shub.patch`가 남으므로, 순정으로 되돌린 뒤 이 파일을 지워야 다시 시도한다.
- 삼성 하이퍼바이저가 EL2를 차지해서 KVM **가상화**는 불가능하다. 여기서 KVM은 키보드·화면 원격 제어를 뜻한다.
- Docker, Samba, NFS는 이미지에 없다. `sudo apt install docker.io samba nfs-kernel-server`로 설치한다. 커널 옵션은 켜져 있다.
- `do-release-upgrade`로 26.04로 올리지 않는다. 안내 창은 꺼 두었다.
- `olddefconfig`는 의존성이 없는 옵션을 말없이 뺀다. 옵션을 추가하면 `build-kernel.sh`의 검사 목록에도 넣는다.
