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

## 9. EL2/uH 정적 분석 (2026-12-28, 실기 미검증)

SM-G975N `G975NKSU7HXJ2`의 `uh.bin`(빌드 문자열 `UH64_23d99e21 ... 08/18/2022_17:38`, ELF 로드 주소 `0x87000000`, 엔트리 `0x87001000`)을 정적으로 분석해 EL1→EL2 코드 실행까지 가는 체인을 찾았다. 아직 실기에서 실행해 보지는 않았고, 아래는 모두 정적 분석 결과다.

### 9.1 핵심 구조

- HVC 핸들러 `0x8701a1bc`: `x0 & ~0xfff == 0xc300c000`만 확인하고 앱 ID는 하위 8비트(`x0 & 0xff`)만 사용한다.
- 앱 디스패처 `0x8700b220`, 구조체 기준 `0x87043280`:
  - 핸들러 테이블: `base + 0x18 + 8*app`
  - 프리핸들러: `base + 0x58 + 8*app`
  - 명령 수: `base + 0x98 + 4*app`
  - 활성 바이트: `base + 0xb8 + 4*app`
- `app >= 8`이어도 거부하지 않는다. `0x8700b278`의 범위 검사는 로그만 찍고 `0x8700b318`부터 그대로 진행한다. 활성 바이트 검사도 로그만 찍고 진행한다.
- `app_id=30`이면 슬롯이 APP_INIT memlist와 겹친다:
  - 테이블 포인터 슬롯 `0x87043388` = memlist data 포인터
  - 명령 수 슬롯 `0x87043390` = memlist capacity (초기 5)
  - 활성 바이트 `0x870433b0` = APP_INIT one-time 플래그
  - 프리핸들러 슬롯 `0x870433c8` = 구조체 `+0x148` 리스트 헤드(부팅 시 자기 주소로 초기화됨)
- `app_id=30`의 command 0/1/4는 각각 memlist data의 8바이트 슬롯 `data+0`, `data+8`, `data+0x20`을 핸들러 주소로 사용한다(memlist 엔트리는 0x20바이트 간격).

### 9.2 APP_INIT으로 memlist 심기

- APP_INIT 앱 ID는 0, 핸들러 테이블은 `0x87042018` (부팅 시 `0x8700c938`으로 등록).
- APP_INIT command 2 = `0x8700ac40`: `[0x870433b0] == 0`일 때 guest `x2`(start)와 `x3`(size)가 모두 0이 아니면 `0x8700d224`로 memlist에 `(start,size)`를 추가한다.
- 부팅 초기화는 APP_INIT command 0만 호출하고 command 4(`0x8700a868`)를 호출하지 않으므로 one-time 플래그는 0으로 남는다.
- memlist는 부팅 시 `0x8700b1d0`에서 `0x8700d530`으로 초기화되어 data 포인터와 capacity 5를 갖는다.

### 9.3 임의 8바이트 쓰기

`0x870076f4`는 `x0=regs` 프레임을 받아 다음을 수행한다.

1. `x21 = [regs+0x10]` (guest `x2`), `x19 = [regs+0x18]` (guest `x3`), `x20 = [regs+0x20]` (guest `x4`)
2. `x22 = 0x87003050(x21)`. guest `x2=0`이면 `0x87003050(0)`이 0을 반환한다.
3. `0x87007780` 검증/로그 호출 (0 주소와 임의 값에서도 안전)
4. `str x20, [x19, x22]` → `x2=0`이면 `*(x3) = x4`
5. 정상 에필로그로 `0x8701a208`에 복귀

따라서 HVC `app_id=30, command=0, x2=0, x3=주소, x4=값`을 반복하면 EL2에서 임의의 8바이트를 쓸 수 있다.

### 9.4 EL2 코드 실행

