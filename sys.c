/* The system calls edgepad needs. No policy lives here: every decision is made in Blood. */
#include <errno.h>
#include <fcntl.h>
#include <linux/input.h>
#include <linux/uinput.h>
#include <poll.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/un.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

#define BIT_SET(bits, n) (((bits)[(n) / 8] >> ((n) % 8)) & 1)

static int copy_str(char *dst, size_t cap, const uint8_t *src, size_t len) {
    if (len >= cap || memchr(src, 0, len)) { errno = EINVAL; return -1; }
    memcpy(dst, src, len);
    dst[len] = 0;
    return 0;
}

int64_t edge_now_ms(void) {
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return (int64_t)t.tv_sec * 1000 + t.tv_nsec / 1000000;
}

/* ---- touchpad ---- */

int edge_open(const uint8_t *path, size_t len) {
    char p[256];
    if (copy_str(p, sizeof p, path, len)) return -errno;
    int fd = open(p, O_RDONLY | O_NONBLOCK | O_CLOEXEC);
    return fd < 0 ? -errno : fd;
}

int edge_close(int fd) { return close(fd); }

/* out: xmin xmax xres ymin ymax yres. Returns 0 only for a multitouch pad (not a touchscreen). */
int edge_pad_info(int fd, int32_t *out, size_t n) {
    uint8_t prop[INPUT_PROP_CNT / 8 + 1] = {0};
    struct input_absinfo x, y, s;
    if (n < 6) return -EINVAL;
    if (ioctl(fd, EVIOCGPROP(sizeof prop), prop) < 0) return -errno;
    if (!BIT_SET(prop, INPUT_PROP_POINTER)) return -ENOTTY;
    if (ioctl(fd, EVIOCGABS(ABS_MT_SLOT), &s) < 0 || s.maximum < 1) return -ENOTTY;
    if (ioctl(fd, EVIOCGABS(ABS_MT_POSITION_X), &x) < 0) return -errno;
    if (ioctl(fd, EVIOCGABS(ABS_MT_POSITION_Y), &y) < 0) return -errno;
    if (x.maximum <= x.minimum || y.maximum <= y.minimum) return -ENOTTY;
    out[0] = x.minimum; out[1] = x.maximum; out[2] = x.resolution;
    out[3] = y.minimum; out[4] = y.maximum; out[5] = y.resolution;
    return 0;
}

/* The value of one multitouch axis in every slot. For ABS_MT_SLOT itself, the current slot. */
int edge_slots(int fd, int code, int32_t *out, size_t n) {
    int32_t req[17] = {code};
    if (code == ABS_MT_SLOT) {
        struct input_absinfo s;
        if (n < 1 || ioctl(fd, EVIOCGABS(ABS_MT_SLOT), &s) < 0) return -errno;
        out[0] = s.value;
        return 0;
    }
    if (n > 16) return -EINVAL;
    for (size_t i = 0; i < n; i++) req[i + 1] = code == ABS_MT_TRACKING_ID ? -1 : 0;
    if (ioctl(fd, EVIOCGMTSLOTS(sizeof(int32_t) * (n + 1)), req) < 0) return -errno;
    memcpy(out, req + 1, n * sizeof(int32_t));
    return 0;
}

int edge_grab(int fd, int on) { return ioctl(fd, EVIOCGRAB, on ? (void *)1 : NULL) < 0 ? -errno : 0; }

int edge_touching(int fd) {
    uint8_t keys[KEY_CNT / 8 + 1] = {0};
    if (ioctl(fd, EVIOCGKEY(sizeof keys), keys) < 0) return -errno;
    return BIT_SET(keys, BTN_TOUCH) || BIT_SET(keys, BTN_LEFT);
}

