#!/usr/bin/env bash
set -euo pipefail

LOCAL_SHA=$(git rev-parse HEAD)
UPSTREAM_SHA=$(git rev-parse upstream/main)

if [ "$LOCAL_SHA" = "$UPSTREAM_SHA" ]; then
  echo "No new commits on upstream/main"
  echo "has_changes=false" >> "$GITHUB_OUTPUT"
  exit 0
fi

SYNC_DATE=$(date -u +%Y%m%d)
SHORT_SHA=${UPSTREAM_SHA:0:7}
BRANCH_NAME="sync/upstream-${SYNC_DATE}"

echo "has_changes=true" >> "$GITHUB_OUTPUT"
echo "upstream_sha=$UPSTREAM_SHA" >> "$GITHUB_OUTPUT"
echo "short_sha=$SHORT_SHA" >> "$GITHUB_OUTPUT"
echo "branch_name=$BRANCH_NAME" >> "$GITHUB_OUTPUT"

git checkout -B "$BRANCH_NAME"

git config user.name "github-actions[bot]"
git config user.email "41898282+github-actions[bot]@users.noreply.github.com"

if ! git merge upstream/main --allow-unrelated-histories --no-edit; then
  echo "Merge conflicts occurred; committing conflict markers for review"
  git add -A
  MSG_FILE=$(mktemp)
  {
    echo "Merge upstream/main (conflicts need resolution)"
    echo ""
    echo "This commit contains conflict markers from the merge of upstream/main."
    echo "Please review and resolve all conflicts before merging this PR."
    echo ""
    echo "Upstream commit: $UPSTREAM_SHA"
  } > "$MSG_FILE"
  git commit -F "$MSG_FILE" || true
  rm -f "$MSG_FILE"
fi

WATCHED_PATHS=(
  "crates/ui-egui"
  "apps/effectcraft"
  "packaging"
  "xtask"
  "Cargo.toml"
)

CHANGED_FILES=""
for path in "${WATCHED_PATHS[@]}"; do
  FILES=$(git diff --name-only HEAD~1..HEAD -- "$path" 2>/dev/null || true)
  if [ -n "$FILES" ]; then
    CHANGED_FILES="${CHANGED_FILES}${FILES}"$'\n'
  fi
done

{
  echo "changed_files<<EOF"
  if [ -n "$CHANGED_FILES" ]; then
    printf '%s' "$CHANGED_FILES" | sort -u
  else
    echo "No files changed in watched paths"
  fi
  echo "EOF"
} >> "$GITHUB_OUTPUT"

git push origin "$BRANCH_NAME" --force
