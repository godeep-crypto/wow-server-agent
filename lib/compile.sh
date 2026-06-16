# compile.sh — AzerothCore source, build, install.
# Sourced by install.sh.

AC_REPO="${AC_REPO:-https://github.com/azerothcore/azerothcore-wotlk.git}"
AC_BRANCH="${AC_BRANCH:-master}"
AC_DB_REPO="${AC_DB_REPO:-https://github.com/azerothcore/acore-mysql-world.git}"
AC_DB_AUTH_REPO="${AC_DB_AUTH_REPO:-https://github.com/azerothcore/acore-mysql-auth.git}"
AC_DB_CHAR_REPO="${AC_DB_CHAR_REPO:-https://github.com/azerothcore/acore-mysql-characters.git}"

: "${AC_HOME:?AC_HOME must be set (default in .env.example)}"
AC_SRC="$AC_HOME/azerothcore-wotlk"
AC_BUILD="$AC_HOME/build"
AC_RUN="$AC_HOME/run"

deps_install() {
    info "installing build dependencies via $PKG_MGR..."
    case "$PKG_MGR" in
        pacman)
            $PKG_UPDATE
            $PKG_INSTALL git cmake gcc make openssl boost boost-libs \
                         mariadb mariadb-clients libmariadbclient-compat \
                         readline zlib bzip2 ncurses
            ;;
        apt)
            $PKG_UPDATE
            $PKG_INSTALL git cmake build-essential libssl-dev libboost-all-dev \
                         mariadb-server mariadb-client libmariadb-dev \
                         libreadline-dev zlib1g-dev libbz2-dev libncurses5-dev
            ;;
        dnf)
            $PKG_UPDATE
            $PKG_INSTALL git cmake gcc-c++ make openssl-devel boost-devel \
                         mariadb-server mariadb-devel \
                         readline-devel zlib-devel bzip2-devel ncurses-devel
            ;;
        *)
            err "no deps recipe for $PKG_MGR. See AzerothCore wiki for your distro."
            return 1
            ;;
    esac
}

ac_clone() {
    mkdir -p "$AC_HOME"
    if [[ -d "$AC_SRC/.git" ]]; then
        info "azerothcore-wotlk already cloned at $AC_SRC — fetching instead"
        (cd "$AC_SRC" && git fetch --all --tags --prune)
        (cd "$AC_SRC" && git checkout "$AC_BRANCH")
        (cd "$AC_SRC" && git pull --ff-only || warn "pull was not fast-forward; continuing")
    else
        run_step "clone azerothcore-wotlk" \
            git clone --depth=1 --branch "$AC_BRANCH" "$AC_REPO" "$AC_SRC"
    fi
}

ac_submodule_init() {
    info "initializing submodules (this pulls in module deps)..."
    (cd "$AC_SRC" && git submodule update --init --recursive --depth=1)
}

ac_cmake() {
    : "${AC_BUILD_TYPE:=Release}"
    info "running cmake (type=$AC_BUILD_TYPE)..."
    mkdir -p "$AC_BUILD"
    (cd "$AC_BUILD" && cmake -S "$AC_SRC" -B . \
        -DCMAKE_BUILD_TYPE="$AC_BUILD_TYPE" \
        -DCMAKE_INSTALL_PREFIX="$AC_RUN" \
        -DTOOLS=1 \
        -DWITH_WARNINGS=0 \
        -DUSE_SCRIPTPCH=1 \
        -DUSE_COREPCH=1 \
        -DENABLE_APPSERVER=0 \
        -DBOOST_ROOT=/usr/include/boost 2>&1 | tee -a "$LOG_FILE")
}

# Limit -j so a 2014 MBP doesn't thermal-throttle. 2 jobs per core,
# capped at 4, with a min of 2. Tunable via AC_MAKEFLAGS.
ac_make() {
    local cores jobs
    cores="$(nproc 2>/dev/null || echo 2)"
    jobs=$(( cores * 2 ))
    [[ $jobs -gt 4 ]] && jobs=4
    [[ $jobs -lt 2 ]] && jobs=2
    jobs="${AC_MAKEFLAGS:-$jobs}"
    info "compiling with -j$jobs (cores=$cores) — this is the long step..."
    run_step "make -j$jobs" make -C "$AC_BUILD" -j"$jobs"
}

ac_install() {
    run_step "make install" make -C "$AC_BUILD" install
    ok "servers installed to $AC_RUN"
}

# Sanity: the binaries exist and are executable.
ac_smoke_test() {
    local ws="$AC_RUN/bin/worldserver"
    local as="$AC_RUN/bin/authserver"
    [[ -x "$ws" ]] || { err "missing $ws"; return 1; }
    [[ -x "$as" ]] || { err "missing $as"; return 1; }
    ok "worldserver and authserver present"
}
