# S10+ EL2 탈취 스모크 테스트 (오딘 직행 이미지 + 화면 색상 바)

정적 uH 분석을 실기에서 확인하는 첫 단계입니다. 이 아티팩트에는 **오딘(AP)에 바로 넣어 플래시할 수 있는 tar.md5 이미지**와 화면 디버깅용 색상 바/진행 표시가 들어 있습니다. 정상 Ubuntu 부팅(`Image`, DTB, `bootargs.env`)은 건드리지 않습니다.

## 아티팩트 구성

- `odin/s10plus-el2test-cache.tar.md5`
  - `boot.img`: EL2 테스트 메뉴가 추가된 U-Boot
  - `vbmeta.img`: 검증 비활성화 vbmeta
  - `cache.img`: 테스트 커널(`Image`) + DTB(`prev.dtb`)가 든 64 MiB ext4 (sparse) 이미지
  - **권장**: 기존 `recovery`/TWRP 파티션을 건드리지 않음
- `odin/s10plus-el2test-recovery.tar.md5`
  - 같은 구성이지만 테스트 커널을 `recovery.img`로 넣음
  - `cache` 이미지가 오딘에서 무시되거나 실패할 때의 대체용
  - **주의**: `recovery` 파티션(기존 순정 리커버리/TWRP)을 덮어씀. 필요하면 나중에 원래 이미지를 다시 플래시해야 함
- `boot/s10/Image.prev`, `boot/s10/prev.dtb`: 예전처럼 `/boot/s10`에 직접 설치하는 방식용 테스트 커널/DTB
- `install-el2test.sh`, `restore-el2test.sh`: 예전 수동 설치/복구 스크립트
- `el2test.config`: 커널 설정
- `el2test-uboot-initial-env`: 테스트 U-Boot 기본 환경 확인용
- `EL2TEST-README.md`, `SHA256SUMS`

테스트 커널에는 `CONFIG_KVM`, `CONFIG_VIRTUALIZATION`, `CONFIG_KEXEC`, `CONFIG_KEXEC_FILE`도 켜져 있어 다음 단계 구성이 이 커널에서 컴파일되는지도 함께 확인합니다.

## 방법 1: 오딘 직행 (권장)

1. 폰을 다운로드 모드로 넣고 오딘을 엽니다.
2. **AP** 칸에 `s10plus-el2test-cache.tar.md5`를 선택합니다.
   - 옵션은 기존처럼 Re-Partition 끄기, 나머지는 기본값(필요하면 Auto Reboot 끄고 직접 재부팅)으로 두면 됩니다.
3. **Start** 후 PASS가 나오면 재부팅합니다.
4. U-Boot가 도는 동안 **볼륨 아래**를 눌러 메뉴를 열고 **`EL2 test (Odin image)`**를 선택합니다.
   - 일반 부팅 기본값은 그대로 `Ubuntu`라서, 아무것도 누르지 않으면 기존 Ubuntu로 부팅됩니다.
   - 테스트 U-Boot는 `cache` 파티션의 `/Image`+`/prev.dtb`를 먼저 찾고, 없으면 `recovery`도 시도합니다.
5. 약 3초 뒤 자동으로 EL2 체인이 실행되면서 화면에 색상 바와 로그가 표시됩니다.

`cache` 이미지로 `EL2 test image loaded from ...` 메시지가 안 나오거나(오딘이 `cache.img`를 플래시하지 않은 경우) 테스트가 시작되지 않으면 `s10plus-el2test-recovery.tar.md5`를 대신 사용하면 됩니다.

### 되돌리기

- 재부팅 후 U-Boot 메뉴에서 **Ubuntu**를 고르면 기존 Ubuntu가 그대로 부팅됩니다.
- 테스트용 U-Boot를 원래 U-Boot로 되돌리려면 기존 릴리스의 `s10plus-uboot.tar.md5`를 오딘 AP로 다시 플래시하면 됩니다.
- `recovery` 변형을 사용했다면 기존 `recovery`(순정 리커버리/TWRP) 이미지를 다시 플래시해야 그 파티션이 복구됩니다. `cache` 변형은 `cache` 파티션만 덮어씁니다.

## 방법 2: 예전 수동 설치 (참고)

이미 Ubuntu가 부팅되는 상태라면 `boot/s10/Image.prev`와 `boot/s10/prev.dtb`를 폰으로 복사하고:

```sh
sudo sh install-el2test.sh
```

