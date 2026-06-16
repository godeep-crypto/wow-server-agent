# vmap extractor fails: Cameras/ dir missing
platforms: all
severity: medium
grep_pattern: vmap.*Cameras.*not found|Cameras.*does not exist|GameObject.*Cameras
fix: bash -c 'cp -r "${WOW_CLIENT_DIR:-./wow_client}/Cameras" "${WOW_CLIENT_DIR:-./wow_client}/Cameras.bak" 2>/dev/null; "$AC_RUN/bin/vmap4_extractor" -d "${WOW_CLIENT_DIR:-./wow_client}" 2>&1 | tail -5'
notes: The vmap extractor reads from the Cameras/ folder in the client. Some clients (especially repacks) have it stripped. Solution: re-extract from a clean source client, or pass -d to vmap4_extractor to point at a different client dir.
