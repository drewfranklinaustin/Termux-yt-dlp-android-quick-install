cd ~/Custom-android-image-for-waydroid

cat << 'EOF' > import-repo.sh
#!/usr/bin/env bash
set -uo pipefail

die() {
  echo "Error: $1" >&2
  return 1 2>/dev/null || exit 1
}

# 1. Verify we are inside a Git repository
REPO_ROOT=$(git rev-parse --show-toplevel 2>/dev/null) || die "Run this script from inside your destination Git repository."
cd "$REPO_ROOT" || die "Could not access $REPO_ROOT"

# 2. Ensure git identity is configured
git config user.name >/dev/null 2>&1 || git config user.name "drewfranklinaustin"
git config user.email >/dev/null 2>&1 || git config user.email "drewfranklinaustin@github.com"

# 3. Check GitHub login and authenticate automatically if needed
ensure_github_auth() {
  if ! command -v gh >/dev/null 2>&1; then
    if command -v pkg >/dev/null 2>&1; then
      echo ">>> Installing GitHub CLI (gh) in Termux..."
      pkg install -y gh || die "Failed to install gh."
    elif command -v apt-get >/dev/null 2>&1; then
      echo ">>> Installing GitHub CLI (gh)..."
      sudo apt-get update && sudo apt-get install -y gh || die "Failed to install gh."
    else
      die "GitHub CLI (gh) is not installed. Install 'gh' or configure a Personal Access Token."
    fi
  fi

  # Clear any stale cached credentials that could cause 403 errors
  rm -f ~/.git-credentials
  git config --local --unset-all credential.helper 2>/dev/null || true
  git config --global --unset-all credential.helper 2>/dev/null || true

  if ! gh auth status >/dev/null 2>&1; then
    echo ">>> Not logged in to GitHub. Launching browser login..."
    gh auth login -h github.com -p https -s repo -w || die "GitHub login failed."
  fi

  gh auth setup-git >/dev/null 2>&1 || true
}

ensure_github_auth || return 1 2>/dev/null || exit 1

# 4. Support either CLI arguments or interactive prompts
ARG_COUNT=$#
if [ "$ARG_COUNT" -ge 1 ]; then
  BRANCH="$1"
  shift
  URLS=("$@")
else
  read -rp "Source repository URL (supports /tree/branch URLs): " RAW_URL
  [ -z "$RAW_URL" ] && die "No URL provided."
  URLS=("$RAW_URL")
  BRANCH=""
fi

ADDED=()

for INPUT_URL in "${URLS[@]}"; do
  CLEAN_URL="${INPUT_URL#"${INPUT_URL%%[![:space:]]*}"}"
  CLEAN_URL="${CLEAN_URL%"${CLEAN_URL##*[![:space:]]}"}"
  DETECTED_BRANCH="${BRANCH:-main}"

  if [[ "$CLEAN_URL" =~ ^(.+)/tree/([^/]+)$ ]]; then
    CLEAN_URL="${BASH_REMATCH[1]}"
    [ -z "$BRANCH" ] && DETECTED_BRANCH="${BASH_REMATCH[2]}"
  fi

  CLEAN_URL="${CLEAN_URL%/}"
  CLEAN_URL="${CLEAN_URL%.git}"

  if [ "$ARG_COUNT" -eq 0 ]; then
    read -rp "Branch name [${DETECTED_BRANCH}]: " USER_BRANCH
    DETECTED_BRANCH="${USER_BRANCH:-$DETECTED_BRANCH}"
  fi

  DEFAULT_DIR=$(basename "$CLEAN_URL")
  if [ "$ARG_COUNT" -eq 0 ]; then
    read -rp "Destination folder name [${DEFAULT_DIR}]: " TARGET_DIR
    TARGET_DIR="${TARGET_DIR:-$DEFAULT_DIR}"
  else
    TARGET_DIR="$DEFAULT_DIR"
  fi

  TMP_DIR=$(mktemp -d "${TMPDIR:-/tmp}/repo_import.XXXXXX")
  echo ">>> Cloning ${CLEAN_URL} (${DETECTED_BRANCH}) -> ${TARGET_DIR}/"

  if ! git clone --depth=1 -b "$DETECTED_BRANCH" "$CLEAN_URL" "$TMP_DIR"; then
    rm -rf "$TMP_DIR"
    die "Failed to clone ${CLEAN_URL} (branch: ${DETECTED_BRANCH})."
  fi

  rm -rf "${TMP_DIR}/.git"
  rm -rf "$TARGET_DIR"
  mkdir -p "$TARGET_DIR"
  cp -a "${TMP_DIR}/." "${TARGET_DIR}/"
  rm -rf "$TMP_DIR"

  ADDED+=("$TARGET_DIR")
  echo ">>> Staged ${TARGET_DIR}/"
done

git add "${ADDED[@]}"
if git diff --cached --quiet; then
  echo ">>> No file changes detected for ${ADDED[*]}."
else
  git commit -m "Import ${ADDED[*]} from external repository"
  git push || die "Committed locally, but 'git push' failed."
  echo ">>> Done! Pushed ${ADDED[*]} to $(git remote get-url origin)"
fi
EOF

chmod +x import-repo.sh
git add import-repo.sh
git commit -m "Add automatic GitHub CLI auth check to import-repo.sh"
git push
