# GCC too old for azerothcore C++17 features
platforms: arch, ubuntu, fedora
severity: high
grep_pattern: error: .* requires compiler.*C\+\+17|error: .*_GLIBCXX_RELEASE|error: .* does not name a type|c\+\+17.*not enabled
fix: echo 'AzerothCore master requires GCC 11+. Arch: gcc 13 is in [extra]; Ubuntu 22.04 has gcc 11; Fedora 36+ has gcc 12. Upgrade or install via: sudo pacman -S gcc; sudo update-alternatives --config gcc' && false
notes: The fix is informational — gcc upgrades are not always safe to automate. Escalate to user.
