# map_extractor fails: client isn't 3.3.5a enUS
platforms: all
severity: high
grep_pattern: map_extractor.*not.*3.3.5|Client build is.*not supported|Wrong client version|MPQ.*not found|unable to open MPQ
fix: echo "WotLK map extractors require a 3.3.5a (build 12340) enUS client. Verify the client: $WOW_CLIENT_DIR/Wow.exe should be ~7.7MB and Data/common.MPQ should be ~2.7GB. A retail or TBC client will not work." && false
notes: Cannot be auto-fixed. The user must obtain the correct client. Common mistake: using a 3.3.5a private-server repack client (which has been pre-extracted and lacks MPQ files) or a Cata/MoP client. The fix is informational; escalate.