- EL2 stage-1 페이지 테이블 루트: `TTBR0_EL2 = 0x87021000`
- `0x87042000` 페이지 L3 PTE: `0x87024210`, 초기값 `0x40000087042743` (RW, UXN)
- 같은 페이지를 `.text` 코드 페이지와 같은 속성으로 바꾸는 값: `0x870427c3` (RO, 실행 가능)
- `0x87042000` 페이지의 `0x87042150`~`0x87042fff`는 섹션 사이의 빈 공간이라 `0x87042300`에 셸코드를 둘 수 있다.
- TLB 무효화 루틴: `0x8701198c` (`isb; tlbi alle2is; dsb sy; ret`)

### 9.5 실행 순서

1. `HVC app=0, cmd=2, x2=0x870076f4, x3=0x8701198c` → entry0 `start=0x870076f4`, `size=0x8701198c`
2. `HVC app=0, cmd=2, x2=0x87042300, x3=1` → entry1 `start=0x87042300`
3. `HVC app=30, cmd=0, x2=0, x3=0x870433c8, x4=0` → 프리핸들러 슬롯을 0으로 지움
4. 셸코드 8바이트씩 `HVC app=30, cmd=0, x2=0, x3=0x87042300+8*i, x4=word`로 기록
5. `HVC app=30, cmd=0, x2=0, x3=0x87024210, x4=0x870427c3` → PTE를 RO/실행 가능으로 변경
6. `HVC app=30, cmd=1` → `0x8701198c`로 EL2 stage-1 TLB 전체 무효화
7. `HVC app=30, cmd=4` → `0x87042300` 셸코드 실행 (`x30=0x8701a208`이므로 `ret`로 정상 복귀)

프리핸들러 슬롯(`0x870433c8`)은 부팅 시 `0x8700c39c`가 자기 주소로 초기화하므로, command가 0이 아닌 호출 전에 반드시 0으로 지워야 한다. 이 리스트를 다른 RKP/명령 경로가 쓰기 전에만 이 방법을 써야 한다.

### 9.6 PoC 셸코드 (0x87042300)

```asm
movz x1, #0x1337
movk x1, #0x1337, lsl #16
movk x1, #0x1337, lsl #32
movk x1, #0x1337, lsl #48
str  x1, [x0]     // HVC 프레임의 saved x0를 덮어씀
ret
```

인코딩: `0xD28266E1, 0xF2A266E1, 0xF2C266E1, 0xF2E266E1, 0xF9000001, 0xD65F03C0`

HVC 복귀 후 EL1의 `x0`가 `0x1337133713371337`이면 체인이 성공한 것이다.

### 9.7 다음 작업

- 실기에서 위 HVC 순서를 실행하는 EL1 커널 모듈/테스트 하네스 작성 (현재는 기기가 없어 동적 검증 불가).
- `0x870433c8` 리스트나 `ctx+0x148`을 영구히 훼손하지 않도록, PTE 변경 후에는 즉시 셸코드로 분기하는 짧은 체인으로 유지.
- 정적 가정: APP_INIT one-time 플래그 `0x870433b0`은 0, `ctx+0x2a0`(0x87043520) 추적 구조체는 0, `ctx+0x148` 리스트 헤드는 부팅 시 자기 주소로 초기화됨. 실기에서 덤프/검증이 필요하다.
- 장기적으로는 EL2 셸코드에서 `SCTLR_EL2`/uH 상태를 정리해 mainline Linux의 KVM hyp 또는 커스텀 EL2 handoff로 넘기는 방법을 설계해야 한다. 표준 `kexec`만으로는 예외 수준이 EL2로 올라가지 않는다.

## 10. EL1→EL2 kexec 핸드오프 설계 (정적 분석, 실기 미검증)

### 10.1 현재 커널 설정에서 빠진 것

`versions`에 고정된 커널은 `omnipha/linux-samsung-s10-exynos9820`의 `bc3534d15a9bcc14dc92f14a38ff690392669df4`(7.3.8)이고, `beyond2lte_defconfig`에는 아래가 없다.

