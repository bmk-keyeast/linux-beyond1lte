Galaxy S10+ (SM-G975N/F, Exynos 9820)용 Ubuntu 24.04. 커널은 S10+ 실기에서 개발된 omnipha의 메인라인 7.3.8이고, S10e에서 확인된 USB 3·허브 수정, DisplayPort 출력, 센서 드라이버를 옮겨 넣었습니다.

**이 이미지는 자동 검사(파일 무결성, U-Boot의 커널 로딩, Ubuntu 사용자 공간 부팅)만 통과했고, 실제 폰에서 부팅해 본 적은 없습니다.** 설치하면 폰의 데이터가 모두 지워집니다. 설치와 복구 방법은 [README](https://github.com/bmk-keyeast/linux-beyond1lte/tree/s10plus#readme)를 보세요.

- `s10plus-uboot.tar.md5`: 부트로더(boot, vbmeta)
- `s10plus-ubuntu-desktop.tar.md5.xz`: GNOME 데스크톱 / `s10plus-ubuntu-server.tar.md5.xz`: 화면 없는 서버 (둘 중 하나)
