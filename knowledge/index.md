# Knowledge Base Index

This is the searchable, grep-friendly failure-mode index for `agent.py`.
Each file in `failures/` follows a strict markdown convention that the
agent parser reads:

    # Title (one line)
    platforms: arch, ubuntu, fedora   (or empty for all)
    severity: high|medium|low
    grep_pattern: <case-insensitive regex matched against the install log>
    fix: <single shell command, may contain pipes, redirects, sudo>
    notes: <freeform>

To add a new failure mode: copy any file in `failures/`, edit it,
commit. The next `agent.py run` will see it.

## Current entries

| id                              | platforms    | severity | what it catches                                  |
|---------------------------------|--------------|----------|--------------------------------------------------|
| mysql-auth-plugin               | arch, ubuntu | high     | MySQL 8 default `caching_sha2_password` break    |
| mariadb-not-running             | all          | high     | service didn't start after install               |
| boost-not-found                 | all          | high     | cmake can't locate Boost                         |
| openssl-3-deprecation           | all          | medium   | openssl 3.0 deprecation warnings as errors       |
| gcc-too-old                     | all          | high     | gcc < 11 hits azerothcore's C++17 wall           |
| submodule-fail                  | all          | medium   | `git submodule update` fails on shallow clone    |
| cmake-build-dir-missing         | all          | low      | `build/` was deleted between runs                |
| thermal-throttle                | all          | low      | compile hits SIGKILL from OOM on 8GB MBP         |
| worldserver-port-3724-in-use    | all          | high     | 3724 already bound, worldserver exits            |
| authserver-port-3724-bind       | all          | high     | authserver can't bind 3724                       |
| db-import-order                 | all          | high     | world DB imported before auth DB, FK error       |
| realmlist-not-updated           | all          | medium   | client realmlist.wtf still points to blizzard    |
| cert-not-trusted-on-client      | all          | high     | `server certificate invalid` on login            |
| map-extractor-missing-client    | all          | high     | `map_extractor` fails: client not 3.3.5a enUS    |
| vmap-extractor-cameras          | all          | medium   | vmap extractor dies on `Cameras/` not present    |
| mmap-generator-ram              | all          | medium   | mmap generator OOM-killed; needs <= 4GB heap      |

## Adding fixes

Two ways:

1. Edit a file by hand and commit.
2. When the agent fails on something new, run:
       ./agent.py record <id> fail
   to mark an existing entry as having failed, then update the entry.
   Or create a new file with a regex that matches the log, a fix
   command, and a title that explains the symptom.

The run counter is updated automatically. Entries with
`success >= 5` are considered "trusted" by the agent — it will apply
them silently. Entries below that threshold are still applied, but
the agent reports what it's doing.