/* A copy of the touchpad that edgepad uses to hand two-finger gestures and clicks back. */
int edge_clone_pad(int pad) {
    uint8_t keys[KEY_CNT / 8 + 1] = {0}, abs[ABS_CNT / 8 + 1] = {0}, prop[INPUT_PROP_CNT / 8 + 1] = {0};
    struct uinput_setup setup = {0};
    int fd = open("/dev/uinput", O_WRONLY | O_NONBLOCK | O_CLOEXEC);
    if (fd < 0) return -errno;
    if (ioctl(pad, EVIOCGBIT(EV_KEY, sizeof keys), keys) < 0 || ioctl(pad, EVIOCGBIT(EV_ABS, sizeof abs), abs) < 0 ||
        ioctl(pad, EVIOCGPROP(sizeof prop), prop) < 0 || ioctl(pad, EVIOCGID, &setup.id) < 0)
        goto fail;
    if (ioctl(fd, UI_SET_EVBIT, EV_KEY) < 0 || ioctl(fd, UI_SET_EVBIT, EV_ABS) < 0) goto fail;
    for (int i = 0; i < KEY_CNT; i++)
        if (BIT_SET(keys, i) && ioctl(fd, UI_SET_KEYBIT, i) < 0) goto fail;
    for (int i = 0; i < INPUT_PROP_CNT; i++)
        if (BIT_SET(prop, i) && ioctl(fd, UI_SET_PROPBIT, i) < 0) goto fail;
    for (int i = 0; i < ABS_CNT; i++) {
        struct uinput_abs_setup a = {.code = (uint16_t)i};
        if (!BIT_SET(abs, i)) continue;
        if (ioctl(pad, EVIOCGABS(i), &a.absinfo) < 0 || ioctl(fd, UI_ABS_SETUP, &a) < 0) goto fail;
    }
    snprintf(setup.name, sizeof setup.name, "edgepad virtual touchpad");
    if (ioctl(fd, UI_DEV_SETUP, &setup) < 0 || ioctl(fd, UI_DEV_CREATE) < 0) goto fail;
    return fd;
fail:;
    int e = errno;
    close(fd);
    return -e;
}

/* items: (type, code, value) triples, written as one batch. */
int edge_emit(int fd, const int32_t *items, size_t n) {
    struct input_event ev[96];
    size_t count = n / 3;
    if (count > 96) return -EINVAL;
    memset(ev, 0, sizeof ev);
    for (size_t i = 0; i < count; i++) {
        ev[i].type = (uint16_t)items[i * 3];
        ev[i].code = (uint16_t)items[i * 3 + 1];
        ev[i].value = items[i * 3 + 2];
    }
    ssize_t w = write(fd, ev, count * sizeof ev[0]);
    return w < 0 ? -errno : 0;
}

/* Reads input events as (type, code, value) triples. Returns how many events, 0 when drained. */
int edge_read_events(int fd, int32_t *out, size_t n) {
    struct input_event ev[64];
    size_t cap = n / 3 < 64 ? n / 3 : 64;
    ssize_t r = read(fd, ev, cap * sizeof ev[0]);
    if (r < 0) return errno == EAGAIN || errno == EINTR ? 0 : -errno;
    int count = (int)(r / (ssize_t)sizeof ev[0]);
    for (int i = 0; i < count; i++) {
        out[i * 3] = ev[i].type; out[i * 3 + 1] = ev[i].code; out[i * 3 + 2] = ev[i].value;
    }
    return count;
}

/* ---- compositor socket and shared memory ---- */

int edge_connect(const uint8_t *path, size_t len) {
    struct sockaddr_un a = {.sun_family = AF_UNIX};
    if (copy_str(a.sun_path, sizeof a.sun_path, path, len)) return -errno;
    int fd = socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0);
    if (fd < 0) return -errno;
    if (connect(fd, (struct sockaddr *)&a, sizeof a) < 0) { int e = errno; close(fd); return -e; }
    return fd;
}

