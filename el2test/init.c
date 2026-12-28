// SPDX-License-Identifier: GPL-2.0
/*
 * Minimal PID 1 for the EL2 test initramfs. The actual EL2 test runs in a
 * delayed work item in the built-in kernel code; this program only keeps the
 * console output visible on the phone screen until the user reboots.
 */
#include <fcntl.h>
#include <string.h>
#include <sys/mount.h>
#include <unistd.h>

static void console_write(const char *s)
{
	int fd = open("/dev/console", O_WRONLY | O_NOCTTY);

	if (fd >= 0) {
		write(fd, s, strlen(s));
		close(fd);
	}
}

int main(void)
{
	char buf[512];
	int fd;
	ssize_t n;

	mount("devtmpfs", "/dev", "devtmpfs", 0, "");
	mount("proc", "/proc", "proc", 0, "");
	mount("sysfs", "/sys", "sysfs", 0, "");

	console_write("\n============================================================\n");
	console_write("EL2TEST: minimal initramfs is running.\n");
	console_write("EL2TEST: the automatic EL2 takeover log is printed above.\n");

	fd = open("/proc/cmdline", O_RDONLY);
	if (fd >= 0) {
		n = read(fd, buf, sizeof(buf) - 1);
		close(fd);
		if (n > 0) {
			buf[n] = '\0';
			console_write("EL2TEST: cmdline: ");
			console_write(buf);
			console_write("\n");
		}
	}

	console_write("EL2TEST: system is held here. Reboot to leave the test.\n");
	console_write("============================================================\n");

	for (;;)
		pause();

	return 0;
}
