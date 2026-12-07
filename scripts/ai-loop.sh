#!/usr/bin/env bash
set -euo pipefail

BRANCH_NAME="ai/${1:?Usage: $0 <branch-name> <test-file-path>}"
TEST_FILE="${2:?Usage: $0 <branch-name> <test-file-path>}"
MAX_ATTEMPTS="${MAX_ATTEMPTS:-4}"
MODEL="${OLLAMA_MODEL:-qwen2.5-coder:7b}"

# git checkout master
# git fetch origin
# git merge --ff-only origin/master
# git checkout -B "${BRANCH_NAME}"

attempt=1
ci_ok=0

while [ ${attempt} -le ${MAX_ATTEMPTS} ]; do
  echo "=== Iteration ${attempt} / ${MAX_ATTEMPTS} on branch ${BRANCH_NAME} ==="

  ERROR_LOG=""
  if [ ${attempt} -gt 1 ] && [ -n "${LAST_RUN_ID:-}" ]; then
    ERROR_LOG=$(gh run view "${LAST_RUN_ID}" --log-failed | tail -n 120 || true)
  fi

  PROMPT_YAML=$(cat << END
---
test_file: "${TEST_FILE}"
test_content: |-
$(cat "${TEST_FILE}" | sed -e 's/^/  /g')
error_log: |-
$(if [ -n "${ERROR_LOG:-}" ]; then echo -e "\n  Errors from the previous CI run:"; fi && echo "${ERROR_LOG}" | sed -e 's/^/  /g')
---
END
  )

  PROMPT=$(mustache - "$(dirname $0)/prompt.txt" <<< ${PROMPT_YAML})

  echo "${PROMPT}"

  attempt=$((${attempt} + 1))
done