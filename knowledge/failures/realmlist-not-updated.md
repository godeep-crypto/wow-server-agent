# Client realmlist.wtf still points at the old Blizzard address
platforms: all
severity: medium
grep_pattern: This realm is not connected.*realmlist|us.logon.worldofwarcraft.com|eu.logon.worldofwarcraft.com
fix: bash -c 'echo "set realmlist ${REALM_ADDRESS:-127.0.0.1}" > "${WOW_CLIENT_DIR:-./wow_client}/Data/enUS/realmlist.wtf && echo "wrote ${WOW_CLIENT_DIR}/Data/enUS/realmlist.wtf"'
notes: The default client realmlist.wtf points at the public Blizzard auth servers, which reject private clients. The fix writes the LAN address from .env (REALM_ADDRESS) into the client's realmlist. Run once after install, and after every client re-extract.
