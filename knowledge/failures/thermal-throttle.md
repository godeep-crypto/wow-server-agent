# Compile killed by OOM on low-RAM machines (e.g. 2014 MBP 8GB)
platforms: all
severity: low
grep_pattern: Killed|signal 9|SIGKILL.*cc1plus|out of memory|virtual memory exhausted
fix: bash -c 'echo reducing -j to 2; export AC_MAKEFLAGS=2; cd ${AC_HOME:-$HOME/wow-server}/build && make -j2'
notes: 2014 MacBook Pro with 8GB RAM will OOM-kill cc1plus if -j is set to nproc. Cap at 2-3 jobs on 8GB. 16GB+ machines can go to 4. The fix above retries with -j2; if that also OOMs, -j1.
