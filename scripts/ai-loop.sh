#!/usr/bin/env bash
set -euo pipefail

# Parameters
# * Test file (default last modified)
# * Ollama model (default arbitrary model)
# * Max attempts (default arbitrary number)
# * Context size (default arbitrary number)
# * Timeout (default arbitrary number)

# 0. Parse options
parseOptions () {
  log "Parsing options..."
  OLLAMA_URL='http://localhost:11434' #FIXME Use environment variable?
  SOURCE_BRANCH="master" #FIXME Choose an explicit source branch, or default to the current local branch.
  DEV_BRANCH="ai/temp" #FIXME Choose an explicit development branch name, or default to one randomly generated.
  TEST_FILE="test/session.spec.ts" #FIXME Specify a test file, or default to the last modified
  COMMIT_MESSAGE="Test commit" #FIXME Pass the commit message as parameter
  MODEL="qwen2.5-coder:7b" #FIXME Specify a model, or default to an arbitrary one
  MAX_ATTEMPTS=4 #FIXME Specify a maximum number of attempts, or default to an arbitrary number
  CONTEXT_SIZE=32000 #FIXME Specify a context size, or default to an arbitrary size
  TIMEOUT=60 #FIXME Specify a timeout in seconds, or default to an arbitrary timeout
}

obtainGlobalParameters () {
  log "Obtaining global parameters..."
  REPOSITORY=$(gh repo view --json nameWithOwner --jq '.nameWithOwner')
  SOURCE_BRANCH_SHA=$(gh api "repos/${REPOSITORY}/git/ref/heads/${SOURCE_BRANCH}" --jq '.object.sha')
}

log () {
  printf "%$((2 * (${#FUNCNAME[@]} - 2)))s- %s\n" "" "${1}" >&2
}

# 2. Iterate as long as the CI fails, or up to MAX_ATTEMPTS times
loopUntilPassingCi () {
  log "Running code generation loop..."

  for ((attempt=1; attempt <= ${MAX_ATTEMPTS}; attempt++)); do
    iterateLoop ${attempt} && break
  done
}

iterateLoop () {
  log "Iteration #${1}"
  resetBranch
  queryAi | commitChanges
  waitForCiResult
}

# 2.0 Reset Git branch
resetBranch () {
  log "Setting development branch ${DEV_BRANCH} to ${SOURCE_BRANCH}..."
  rollback
  gh api --method POST "/repos/${REPOSITORY}/git/refs" --raw-field "ref=refs/heads/${DEV_BRANCH}" --raw-field "sha=${SOURCE_BRANCH_SHA}" > /dev/null
}

# 2.1. Fetch AI response
queryAi () {
  log "Querying AI..."
  SYSTEM_PROMPT=$(cat "$(dirname $0)/system-prompt.md")
  USER_PROMPT=$(mustache - "$(dirname $0)/user-prompt.md" << END
---
test_file: "${TEST_FILE}"
test_content: |-
  \`\`\`
$(cat "${TEST_FILE}" | sed -e 's/^/  /g')
  \`\`\`
error_log: |-
---
END
  )
  PAYLOAD=$(jq \
    --raw-output \
    --arg model "${MODEL}" \
    --arg systemPrompt "${SYSTEM_PROMPT}" \
    --arg userPrompt "${USER_PROMPT}" \
    '.model = $model | .messages |= map(if .role == "system" then .content = $systemPrompt elif .role == "user" then .content = $userPrompt else . end)' \
    "$(dirname $0)/payload.json"
  )
  RESPONSE=$(curl \
    --silent \
    --fail-with-body \
    --show-error \
    --request POST \
    --header 'Content-Typee: application/json' \
    --max-time ${TIMEOUT} \
    --data-binary "${PAYLOAD}" \
    "${OLLAMA_URL}/api/chat"
  )
  echo "${RESPONSE}"
}

# 2.2. Update remote files in a single commit
commitChanges () {
  log "Commiting changes..."
  TREE_SHA=$(jq --arg baseTree "${SOURCE_BRANCH_SHA}" --compact-output '.message.content | fromjson | .files | map(.mode = "100644" | .type = "blob") | { base_tree: $baseTree, tree: . }' \
  | gh api --method POST "repos/${REPOSITORY}/git/trees" --input - --jq '.sha' | cat)
  log "Tree SHA: ${TREE_SHA}"
  COMMIT_SHA=$(jq --null-input --arg treeSha "${TREE_SHA}" --arg commitMessage "${COMMIT_MESSAGE}" --arg sourceBranchSha "${SOURCE_BRANCH_SHA}" --compact-output '{ "message": $commitMessage, "tree": $treeSha, "parents": [ $sourceBranchSha ] }' \
  | gh api --method POST "repos/${REPOSITORY}/git/commits" --input - --jq '.sha' | cat)
  log "Commit SHA: ${COMMIT_SHA}"
  gh api "repos/${REPOSITORY}/git/refs/heads/${DEV_BRANCH}" --method PATCH --raw-field sha="${COMMIT_SHA}" | cat
}

# 2.3. Wait for the CI result
waitForCiResult () {
  log "Waiting for CI result..."
  RUN_ID=""
  for ((attempt=1; attempt <= ${MAX_ATTEMPTS}; attempt++)); do
    RUN_ID=$(gh run list --repo "${REPOSITORY}" --branch "${DEV_BRANCH}" --commit "${COMMIT_SHA}" --limit 1 --json databaseId --jq '.[0].databaseId // empty')
    if [ -n "${RUN_ID}" ]; then
      break
    fi
    sleep 5
  done
  if [ -z "${RUN_ID}" ]; then
    rollback
  else
    gh run watch --repo "${REPOSITORY}" "${RUN_ID}" --exit-status || true
    CI_RESULT=$(gh run view --repo "${REPOSITORY}" "${RUN_ID}" --json conclusion --jq '.conclusion')
  fi
  #FIXME Do the following in a better way
  if [ "${CI_RESULT}" == "success" ]; then
    return 0
  else
    return 1
  fi
}

rollback () {
  gh api --method DELETE "/repos/${REPOSITORY}/git/refs/heads/${DEV_BRANCH}" > /dev/null
}

# 3. Create a pull request when the CI pass
createPullRequest () {
  log "Creating pull request..."
}

# 4. Notify the user for review
notifySuccess () {
  log "Notifying user for success..."
}

notifyFailure () {
  log "Notifying user for failure..."
}

trap 'notifyFailure' ERR

parseOptions
obtainGlobalParameters
loopUntilPassingCi
createPullRequest
notifySuccess
exit 0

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