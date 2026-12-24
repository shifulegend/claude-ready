#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
SKILL_SRC="${REPO_ROOT}/skills/claude-ready/SKILL.md"
SKILL_DIR_SRC="${REPO_ROOT}/skills/claude-ready"

MODE=""
TARGET_REPO=""
DRY_RUN=0

usage() {
  cat <<'EOF'
Usage: scripts/install.sh [OPTIONS]

Install the /claude-ready skill into Claude Code.

Options:
  --global            Install to ~/.claude/skills/claude-ready/SKILL.md
  --repo <path>       Copy into <path>/.claude/skills/claude-ready/SKILL.md
  --symlink <path>    Symlink into <path>/.claude/skills/claude-ready
  --dry-run           Print actions without modifying files
  -h, --help          Show this help message
EOF
}

set_mode() {
  if [[ -n "$MODE" ]]; then
    echo "Error: specify only one of --global, --repo, or --symlink" >&2
    exit 1
  fi
  MODE="$1"
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --global)
      set_mode "global"
      shift
      ;;
    --repo)
      if [[ $# -lt 2 ]]; then
        echo "Error: --repo requires a directory path" >&2
        exit 1
      fi
      if [[ "$2" == --* ]]; then
        echo "Error: --repo requires a directory path, got option $2" >&2
        exit 1
      fi
      set_mode "repo"
      TARGET_REPO="$2"
      shift 2
      ;;
    --symlink)
      if [[ $# -lt 2 ]]; then
        echo "Error: --symlink requires a directory path" >&2
        exit 1
      fi
      if [[ "$2" == --* ]]; then
        echo "Error: --symlink requires a directory path, got option $2" >&2
        exit 1
      fi
      set_mode "symlink"
      TARGET_REPO="$2"
      shift 2
      ;;
    --dry-run)
      DRY_RUN=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Error: unknown option '$1'" >&2
      usage >&2
      exit 1
      ;;
  esac
done

if [[ -z "$MODE" ]]; then
  echo "Error: specify one of --global, --repo <path>, or --symlink <path>" >&2
  usage >&2
  exit 1
fi

if [[ ! -f "$SKILL_SRC" ]]; then
  echo "Error: skill source not found at $SKILL_SRC" >&2
  exit 1
fi

run_cmd() {
  if [[ "$DRY_RUN" -eq 1 ]]; then
    printf '[dry-run] '
    printf '%q ' "$@"
    printf '\n'
  else
    "$@"
  fi
}

check_no_symlink_target() {
  local dir="$1"
  if [[ -L "$dir" || -L "${dir}/SKILL.md" ]]; then
    echo "Error: $dir or SKILL.md is already a symlink; remove it before copying" >&2
    exit 1
  fi
}

# A cloned repo can ship a .claude or .claude/skills symlink that points
# outside the repo. Refuse to write through one, and refuse a bare "/".
check_repo_target() {
  local base="${TARGET_REPO%/}"
  if [[ -z "$base" ]]; then
    echo "Error: refusing to install into the filesystem root" >&2
    exit 1
  fi
  local p
  for p in "${base}/.claude" "${base}/.claude/skills"; do
    if [[ -L "$p" ]]; then
      echo "Error: $p is a symlink; remove it before installing" >&2
      exit 1
    fi
  done
}

case "$MODE" in
  global)
    if [[ -z "${HOME:-}" ]]; then
      echo "Error: HOME is not set" >&2
      exit 1
    fi
    DEST_DIR="${HOME}/.claude/skills/claude-ready"
    check_no_symlink_target "$DEST_DIR"
    run_cmd mkdir -p -- "$DEST_DIR"
    run_cmd cp -- "$SKILL_SRC" "${DEST_DIR}/SKILL.md"
    if [[ "$DRY_RUN" -eq 0 ]]; then
      echo "Installed /claude-ready globally at ${DEST_DIR}/SKILL.md"
    fi
    ;;
  repo)
    if [[ ! -d "$TARGET_REPO" ]]; then
      echo "Error: target repo directory does not exist: $TARGET_REPO" >&2
      exit 1
    fi
    check_repo_target
    DEST_DIR="${TARGET_REPO%/}/.claude/skills/claude-ready"
    check_no_symlink_target "$DEST_DIR"
    run_cmd mkdir -p -- "$DEST_DIR"
    run_cmd cp -- "$SKILL_SRC" "${DEST_DIR}/SKILL.md"
    if [[ "$DRY_RUN" -eq 0 ]]; then
      echo "Installed /claude-ready in repo at ${DEST_DIR}/SKILL.md"
    fi
    ;;
  symlink)
    if [[ ! -d "$TARGET_REPO" ]]; then
      echo "Error: target repo directory does not exist: $TARGET_REPO" >&2
      exit 1
    fi
    check_repo_target
    DEST_PARENT="${TARGET_REPO%/}/.claude/skills"
    DEST_LINK="${DEST_PARENT}/claude-ready"
    if [[ -e "$DEST_LINK" && ! -L "$DEST_LINK" ]]; then
      echo "Error: $DEST_LINK already exists and is not a symlink" >&2
      exit 1
    fi
    run_cmd mkdir -p -- "$DEST_PARENT"
    run_cmd ln -sfn -- "$SKILL_DIR_SRC" "$DEST_LINK"
    if [[ "$DRY_RUN" -eq 0 ]]; then
      echo "Symlinked /claude-ready at ${DEST_LINK} -> ${SKILL_DIR_SRC}"
    fi
    ;;
esac
