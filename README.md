# wow-server-agent

A portable, self-improving agent that installs a private [AzerothCore]
World of Warcraft 3.3.5a (WotLK) server on a fresh Linux box, and learns
from the errors it hits.

Built so that one install process works on every machine you own: a
2014 MacBook Pro running Arch Linux (the canonical target), an Ubuntu
server, a Raspberry Pi, a VPS — all from the same folder.

## What it does

1. Detects OS and package manager
2. Installs build dependencies (cmake, gcc, Boost, OpenSSL, MySQL/MariaDB)
3. Clones AzerothCore and its database repos
4. Compiles `worldserver` and `authserver` (idempotent, resumable)
5. Sets up the three databases (acore_auth, acore_characters, acore_world)
6. Generates the authserver TLS cert and the client-side `AuthServer.pem`
7. Extracts maps/vmaps/mmaps from your local 3.3.5a client
8. Starts the servers and writes LAN realmlist addresses
9. Remembers every error it hit, every fix that worked, and how often —
   in a plain-markdown knowledge base the next install can grep.

## Quick start

On a fresh Arch Linux box:

```
git clone https://github.com/godeep-crypto/wow-server-agent
cd wow-server-agent
cp .env.example .env
# edit .env to set WOW_CLIENT_DIR and DB_ROOT_PASS
./install.sh
```

That's it. The script will:

- refuse to run as root (creates a `_runas` user if you insist)
- detect your OS, install packages
- log every step to `state/install.log`
- on failure, consult `knowledge/failures/`
- if it finds a matching fix, apply it and retry
- if it can't, stop and tell you exactly what to do

## What you need before you start

- A WotLK 3.3.5a enUS client. The cleanest public source is
  github.com/devovh/wotlk (linked from a 3.3.5a server gist).
  You have one already at `~/Videos/woltk/merge/wow_client`.
- 10 GB free disk for the build dir, 30 GB total recommended
- Patience for the first compile (~30-60 min on a 2014 MBP)

## Layout

```
install.sh          # the main installer (bash, idempotent)
agent.py            # the LLM-optional retry/learning loop
lib/                # bash helpers (config, db, compile, cert)
knowledge/          # markdown failure modes + grep-able fixes
skills/             # optional Hermes Agent skill definition
state/              # install logs, run counters, machine profile (gitignored)
```

## How the learning works

Every install step captures its stderr. On failure, the agent greps the
log for patterns in `knowledge/failures/*.md`. Each entry has a
`grep_pattern`, a `platforms:` filter, and a `fix:` command. Matches get
applied, outcomes get recorded in `state/run-counts.json`.

This means: the second install on a new machine is faster than the
first. The tenth install, on a similar OS, is nearly silent.

The knowledge base is plain markdown. You can read, edit, and
contribute fixes by hand. There is no database, no proprietary format,
no opaque embeddings.

## Platform support

- Arch Linux — primary target, full coverage
- Ubuntu / Debian — works, may need to install `software-properties-common`
  and add the MySQL APT repo for MySQL 8
- Fedora / RHEL — works via `dnf`, package names differ
- macOS — not supported (AzerothCore compiles but `worldserver`
  depends on Linux-specific epoll/iouring behavior)

## License

MIT. See `LICENSE`.
