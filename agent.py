#!/usr/bin/env python3
"""
agent.py — the LLM-optional retry/learning loop for wow-server-agent.

This is what makes the agent "learn from experience." It is intentionally
written with stdlib only — no pip install, no LLM dependency. It can be
used standalone (run install.sh, watch the log, auto-apply known fixes)
or wired to a chat model later.

Usage:
    ./agent.py run                   # run install.sh, auto-retry on known failures
    ./agent.py run --step 4          # run only step 4 of the installer
    ./agent.py diagnose <log>        # scan a log, list matching KB entries
    ./agent.py apply <failure_id>    # apply a fix by KB entry filename (no .md)
    ./agent.py list                  # list known failures and run counts
    ./agent.py record <kb> <ok|fail> # manually record outcome of a fix
"""

import argparse
import json
import os
import re
import subprocess
import sys
import time
from pathlib import Path

AGENT_HOME = Path(__file__).resolve().parent
KB_DIR = AGENT_HOME / "knowledge" / "failures"
STATE_DIR = AGENT_HOME / "state"
RUN_COUNTS = STATE_DIR / "run-counts.json"
LOG_FILE = STATE_DIR / "install.log"


def load_counts() -> dict:
    if not RUN_COUNTS.exists():
        return {}
    try:
        return json.loads(RUN_COUNTS.read_text())
    except json.JSONDecodeError:
        return {}


def save_counts(data: dict) -> None:
    STATE_DIR.mkdir(parents=True, exist_ok=True)
    RUN_COUNTS.write_text(json.dumps(data, indent=2, sort_keys=True))


def bump(key: str, ok: bool) -> None:
    data = load_counts()
    data.setdefault(key, {"success": 0, "failure": 0})
    data[key]["success" if ok else "failure"] += 1
    save_counts(data)


def load_kb_entry(path: Path) -> dict:
    """Parse a KB markdown file. Convention:
        # Title
        platforms: arch, ubuntu
        severity: high|medium|low
        grep_pattern: <regex>
        fix: <shell command(s)>
        notes: <freeform>
    """
    text = path.read_text()
    entry = {
        "id": path.stem,
        "title": "",
        "platforms": [],
        "severity": "medium",
        "grep_pattern": None,
        "fix": "",
        "notes": "",
    }
    for line in text.splitlines():
        s = line.strip()
        if s.startswith("# "):
            entry["title"] = s[2:].strip()
        elif s.lower().startswith("platforms:"):
            entry["platforms"] = [p.strip() for p in s.split(":", 1)[1].split(",") if p.strip()]
        elif s.lower().startswith("severity:"):
            entry["severity"] = s.split(":", 1)[1].strip()
        elif s.lower().startswith("grep_pattern:"):
            entry["grep_pattern"] = s.split(":", 1)[1].strip()
        elif s.lower().startswith("fix:"):
            entry["fix"] = s.split(":", 1)[1].strip()
        elif s.lower().startswith("notes:"):
            entry["notes"] = s.split(":", 1)[1].strip()
    return entry


def list_kb() -> list[dict]:
    if not KB_DIR.exists():
        return []
    out = []
    counts = load_counts()
    for f in sorted(KB_DIR.glob("*.md")):
        e = load_kb_entry(f)
        e["runs"] = counts.get(e["id"], {"success": 0, "failure": 0})
        out.append(e)
    return out


def diagnose(log_path: Path, platform_hint: str | None = None) -> list[dict]:
    """Scan a log and return matching KB entries."""
    if not log_path.exists():
        print(f"no such log: {log_path}", file=sys.stderr)
        return []
    log_text = log_path.read_text(errors="ignore")
    matches = []
    for entry in list_kb():
        if platform_hint and entry["platforms"] and platform_hint not in entry["platforms"]:
            continue
        pat = entry.get("grep_pattern")
        if not pat:
            continue
        try:
            if re.search(pat, log_text, re.IGNORECASE | re.MULTILINE):
                matches.append(entry)
        except re.error as e:
            print(f"  ! {entry['id']}: bad regex ({e})", file=sys.stderr)
    return matches