/* Sends all of buf; pass_fd >= 0 travels with the first byte. */
int edge_send(int sock, const uint8_t *buf, size_t len, int pass_fd) {
    while (len > 0) {
        struct iovec io = {(void *)buf, len};
        union { char b[CMSG_SPACE(sizeof(int))]; struct cmsghdr align; } c;
        struct msghdr m = {.msg_iov = &io, .msg_iovlen = 1};
        if (pass_fd >= 0) {
            memset(&c, 0, sizeof c);
            m.msg_control = c.b;
            m.msg_controllen = sizeof c.b;
            struct cmsghdr *h = CMSG_FIRSTHDR(&m);
            h->cmsg_level = SOL_SOCKET; h->cmsg_type = SCM_RIGHTS; h->cmsg_len = CMSG_LEN(sizeof(int));
            memcpy(CMSG_DATA(h), &pass_fd, sizeof(int));
        }
        ssize_t w = sendmsg(sock, &m, MSG_NOSIGNAL);
        if (w < 0) { if (errno == EINTR) continue; return -errno; }
        pass_fd = -1;
        buf += w; len -= (size_t)w;
    }
    return 0;
}

/* Returns bytes read, 0 when there is nothing to read, negative when the socket is gone. */
int edge_recv(int sock, uint8_t *buf, size_t len) {
    ssize_t r = recv(sock, buf, len, MSG_DONTWAIT);
    if (r == 0) return -EPIPE;
    if (r < 0) return errno == EAGAIN || errno == EINTR ? 0 : -errno;
    return (int)r;
}

/* A socket at `path` that gets one short message at a time. Replaces what is there. */
int edge_listen(const uint8_t *path, size_t len) {
    struct sockaddr_un a = {.sun_family = AF_UNIX};
    if (copy_str(a.sun_path, sizeof a.sun_path, path, len)) return -errno;
    int fd = socket(AF_UNIX, SOCK_DGRAM | SOCK_CLOEXEC | SOCK_NONBLOCK, 0);
    if (fd < 0) return -errno;
    unlink(a.sun_path);
    if (bind(fd, (struct sockaddr *)&a, sizeof a) < 0 || chmod(a.sun_path, 0600) < 0) { int e = errno; close(fd); return -e; }
    return fd;
}

/* Sends one message to the socket at `path`. Fails if nobody listens there. */
int edge_tell(const uint8_t *path, size_t len, const uint8_t *msg, size_t n) {
    struct sockaddr_un a = {.sun_family = AF_UNIX};
    if (copy_str(a.sun_path, sizeof a.sun_path, path, len)) return -errno;
    int fd = socket(AF_UNIX, SOCK_DGRAM | SOCK_CLOEXEC, 0);
    if (fd < 0) return -errno;
    int r = sendto(fd, msg, n, MSG_DONTWAIT | MSG_NOSIGNAL, (struct sockaddr *)&a, sizeof a) < 0 ? -errno : 0;
    close(fd);
    return r;
}

static uint8_t *shm_map;
static size_t shm_len;