- `CONFIG_VIRTUALIZATION` / `CONFIG_KVM` 없음
- `CONFIG_KEXEC` / `CONFIG_KEXEC_FILE` 없음
- `CONFIG_ARM64_HW_AFDBM` 없음(KVM 필수는 아니지만 dirty-log 성능에는 유리)
- `CONFIG_KEXEC_SIG_FORCE`는 켜지 않는다. 서명 없는 자체 빌드 `Image`를 `kexec_file_load`로 넣을 예정이므로 `CONFIG_KEXEC_SIG`/`KEXEC_IMAGE_VERIFY_SIG` 관련 강제 검증은 피한다.

최소 추가 설정은 `CONFIG_VIRTUALIZATION=y`, `CONFIG_KVM=y`, `CONFIG_KEXEC=y`, `CONFIG_KEXEC_FILE=y`다. KVM은 arm64에서 VHE/nVHE와 GICv2 `vgic-v2.o`를 별도 Kconfig 없이 함께 빌드한다. `CONFIG_ARM64_VHE`는 7.x Kconfig에 없고 하드웨어 capability(`ID_AA64MMFR1_EL1.VH`)로 런타임 결정된다.

### 10.2 이 기기의 VHE 가능성

저장소 문서 `Documentation/beyond2lte/cpu-features-479.md`의 실측값:

- Cortex-A55(A55, CPU0): `ID_AA64MMFR1_EL1 = 0x10212122` → `VH = 1`
- Mongoose M4(CPU6/7): `ID_AA64MMFR1_EL1 = 0x10211102` → `VH = 1`

따라서 새 커널을 EL2에서 부팅하면 `head.S`의 `init_el2` 이후 `__primary_switched → finalise_el2()`가 `HVC_FINALISE_EL2`를 통해 VHE(`HCR_EL2.E2H=1`)로 승격할 수 있다. 이 경우 KVM 호스트 커널은 EL2에서 동작한다. VHE를 끄거나 실패하면 nVHE로 남아 EL1 커널 + EL2 KVM hyp 구조로도 동작할 수 있다.

GIC는 DTS상 GICv2(`arm,cortex-a15-gic`)이고 KVM의 `vgic-v2`가 이를 지원한다. 단, DTS `timer` 노드에 "Hypervisor Virtual Timer interrupt is not wired to GIC" 주석이 있으므로 VHE KVM의 `kvm_timer_hyp_init()`가 요구하는 물리/가상 타이머 IRQ(특히 `info->physical_irq`)가 실제로 올라오는지 실기에서 `vgic-v2` 프로브와 함께 반드시 확인해야 한다. `CNTFRQ_EL0` 미설정 문제는 DTS `clock-frequency = <26000000>`으로 커널이 보정한다.

### 10.3 현재 EL1 커널의 kexec 경로와 문제

arm64 `kernel_kexec()`는 다음 순서다.

1. `kernel_restart_prepare("kexec reboot")`
2. `migrate_to_reboot_cpu()`로 재부팅 CPU 고정
3. `machine_shutdown()` → `smp_shutdown_nonboot_cpus(reboot_cpu)`로 보조 CPU 오프라인(PSCI CPU_OFF)
4. `machine_kexec(kexec_image)`:
   - `num_online_cpus() > 1`이거나 stuck CPU가 있으면 `BUG_ON`
   - `local_daif_mask()`
   - `kimage->head & IND_DONE`이면 in-place 경로: `cpu_soft_restart(is_hyp_nvhe(), kimage->start, kimage->arch.dtb_mem, 0, 0)`
   - 아니면 relocation 경로: `if (is_hyp_nvhe()) __hyp_set_vectors(kimage->arch.el2_vectors);` 후 `arm64_relocate_new_kernel`

`cpu_soft_restart()`는 `SCTLR_EL1` MMU를 끄고,
- `el2_switch=0`이면 새 커널 entry로 EL1에서 `br`
- `el2_switch=1`이면 `x0=HVC_SOFT_RESTART, x1=entry, x2=dtb, x3=0, x4=0`으로 `hvc #0`

