// SPDX-License-Identifier: GPL-2.0
/*
 * Minimal PID 1 for the EL2 test initramfs.
 *
 * The actual EL2 test runs in a delayed work item in the built-in kernel code.
 * This program draws colour bars + a live progress/result strip on /dev/fb0
 * (simpledrm over U-Boot's framebuffer) and keeps the console open until the
 * user reboots:
 *
 *   top 1/3          kernel / init console text
 *   8 vertical bars  white yellow cyan green magenta red blue black
 *   7 segments       stage progress, filled as /proc/el2test advances
 *   bottom band      amber = waiting/running, green = PASS, red = FAIL
 */
#include <fcntl.h>
#include <linux/fb.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <sys/mount.h>
#include <unistd.h>

static int fb_fd = -1;
static struct fb_fix_screeninfo fb_fix;
static struct fb_var_screeninfo fb_var;
static uint8_t *fb_map;

static void console_write(const char *s)
{
	int fd = open("/dev/console", O_WRONLY | O_NOCTTY);

	if (fd >= 0) {
		write(fd, s, strlen(s));
		close(fd);
	}
}

static int fb_open(void)
{
	void *map;
	size_t len;

	if (fb_fd >= 0)
		return 0;

	int fd = open("/dev/fb0", O_RDWR);
	if (fd < 0)
		return -1;

	memset(&fb_fix, 0, sizeof(fb_fix));
	memset(&fb_var, 0, sizeof(fb_var));
	if (ioctl(fd, FBIOGET_FSCREENINFO, &fb_fix) < 0 ||
	    ioctl(fd, FBIOGET_VSCREENINFO, &fb_var) < 0) {
		close(fd);
		return -1;
	}
	if (fb_var.bits_per_pixel != 32 || !fb_var.xres || !fb_var.yres ||
	    !fb_fix.line_length) {
		close(fd);
		return -1;
	}

	len = fb_fix.smem_len;
	if (!len)
		len = (size_t)fb_fix.line_length * fb_var.yres;
	map = mmap(NULL, len, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
	if (map == MAP_FAILED) {
		close(fd);
		return -1;
	}

	fb_fd = fd;
	fb_map = map;
	return 0;
}

static uint32_t fb_rgb(unsigned int r, unsigned int g, unsigned int b)
{
	uint32_t v = 0;

	if (fb_var.red.length)
		v |= (uint32_t)(r >> (8 - fb_var.red.length)) << fb_var.red.offset;
	if (fb_var.green.length)
		v |= (uint32_t)(g >> (8 - fb_var.green.length)) << fb_var.green.offset;
	if (fb_var.blue.length)
		v |= (uint32_t)(b >> (8 - fb_var.blue.length)) << fb_var.blue.offset;
	if (fb_var.transp.length)
		v |= (uint32_t)(0xff >> (8 - fb_var.transp.length))
		     << fb_var.transp.offset;
	return v;
}

static void fb_fill(int x, int y, int w, int h, uint32_t color)
{
	int width = (int)fb_var.xres;
	int height = (int)fb_var.yres;
	int stride = (int)fb_fix.line_length;

	if (x < 0) {
		w += x;
		x = 0;
	}
	if (y < 0) {
		h += y;
		y = 0;
	}
	if (x + w > width)
		w = width - x;
	if (y + h > height)
		h = height - y;
	if (w <= 0 || h <= 0)
		return;

	for (int yy = y; yy < y + h; yy++) {
		uint32_t *row = (uint32_t *)(fb_map + (size_t)yy * stride);

		for (int xx = x; xx < x + w; xx++)
			row[xx] = color;
	}
}

static void draw_display(int stage, int result, int have_status)
{
	static const unsigned char bars[8][3] = {
		{ 255, 255, 255 }, { 255, 255, 0 }, { 0, 255, 255 },
		{ 0, 255, 0 }, { 255, 0, 255 }, { 255, 0, 0 },
		{ 0, 0, 255 }, { 0, 0, 0 },
	};
	int width = (int)fb_var.xres;
	int height = (int)fb_var.yres;
	uint32_t black = fb_rgb(0, 0, 0);
	uint32_t dark = fb_rgb(32, 32, 32);
	uint32_t green = fb_rgb(0, 220, 0);
	uint32_t red = fb_rgb(230, 0, 0);
	uint32_t amber = fb_rgb(255, 160, 0);
	uint32_t cyan = fb_rgb(0, 200, 255);
	uint32_t magenta = fb_rgb(255, 0, 255);
	int bar_top = height / 3;
	int bar_bottom = height * 73 / 100;
	int prog_top = height * 75 / 100;
	int prog_bottom = height * 83 / 100;
	int status_top = height * 85 / 100;
	int gap, seg_w;

	for (int i = 0; i < 8; i++) {
		int x0 = width * i / 8;
		int x1 = width * (i + 1) / 8;

		fb_fill(x0, bar_top, x1 - x0, bar_bottom - bar_top,
			fb_rgb(bars[i][0], bars[i][1], bars[i][2]));
	}

	fb_fill(0, prog_top, width, prog_bottom - prog_top, black);
	gap = width / 160;
	if (gap < 2)
		gap = 2;
	seg_w = (width - gap * 8) / 7;
	for (int i = 0; i < 7; i++) {
		int seg_stage = i + 1;
		int x = gap + i * (seg_w + gap);
		uint32_t color;

		if (!have_status) {
			color = dark;
		} else if (result > 0) {
			color = green;
		} else if (result < 0) {
			if (stage > seg_stage)
				color = green;
			else if (stage == seg_stage)
				color = red;
			else
				color = dark;
		} else {
			color = stage >= seg_stage ? cyan : dark;
		}
		fb_fill(x, prog_top + (prog_bottom - prog_top) / 4, seg_w,
			(prog_bottom - prog_top) / 2, color);
	}

	if (!have_status)
		fb_fill(0, status_top, width, height - status_top, magenta);
	else if (result > 0)
		fb_fill(0, status_top, width, height - status_top, green);
	else if (result < 0)
		fb_fill(0, status_top, width, height - status_top, red);
	else
		fb_fill(0, status_top, width, height - status_top, amber);
}

static int read_status(int *stage, int *result)
{
	char buf[64];
	int fd, n;

	fd = open("/proc/el2test", O_RDONLY);
	if (fd < 0)
		return 0;
	n = read(fd, buf, sizeof(buf) - 1);
	close(fd);
	if (n <= 0)
		return 0;
	buf[n] = '\0';
	if (sscanf(buf, "%d %d", stage, result) != 2)
		return 0;
	return 1;
}

int main(void)
{
	char buf[160];
	int fb_ready = 0;
	int last_have = -1, last_stage = -1, last_result = -2;

	mount("devtmpfs", "/dev", "devtmpfs", 0, "");
	mount("proc", "/proc", "proc", 0, "");
	mount("sysfs", "/sys", "sysfs", 0, "");

	console_write("\nEL2TEST: minimal initramfs is running.\n");

	/* simpledrm/fbdev may still be probing; wait up to 5 seconds. */
	for (int i = 0; i < 50 && !fb_ready; i++) {
		if (!fb_open())
			fb_ready = 1;
		else
			usleep(100000);
	}
	if (fb_ready)
		console_write("EL2TEST: /dev/fb0 ready; colour bars enabled.\n");
	else
		console_write("EL2TEST: /dev/fb0 missing; colour bars disabled.\n");

	for (;;) {
		int stage = -1, result = 0;
		int have = read_status(&stage, &result);

		if (!fb_ready && !fb_open()) {
			fb_ready = 1;
			console_write("EL2TEST: /dev/fb0 ready; colour bars enabled.\n");
		}

		if (fb_ready &&
		    (have != last_have || stage != last_stage ||
		     result != last_result)) {
			draw_display(stage, result, have);
			if (!have)
				snprintf(buf, sizeof(buf),
					 "EL2TEST: display: status=NO_PROC\n");
			else if (result > 0)
				snprintf(buf, sizeof(buf),
					 "EL2TEST: display: PASS (green band, all segments green)\n");
			else if (result < 0)
				snprintf(buf, sizeof(buf),
					 "EL2TEST: display: FAIL at stage %d (red band/segment)\n",
					 stage);
			else
				snprintf(buf, sizeof(buf),
					 "EL2TEST: display: running stage %d (amber band, cyan progress)\n",
					 stage);
			console_write(buf);
			last_have = have;
			last_stage = stage;
			last_result = result;
		}

		usleep(100000);
	}

	return 0;
}
