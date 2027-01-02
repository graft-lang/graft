#if !defined(_WIN32) && !defined(__APPLE__)
#ifndef _DEFAULT_SOURCE
#define _DEFAULT_SOURCE
#endif
#ifndef _POSIX_C_SOURCE
#define _POSIX_C_SOURCE 200809L
#endif
#endif

#include <moonbit.h>
#include <stdint.h>
#ifdef _WIN32
#define WIN32_LEAN_AND_MEAN
#include <io.h>
#include <process.h>
#include <windows.h>
#else
#include <sys/ioctl.h>
#include <time.h>
#include <unistd.h>
#endif

MOONBIT_FFI_EXPORT
int32_t mbt_graft_cli_isatty(int32_t fd) {
  if (fd < 0) {
    return 0;
  }
#ifdef _WIN32
  return _isatty(fd) ? 1 : 0;
#else
  return isatty(fd) ? 1 : 0;
#endif
}

MOONBIT_FFI_EXPORT
int32_t mbt_graft_cli_terminal_width(int32_t fd) {
#ifdef _WIN32
  HANDLE h = (fd == 2) ? GetStdHandle(STD_ERROR_HANDLE)
                       : (fd == 1) ? GetStdHandle(STD_OUTPUT_HANDLE)
                                   : INVALID_HANDLE_VALUE;
  if (h == INVALID_HANDLE_VALUE || h == NULL) {
    return 0;
  }
  CONSOLE_SCREEN_BUFFER_INFO csbi;
  if (GetConsoleScreenBufferInfo(h, &csbi)) {
    int cols = (int)(csbi.srWindow.Right - csbi.srWindow.Left + 1);
    return cols > 0 ? (int32_t)cols : 0;
  }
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

MOONBIT_FFI_EXPORT
int64_t mbt_graft_cli_monotonic_ns(void) {
#ifdef _WIN32
  LARGE_INTEGER freq, cnt;
  if (QueryPerformanceFrequency(&freq) && QueryPerformanceCounter(&cnt) &&
      freq.QuadPart > 0) {
    int64_t sec = cnt.QuadPart / freq.QuadPart;
    int64_t rem = cnt.QuadPart % freq.QuadPart;
    return sec * 1000000000LL + (rem * 1000000000LL) / freq.QuadPart;
  }
  return 0;
#else
  struct timespec ts;
  if (clock_gettime(CLOCK_MONOTONIC, &ts) == 0) {
    return (int64_t)ts.tv_sec * 1000000000LL + (int64_t)ts.tv_nsec;
  }
  return 0;
#endif
}

MOONBIT_FFI_EXPORT
int32_t mbt_graft_cli_cpu_count(void) {
#ifdef _WIN32
  SYSTEM_INFO si;
  GetSystemInfo(&si);
  return (si.dwNumberOfProcessors > 0) ? (int32_t)si.dwNumberOfProcessors : 1;
#else
  long n = sysconf(_SC_NPROCESSORS_ONLN);
  return (n > 0) ? (int32_t)n : 1;
#endif
}