relocation 경로도 `x27 = kimage->arch.el2_vectors`가 0이 아니면 `HVC_SOFT_RESTART`를 호출하고, 0이면 EL1에서 새 커널로 `br`한다.

문제는 현재 커널이 uH 아래 EL1에서 부팅되어 `__boot_cpu_mode[0..1] = BOOT_CPU_MODE_EL1`이므로 `is_hyp_nvhe()`가 **false**라는 점이다. 즉 지금 kexec를 켜기만 하면 새 커널을 EL1로 띄워 KVM은 여전히 불가능하다. `is_hyp_mode_available()`은 두 CPU 모드 값이 모두 `BOOT_CPU_MODE_EL2(0xe12)`일 때만 참이다.

### 10.4 EL2 핸드오프 방식

권장안은 arm64 kexec에 작은 패치를 넣어 "EL2 handoff 강제" 플래그를 두는 것이다.

1. EL1 모듈이 앞서 찾은 HVC OOB 체인으로 EL2에 상주 stub을 설치한다.
2. 모듈이 `/sys`/module param 등으로 `arm64_kexec_el2_handoff=1`을 세운다.
3. `machine_kexec_post_load()`와 `machine_kexec()`의 `is_hyp_nvhe()` 판단을 이 플래그와 OR한다.
   - relocation 경로를 위해 `kimage->arch.el2_vectors`는 0이 아니어야 한다. `trans_pgd_copy_el2_vectors()`를 그대로 호출해도 되고, EL2 stub이 벡터 설치 HVC를 무시한다면 더미 non-zero 값이어도 된다.
   - `__hyp_set_vectors`는 HVC_SET_VECTORS를 우리 stub으로 보내므로 stub이 정상 응답해야 한다.
4. EL1에서 `kexec_file_load(Image, cmdline)`로 새 `Image`와 DTB를 물리 메모리에 적재한 뒤 `reboot(LINUX_REBOOT_CMD_KEXEC)`를 호출한다.
5. `machine_shutdown()`이 보조 CPU를 모두 내리고, 마지막 CPU가 `HVC_SOFT_RESTART`로 EL2 stub에 들어온다.
6. EL2 stub은 `x1=새 커널 entry`, `x2=새 DTB`를 받아 EL2 상태를 초기화하고 새 커널 entry로 EL2 진입한다.

`__boot_cpu_mode` 두 값을 임시로 `0xe12`로 바꾸는 방법도 가능하지만, `is_hyp_mode_available()`을 다른 코드(KVM 초기화, hibernate, SDEI, fp/simd 등)도 함께 믿게 되므로 kexec 직전 외에는 쓰지 않는 전용 플래그 패치가 안전하다.

### 10.5 상주 EL2 stub 요구사항

- uH는 `0x87000000`(엘프 로드), `0x87044000` 스택, `0x87100000` `UH_LOG`를 쓰고, DTS `reserved-memory`의 `el2_code@87000000`이 `0x87000000..0x871fffff` 2MB를 `no-map`으로 예약한다. 따라서 이 범위는 kexec 이후에도 새 커널이 덮어쓰지 않는다. 상주 stub/벡터/스택을 여기에 둔다.
- 다만 이 영역은 EL1 커널의 선형 매핑에 없고 EL2에서만 접근 가능하다. 초기 EL2 코드 실행은 앞서 설계한 것처럼 별도 VA(예: `0x87180000`) PTE를 EL1이 할당한 정규 페이지로 잠시 매핑해 실행하고, 그 코드가 스스로 identity 물리 주소(예: `0x87190000`)로 복사한 뒤 D-cache clean/I-cache invalidate, PTE를 RO+X(`0x871907c3`)로 변경, `tlbi`, `vbar_el2=0x87190000`을 수행하게 한다. 최종 stub은 반드시 `VA == PA`인 identity 주소에 있어야 `SCTLR_EL2.M=0`으로 끈 직후에도 계속 실행된다.
- HVC 벡터는 lower EL AArch64 Synchronous offset `0x400`에 둔다.
  - `HVC_SET_VECTORS (x0=0)`: 우리 stub을 유지하거나 요청대로 `VBAR_EL2`를 설정하고 `x0=0; eret`
  - `HVC_SOFT_RESTART (x0=1)`: `entry=x1`, `dtb=x2`로 보고 최종 점프
  - `HVC_RESET_VECTORS (x0=2)`: `x0=0; eret` 정도로 응답
  - 모르는 HVC는 `x0=HVC_STUB_ERR(0xbadca11); eret`
