# config.sh — shared logging, env loading, OS detection.
# Sourced by install.sh and the lib/*.sh helpers. Don't execute directly.

# Strict mode. Treat unset vars and pipe failures as errors.
set -Eeuo pipefail

# Where the agent lives. Caller sets AGENT_HOME before sourcing.
: "${AGENT_HOME:?AGENT_HOME must be set before sourcing config.sh}"

# --- paths ------------------------------------------------------------------
STATE_DIR="$AGENT_HOME/state"
LIB_DIR="$AGENT_HOME/lib"
KB_DIR="$AGENT_HOME/knowledge/failures"
LOG_FILE="$STATE_DIR/install.log"
RUN_COUNTS="$STATE_DIR/run-counts.json"
MACHINE_PROFILE="$STATE_DIR/machine-profile.json"
ENV_FILE="$AGENT_HOME/.env"

mkdir -p "$STATE_DIR"

# --- env loading ------------------------------------------------------------
load_env() {
    if [[ -f "$ENV_FILE" ]]; then
        # shellcheck disable=SC1090
        set -a
        . "$ENV_FILE"
        set +a
    fi
}

# --- logging ----------------------------------------------------------------
log() {
    local level="$1"; shift
    local ts
    ts="$(date -Iseconds 2>/dev/null || date)"
    local line="[$ts] [$level] $*"
    # tee so the log file and stdout both see it
    echo "$line" | tee -a "$LOG_FILE" >&2
}
info()  { log "INFO"  "$@"; }
warn()  { log "WARN"  "$@"; }
err()   { log "ERROR" "$@"; }
ok()    { log "OK"    "$@"; }

# Run a command, capture combined output to LOG_FILE, also print stdout live.
# Returns the command's exit code. Usage: run_step "label" cmd args...
run_step() {
    local label="$1"; shift
    info "--- STEP: $label ---"
    local tmp
    tmp="$(mktemp)"
    local rc=0
    if "$@" 2>&1 | tee "$tmp" | tee -a "$LOG_FILE" >&2; then
        rc=0
    else
        rc=$?
    fi
    if [[ $rc -ne 0 ]]; then
        err "step '$label' failed (exit $rc). Log: $LOG_FILE"
        # Emit the last 50 lines of the captured output for fast diagnosis.
        tail -n 50 "$tmp" | sed 's/^/  | /' >&2
    fi
    rm -f "$tmp"
    return $rc
}

# --- OS detection -----------------------------------------------------------
detect_os() {
    OS_NAME="unknown"
    PKG_MGR="unknown"
    PKG_INSTALL=""
    PKG_UPDATE=""
    if [[ -f /etc/os-release ]]; then
        # shellcheck disable=SC1091
        . /etc/os-release
        OS_NAME="${ID:-unknown}"
        case "$ID" in
            arch|archarm|manjaro)
                PKG_MGR="pacman"
                PKG_UPDATE="sudo pacman -Syu --noconfirm"
                PKG_INSTALL="sudo pacman -S --noconfirm --needed"
                ;;
            ubuntu|debian|pop|linuxmint)
                PKG_MGR="apt"
                PKG_UPDATE="sudo apt-get update -y"
                PKG_INSTALL="sudo apt-get install -y"
                ;;
            fedora|rhel|centos|rocky|almalinux)
                PKG_MGR="dnf"
                PKG_UPDATE="sudo dnf -y check-update || true"
                PKG_INSTALL="sudo dnf -y install"
                ;;
            *)
                warn "unrecognized ID='$ID', falling back to detection"
                ;;
        esac
    fi
    if [[ "$PKG_MGR" == "unknown" ]]; then
        if command -v pacman >/dev/null 2>&1; then PKG_MGR="pacman"; fi
        if command -v apt-get >/dev/null 2>&1; then PKG_MGR="apt"; fi
        if command -v dnf >/dev/null 2>&1; then PKG_MGR="dnf"; fi
    fi
    info "detected OS: $OS_NAME / pkg: $PKG_MGR"
}

# --- machine profile --------------------------------------------------------
write_machine_profile() {
    local cpu mem disk
    cpu="$(nproc 2>/dev/null || echo 1)"
    mem="$(awk '/MemTotal/ {print int($2/1024)}' /proc/meminfo 2>/dev/null || echo 0)"
    disk="$(df -BG --output=avail "$AGENT_HOME" 2>/dev/null | tail -1 | tr -dc '0-9' || echo 0)"
    cat > "$MACHINE_PROFILE" <<EOF
{
  "hostname": "$(hostname)",
  "os": "$OS_NAME",
  "pkg_manager": "$PKG_MGR",
  "kernel": "$(uname -r)",
  "cpu_count": $cpu,
  "mem_mb": $mem,
  "disk_free_gb": $disk,
  "first_seen": "$(date -Iseconds 2>/dev/null || date)",
  "agent_version": "$(cat "$AGENT_HOME/VERSION" 2>/dev/null || echo dev)"
}
EOF
    info "machine profile written to $MACHINE_PROFILE"
}

# --- run counters (for the learning loop) ----------------------------------
bump_counter() {
    local key="$1"
    local result="$2"   # "success" or "failure"
    python3 - "$RUN_COUNTS" "$key" "$result" <<'PY'
import json, os, sys
path, key, result = sys.argv[1], sys.argv[2], sys.argv[3]
try:
    with open(path) as f:
        data = json.load(f)
except (FileNotFoundError, json.JSONDecodeError):
    data = {}
data.setdefault(key, {"success": 0, "failure": 0})
data[key][result] = data[key].get(result, 0) + 1
os.makedirs(os.path.dirname(path), exist_ok=True)
with open(path, "w") as f:
    json.dump(data, f, indent=2, sort_keys=True)
PY
}

# --- safety nets ------------------------------------------------------------
require_root() {
    if [[ $EUID -ne 0 ]]; then
        err "this step requires root. re-run with sudo, or set AC_NO_SUDO=1 to skip."
        return 1
    fi
}

require_cmd() {
    local cmd="$1"
    if ! command -v "$cmd" >/dev/null 2>&1; then
        err "required command '$cmd' is not installed"
        return 1
    fi
}

require_env() {
    local var="$1"
    if [[ -z "${!var:-}" ]]; then
        err "required env var '$var' is not set. Edit $ENV_FILE."
        return 1
    fi
}
