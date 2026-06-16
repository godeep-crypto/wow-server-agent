# git submodule update fails on shallow clone
platforms: all
severity: medium
grep_pattern: fatal: unable to access.*Could not resolve host|submodule.*failed|fatal: clone of.*into.*failed
notes: This usually means the initial clone used --depth=1, but the submodule points to a commit not in the shallow history. Fix is to remove --depth=1 from the ac_clone step, OR run: cd $AC_SRC && git submodule sync && git fetch --unshallow && git submodule update --init --recursive
fix: cd ${AC_HOME:-$HOME/wow-server}/azerothcore-wotlk && git submodule sync && git submodule update --init --recursive
