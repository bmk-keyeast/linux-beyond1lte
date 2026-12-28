# S10+ EL2 takeover smoke test

This is the first real-device step after the static uH analysis. It does **not**
change U-Boot, the normal kernel, or the Ubuntu rootfs chain.

## What is in the artifact

- `boot/s10/Image.prev`: test kernel with the EL2 test module built in and a
  built-in minimal initramfs (`/init` is a tiny static PID 1).
- `boot/s10/prev.dtb`: matching Exynos 9820 beyond2lte device tree.
- `install-el2test.sh`: copies the two files into `/boot/s10` and saves the old
  `Image.prev` / `prev.dtb` as `*.orig`.
- `restore-el2test.sh`: restores the saved `*.orig` files.
- `EL2TEST-README.md`: this file.
- `el2test.config`: kernel config used for the build.
- `SHA256SUMS`: checksums for the two boot files.

The test kernel has `CONFIG_KVM`, `CONFIG_VIRTUALIZATION`, `CONFIG_KEXEC`, and
`CONFIG_KEXEC_FILE` enabled as well, so the same build proves that the new
options compile and link on this tree.

## U-Boot chain

Existing U-Boot already loads files from the ext4 `userdata` partition:

- normal boot: `/boot/s10/Image` + `/boot/s10/exynos9820-beyond2lte.dtb`
- previous kernel: `/boot/s10/Image.prev` + `/boot/s10/prev.dtb`

The test uses the existing `Ubuntu, previous kernel` menu entry. The normal
`Image`, its DTB, and `/boot/s10/bootargs.env` are not changed.

## Install on the phone

Copy the extracted artifact directory to the phone (Ubuntu, USB SSH/serial) and
run as root:

```sh
sudo sh install-el2test.sh
```

Then reboot and during U-Boot:

- press and hold **Volume Down** until the boot menu appears
- choose **Ubuntu, previous kernel**

U-Boot loads `/boot/s10/Image.prev` and `/boot/s10/prev.dtb` with the normal
`s10_args` (`console=tty0 loglevel=4 ...`). The test kernel has a built-in
initramfs, so it runs `/init` immediately and does not mount the rootfs.

## Expected screen log

The test module runs from a delayed workqueue about 3 seconds after
`late_initcall`, and every line uses `KERN_EMERG` so it remains visible even
with `loglevel=4`. The screen should show lines like:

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

`EL2TEST: PASS EL2 code execution` means the HVC OOB dispatcher actually
executed our shellcode from an injected EL2 page and returned the marker in
the saved guest `x0`.

If the last line seen is `... jumping to 0x87180000`, the test reached the
final jump but the EL2 instruction fetch or return failed. If it stops earlier,
the last stage printed identifies which HVC setup step did not complete.

## Return to normal

Reboot and choose the normal **Ubuntu** entry. The normal chain was untouched.
To put the old previous-kernel files back:

```sh
sudo sh restore-el2test.sh
```

## Why this chain is useful

- It validates the static exploit assumptions on the real uH binary:
  - APP_INIT command 2 appends to the memlist before the one-time flag
  - app 30 OOB dispatch reaches memlist capacity 10
  - the pre-handler slot can be cleared with the arbitrary write
  - `0x870076f4` works as an arbitrary 8-byte EL2 write
  - the PTE for `0x87180000` can be redirected and made RO+X
  - `0x87011984`/`0x8701198c` provide DSB/TLBI ordering
- Once this passes, the next step is replacing the marker shellcode with a
  persistent EL2 stub and then using the kexec/EL2 handoff path.
