#include <moonbit.h>
#include <stdint.h>
#ifdef _WIN32
#include <process.h>
#else
#include <sys/ioctl.h>
#include <unistd.h>
#endif

MOONBIT_FFI_EXPORT
int32_t mbt_graft_cli_terminal_width(int32_t fd) {
#ifdef _WIN32
  (void)fd;
  return 0;
#else
  if (fd < 0 || !isatty(fd)) {
    return 0;
  }
  struct winsize ws;
  if (ioctl(fd, TIOCGWINSZ, &ws) == 0 && ws.ws_col > 0) {
    return (int32_t)ws.ws_col;
  }
  return 0;
#endif
}

MOONBIT_FFI_EXPORT
int32_t mbt_graft_cli_getpid(void) {
#ifdef _WIN32
  return (int32_t)_getpid();
#else
  return (int32_t)getpid();
#endif
}