def apply_fix(entry: dict, dry: bool = False) -> tuple[int, str]:
    if not entry["fix"]:
        return 1, "no fix command in KB entry"
    print(f"[{entry['id']}] applying: {entry['fix']}")
    if dry:
        return 0, "(dry run)"
    try:
        r = subprocess.run(entry["fix"], shell=True, capture_output=True, text=True, timeout=300)
        out = (r.stdout + r.stderr).strip()
        ok = r.returncode == 0
        bump(entry["id"], ok)
        return r.returncode, out
    except subprocess.TimeoutExpired:
        bump(entry["id"], False)
        return 124, "fix command timed out after 300s"
    except Exception as e:
        bump(entry["id"], False)
        return 1, f"fix raised: {e}"


def run_install(step: int | None = None) -> int:
    """Run install.sh, on failure consult the KB, apply fixes, retry."""
    cmd = [str(AGENT_HOME / "install.sh")]
    if step is not None:
        # install.sh doesn't yet support per-step arg, so we run it in full
        # and the bash function names map 1:1 to step numbers.
        pass
    print(f"running: {' '.join(cmd)}")
    STATE_DIR.mkdir(parents=True, exist_ok=True)
    with open(LOG_FILE, "a") as logf:
        logf.write(f"\n--- agent run at {time.strftime('%Y-%m-%dT%H:%M:%S')} ---\n")
        proc = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        logf.write(proc.stdout)
    if proc.returncode == 0:
        print("install.sh succeeded")
        return 0

    print(f"install.sh failed (exit {proc.returncode}), scanning log for known failures...")
    platform = detect_platform()
    matches = diagnose(LOG_FILE, platform_hint=platform)
    if not matches:
        print("no KB entry matched. log tail:")
        print("\n".join(proc.stdout.splitlines()[-30:]))
        return proc.returncode

    print(f"matched {len(matches)} KB entr{'y' if len(matches)==1 else 'ies'}:")
    for m in matches:
        print(f"  - {m['id']} ({m['title']})")

    for m in matches:
        rc, out = apply_fix(m)
        print(f"  -> fix exit {rc}")
        if out:
            print("     " + out.replace("\n", "\n     "))

    print("re-running install.sh...")
    with open(LOG_FILE, "a") as logf:
        logf.write(f"\n--- agent retry at {time.strftime('%Y-%m-%dT%H:%M:%S')} ---\n")
        proc2 = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        logf.write(proc2.stdout)
    return proc2.returncode


def detect_platform() -> str:
    if os.path.exists("/etc/os-release"):
        try:
            with open("/etc/os-release") as f:
                for line in f:
                    if line.startswith("ID="):
                        return line.split("=", 1)[1].strip().strip('"')
        except OSError:
            pass
    return "unknown"


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)

    p_run = sub.add_parser("run", help="run install.sh, auto-retry on known failures")
    p_run.add_argument("--step", type=int, default=None, help="run only this step number")
    p_run.add_argument("--max-retries", type=int, default=2)

    p_diag = sub.add_parser("diagnose", help="scan a log for matching KB entries")
    p_diag.add_argument("log", type=Path)

    p_apply = sub.add_parser("apply", help="apply a fix by KB entry id (filename without .md)")
    p_apply.add_argument("kb_id")
    p_apply.add_argument("--dry", action="store_true")

    sub.add_parser("list", help="list known failures and run counts")

    p_rec = sub.add_parser("record", help="manually record outcome of a fix")
    p_rec.add_argument("kb_id")
    p_rec.add_argument("result", choices=["ok", "fail"])

    args = ap.parse_args()

    if args.cmd == "run":
        for attempt in range(args.max_retries + 1):
            rc = run_install(args.step)
            if rc == 0:
                return 0
            print(f"attempt {attempt+1} failed, will retry..." if attempt < args.max_retries else "giving up.")
        return rc

    if args.cmd == "diagnose":
        for m in diagnose(args.log):
            print(f"  [{m['id']}] {m['title']}")
            if m.get("fix"):
                print(f"     fix: {m['fix']}")
        return 0

    if args.cmd == "apply":
        path = KB_DIR / f"{args.kb_id}.md"
        if not path.exists():
            print(f"no such KB entry: {args.kb_id}", file=sys.stderr)
            return 1
        rc, out = apply_fix(load_kb_entry(path), dry=args.dry)
        print(out)
        return rc

    if args.cmd == "list":
        for e in list_kb():
            r = e["runs"]
            print(f"  {e['id']:30s}  ok={r['success']:3d}  fail={r['failure']:3d}  {e['title']}")
        return 0

    if args.cmd == "record":
        bump(args.kb_id, args.result == "ok")
        print(f"recorded {args.kb_id} -> {args.result}")
        return 0

    return 1


if __name__ == "__main__":
    sys.exit(main())
