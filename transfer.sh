#!/usr/bin/env bash
# transfer.sh — package the agent for transport to another machine.
#
# Two modes:
#   ./transfer.sh zip        # writes wow-server-agent.zip in CWD
#   ./transfer.sh git        # initializes a git repo and shows push commands
#
# For one-off moves, zip + scp/git/icloud/whatever. For ongoing work
# across multiple machines, git is the right answer.

set -euo pipefail

AGENT_HOME="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd)"
VERSION="$(date +%Y.%m.%d)"
OUT_ZIP="wow-server-agent-${VERSION}.zip"

usage() {
    cat <<EOF
usage: $0 <zip|git>

  zip   - package the folder (excluding build artifacts, state, .env) into a zip
  git   - git init / add / commit, then print the gh/git push commands
EOF
}

case "${1:-}" in
    zip)
        if ! command -v zip >/dev/null 2>&1 && ! command -v 7z >/dev/null 2>&1; then
            echo "neither zip nor 7z found in PATH" >&2
            exit 1
        fi
        echo "packaging $AGENT_HOME -> $OUT_ZIP"
        if command -v 7z >/dev/null 2>&1; then
            (cd "$(dirname "$AGENT_HOME")" \
                && 7z a "$OUT_ZIP" "$(basename "$AGENT_HOME")" \
                    -xr'!state' -xr'!.env' -xr'!build' -xr'!azerothcore*' \
                    -xr'!vmaps' -xr'!mmaps' -xr'!maps' -xr'!dbc' -xr'!Cameras' -xr'!gt' \
                    -xr'!__pycache__' -xr'!*.pyc' -x'!*.log')
        else
            (cd "$(dirname "$AGENT_HOME")" \
                && zip -r "$OUT_ZIP" "$(basename "$AGENT_HOME")" \
                    -x '*/state/*' '*/.env' '*/build/*' '*/azerothcore*/*' \
                       '*/vmaps/*' '*/mmaps/*' '*/maps/*' '*/dbc/*' '*/Cameras/*' '*/gt/*' \
                       '*/__pycache__/*' '*.pyc' '*.log')
        fi
        echo "wrote $OUT_ZIP"
        echo "on the target machine: unzip $OUT_ZIP && cd $(basename "$AGENT_HOME") && ./install.sh"
        ;;
    git)
        cd "$AGENT_HOME"
        if [[ -d .git ]]; then
            echo "git repo already initialized at $AGENT_HOME"
        else
            git init -q
            git config user.name  "wow-server-agent"
            git config user.email "agent@localhost"
            echo "git repo initialized"
        fi
        git add -A
        if ! git diff --cached --quiet 2>/dev/null; then
            git commit -q -m "wow-server-agent snapshot ${VERSION}"
            echo "committed"
        else
            echo "nothing to commit"
        fi
        cat <<EOF

next steps — run these on the source machine (this one):

  # Option A: use gh CLI (recommended if you have it)
  gh repo create wow-server-agent --public --source=. --remote=origin --push
    # or for an existing repo:
  git remote add origin git@github.com:godeep-crypto/wow-server-agent.git
  git branch -M main
  git push -u origin main

  # Option B: use a Personal Access Token (no gh needed)
  TOKEN=ghp_xxx
  git remote add origin https://${TOKEN}@github.com/godeep-crypto/wow-server-agent.git
  git branch -M main
  git push -u origin main

then on the target machine (the MacBook):

  git clone https://github.com/godeep-crypto/wow-server-agent
  cd wow-server-agent
  cp .env.example .env
  \$EDITOR .env   # fill in WOW_CLIENT_DIR, DB_ROOT_PASS, REALM_ADDRESS
  ./install.sh
EOF
        ;;
    *)
        usage
        exit 1
        ;;
esac
