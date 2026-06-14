// SPDX-License-Identifier: GPL-2.0
#include <linux/init.h>
#include <linux/kernel.h>
#include <linux/module.h>
#include <linux/proc_fs.h>
#include <linux/seq_file.h>
#include <linux/timekeeping.h>
#include <linux/types.h>

#define MODULE_NAME "uptime_lkm"
#define PROC_ENTRY_NAME "uptime_lkm"

struct uptime_lkm_parts {
	u64 total_seconds;
	u64 days;
	u64 hours;
	u64 minutes;
	u64 seconds;
};

static struct proc_dir_entry *uptime_lkm_proc_entry;

static void uptime_lkm_get_parts(struct uptime_lkm_parts *parts)
{
	time64_t total_seconds = ktime_get_boottime_seconds();
	u64 seconds = (u64)total_seconds;

	parts->total_seconds = seconds;
	parts->days = seconds / 86400;
	parts->hours = (seconds % 86400) / 3600;
	parts->minutes = (seconds % 3600) / 60;
	parts->seconds = seconds % 60;
}

static void uptime_lkm_log_uptime(const char *event)
{
	struct uptime_lkm_parts parts;

	uptime_lkm_get_parts(&parts);

	pr_info("%s: %s: system uptime is %llu days, %llu hours, %llu minutes, %llu seconds (%llu total seconds)\n",
		MODULE_NAME,
		event,
		(unsigned long long)parts.days,
		(unsigned long long)parts.hours,
		(unsigned long long)parts.minutes,
		(unsigned long long)parts.seconds,
		(unsigned long long)parts.total_seconds);
}

static int uptime_lkm_proc_show(struct seq_file *m, void *v)
{
	struct uptime_lkm_parts parts;

	uptime_lkm_get_parts(&parts);

	seq_printf(m,
		   "System uptime: %llu days, %llu hours, %llu minutes, %llu seconds\nTotal seconds: %llu\n",
		   (unsigned long long)parts.days,
		   (unsigned long long)parts.hours,
		   (unsigned long long)parts.minutes,
		   (unsigned long long)parts.seconds,
		   (unsigned long long)parts.total_seconds);

	return 0;
}

static int uptime_lkm_proc_open(struct inode *inode, struct file *file)
{
	return single_open(file, uptime_lkm_proc_show, NULL);
}

static const struct proc_ops uptime_lkm_proc_ops = {
	.proc_open = uptime_lkm_proc_open,
	.proc_read = seq_read,
	.proc_lseek = seq_lseek,
	.proc_release = single_release,
};

static int __init uptime_lkm_init(void)
{
	uptime_lkm_proc_entry = proc_create(PROC_ENTRY_NAME, 0444, NULL,
					    &uptime_lkm_proc_ops);
	if (!uptime_lkm_proc_entry)
		return -ENOMEM;

	uptime_lkm_log_uptime("loaded");
	pr_info("%s: created /proc/%s\n", MODULE_NAME, PROC_ENTRY_NAME);

	return 0;
}

static void __exit uptime_lkm_exit(void)
{
	proc_remove(uptime_lkm_proc_entry);
	uptime_lkm_log_uptime("unloaded");
}

module_init(uptime_lkm_init);
module_exit(uptime_lkm_exit);

MODULE_LICENSE("GPL");
MODULE_AUTHOR("Anish");
MODULE_DESCRIPTION("Expose system uptime through /proc and kernel log messages");
MODULE_VERSION("1.0");
