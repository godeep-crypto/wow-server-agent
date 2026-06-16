# Database import order: auth -> characters -> world -> world updates
platforms: all
severity: high
grep_pattern: Cannot add or update a child row.*foreign key|FOREIGN KEY.*constraint.*fail|Table .acore_world..table .acore_auth. doesn't exist
fix: echo 'Always import in this order: 1) acore_auth (base + updates), 2) acore_characters (base + updates), 3) acore_world (base + updates), 4) world custom data. Foreign keys from characters and world tables reference auth.account, so auth MUST be imported first.'
notes: This is a sequencing rule, not a shell fix. The agent.py fix is to print the rule and stop; the install.sh step 5 needs to enforce it. Look at $AC_SRC/data/sql/apply_sql.sh or use the azerothcore 'db_assembler' or 'client_server' tool to do it right.
