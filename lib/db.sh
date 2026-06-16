# db.sh — MySQL/MariaDB setup, database creation, user grants.
# Sourced by install.sh.

db_install() {
    info "installing MySQL/MariaDB..."
    case "$PKG_MGR" in
        pacman)
            run_step "install mariadb" sudo pacman -S --noconfirm --needed mariadb
            run_step "initialize mariadb datadir" sudo mariadb-install-db --user=mysql --basedir=/usr --datadir=/var/lib/mysql
            run_step "enable+start mariadb" sudo systemctl enable --now mariadb
            ;;
        apt)
            export DEBIAN_FRONTEND=noninteractive
            run_step "install mariadb-server" $PKG_INSTALL mariadb-server
            run_step "enable+start mariadb" sudo systemctl enable --now mariadb
            ;;
        dnf)
            run_step "install mariadb-server" $PKG_INSTALL mariadb-server
            run_step "enable+start mariadb" sudo systemctl enable --now mariadb
            ;;
        *)
            err "no DB installer for pkg manager: $PKG_MGR"
            return 1
            ;;
    esac
}

# Ensure MySQL is using mysql_native_password (AzerothCore auth
# requires it; mysql 8 default is caching_sha2_password which breaks).
db_force_native_password() {
    info "ensuring mysql_native_password compatibility..."
    case "$PKG_MGR" in
        pacman) conf=/etc/my.cnf.d/mariadb-server.cnf ;;
        apt)    conf=/etc/mysql/mariadb.conf.d/99-acore.cnf ;;
        dnf)    conf=/etc/my.cnf.d/mariadb-server.cnf ;;
    esac
    if [[ -f "$conf" ]] && ! grep -q "default-authentication-plugin" "$conf" 2>/dev/null; then
        sudo tee -a "$conf" >/dev/null <<'EOF'

# Added by wow-server-agent for AzerothCore auth compatibility
[mysqld]
default-authentication-plugin = mysql_native_password
EOF
        run_step "restart mariadb for plugin change" sudo systemctl restart mariadb
    else
        info "auth plugin already set or config path unknown (continuing)"
    fi
}

# Set the root password if .env has DB_ROOT_PASS and the server has no root pw.
db_set_root_password() {
    : "${DB_ROOT_PASS:?DB_ROOT_PASS must be set in .env}"
    info "ensuring root@localhost has password set..."
    # Try unix_socket auth first (mariadb default on some distros),
    # then password auth. Whichever works, use it to set the password.
    if mysql -u root -e "SELECT 1" >/dev/null 2>&1; then
        # socket auth works, set the password now
        mysql -u root <<SQL
ALTER USER 'root'@'localhost' IDENTIFIED BY '${DB_ROOT_PASS}';
FLUSH PRIVILEGES;
SQL
    elif mysql -u root -p"${DB_ROOT_PASS}" -e "SELECT 1" >/dev/null 2>&1; then
        info "root password already matches .env"
    else
        err "cannot reach mariadb as root (neither socket nor password)"
        return 1
    fi
}

# Create the three AzerothCore databases and a non-root admin user.
db_create_acore() {
    : "${DB_ROOT_PASS:?DB_ROOT_PASS must be set in .env}"
    : "${AC_DB_USER:=acore}" "${AC_DB_PASS:=acore}"
    info "creating AzerothCore databases and user '$AC_DB_USER'..."
    mysql -u root -p"${DB_ROOT_PASS}" <<SQL
CREATE DATABASE IF NOT EXISTS acore_auth       CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE DATABASE IF NOT EXISTS acore_characters CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE DATABASE IF NOT EXISTS acore_world      CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER IF NOT EXISTS '${AC_DB_USER}'@'localhost' IDENTIFIED BY '${AC_DB_PASS}';
GRANT ALL PRIVILEGES ON acore_auth.*       TO '${AC_DB_USER}'@'localhost';
GRANT ALL PRIVILEGES ON acore_characters.* TO '${AC_DB_USER}'@'localhost';
GRANT ALL PRIVILEGES ON acore_world.*      TO '${AC_DB_USER}'@'localhost';
FLUSH PRIVILEGES;
SQL
    ok "acore databases + user '$AC_DB_USER' ready"
}

db_smoke_test() {
    : "${AC_DB_USER:=acore}" "${AC_DB_PASS:=acore}"
    info "DB smoke test..."
    mysql -u"$AC_DB_USER" -p"$AC_DB_PASS" -e "SHOW DATABASES LIKE 'acore_%';" 2>&1 | tee -a "$LOG_FILE"
}
