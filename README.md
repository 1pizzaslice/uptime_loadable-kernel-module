# Uptime LKM

`uptime_lkm` is a small Linux Loadable Kernel Module (LKM) that reports how
long the system has been running since boot.

When loaded, it creates:

```text
/proc/uptime_lkm
```

Reading that file prints the current uptime in days, hours, minutes, seconds,
and total seconds.

## Platform Support

This project is for Linux only.

It will not run directly on macOS or Windows because those systems do not use
the Linux kernel module interface. To try it from macOS or Windows, use a Linux
virtual machine. Arch Linux, Ubuntu, Fedora, Debian, and similar distributions
can all work as long as the correct kernel headers are installed.

## Safety

Building this project is safe; it only compiles files in this directory.

Loading any kernel module is more serious. Kernel module code runs inside the
kernel, not as a normal user-space program. A buggy module can crash or hang the
machine.

This module is intentionally low risk because it only:

- reads the kernel's boot-time clock
- creates one read-only `/proc/uptime_lkm` entry
- writes short messages to the kernel log

Still, no LKM is zero risk. If you are learning and nervous, test it in a Linux
VM first.

## Requirements

You need:

- Linux
- `make`
- `gcc` or the compiler expected by your kernel build
- kernel headers for the exact kernel shown by `uname -r`
- `sudo` access to load and unload the module

Check your running kernel:

```sh
uname -r
```

The matching kernel build directory must exist:

```sh
ls /lib/modules/$(uname -r)/build
```

On Arch Linux, install the header package that matches the kernel you booted:

```sh
sudo pacman -S base-devel linux-headers
```

For Arch LTS:

```sh
sudo pacman -S base-devel linux-lts-headers
```

Other common Arch kernels use matching packages such as:

```sh
sudo pacman -S base-devel linux-zen-headers
sudo pacman -S base-devel linux-hardened-headers
```

If you recently updated your kernel, reboot before building. A common failure
case is having headers for the newly installed kernel while still running the
old kernel.

## Quick Start

From this project directory:

```sh
chmod +x uptime_lkm.sh
./uptime_lkm.sh run
```

`run` builds the module if needed, loads it with root privileges, and prints the
current uptime from `/proc/uptime_lkm`.

Example output:

```text
Loaded uptime_lkm.
System uptime: 0 days, 2 hours, 10 minutes, 5 seconds
Total seconds: 7805
```

Show uptime again:

```sh
./uptime_lkm.sh show
```

Stop and remove the module:

```sh
./uptime_lkm.sh stop
```

## Script Commands

The helper script keeps the common commands in one place:

```sh
./uptime_lkm.sh build
./uptime_lkm.sh run
./uptime_lkm.sh show
./uptime_lkm.sh status
./uptime_lkm.sh logs
./uptime_lkm.sh stop
./uptime_lkm.sh reload
./uptime_lkm.sh clean
```

Command meanings:

- `build`: compile `uptime_lkm.ko` for the currently running kernel
- `run`: build if needed, load the module, then show uptime
- `show`: read uptime from `/proc/uptime_lkm`
- `status`: show kernel version, header status, module file status, and load status
- `logs`: show recent kernel log lines from this module
- `stop`: unload the module with `rmmod`
- `reload`: unload and load again
- `clean`: remove generated build files

## Manual Commands

The script is only a wrapper. These are the underlying commands.

Build:

```sh
make
```

Load:

```sh
sudo insmod uptime_lkm.ko
```

Read uptime:

```sh
cat /proc/uptime_lkm
```

Check whether it is loaded:

```sh
lsmod | grep uptime_lkm
```

View kernel logs:

```sh
journalctl -k -n 20
```

or:

```sh
sudo dmesg | tail -20
```

Unload:

```sh
sudo rmmod uptime_lkm
```

Clean:

```sh
make clean
```

## How It Works

Linux is split into user space and kernel space.

Normal programs run in user space. They call into the kernel when they need
files, memory, networking, processes, devices, and other operating-system
services.

Kernel modules run in kernel space. They can be loaded into the running kernel
without rebooting. That is powerful, but it is also why module bugs can affect
the whole machine.

This module uses the usual LKM lifecycle:

- `module_init(uptime_lkm_init)` registers the function called when the module
  is loaded.
- `module_exit(uptime_lkm_exit)` registers the function called when the module
  is unloaded.
- `proc_create()` creates `/proc/uptime_lkm`.
- `single_open()`, `seq_read()`, and `seq_printf()` implement the readable
  `/proc` output.
- `ktime_get_boottime_seconds()` asks the kernel how many seconds have passed
  since boot, including time spent suspended.
- `proc_remove()` removes `/proc/uptime_lkm` during unload.
- `pr_info()` writes messages to the kernel log.

The module does not create a background process, kernel thread, or repeating
timer. It is loaded into the kernel and stays idle until one of these happens:

- you read `/proc/uptime_lkm`
- you unload it

## Why Users Must Build Locally

The compiled `.ko` file is tied to a specific kernel build. A module compiled
for one kernel release usually cannot be loaded into another kernel release.

That is why GitHub should contain the source code, not a prebuilt `.ko` as the
main installation method. Each user should run:

```sh
./uptime_lkm.sh build
```

on their own Linux machine. The Makefile uses:

```sh
/lib/modules/$(uname -r)/build
```

so it targets the kernel they are currently running.

## Common Problems

`/lib/modules/$(uname -r)/build` is missing:

Install the matching kernel headers. On Arch, use the package matching your
kernel, such as `linux-headers` or `linux-lts-headers`.

`insmod: ERROR: could not insert module uptime_lkm.ko: Invalid module format`:

The module was built for a different kernel than the one currently running.
Run `make clean`, rebuild, and make sure `uname -r` matches the installed
headers.

`Operation not permitted` while loading:

You need root privileges, module loading may be disabled, or Secure Boot/module
signing policy may be blocking unsigned modules.

`rmmod: ERROR: Module uptime_lkm is in use`:

Close any process currently reading `/proc/uptime_lkm`, then try again.

## Repository Notes

Do not commit generated build files such as:

- `*.ko`
- `*.o`
- `*.mod`
- `*.mod.c`
- `Module.symvers`
- `modules.order`

The included `.gitignore` ignores these files.