int edge_shm(uint64_t size) {
    if (shm_map) munmap(shm_map, shm_len);
    shm_map = NULL;
    int fd = memfd_create("edgepad", MFD_CLOEXEC);
    if (fd < 0) return -errno;
    if (ftruncate(fd, (off_t)size) < 0) { int e = errno; close(fd); return -e; }
    void *p = mmap(NULL, size, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
    if (p == MAP_FAILED) { int e = errno; close(fd); return -e; }
    shm_map = p; shm_len = size;
    return fd;
}

/* Copies premultiplied RGBA into the buffer as ARGB8888, scaled by alpha (0..256) for fades. */
int edge_blit(uint64_t offset, const uint8_t *px, size_t n, uint32_t alpha) {
    if (!shm_map || offset > shm_len || n > shm_len - offset) return -EINVAL;
    uint8_t *d = shm_map + offset;
    for (size_t i = 0; i + 3 < n; i += 4) {
        d[i] = (uint8_t)(px[i + 2] * alpha >> 8);
        d[i + 1] = (uint8_t)(px[i + 1] * alpha >> 8);
        d[i + 2] = (uint8_t)(px[i] * alpha >> 8);
        d[i + 3] = (uint8_t)(px[i + 3] * alpha >> 8);
    }
    return 0;
}

/* Bit i of the result is set when fds[i] is ready or broken. Negative fds are skipped. */
int edge_poll(const int32_t *fds, size_t n, int timeout_ms) {
    struct pollfd p[8];
    if (n > 8) return -EINVAL;
    for (size_t i = 0; i < n; i++) p[i] = (struct pollfd){fds[i], POLLIN, 0};
    int r = poll(p, n, timeout_ms), ready = 0;
    if (r < 0) return errno == EINTR ? 0 : -errno;
    for (size_t i = 0; i < n; i++) if (p[i].revents) ready |= 1 << i;
    return ready;
}

/* ---- commands ---- */

/* Runs `sh -c cmd` in its own session. Detached: returns 0 and init reaps it. Otherwise returns
 * the pid, which the caller reaps through edge_running. */
int edge_spawn(const uint8_t *cmd, size_t len, int detach) {
    char c[4096];
    if (copy_str(c, sizeof c, cmd, len)) return -errno;
    pid_t pid = fork();
    if (pid < 0) return -errno;
    if (pid == 0) {
        if (detach && fork() != 0) _exit(0);
        int null = open("/dev/null", O_RDWR);
        setsid();
        if (null >= 0) { dup2(null, 0); dup2(null, 1); }
        execl("/bin/sh", "sh", "-c", c, (char *)NULL);
        _exit(127);
    }
    if (!detach) return pid;
    while (waitpid(pid, NULL, 0) < 0 && errno == EINTR) {}
    return 0;
}

int edge_running(int pid) {
    int st;
    return waitpid(pid, &st, WNOHANG) == 0;
}

/* Runs a short command and returns the length of its output. */
int edge_capture(const uint8_t *cmd, size_t len, uint8_t *out, size_t cap) {
    char c[4096];
    if (copy_str(c, sizeof c, cmd, len)) return -errno;
    FILE *f = popen(c, "re");
    if (!f) return -errno;
    size_t n = fread(out, 1, cap, f);
    int st = pclose(f);
    return st == 0 ? (int)n : -EIO;
}

/* ---- one instance ---- */

/* The path of this program. Returns its length. */
int edge_self_path(uint8_t *out, size_t cap) {
    ssize_t n = readlink("/proc/self/exe", (char *)out, cap);
    return n < 0 || (size_t)n == cap ? -EINVAL : (int)n;
}

/* Locks path for the life of this process. -EAGAIN or -EACCES: another process has it. */
int edge_lock(const uint8_t *path, size_t len) {
    char p[256];
    struct flock l = {.l_type = F_WRLCK, .l_whence = SEEK_SET};
    if (copy_str(p, sizeof p, path, len)) return -errno;
    int fd = open(p, O_RDWR | O_CREAT | O_CLOEXEC, 0600);
    if (fd < 0) return -errno;
    if (fcntl(fd, F_SETLK, &l) < 0) { int e = errno; close(fd); return -e; }
    return fd;
}

/* Whether another process holds the lock. */
int edge_has_owner(const uint8_t *path, size_t len) {
    char p[256];
    struct flock l = {.l_type = F_WRLCK, .l_whence = SEEK_SET};
    if (copy_str(p, sizeof p, path, len)) return -errno;
    int fd = open(p, O_RDWR | O_CLOEXEC);
    if (fd < 0) return errno == ENOENT ? 0 : -errno;
    int r = fcntl(fd, F_GETLK, &l) < 0 ? -errno : l.l_type != F_UNLCK;
    close(fd);
    return r;
}

/* Asks the process that holds the lock to exit and waits for it. 0: none was running. */
int edge_stop_owner(const uint8_t *path, size_t len) {
    char p[256];
    pid_t owner = 0;
    if (copy_str(p, sizeof p, path, len)) return -errno;
    int fd = open(p, O_RDWR | O_CLOEXEC);
    if (fd < 0) return errno == ENOENT ? 0 : -errno;
    for (int i = 0; i < 100; i++) {
        struct flock l = {.l_type = F_WRLCK, .l_whence = SEEK_SET};
        if (fcntl(fd, F_GETLK, &l) < 0) { int e = errno; close(fd); return -e; }
        if (l.l_type == F_UNLCK) { close(fd); return owner; }
        if (!owner) { owner = l.l_pid; kill(owner, SIGTERM); }
        usleep(20000);
    }
    close(fd);
    return -ETIMEDOUT;
}