- 최종 점프 전 상태:
  - `x0 = dtb`, `x1 = x2 = x3 = 0`
  - `PSTATE = EL2h`, `DAIF` 모두 마스크
  - `SCTLR_EL2`: `M=0`(MMU off), `C=0`(D-cache off), `I=0` 또는 off, `EE=0`(little endian). 새 커널 진입 요구사항은 MMU off, D-cache off
  - `HCR_EL2`: `E2H=0` 등 최소 상태(`init_kernel_el`이 곧 `HCR_HOST_NVHE_FLAGS|HCR_ATA`로 다시 씀)
  - `TLBI ALLE2`, `DSB SY`, `ISB`, 필요하면 `IC IALLU`로 새 커널 이미지의 stale I-cache 제거(kexec relocation 경로는 이미 `ic iallu`를 하지만 in-place 경로는 별도 보장이 없음)
  - `CNTVOFF_EL2=0`/`CNTHCTL_EL2` 정리(새 커널 `init_el2_timers`가 다시 설정)
  - `SP_EL2`, `SP_EL1`은 예약 영역의 안전한 스택으로 설정
- kexec `Image`와 DTB는 `machine_kexec_post_load()`/relocation 코드가 PoC까지 clean 하므로, EL2 stub은 캐시 flush를 새로 할 필요는 없지만 I-cache stale 방지는 수행하는 편이 안전하다.

### 10.6 새 커널로 넘긴 뒤

- 새 커널 `head.S`가 `CurrentEL == EL2`를 보고 `init_kernel_el → init_el2`를 수행한다.
- primary는 `BOOT_CPU_MODE_EL2`를 기록하고 EL1로 ERET한 뒤, `finalise_el2()`에서 `HVC_FINALISE_EL2`로 VHE로 승격한다. 이 기기는 `VH=1`이므로 VHE 호스트가 되어 `is_kernel_in_hyp_mode()`가 참이 된다.
- PSCI는 DTS상 `method = "smc"`다. PSCI 스펙/TF-A 기준으로 `SCR_EL3.HCE=1`(HVC를 쓰려면 필요)이면 `CPU_ON`으로 깨어난 보조 CPU의 첫 non-secure EL은 EL2이고 `SP_EL2`/`EL2h`로 진입한다. 새 커널 `secondary_entry`도 EL2에서 시작해 같은 `init_kernel_el`을 타고 `__boot_cpu_mode` 두 값을 EL2로 채운다.
- 실기 검증 시 처음에는 새 커널 cmdline에 `maxcpus=1`을 넣고 부팅해 VHE/KVM 초기화를 본 뒤, 핫플러그로 CPU1을 올려 PSCI EL2 진입과 per-CPU KVM hyp 초기화를 확인한다.
- kexec 전 현재 커널은 `maxcpus=1`로 부팅하거나 `machine_shutdown()`의 CPU 오프라인 경로를 그대로 태워야 한다. `machine_kexec()`는 보조 CPU가 온라인이면 BUG_ON이다.

### 10.7 다운스트림/RKP 포팅 결론

