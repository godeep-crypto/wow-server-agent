# CMake can't find Boost
platforms: arch, ubuntu
severity: high
grep_pattern: Could NOT find Boost|find_package.*Boost.*FAILED|Boost.*not found
fix: echo 'On Arch: sudo pacman -S boost boost-libs; on Ubuntu: sudo apt-get install libboost-all-dev; on Fedora: sudo dnf install boost-devel' && false
notes: This is a multi-line fix, so the fix: field above prints the right command and returns nonzero, signaling the agent to escalate. The real fix depends on the platform; the agent should detect and re-run with the right command. If a specific boost version is required (rare for azerothcore), check the cmake output for "Boost 1.X requested".
