#!/usr/bin/env bash
# System Health Monitoring Script
# Monitors CPU, memory, disk usage, and top running processes.
# Logs alerts to both stdout and a log file when thresholds are exceeded.

set -uo pipefail

CPU_THRESHOLD="${CPU_THRESHOLD:-80}"
MEM_THRESHOLD="${MEM_THRESHOLD:-80}"
DISK_THRESHOLD="${DISK_THRESHOLD:-80}"
PROC_THRESHOLD="${PROC_THRESHOLD:-300}"
LOG_FILE="${LOG_FILE:-/tmp/system_health.log}"

timestamp() {
    date "+%Y-%m-%d %H:%M:%S"
}

log_msg() {
    local level="$1"
    local message="$2"
    printf "[%s] [%s] %s\n" "$(timestamp)" "$level" "$message" | tee -a "$LOG_FILE"
}

check_cpu() {
    # Calculate busy CPU percentage from /proc/stat over a 1-second interval
    read -r _ u1 n1 s1 i1 w1 q1 sq1 st1 _ < /proc/stat
    sleep 1
    read -r _ u2 n2 s2 i2 w2 q2 sq2 st2 _ < /proc/stat

    local idle1=$((i1 + w1))
    local idle2=$((i2 + w2))
    local total1=$((u1 + n1 + s1 + i1 + w1 + q1 + sq1 + st1))
    local total2=$((u2 + n2 + s2 + i2 + w2 + q2 + sq2 + st2))

    local total_diff=$((total2 - total1))
    local idle_diff=$((idle2 - idle1))
    local usage=0
    if (( total_diff > 0 )); then
        usage=$(( (100 * (total_diff - idle_diff)) / total_diff ))
    fi

    if (( usage > CPU_THRESHOLD )); then
        log_msg "ALERT" "CPU usage is ${usage}% (threshold: ${CPU_THRESHOLD}%)"
        return 1
    fi
    log_msg "OK" "CPU usage is ${usage}% (threshold: ${CPU_THRESHOLD}%)"
    return 0
}

check_memory() {
    local usage
    usage=$(free | awk '/^Mem:/ { printf "%.0f", ($3 / $2) * 100 }')

    if (( usage > MEM_THRESHOLD )); then
        log_msg "ALERT" "Memory usage is ${usage}% (threshold: ${MEM_THRESHOLD}%)"
        return 1
    fi
    log_msg "OK" "Memory usage is ${usage}% (threshold: ${MEM_THRESHOLD}%)"
    return 0
}

check_disk() {
    local alerts=0
    while read -r fs pct mount; do
        pct_num="${pct%\%}"
        if (( pct_num > DISK_THRESHOLD )); then
            log_msg "ALERT" "Disk usage on ${mount} (${fs}) is ${pct} (threshold: ${DISK_THRESHOLD}%)"
            alerts=$((alerts + 1))
        else
            log_msg "OK" "Disk usage on ${mount} (${fs}) is ${pct} (threshold: ${DISK_THRESHOLD}%)"
        fi
    done < <(df -P -x tmpfs -x devtmpfs | awk 'NR>1 {print $1, $5, $6}')
    return "$alerts"
}

check_processes() {
    local proc_count
    proc_count=$(ps -e --no-headers | wc -l)
    if (( proc_count > PROC_THRESHOLD )); then
        log_msg "ALERT" "Running process count is ${proc_count} (threshold: ${PROC_THRESHOLD})"
        log_msg "INFO" "Top 5 CPU processes:\n$(ps -eo pid,comm,%cpu,%mem --sort=-%cpu | head -n 6)"
        return 1
    fi
    log_msg "OK" "Running process count is ${proc_count} (threshold: ${PROC_THRESHOLD})"
    return 0
}

main() {
    local failures=0
    log_msg "INFO" "Starting system health check (log: ${LOG_FILE})"
    check_cpu || failures=$((failures + 1))
    check_memory || failures=$((failures + 1))
    check_disk || failures=$((failures + 1))
    check_processes || failures=$((failures + 1))

    if (( failures > 0 )); then
        log_msg "SUMMARY" "Health check finished with ${failures} alert(s)."
        exit 1
    fi
    log_msg "SUMMARY" "All system health checks passed."
    exit 0
}

main "$@"
