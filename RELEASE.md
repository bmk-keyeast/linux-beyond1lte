Galaxy S10+ (SM-G975N/F, Exynos 9820)용 Ubuntu 24.04. 커널만 다른 두 가지 이미지가 있습니다.

- **verified**: S10+ 실기에서 개발된 omnipha의 메인라인 7.3.8 그대로. NAS·KVM용 드라이버 옵션만 켰습니다.
- **modified**: 같은 커널에 S10e에서 확인된 USB 3·허브 수정, DisplayPort 출력, 센서 드라이버와 충전 상한을 넣었습니다. U-Boot 메뉴의 `Ubuntu, previous kernel`로 verified 커널도 켤 수 있습니다.

v2에서 바뀐 점: 블루투스 주소 설정이 끝나지 않던 문제 수정, Wi-Fi가 멈추면 다시 살리는 서비스 추가, 로그인 화면에서도 화면 키보드 사용, 로그인할 때 비밀번호 저장소 열기, Ubuntu 26.04 업그레이드 안내 끔.

**두 이미지 모두 자동 검사와 가상 머신(QEMU) 부팅만 통과했고, 실제 폰에서 부팅해 본 적은 없습니다.** 설치하면 폰의 데이터가 모두 지워집니다. 설치와 복구 방법은 [README](https://github.com/bmk-keyeast/linux-beyond1lte/tree/s10plus#readme)를 보세요.

필요한 파일은 두 개입니다.
- `s10plus-uboot.tar.md5`: 부트로더(boot, vbmeta). 두 이미지에 공통
- `s10plus-ubuntu-desktop-*.tar.md5.xz`(GNOME 데스크톱) 또는 `s10plus-ubuntu-server-*.tar.md5.xz`(화면 없는 서버) 중 하나
