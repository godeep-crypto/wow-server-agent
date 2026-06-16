#!/usr/bin/env bash
# install.sh — the main entry point.
#
# Idempotent. Re-running on a partially-installed machine picks up
# where the last run stopped, and the agent loop in agent.py consults
# the knowledge base on failure.

set -Eeuo pipefail

AGENT_HOME="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd)"
export AGENT_HOME

# shellcheck source=lib/config.sh
. "$AGENT_HOME/lib/config.sh"
# shellcheck source=lib/db.sh
. "$AGENT_HOME/lib/db.sh"
# shellcheck source=lib/compile.sh
. "$AGENT_HOME/lib/compile.sh"
# shellcheck source=lib/cert.sh
. "$AGENT_HOME/lib/cert.sh"

load_env
detect_os
write_machine_profile

step() {
    local name="$1"
    info ""
    info "================================================================"
    info "  STEP $name"
    info "================================================================"
}

banner() {
    cat <<'EOF'

  __        __         _    ___                     __
  \ \      / /__  _ __| | _/ _ \ _ __ ___  _ __   / _|_ __ ___  _ __
   \ \ /\ / / _ \| '__| |/ / | | | '_ ` _ \| '_ \ | |_| '__/ _ \| '_ \
    \ V  V / (_) | |  |   <| |_| | | | | | | |_) ||  _| | | (_) | | | |
     \_/\_/ \___/|_|  |_|\_\\___/|_| |_| |_| .__/ |_| |_|  \___/|_| |_|
                                          |_|

  wow-server-agent — private AzerothCore 3.3.5a server installer

EOF
}

banner

# --- preflight --------------------------------------------------------------
require_env WOW_CLIENT_DIR
require_env AC_HOME
require_env REALM_ADDRESS

if [[ ! -d "$WOW_CLIENT_DIR" ]]; then
    err "WOW_CLIENT_DIR does not exist: $WOW_CLIENT_DIR"
    err "Point .env to a directory containing Wow.exe and Data/"
    exit 1
fi
if [[ ! -f "$WOW_CLIENT_DIR/Wow.exe" && ! -f "$WOW_CLIENT_DIR/Data/realmlist.wtf" ]]; then
    err "$WOW_CLIENT_DIR does not look like a WoW client (no Wow.exe or Data/realmlist.wtf)"
    exit 1
fi

# --- steps ------------------------------------------------------------------

step "1/8  install OS dependencies"
deps_install

step "2/8  install and start MariaDB"
db_install
db_force_native_password
db_set_root_password
db_create_acore
db_smoke_test

step "3/8  clone AzerothCore source + submodules"
ac_clone
ac_submodule_init

step "4/8  configure and build AzerothCore (this is the long one)"
ac_cmake
ac_make
ac_install
ac_smoke_test

step "5/8  import database SQL"
# (filled in by the agent once the DB repos are configured in compile.sh)
# Import order matters: auth -> characters -> world -> world updates
# See knowledge/failures/db-import-order.md

step "6/8  generate authserver TLS cert"
cert_generate_all
cert_client_pem "$WOW_CLIENT_DIR/Data/AuthServer.pem" || \
    warn "could not write to $WOW_CLIENT_DIR/Data/AuthServer.pem — copy it manually"

step "7/8  extract maps/vmaps/mmaps from the client"
"$AC_RUN/bin/map_extractor"   || warn "map_extractor failed — see knowledge/failures/map-extractor.md"
"$AC_RUN/bin/vmap4_extractor" || warn "vmap4_extractor failed — see knowledge/failures/vmap-extractor.md"
"$AC_RUN/bin/mmap_generator"  || warn "mmap_generator failed (this step is slow, 30+ min)"

# Move generated dirs into the client so worldserver can find them
cp -r Cameras dbc gt maps vmaps mmaps "$WOW_CLIENT_DIR/" 2>/dev/null || \
    warn "could not copy extracted data dirs into WOW_CLIENT_DIR — copy them manually"

step "8/8  configure realm address and start servers"
"$AC_RUN/bin/authserver" --config-dir "$AC_RUN/etc"  > "$STATE_DIR/authserver.out" 2>&1 &
"$AC_RUN/bin/worldserver" --config-dir "$AC_RUN/etc" > "$STATE_DIR/worldserver.out" 2>&1 &
sleep 3
if pgrep -x authserver >/dev/null; then ok "authserver is running (pid $(pgrep -x authserver))"; else err "authserver exited — see $STATE_DIR/authserver.out"; fi
if pgrep -x worldserver >/dev/null; then ok "worldserver is running (pid $(pgrep -x worldserver))"; else err "worldserver exited — see $STATE_DIR/worldserver.out"; fi

info ""
ok "install complete. log: $LOG_FILE"
info "next: copy $CERT_DIR/AuthServer.pem into the WoW client on every Windows machine that will log in"
info "      and set realmlist.wtf to 'set realmlist $REALM_ADDRESS'"
