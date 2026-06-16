# mmap_generator OOM-killed; needs <= 4GB heap
platforms: all
severity: medium
grep_pattern: mmap.*Killed|mmap.*out of memory|terminate called after throwing.*bad_alloc
fix: bash -c 'echo "mmap_generator is single-threaded and very memory-hungry. On 8GB MBP run with: ulimit -v 4194304; $AC_RUN/bin/mmap_generator"; ulimit -v 4194304 && $AC_RUN/bin/mmap_generator'
notes: mmap_generator processes every map and allocates gigabytes. On 8GB machines it OOMs. The ulimit -v 4194304 caps virtual memory at 4GB and forces the OS to swap instead of OOM-killing (slower but completes). On 16GB+ machines, this shouldn't be needed.