재부팅 후 U-Boot 메뉴에서 `Ubuntu, previous kernel`을 선택합니다. 이 경우 테스트 커널은 일반 `s10_args`로 부팅되며, 화면 색상 바를 위해 U-Boot 명령줄에 `exynos9820_decon.disable=1`이 자동으로 들어가지는 않습니다.

## 화면 색상 바 보는 법

테스트 U-Boot는 테스트 커널에 다음 인자를 넘깁니다.

```text
console=tty0 loglevel=4 pstore.compress=none maxcpus=1 exynos9820_decon.disable=1
```

- `maxcpus=1`: 메인라인 커널이 보조 CPU를 올리지 않게 해서 EL2 테스트가 CPU0에서만 실행되게 합니다. 테스트 모듈의 지연 작업도 `schedule_delayed_work_on(0, ...)`으로 CPU0에 고정돼 있습니다.
- `exynos9820_decon.disable=1`: 네이티브 DECON 드라이버 대신 `simpledrm`이 U-Boot가 남긴 프레임버퍼(0xca000000)를 계속 쓰게 합니다. 최소 initramfs의 `/init`이 `/dev/fb0`에 직접 그립니다.

화면 구성:

```text
┌─────────────────────────────────────────────┐
│ 상단 1/3: 커널 + EL2TEST 로그 텍스트        │
├─────────────────────────────────────────────┤
│ 색상 바 8개:                                │
│   흰색 노랑 청록 초록 자홍 빨강 파랑 검정   │
├─────────────────────────────────────────────┤
│ 진행 세그먼트 7개 (단계 1~7)                │
├─────────────────────────────────────────────┤
│ 하단 상태 띠                                │
└─────────────────────────────────────────────┘
```

진행 세그먼트는 `/proc/el2test`의 `stage` 값에 따라 채워집니다.

| 단계 | 내용 |
|---|---|
| 1 | 테스트 작업 시작 |
| 2 | APP_INIT memlist 6개 append 완료 |
| 3 | app 30 pre-handler 슬롯 clear 완료 |
| 4 | EL2 셸코드 페이지 준비 완료 |
| 5 | PTE 쓰기 + DSB + TLBI 완료 |
| 6 | HVC 점프 후 EL1 복귀 |
| 7 | 최종 결과 확정 |

색 의미:

- **하단 상태 띠**
  - 주황(호박색): 실행 중/대기
  - 초록: `PASS EL2 code execution`
  - 빨강: 실패 (진행 세그먼트에서 빨간 세그먼트가 실패한 단계)
  - 자홍: `/proc/el2test`가 없음 (테스트 모듈이 안 올라온 잘못된 커널)
- **진행 세그먼트**
  - 실행 중: 완료한 단계까지 하늘색
  - 성공: 7개 모두 초록
  - 실패: 실패한 단계까지 초록, 실패 단계는 빨강, 이후는 어두운 회색

색상 바 자체는 화면이 살아 있고 framebuffer 출력이 동작하는지 확인하는 용도입니다.

## 예상 로그

상단 텍스트에 다음 줄들이 보이면 성공입니다.

```text
EL2TEST: start on CPU0
EL2TEST: APP_INIT memlist seed sent (6 entries, cap should be 10)
EL2TEST: pre-handler slot 0x870433c8 cleared
EL2TEST: shellcode page vaddr=... pa=... pte=...
EL2TEST: PTE installed, DSB and TLBI issued; jumping to 0x87180000
EL2TEST: returned from EL2, x0=1337133713371337 (expect 1337133713371337)
EL2TEST: PASS EL2 code execution
EL2TEST: done; initramfs /init keeps the console open
```

마지막에 초록 하단 띠와 7개 초록 세그먼트가 보이면 실기에서 EL2 코드 실행까지 확인된 것입니다.

- `jumping to 0x87180000`에서 멈추면: EL2 인스트럭션 인출/복귀 문제 (하단 띠는 주황, 진행 세그먼트 5까지 하늘색)
- `returned from EL2`는 나오는데 `FAIL marker mismatch`면: 셸코드는 실행됐지만 `x0` 마커가 다름 (하단 빨강, 7번째 세그먼트 빨강)
- 화면에 색상 바만 보이고 하단이 자홍이면: `/proc/el2test`가 없는 커널이 부팅된 것

재부팅 후 U-Boot 메뉴의 `Last kernel log`(ramoops)에서도 직전 로그를 볼 수 있습니다.
