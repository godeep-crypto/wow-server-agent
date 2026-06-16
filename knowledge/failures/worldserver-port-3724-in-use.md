# worldserver 8085 (or authserver 3724) port already in use
platforms: all
severity: high
grep_pattern: bind: address already in use|Address already in use.*8085|Address already in use.*3724|listen.*failed
fix: bash -c 'ss -tlnp 2>/dev/null | grep -E ":(3724|8085|3306)" || sudo lsof -i :3724 -i :8085 -i :3306 2>/dev/null; echo "kill the PID listed, or change the port in etc/worldserver.conf / etc/authserver.conf"'
notes: Common on dev machines running multiple azerothcore checkouts. The fix is informational: the agent should print which process owns the port and let the user decide.
