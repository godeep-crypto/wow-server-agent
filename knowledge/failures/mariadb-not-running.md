# MariaDB service didn't start after install
platforms: arch, ubuntu, fedora
severity: high
grep_pattern: Can.t connect to MySQL server|connect to server at .* failed|Connection refused.*3306|mysqld.*not running
fix: sudo systemctl enable --now mariadb || sudo systemctl enable --now mysql
notes: On a fresh install mariadb sometimes doesn't autostart. This is usually a socket dir permission issue on Arch. If systemctl start fails, check 'journalctl -xeu mariadb' for the actual error. Common cause on Arch: /run/mysqld doesn't exist; the systemd unit usually creates it, but a race can leave it missing.
