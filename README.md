# Galaxy S10+ (beyond2lte)용 Ubuntu 24.04, 메인라인 커널

대상: SM-G975N(한국, Exynos 9820). 용도: 항상 전원에 꽂아 두는 USB KVM / NAS.

| 구성 | 출처 |
|---|---|
| 커널 7.3.8 | [omnipha/linux-samsung-s10-exynos9820](https://github.com/omnipha/linux-samsung-s10-exynos9820): S10+ 실기(8GB, 12GB)에서 개발 + `patches/` + NAS·KVM용 드라이버 |
| USB 3·허브 수정, DisplayPort, 센서 드라이버 (`patches/0002`~`0006`) | [pulpoff/linux-beyond0lte](https://github.com/pulpoff/linux-beyond0lte): S10e 실기에서 개발, S10+ 핀과 센서 값으로 맞춤 |
| U-Boot | [chiffathefox/u-boot](https://github.com/chiffathefox/u-boot) + `uboot/exynos-mobile.env` |
| Ubuntu 24.04 | `build-rootfs.sh` (debootstrap): `desktop`(GNOME) 또는 `server` |

버전은 `versions`에 고정돼 있습니다. 이 브랜치에 푸시하면 GitHub Actions가 빌드하고, 검사를 통과한 파일만 릴리스 초안에 올립니다.

## 두 가지 이미지

| | `verified` | `modified` |
|---|---|---|
| 커널 | omnipha 커널 그대로(NAS·KVM용 드라이버 옵션만 켬) | 같은 커널 + `patches/` |
| USB 2, 화면, 터치, GPU, Wi-Fi, 영상 코덱 | O | O |
| PD 허브에서 호스트 전환, 충전 상한, 일반 충전기 전류 제한 | X | O |
| USB 3와 허브 수정, DisplayPort, 센서 | X | O |
| U-Boot 메뉴 `Ubuntu, previous kernel` | 없음 | `verified` 커널로 켬 |

`verified`의 커널은 다른 개발자가 S10+에서 확인한 소스입니다. `modified`는 그 위에 S10e에서 확인된 코드를 합친 것이라 이 조합으로 확인된 적이 없습니다.

## 상태

**이 저장소의 이미지는 실제 폰에서 부팅해 본 적이 없습니다.** 아래 "실기 확인"은 omnipha가 자신의 S10+(SM-G975F)에서 같은 커널로 확인했다고 적은 것이고, "S10e에서 확인"은 pulpoff가 S10e에서 확인한 코드를 이 커널로 옮긴 것입니다(S10+에서는 미확인).

`modified` 기준:

| 기능 | 상태 |
|---|---|
| 화면, 밝기, 터치 / GPU 가속(panfrost) / Wi-Fi / PD 9V 충전 / USB 2 호스트 | 실기 확인 |
| 영상 코덱(MFC) | 실기 확인 |
| 블루투스, 스피커, 마이크 | 일부만 확인 |
| USB 3(5Gbps), USB 허브·독 | S10e에서 확인 |
| DisplayPort 출력(USB-C, 1080p120까지) | S10e에서 확인. 소리는 나오지 않음 |
| PD 허브에서 호스트 전환, 일반(비PD) 충전기 전류 제한 | S10e에서 확인 |
| 충전 상한(75~80%) | 이 저장소에서 추가, 미확인 |
| 센서(가속도·조도·근접·나침반 방위) | S10e에서 확인. 펌웨어는 첫 부팅에서 순정 리커버리에서 꺼내므로 TWRP를 먼저 설치하면 동작하지 않음 |
| Docker, LXC 컨테이너 | 커널 옵션 켬 |
| 절전(suspend), LTE | 없음 |
| KVM 가상화 | 불가능: 삼성의 하이퍼바이저가 EL2를 차지하고 리눅스를 EL1로 부팅 |

**USB 3와 DP를 같이 쓸 때**: 기본은 USB 3를 유지하는 2레인(핀 D)입니다. 4K60이 필요하면 `/boot/s10/bootargs.env`의 커널 인자에 `max77705_typec.dp_four_lanes=1`을 넣습니다. 이때 USB는 2.0 속도로 내려갑니다. DP만 끄려면 `max77705_typec.dp_altmode=0`.

## 설치

**폰의 데이터가 모두 지워지고 Knox가 영구히 꺼집니다**(삼성페이, 보안 폴더 사용 불가).

1. 순정 펌웨어 4종(BL, AP, CP, CSC)을 PC에 받아 둡니다. 되돌릴 때 필요합니다.
2. 부트로더 언락: 설정 → 휴대전화 정보 → 소프트웨어 정보 → 빌드번호 7번 → 개발자 옵션 → **OEM 잠금 해제**. 전원을 끄고 볼륨 아래 + 빅스비를 누른 채 PC에 USB를 연결하고, 볼륨 위를 길게 눌러 해제합니다. 폰이 초기화됩니다.
3. 안드로이드를 한 번 켜서 Wi-Fi에 연결하고, OEM 잠금 해제가 켜진 채 회색인지 확인합니다.
4. 릴리스에서 `s10plus-uboot.tar.md5`와 `s10plus-ubuntu-desktop-modified.tar.md5.xz`(또는 `-verified`, 화면이 필요 없으면 `server`)를 받고, `.xz`는 7-Zip으로 풉니다.
5. 다운로드 모드 → Odin → 옵션에서 **Auto Reboot 끄기**, Re-Partition은 꺼진 그대로 → AP에 `s10plus-ubuntu-*.tar.md5` → Start.
6. 다운로드 모드로 다시 들어가 AP에 `s10plus-uboot.tar.md5` → Start.
7. 볼륨 아래 + 전원을 길게 눌러 재시작합니다. 첫 부팅에서 폰에 남아 있는 vendor·recovery 파티션의 Wi-Fi·블루투스·센서 펌웨어를 복사하고 한 번 더 재시작합니다.

로그인은 `ubuntu` / `ubuntu`이고 처음에 비밀번호를 바꾸게 합니다. 루트 파일 시스템은 첫 부팅에서 남은 용량 전체로 늘어납니다.

## 문제가 생기면

- **U-Boot 메뉴**: 켜질 때 볼륨 아래. `Ubuntu, previous kernel`은 `modified` 이미지에 함께 든 `verified` 커널로 켭니다(화면이 안 나올 때). `Ubuntu, verbose`는 커널 메시지를 화면에 보이고, `Last kernel log`는 직전 커널의 로그(ramoops)를 보여 줍니다.
- **PC의 USB 포트에 연결**: 시리얼 포트(CDC-ACM)가 생기고 로그인할 수 있습니다.
- **부팅된 뒤**: `journalctl -b -1`, 커널 패닉은 `/var/lib/systemd/pstore`.
- 순정 리커버리와 TWRP로는 ramoops를 읽을 수 없습니다. 삼성 커널이 시작할 때 그 메모리를 지웁니다.
- 커널 인자 바꾸기: `/boot/s10/bootargs.env`에 `s10_args=...` 한 줄.
- 충전 상한: `/etc/s10/charge-limit.conf`.
- `do-release-upgrade`로 다음 Ubuntu 버전으로 올리지 마세요. 커널과 부팅 구성이 이 이미지 전용이라 확인된 적이 없습니다.

**순정 복구**: 다운로드 모드에서 Odin으로 BL, AP, CP, CSC를 모두 플래시합니다. 다운로드 모드는 U-Boot와 무관하게 볼륨 키로 들어갑니다.