- **다운스트림 커널에서 취약점을 실행할 필요는 없다.** 이 취약점은 Samsung 드라이버가 아니라 순수 `HVC` ABI(APP_INIT app 0 cmd 2 + OOB app 30)만 사용한다. mainline EL1 커널 모듈에서 인라인 어셈블리로 `hvc #0`을 보내고 `x0..x4`를 제어하면 되며, `uh_call` 래퍼는 몇 줄이면 된다. mainline은 PSCI를 SMC로 쓰고 KVM도 아직 없어 HVC를 다른 용도로 쓰지 않으므로 충돌도 적다.
- **RKP 포팅은 익스플로이트에 필요 없다.** 우리 체인은 RKP app 2(`0x8701d120` 핸들러)를 전혀 호출하지 않는다. `APP_INIT`과 OOB app 30만 쓰므로 RKP 서비스/드라이버를 mainline에 이식할 이유가 없다.
- 만약 RKP 클라이언트를 이식한다면 `uh_call` HVC 래퍼와 `rkp.h` 상수 정도는 쉽지만, Samsung의 커널 보호 연동(페이지 테이블/RO 메모리 등록, S5/EL3와의 핸드셰이크, dynamic load, 사용자 공간 RKP 에이전트, downstream 보안 드라이버)은 mainline 메모리 레이아웃·KASLR·KVM과 충돌하고 이식 난이도가 높으며, EL2를 우리가 장악할 계획에는 오히려 방해가 된다. 필요하면 참고/테스트용으로만 다운스트림을 쓰고, 실제 경로는 mainline EL1 + EL2 stub으로 가는 것이 맞다.

## 11. 실기 EL2 스모크 테스트 경로 (`el2-test` 브랜치)

프로덕션 `s10plus` 릴리스와 분리해 `el2-test` 브랜치와 `.github/workflows/el2test.yml`을 추가했다. 이 워크플로는 U-Boot를 다시 굽지 않고, 기존 U-Boot의 `Ubuntu, previous kernel` 메뉴 엔트리(`/boot/s10/Image.prev` + `prev.dtb`)로 부팅하는 최소 initramfs 테스트 커널을 만든다.

- `build-el2test.sh`: 고정 커널 소스(`versions`)를 받아 `drivers/misc/el2test.c`를 추가하고, `CONFIG_KVM`, `CONFIG_VIRTUALIZATION`, `CONFIG_KEXEC`, `CONFIG_KEXEC_FILE`, `CONFIG_BLK_DEV_INITRD`, `CONFIG_INITRAMFS_SOURCE`를 켜서 `Image`와 DTB를 빌드한다.
- `el2test/el2test.c`: late_initcall 뒤 3초 후 자동으로 아래 체인을 시도하고 결과를 `KERN_EMERG`로 폰 화면에 출력한다.
  1. APP_INIT app 0 cmd 2로 memlist 6개 추가(capacity 5→10)
  2. app 30 cmd 0으로 프리핸들러 `0x870433c8`을 0으로 제거
  3. EL1이 할당한 페이지에 `0x1337133713371337`을 반환하는 EL2 셸코드를 작성하고 `flush_icache_range()` 수행
  4. `0x87024c00`의 PTE를 해당 페이지 물리주소 | `0x7c3`으로 변경
  5. app 30 cmd 4(`0x87011984` DSB; RET) → cmd 1(`0x8701198c` TLBI ALLE2IS) → cmd 8(0x87180000 EL2 셸코드)
  6. 반환된 `x0`가 `0x1337133713371337`이면 `EL2TEST: PASS EL2 code execution`
  7. 끝나면 PTE를 원래 값(`0x40000087180743`)으로 복원하고 페이지 해제
- `el2test/init.c`, `el2test/mkcpio.py`: static PID 1과 cpio initramfs 생성. 부팅 후 콘솔을 잡고 화면에 로그가 남게 한다.
- 아티팩트 `s10plus-el2test`: `boot/s10/Image.prev`, `boot/s10/prev.dtb`, `install-el2test.sh`, `restore-el2test.sh`, `el2test.config`, `EL2TEST-README.md`, `SHA256SUMS`.

실기 절차:

