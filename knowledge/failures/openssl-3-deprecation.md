# OpenSSL 3.0 deprecation warnings treated as errors
platforms: all
severity: medium
grep_pattern: error: .* is deprecated.*declared here|deprecated in OpenSSL 3.0
fix: bash -c 'cd $AC_HOME/azerothcore-wotlk && grep -rl "OPENSSL_API_COMPAT" cmake 2>/dev/null | head -3 && sed -i "s/0x10101000L/0x30000000L/g; s/0x10100000L/0x30000000L/g" $(grep -rl OPENSSL_API_COMPAT cmake) 2>/dev/null || true; echo "Re-run cmake with -DAC_OPENSSL_VERSION=3.0"'
notes: AzerothCore on older commits hardcoded OPENSSL_API_COMPAT=0x10101000L. Bumping the macro to 0x30000000L makes the deprecation warnings go away. The fix command is conservative — it only edits cmake/ files and only if the macro is present.
