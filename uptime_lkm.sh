#!/usr/bin/env bash
set -euo pipefail

MODULE_NAME="uptime_lkm"
MODULE_FILE="${MODULE_NAME}.ko"
PROC_FILE="/proc/${MODULE_NAME}"

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
KERNEL_RELEASE="$(uname -r)"
BUILD_DIR="/lib/modules/${KERNEL_RELEASE}/build"

usage() {
	cat <<USAGE
Usage: ./uptime_lkm.sh <command>

Commands:
  build    Build ${MODULE_FILE} for the currently running kernel
  run      Build if needed, load the module, then print uptime
  show     Print uptime from ${PROC_FILE}
  status   Show kernel/module status
  logs     Show recent kernel log lines from this module
  stop     Unload the module
  reload   Stop, then run again
  clean    Remove generated build files
  help     Show this help text

Typical flow:
  ./uptime_lkm.sh run
  ./uptime_lkm.sh show
  ./uptime_lkm.sh stop
USAGE
}

die() {
	printf 'error: %s\n' "$*" >&2
	exit 1
}

require_linux() {
	if [[ "$(uname -s)" != "Linux" ]]; then
		die "this is a Linux kernel module; run it on Linux or inside a Linux VM"
	fi
}

require_kernel_headers() {
	if [[ ! -d "${BUILD_DIR}" ]]; then
		cat >&2 <<EOF
error: kernel build directory not found:
  ${BUILD_DIR}

Install headers for the exact running kernel:
  uname -r

Arch Linux examples:
  sudo pacman -S base-devel linux-headers
  sudo pacman -S base-devel linux-lts-headers
  sudo pacman -S base-devel linux-zen-headers
  sudo pacman -S base-devel linux-hardened-headers

Use the header package matching the kernel you actually booted into.
EOF
		exit 1
	fi
}

run_as_root() {
	if [[ "${EUID}" -eq 0 ]]; then
		"$@"
	else
		command -v sudo >/dev/null 2>&1 || die "sudo is required for this command"
		sudo "$@"
	fi
}

is_loaded() {
	[[ -r /proc/modules ]] && grep -q "^${MODULE_NAME}[[:space:]]" /proc/modules
}

build_module() {
	require_linux
	require_kernel_headers
	make -C "${SCRIPT_DIR}"
}

run_module() {
	require_linux

	if is_loaded; then
		printf '%s is already loaded.\n' "${MODULE_NAME}"
	else
		build_module
		run_as_root insmod "${SCRIPT_DIR}/${MODULE_FILE}"
		printf 'Loaded %s.\n' "${MODULE_NAME}"
	fi

	show_uptime
}

show_uptime() {
	require_linux

	if [[ ! -r "${PROC_FILE}" ]]; then
		die "${PROC_FILE} is not available; load the module first with ./uptime_lkm.sh run"
	fi

	cat "${PROC_FILE}"
}

show_status() {
	require_linux

	printf 'kernel release: %s\n' "${KERNEL_RELEASE}"
	printf 'kernel build dir: %s\n' "${BUILD_DIR}"

	if [[ -d "${BUILD_DIR}" ]]; then
		printf 'headers: present\n'
	else
		printf 'headers: missing\n'
	fi

	if [[ -f "${SCRIPT_DIR}/${MODULE_FILE}" ]]; then
		printf 'module file: %s\n' "${SCRIPT_DIR}/${MODULE_FILE}"
		if command -v modinfo >/dev/null 2>&1; then
			local vermagic
			vermagic="$(modinfo -F vermagic "${SCRIPT_DIR}/${MODULE_FILE}" 2>/dev/null || true)"
			if [[ -n "${vermagic}" ]]; then
				printf 'module vermagic: %s\n' "${vermagic}"
			fi
		fi
	else
		printf 'module file: not built yet\n'
	fi

	if is_loaded; then
		printf 'loaded: yes\n'
	else
		printf 'loaded: no\n'
	fi

	if [[ -e "${PROC_FILE}" ]]; then
		printf 'proc entry: %s\n' "${PROC_FILE}"
	else
		printf 'proc entry: not present\n'
	fi
}

show_logs() {
	require_linux

	if command -v journalctl >/dev/null 2>&1; then
		journalctl -k -n 200 --no-pager | grep "${MODULE_NAME}" | tail -20 || true
	else
		run_as_root dmesg | grep "${MODULE_NAME}" | tail -20 || true
	fi
}

stop_module() {
	require_linux

	if is_loaded; then
		run_as_root rmmod "${MODULE_NAME}"
		printf 'Unloaded %s.\n' "${MODULE_NAME}"
	else
		printf '%s is not loaded.\n' "${MODULE_NAME}"
	fi
}

clean_module() {
	require_linux
	require_kernel_headers
	make -C "${SCRIPT_DIR}" clean
}

case "${1:-help}" in
	build)
		build_module
		;;
	run|start|load)
		run_module
		;;
	show|read|uptime)
		show_uptime
		;;
	status)
		show_status
		;;
	logs|log)
		show_logs
		;;
	stop|unload)
		stop_module
		;;
	reload|restart)
		stop_module
		run_module
		;;
	clean)
		clean_module
		;;
	help|-h|--help)
		usage
		;;
	*)
		usage >&2
		exit 1
		;;
esac