1. GitHub Actions `el2test` 아티팩트를 폰으로 복사
2. 폰에서 `sudo sh install-el2test.sh` (기존 `Image.prev`/`prev.dtb`는 `*.orig`로 백업)
3. 재부팅 중 볼륨 아래로 U-Boot 메뉴 → `Ubuntu, previous kernel`
4. 폰 화면에서 `EL2TEST: PASS EL2 code execution` 확인
5. 다시 부팅해 일반 `Ubuntu` 엔트리 사용, 필요하면 `sudo sh restore-el2test.sh`

이 테스트가 통과하면 다음 단계는 marker 셸코드를 상주 EL2 stub으로 교체하고 kexec EL2 핸드오프를 붙이는 것이다.

## 12. 오딘 직행 EL2 테스트 이미지 + 화면 색상 바 (`el2-test`, d54583b82)

- `build-el2test.sh`가 테스트 커널/DTB에 더해 테스트 U-Boot(`boot.img`)와 vbmeta, 64 MiB ext4 페이로드(`cache.img` 또는 `recovery.img`)를 만들어 오딘 AP용 `odin/s10plus-el2test-cache.tar.md5`와 `odin/s10plus-el2test-recovery.tar.md5`를 생성한다.
- 테스트 U-Boot 환경(`el2test/exynos-mobile.env`)은 `EL2 test (Odin image)` 메뉴를 추가한다. `cache` 파티션의 `/Image`+`/prev.dtb`를 먼저 읽고, 없으면 `recovery`를 시도한다. 일반 Ubuntu 메뉴와 체인은 그대로 둔다.
- 테스트 부팅 인자: `console=tty0 loglevel=4 pstore.compress=none maxcpus=1 exynos9820_decon.disable=1`. `maxcpus=1`로 보조 CPU를 올리지 않고, 테스트 지연 작업도 `schedule_delayed_work_on(0, ...)`로 CPU0에 고정한다(커밋 `a0970aaf5`). `exynos9820_decon.disable=1`로 네이티브 DECON 대신 `simpledrm`이 U-Boot 프레임버퍼(`0xca000000`)를 유지하게 한다.
- `el2test/el2test.c`가 `/proc/el2test`에 `stage result`를 노출하고, `/init`이 `/dev/fb0`에 8색 바, 7단계 진행 세그먼트, 하단 상태 띠(호박=대기/실행, 초록=PASS, 빨강=FAIL, 자홍=상태 없음)를 그린다.
- 실기 테스트: 오딘 AP에 `s10plus-el2test-cache.tar.md5`를 플래시하고 재부팅 중 볼륨 아래 → U-Boot 메뉴 `EL2 test (Odin image)` 선택. `cache` 변형이 안 되면 `recovery` 변형 사용(기존 recovery/TWRP 덮어씀 주의).
- 빌드 워크플로 실행: 52215621657 (`maxcpus=1` + CPU0 고정, 성공). 아티팩트 `s10plus-el2test` 검증 완료:
  - `odin/s10plus-el2test-cache.tar.md5` (36,085,876 bytes), `odin/s10plus-el2test-recovery.tar.md5` (36,085,879 bytes); SHA256 `f678292c...` / `b4697bc0...`
  - 각 tar은 `boot.img` (U-Boot, 962,576 bytes), `vbmeta.img`, 64 MiB ext4 sparse 페이로드(`cache.img`/`recovery.img`) 포함
  - `boot.img`에 `EL2 test (Odin image)`/`s10_el2_boot`/`exynos9820_decon.disable=1` 포함 확인, sparse 확장 시 ext4 magic `53ef` 및 EL2TEST 문자열 확인, SHA256SUMS 일치
- 실기 테스트는 아직 미실행. 오딘 AP에 cache 변형 플래시 → 재부팅 중 볼륨 아래 → `EL2 test (Odin image)` 선택 → 초록 하단 띠/7개 초록 세그먼트와 `EL2TEST: PASS EL2 code execution` 확인 필요.
