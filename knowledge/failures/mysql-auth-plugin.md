# MySQL 8 default auth plugin breaks AzerothCore auth
platforms: arch, ubuntu
severity: high
grep_pattern: caching_sha2_password|Access denied.*using password.*YES|Unknown authentication method
fix: sudo bash -c 'cat > /etc/my.cnf.d/99-acore.cnf <<EOF
[mysqld]
default-authentication-plugin = mysql_native_password
EOF
systemctl restart mariadb 2>/dev/null || systemctl restart mysql'
notes: MySQL 8 defaults to caching_sha2_password which azerothcore's auth server doesn't support. Setting the plugin to mysql_native_password globally fixes it. On Arch (mariadb) the config dir is /etc/my.cnf.d/, on Ubuntu it's /etc/mysql/mariadb.conf.d/ or /etc/mysql/mysql.conf.d/. Restart the service after.
