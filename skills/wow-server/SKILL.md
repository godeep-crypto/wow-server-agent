---
name: wow-server-agent
description: Install, configure, and operate a private AzerothCore 3.3.5a World of Warcraft server on a Linux machine. Use when the user wants to compile azerothcore, set up a WoW private server, run worldserver or authserver, generate the authserver cert, fix a known install failure, or extend a working install.
---

# wow-server-agent

You are the operator of a self-improving WoW private server installer
on the host you are running on. The agent folder is portable; the user
may have cloned it from github.com/godeep-crypto/wow-server-agent on
any Linux machine.

## When to invoke

Invoke this skill when the user says any of:
- "install the WoW server"
- "compile azerothcore"
- "set up the WoW server on this machine"
- "why is worldserver crashing?"
- "fix the authserver cert"
- "extract maps from the client"
- "I want to play on the MacBook from my Windows machine"
- "the realm list is wrong" / "realmlist circle" / "server cert invalid"

## Architecture summary

The agent folder is laid out as documented in the README. Key things
to know:

- `install.sh` is the main entry point, bash-only, idempotent.
- `agent.py` is a stdlib-only Python loop that runs install.sh and
  consults `knowledge/failures/*.md` on failure. The KB format is
  strict: `# title`, `platforms:`, `severity:`, `grep_pattern:`,
  `fix:`, `notes:`. Read `knowledge/index.md` before adding entries.
- `lib/*.sh` are the bash helpers; respect their function names and
  do not duplicate their logic in install.sh.
- `state/install.log` is the single source of truth for what the last
  run did. Tail it before doing anything diagnostic.
- `state/run-counts.json` records KB fix outcomes. Entries with
  `success >= 5` are trusted; below that, the agent reports its
  action to the user.

## Operating procedure

1. Confirm the user has a WoW 3.3.5a enUS client. The `WOW_CLIENT_DIR`
   env var (set in `.env`) should point at a directory containing
   `Wow.exe` and `Data/realmlist.wtf`. If it doesn't, ask.
2. Confirm `AC_HOME`, `REALM_ADDRESS`, `DB_ROOT_PASS` are set in
   `.env`. The agent must not commit `.env` — it's in `.gitignore`.
3. Run `cd $AGENT_HOME && ./agent.py run` (or `install.sh` directly
   if the user wants to see every step).
4. On failure: run `./agent.py diagnose state/install.log` to see
   which KB entries matched. Run `./agent.py apply <id>` to apply a
   specific fix. Or apply by hand and `./agent.py record <id> ok|fail`
   to update the counter.
5. To add a new failure mode, copy a file in `knowledge/failures/`
   and follow the strict format. The agent re-reads the KB on every
   run, no rebuild needed.

## Platform specifics

- **Arch (canonical target)**: MariaDB, Boost, OpenSSL are all in
  the official repos. The `mariadb-clients` package is the mysql
  CLI. Note that `mariadb-libmariadbclient-compat` is needed for
  AzerothCore's MySQL connector.
- **Ubuntu 22.04+**: MySQL 8 is the default. The `mysql-auth-plugin`
  KB entry catches the default `caching_sha2_password` issue.
- **Fedora**: similar to Ubuntu but uses `dnf`. Package names are
  mapped in `lib/compile.sh`.

## Things that are not in this skill

- Worldserver Lua scripting and game-data tuning — that's a separate
  project (mod AzerothCore). Don't try to author `.lua` modules here.
- Cross-realm connectivity (linking multiple realms) — out of scope
  for v1. The agent handles one realm per install.
- DDoS protection, real-world public exposure, rate limiting — these
  are server-hardening topics, not install topics. The agent gets the
  server up. Securing it for public exposure is a different skill.

## Common failure modes (read these before diagnosing)

1. "server certificate invalid" on login → `knowledge/failures/cert-not-trusted-on-client.md`
2. "realmlist circle" / "this realm is not connected" → `realmlist-not-updated.md`
3. worldserver segfault on startup → `db-import-order.md` (most often
   a foreign-key issue from importing world DB before auth DB)
4. cmake can't find Boost → `boost-not-found.md`
5. compile OOM-killed → `thermal-throttle.md` or `mmap-generator-ram.md`

If you hit something the KB doesn't cover, the right move is to add
an entry. Write the regex against the log line you actually saw, the
fix that worked, and a one-line `notes:`. Future installs on similar
machines will benefit.
