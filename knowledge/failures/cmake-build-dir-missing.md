# build/ dir was removed between runs
platforms: all
severity: low
grep_pattern: build directory does not exist|directory.*not.*found.*CMakeFiles|Error: missing build/
fix: mkdir -p ${AC_HOME:-$HOME/wow-server}/build && echo "recreated build dir, re-run install.sh"
notes: This is more of a recovery hint than a real failure. The user (or a prior run with --clean) wiped build/ but the agent's state file thinks we're past the cmake step. Recreate the dir and let cmake re-run.
