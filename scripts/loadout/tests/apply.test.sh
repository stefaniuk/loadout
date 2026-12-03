#!/bin/bash
# shellcheck disable=SC2329

set -euo pipefail

# Test suite for the apply command.
#
# Optimised for speed: all apply destinations are pre-built in parallel
# during suite setup and reused as read-only by assertion tests. Only
# fast-failing validation tests run apply sequentially.
#
# Usage:
#   $ ./apply.test.sh
#
# Arguments (provided as environment variables):
#   VERBOSE=true  # Show all the executed commands, default is 'false'

# ==============================================================================

TEMP_DIR=""
DEFAULT_DEST=""
ALL_DEST=""
REVERT_DEST=""
TAURI_DEST=""
PLAYWRIGHT_PY_DEST=""
CLEAN_DEST=""
SKIP_SINGLETONS_DEST=""
GITIGNORE_DEST=""
OWNED_FILES_DEST=""
OWNED_REVERT_DEST=""
LEGACY_HOOKS_DEST=""
LEGACY_REVERT_DEST=""
LEGACY_MODE_DEST=""
ESCAPED_SPACE_ROOT=""

# Subset shared dests
SUBSET_AGENTS_DEST=""
SUBSET_PROMPTS_AGENTS_DEST=""
SUBSET_INSTR_PY_DEST=""
SUBSET_SPECKIT_DEST=""
SUBSET_DOCS_DEST=""
SUBSET_PROJECT_DEST=""

# Makefile-integration shared dests
MAKE_PATCH_DEST=""
MAKE_REAPPLY_DEST=""
MAKE_REVERT_DEST=""
MAKE_MODULES_DEST=""
MAKE_LEGACY_DEST=""
MAKE_UNSUPPORTED_DEST=""

function main() {

  cd "$(git rev-parse --show-toplevel)"

  # A git hook's GIT_INDEX_FILE and GIT_DIR must not reach scratch repositories
  local var
  while IFS= read -r var; do
    unset -v "$var"
  done < <(git rev-parse --local-env-vars)

  test-apply-suite-setup
  local tests=( \
    test-apply-no-args-fails \
    test-apply-empty-dest-fails \
    test-apply-normalises-escaped-space-destination \
    test-apply-default-copies-expected-artefacts \
    test-apply-uses-repository-local-excludes \
    test-apply-default-excludes-tech-files \
    test-apply-all-copies-all-tech-files \
    test-apply-tauri-auto-enables-rust-typescript-reactjs \
    test-apply-playwright-python-copies-both-instructions \
    test-apply-playwright-without-lang-fails \
    test-apply-clean-removes-previous-tech-files \
    test-apply-template-destination-installs-loadout-extension \
    test-apply-module-loader-destination-installs-loadout-extension \
    test-apply-template-destination-keeps-template-owned-files \
    test-apply-reapply-is-idempotent-on-template-destination \
    test-apply-migrates-legacy-loadout-make-integration \
    test-apply-skips-loadout-extension-without-ext-mk-support \
    test-revert-removes-all-managed-artefacts \
    test-revert-restores-template-destination-to-clean-state \
    test-apply-skips-existing-singletons \
    test-apply-migrates-legacy-gitignore-managed-section \
    test-apply-respects-git-tracked-destination-owned-files \
    test-revert-respects-destination-owned-adr-template \
    test-apply-removes-legacy-hook-files \
    test-revert-removes-legacy-hook-files \
    test-legacy-hook-cleanup-keeps-files-git-cannot-check \
    test-legacy-hook-cleanup-keeps-files-behind-a-link \
    test-apply-moves-legacy-workflow-mode \
    test-apply-keeps-a-chosen-workflow-mode \
    test-apply-subset-agents-only \
    test-apply-subset-prompts-and-agents \
    test-apply-subset-instructions-only-with-python-tech \
    test-apply-subset-invalid-value-fails-with-helpful-message \
    test-apply-subset-speckit-only-narrows-prompts \
    test-apply-subset-docs-only \
    test-apply-subset-project-only \
  )
  local status=0
  for test in "${tests[@]}"; do
    {
      echo -n "$test"
      # shellcheck disable=SC2015
      $test && echo " PASS" || { echo " FAIL"; status=$((status + 1)); }
    }
  done
  echo "Total: ${#tests[@]}, Passed: $(( ${#tests[@]} - status )), Failed: $status"
  test-apply-suite-teardown
  [ $status -gt 0 ] && return 1 || return 0
}

# ==============================================================================

function test-apply-suite-setup() {

  TEMP_DIR=$(mktemp -d)
  DEFAULT_DEST="${TEMP_DIR}/_shared_default"
  ALL_DEST="${TEMP_DIR}/_shared_all"
  REVERT_DEST="${TEMP_DIR}/_shared_revert"
  TAURI_DEST="${TEMP_DIR}/_shared_tauri"
  PLAYWRIGHT_PY_DEST="${TEMP_DIR}/_shared_playwright_py"
  CLEAN_DEST="${TEMP_DIR}/_shared_clean"
  SKIP_SINGLETONS_DEST="${TEMP_DIR}/_shared_skip_singletons"
  GITIGNORE_DEST="${TEMP_DIR}/_shared_gitignore"
  OWNED_FILES_DEST="${TEMP_DIR}/_shared_owned_files"
  OWNED_REVERT_DEST="${TEMP_DIR}/_shared_owned_revert"
  LEGACY_HOOKS_DEST="${TEMP_DIR}/_shared_legacy_hooks"
  LEGACY_REVERT_DEST="${TEMP_DIR}/_shared_legacy_revert"
  LEGACY_MODE_DEST="${TEMP_DIR}/_shared_legacy_mode"
  ESCAPED_SPACE_ROOT="${TEMP_DIR}/_esc_space"
  SUBSET_AGENTS_DEST="${TEMP_DIR}/_subset_agents"
  SUBSET_PROMPTS_AGENTS_DEST="${TEMP_DIR}/_subset_prompts_agents"
  SUBSET_INSTR_PY_DEST="${TEMP_DIR}/_subset_instr_py"
  SUBSET_SPECKIT_DEST="${TEMP_DIR}/_subset_speckit"
  SUBSET_DOCS_DEST="${TEMP_DIR}/_subset_docs"
  SUBSET_PROJECT_DEST="${TEMP_DIR}/_subset_project"
  MAKE_PATCH_DEST="${TEMP_DIR}/_make_patch"
  MAKE_REAPPLY_DEST="${TEMP_DIR}/_make_reapply"
  MAKE_REVERT_DEST="${TEMP_DIR}/_make_revert"
  MAKE_MODULES_DEST="${TEMP_DIR}/_make_modules"
  MAKE_LEGACY_DEST="${TEMP_DIR}/_make_legacy"
  MAKE_UNSUPPORTED_DEST="${TEMP_DIR}/_make_unsupported"

  mkdir -p "${DEFAULT_DEST}" "${REVERT_DEST}" "${GITIGNORE_DEST}" "${SUBSET_PROJECT_DEST}"
  git -C "${DEFAULT_DEST}" init -q
  git -C "${REVERT_DEST}" init -q
  git -C "${GITIGNORE_DEST}" init -q
  git -C "${SUBSET_PROJECT_DEST}" init -q

  # Pre-build all destinations in parallel.
  (./scripts/apply.sh "${DEFAULT_DEST}" > /dev/null 2>&1) &
  (all=true ./scripts/apply.sh "${ALL_DEST}" > /dev/null 2>&1) &
  (./scripts/apply.sh "${REVERT_DEST}" > /dev/null 2>&1 && \
    bash ./scripts/revert.sh --dest "${REVERT_DEST}" > /dev/null 2>&1) &
  (tauri=true ./scripts/apply.sh "${TAURI_DEST}" > /dev/null 2>&1) &
  (python=true playwright=true ./scripts/apply.sh "${PLAYWRIGHT_PY_DEST}" > /dev/null 2>&1) &
  (python=true ./scripts/apply.sh "${CLEAN_DEST}" > /dev/null 2>&1 && \
    clean=true ./scripts/apply.sh "${CLEAN_DEST}" > /dev/null 2>&1) &
  ({
    mkdir -p "${SKIP_SINGLETONS_DEST}/.github"
    echo "custom-pr-template" > "${SKIP_SINGLETONS_DEST}/.github/pull_request_template.md"
    ./scripts/apply.sh "${SKIP_SINGLETONS_DEST}" > /dev/null 2>&1
  }) &
  ({
    mkdir -p "${GITIGNORE_DEST}"
    printf '%s\n' "# Custom rules" "*.log" \
      "# >>> loadout managed content - DO NOT EDIT BELOW THIS LINE >>>" \
      "old-managed-content" \
      "# <<< loadout managed content - DO NOT EDIT ABOVE THIS LINE <<<" \
      > "${GITIGNORE_DEST}/.gitignore"
    ./scripts/apply.sh "${GITIGNORE_DEST}" > /dev/null 2>&1
  }) &
  ({
    mkdir -p "${ESCAPED_SPACE_ROOT}"
    ./scripts/apply.sh "${ESCAPED_SPACE_ROOT}/Mobile\\ Documents/iCloud~md~obsidian/Documents" > /dev/null 2>&1
  }) &
  ({
    seed-destination-owned-files "${OWNED_FILES_DEST}"
    ./scripts/apply.sh "${OWNED_FILES_DEST}" > /dev/null 2>&1
  }) &
  ({
    seed-destination-owned-files "${OWNED_REVERT_DEST}"
    ./scripts/apply.sh "${OWNED_REVERT_DEST}" > /dev/null 2>&1
    bash ./scripts/revert.sh --dest "${OWNED_REVERT_DEST}" > /dev/null 2>&1
  }) &
  ({
    seed-legacy-hook-files "${LEGACY_HOOKS_DEST}"
    ./scripts/apply.sh "${LEGACY_HOOKS_DEST}" > /dev/null 2>&1
  }) &
  ({
    ./scripts/apply.sh "${LEGACY_REVERT_DEST}" > /dev/null 2>&1
    mkdir -p "${LEGACY_REVERT_DEST}/.github/hooks"
    echo '{"hooks":{}}' > "${LEGACY_REVERT_DEST}/.github/hooks/quality-gates.json"
    bash ./scripts/revert.sh --dest "${LEGACY_REVERT_DEST}" > /dev/null 2>&1
  }) &
  ({
    seed-legacy-workflow-mode "${LEGACY_MODE_DEST}" speckit
    ./scripts/apply.sh "${LEGACY_MODE_DEST}" > /dev/null 2>&1
  }) &
  (subset=agents ./scripts/apply.sh "${SUBSET_AGENTS_DEST}" > /dev/null 2>&1) &
  (subset="prompts,agents" ./scripts/apply.sh "${SUBSET_PROMPTS_AGENTS_DEST}" > /dev/null 2>&1) &
  (subset=instructions python=true ./scripts/apply.sh "${SUBSET_INSTR_PY_DEST}" > /dev/null 2>&1) &
  (subset=speckit ./scripts/apply.sh "${SUBSET_SPECKIT_DEST}" > /dev/null 2>&1) &
  (subset=docs ./scripts/apply.sh "${SUBSET_DOCS_DEST}" > /dev/null 2>&1) &
  (subset=project ./scripts/apply.sh "${SUBSET_PROJECT_DEST}" > /dev/null 2>&1) &
  (create-template-destination "${MAKE_PATCH_DEST}" && \
    ./scripts/apply.sh "${MAKE_PATCH_DEST}" > /dev/null 2>&1) &
  (create-template-destination "${MAKE_REAPPLY_DEST}" && \
    ./scripts/apply.sh "${MAKE_REAPPLY_DEST}" > /dev/null 2>&1 && \
    exclude_file="$(destination-exclude-file "${MAKE_REAPPLY_DEST}")" && \
    cp "${exclude_file}" "${exclude_file}.first" && \
    ./scripts/apply.sh "${MAKE_REAPPLY_DEST}" > /dev/null 2>&1) &
  (create-template-destination "${MAKE_REVERT_DEST}" && \
    ./scripts/apply.sh "${MAKE_REVERT_DEST}" > /dev/null 2>&1 && \
    bash ./scripts/revert.sh --dest "${MAKE_REVERT_DEST}" > /dev/null 2>&1) &
  (create-template-destination "${MAKE_MODULES_DEST}" modules && \
    ./scripts/apply.sh "${MAKE_MODULES_DEST}" > /dev/null 2>&1) &
  (create-template-destination "${MAKE_LEGACY_DEST}" && \
    seed-legacy-loadout-make-integration "${MAKE_LEGACY_DEST}" && \
    ./scripts/apply.sh "${MAKE_LEGACY_DEST}" > /dev/null 2>&1) &
  (create-template-destination "${MAKE_UNSUPPORTED_DEST}" && \
    printf '%s\n' 'help: # Print help @Others' > "${MAKE_UNSUPPORTED_DEST}/scripts/init.mk" && \
    ./scripts/apply.sh "${MAKE_UNSUPPORTED_DEST}" > /dev/null 2>&1) &
  wait

  return 0
}

function test-apply-suite-teardown() {

  if [[ -n "${TEMP_DIR}" ]] && [[ -d "${TEMP_DIR}" ]]; then
    rm -rf "${TEMP_DIR}"
  fi

  return 0
}

# ==============================================================================
# Argument validation

function test-apply-no-args-fails() {

  local output
  output=$(./scripts/apply.sh 2>&1) && return 1
  echo "${output}" | grep -qi "usage" || return 1
  return 0
}

function test-apply-empty-dest-fails() {

  local output
  output=$(./scripts/apply.sh "" 2>&1) && return 1
  echo "${output}" | grep -qi "empty" || return 1
  return 0
}

function test-apply-normalises-escaped-space-destination() {

  local expected="${ESCAPED_SPACE_ROOT}/Mobile Documents/iCloud~md~obsidian/Documents"
  [[ -d "${expected}/.github/agents" ]] || return 1
  [[ ! -d "${ESCAPED_SPACE_ROOT}/Mobile\\ Documents" ]] || return 1
  return 0
}

# ==============================================================================
# Default apply (read-only checks against shared DEFAULT_DEST)

function test-apply-default-copies-expected-artefacts() {

  local d="${DEFAULT_DEST}"
  # Agents
  [[ -d "${d}/.github/agents" ]] || return 1
  [[ $(find "${d}/.github/agents" -name "*.md" -type f | wc -l | tr -d ' ') -gt 0 ]] || return 1
  # Default instructions
  [[ -f "${d}/.github/instructions/shell.instructions.md" ]] || return 1
  [[ -f "${d}/.github/instructions/docker.instructions.md" ]] || return 1
  [[ -f "${d}/.github/instructions/makefile.instructions.md" ]] || return 1
  [[ -f "${d}/.github/instructions/readme.instructions.md" ]] || return 1
  # Default prompts
  [[ -f "${d}/.github/prompts/enforce.shell.prompt.md" ]] || return 1
  [[ -f "${d}/.github/prompts/enforce.docker.prompt.md" ]] || return 1
  [[ -f "${d}/.github/prompts/enforce.makefile.prompt.md" ]] || return 1
  [[ -f "${d}/.github/prompts/spec.consolidate.prompt.md" ]] || return 1
  # Skills (all skills copied)
  [[ ! -e "${d}/.github/skills/repository-template" ]] || return 1
  [[ -f "${d}/.github/skills/enforcement-audit/SKILL.md" ]] || return 1
  [[ -f "${d}/.github/skills/architecture-docs/SKILL.md" ]] || return 1
  [[ -f "${d}/.github/skills/code-review/SKILL.md" ]] || return 1
  [[ -f "${d}/.github/skills/spec-consolidation/SKILL.md" ]] || return 1
  [[ -f "${d}/.github/skills/system-documentation/SKILL.md" ]] || return 1
  [[ -f "${d}/.github/skills/brainstorming/SKILL.md" ]] || return 1
  [[ -f "${d}/.github/skills/find-bugs/SKILL.md" ]] || return 1
  [[ -f "${d}/.github/skills/systematic-debugging/SKILL.md" ]] || return 1
  [[ -f "${d}/.github/skills/test-driven-development/SKILL.md" ]] || return 1
  [[ -f "${d}/.github/skills/virtual-think-tank/SKILL.md" ]] || return 1
  [[ -f "${d}/.github/skills/verification-before-completion/SKILL.md" ]] || return 1
  # Singleton files
  [[ -f "${d}/.github/copilot-instructions.md" ]] || return 1
  # The file name is checked exactly, macOS file systems ignore case
  [[ "$(list-pr-templates "${d}/.github")" == "PULL_REQUEST_TEMPLATE.md" ]] || return 1
  cmp -s .github/PULL_REQUEST_TEMPLATE.md "${d}/.github/PULL_REQUEST_TEMPLATE.md" || return 1
  # Shared resources
  [[ -d "${d}/.specify/memory" ]] || return 1
  [[ -d "${d}/.specify/scripts/python" ]] || return 1
  [[ -d "${d}/.specify/templates" ]] || return 1
  [[ -f "${d}/docs/adr/ADR-nnn_Any_Decision_Record_Template.md" ]] || return 1
  [[ -f "${d}/docs/adr/Tech_Radar.md" ]] || return 1
  cmp -s docs/adr/Technology_Recommendations.md "${d}/docs/adr/Technology_Recommendations.md" || return 1
  [[ -f "${d}/.copilot/analysis/.gitignore" ]] || return 1
  [[ "$(find "${d}/docs" -maxdepth 1 -mindepth 1 -type d | wc -l | tr -d ' ')" -eq 1 ]] || return 1
  # Repository-local excludes
  [[ ! -e "${d}/.gitignore" ]] || return 1
  local exclude_file
  exclude_file="$(destination-exclude-file "${d}")"
  grep -qF "loadout managed content" "${exclude_file}" || return 1
  # Hooks
  [[ "$(ls -A "${d}/.github/hooks")" == "workflow-mode.json" ]] || return 1
  cmp -s .github/hooks/workflow-mode.json "${d}/.github/hooks/workflow-mode.json" || return 1
  grep -qxF ".github/hooks/workflow-mode.json" "${exclude_file}" || return 1
  [[ ! -f "${d}/hooks.json" ]] || return 1
  [[ -x "${d}/scripts/hooks/workflow-mode.sh" ]] || return 1
  cmp -s scripts/hooks/workflow-mode.jq "${d}/scripts/hooks/workflow-mode.jq" || return 1
  cmp -s scripts/hooks/workflow-modes.yaml "${d}/scripts/hooks/workflow-modes.yaml" || return 1
  [[ ! -e "${d}/scripts/hooks/workflow-mode.lib.sh" ]] || return 1
  [[ ! -e "${d}/scripts/hooks/stop-gate.sh" ]] || return 1
  return 0
}

function test-apply-uses-repository-local-excludes() {

  local root="${TEMP_DIR}/repository-local-excludes"
  local dest="${root}/destination" other="${root}/other"
  local exclude first_exclude

  mkdir -p "${dest}" "${other}/.github/agents"
  git -C "${dest}" init -q
  git -C "${other}" init -q
  printf '%s\n' "custom-ignore-rule" \
    "# >>> loadout managed content - DO NOT EDIT BELOW THIS LINE >>>" \
    "old-managed-content" \
    "# <<< loadout managed content - DO NOT EDIT ABOVE THIS LINE <<<" \
    > "${dest}/.gitignore"
  printf '%s\n' "custom-exclude-rule" > "${dest}/.git/info/exclude"
  : > "${other}/.github/agents/README.md"

  ./scripts/apply.sh "${dest}" > /dev/null 2>&1 || return 1
  ! grep -qF "loadout managed content" "${dest}/.gitignore" || return 1
  grep -qxF "custom-ignore-rule" "${dest}/.gitignore" || return 1

  exclude=$(git -C "${dest}" rev-parse --git-path info/exclude)
  [[ "${exclude}" == /* ]] || exclude="${dest}/${exclude}"
  grep -qxF "custom-exclude-rule" "${exclude}" || return 1
  grep -qF "loadout managed content" "${exclude}" || return 1
  git -C "${dest}" -c core.excludesFile=/dev/null \
    check-ignore -q --no-index .github/agents/README.md || return 1

  first_exclude="${root}/exclude.first"
  cp "${exclude}" "${first_exclude}"
  ./scripts/apply.sh "${dest}" > /dev/null 2>&1 || return 1
  cmp -s "${exclude}" "${first_exclude}" || return 1
  if git -C "${other}" -c core.excludesFile=/dev/null \
    check-ignore -q --no-index .github/agents/README.md; then
    return 1
  fi
  local worktree_main="${root}/worktree-main" worktree_linked="${root}/worktree-linked"
  local linked_exclude main_exclude
  mkdir -p "${worktree_main}"
  git -C "${worktree_main}" init -q
  git -C "${worktree_main}" -c user.name="Loadout Test" \
    -c user.email="test@example.com" commit --allow-empty -q -m "seed"
  git -C "${worktree_main}" worktree add -q -b loadout-excludes "${worktree_linked}"
  ./scripts/apply.sh "${worktree_linked}" > /dev/null 2>&1 || { echo "apply failed in linked worktree"; return 1; }
  linked_exclude="$(destination-exclude-file "${worktree_linked}")"
  main_exclude="$(destination-exclude-file "${worktree_main}")"
  [[ "${linked_exclude}" == "${main_exclude}" ]] || { printf 'exclude paths differ: %s vs %s\n' "${linked_exclude}" "${main_exclude}"; return 1; }
  grep -qF "loadout managed content" "${linked_exclude}" || { echo "linked exclude lacks loadout block"; return 1; }
  [[ ! -e "${worktree_linked}/.gitignore" ]] || { echo "apply created linked .gitignore"; return 1; }
  bash ./scripts/revert.sh --dest "${worktree_linked}" > /dev/null 2>&1 || { echo "revert failed in linked worktree"; return 1; }
  ! grep -qF "loadout managed content" "${linked_exclude}" || { echo "revert left linked exclude block"; return 1; }

  bash ./scripts/revert.sh --dest "${dest}" > /dev/null 2>&1 || return 1
  grep -qxF "custom-exclude-rule" "${exclude}" || return 1
  ! grep -qF "loadout managed content" "${exclude}" || return 1
  grep -qxF "custom-ignore-rule" "${dest}/.gitignore" || return 1

  local plain="${root}/plain" parent="${root}/parent"
  mkdir -p "${plain}" "${parent}/nested"
  ./scripts/apply.sh "${plain}" > /dev/null 2>&1 || return 1
  [[ ! -e "${plain}/.gitignore" ]] || return 1

  git -C "${parent}" init -q
  printf '%s\n' "parent-custom-rule" > "${parent}/.git/info/exclude"
  ./scripts/apply.sh "${parent}/nested" > /dev/null 2>&1 || return 1
  [[ ! -e "${parent}/nested/.gitignore" ]] || return 1
  grep -qxF "parent-custom-rule" "${parent}/.git/info/exclude" || return 1

  return 0
}

function test-apply-default-excludes-tech-files() {

  local d="${DEFAULT_DEST}"
  [[ ! -f "${d}/.github/instructions/python.instructions.md" ]] || return 1
  [[ ! -f "${d}/.github/instructions/typescript.instructions.md" ]] || return 1
  [[ ! -f "${d}/.github/instructions/go.instructions.md" ]] || return 1
  [[ ! -f "${d}/.github/instructions/rust.instructions.md" ]] || return 1
  [[ ! -f "${d}/.github/prompts/enforce.python.prompt.md" ]] || return 1
  [[ ! -f "${d}/.github/prompts/enforce.typescript.prompt.md" ]] || return 1
  [[ ! -f "${d}/.github/prompts/enforce.go.prompt.md" ]] || return 1
  return 0
}

# ==============================================================================
# all=true (read-only checks against shared ALL_DEST)

function test-apply-all-copies-all-tech-files() {

  local d="${ALL_DEST}"
  [[ -f "${d}/.github/instructions/python.instructions.md" ]] || return 1
  [[ -f "${d}/.github/instructions/typescript.instructions.md" ]] || return 1
  [[ -f "${d}/.github/instructions/go.instructions.md" ]] || return 1
  [[ -f "${d}/.github/instructions/rust.instructions.md" ]] || return 1
  [[ -f "${d}/.github/instructions/reactjs.instructions.md" ]] || return 1
  [[ -f "${d}/.github/instructions/terraform.instructions.md" ]] || return 1
  [[ -f "${d}/.github/instructions/tauri.instructions.md" ]] || return 1
  [[ -f "${d}/.github/instructions/playwright-python.instructions.md" ]] || return 1
  [[ -f "${d}/.github/instructions/playwright-typescript.instructions.md" ]] || return 1
  [[ -f "${d}/.github/prompts/enforce.python.prompt.md" ]] || return 1
  [[ -f "${d}/.github/prompts/enforce.typescript.prompt.md" ]] || return 1
  [[ -f "${d}/.github/prompts/enforce.go.prompt.md" ]] || return 1
  [[ -f "${d}/.github/prompts/enforce.rust.prompt.md" ]] || return 1
  [[ -f "${d}/.github/prompts/enforce.reactjs.prompt.md" ]] || return 1
  [[ -f "${d}/.github/prompts/enforce.terraform.prompt.md" ]] || return 1
  [[ -f "${d}/.github/prompts/enforce.tauri.prompt.md" ]] || return 1
  [[ -f "${d}/.github/prompts/enforce.playwright-python.prompt.md" ]] || return 1
  [[ -f "${d}/.github/prompts/enforce.playwright-typescript.prompt.md" ]] || return 1
  [[ -f "${d}/.github/instructions/templates/pyproject.toml" ]] || return 1
  [[ ! -e "${d}/.github/skills/repository-template" ]] || return 1
  return 0
}

# ==============================================================================
# Technology auto-enable and validation

function test-apply-tauri-auto-enables-rust-typescript-reactjs() {

  local d="${TAURI_DEST}"
  [[ -f "${d}/.github/instructions/tauri.instructions.md" ]] || return 1
  [[ -f "${d}/.github/prompts/enforce.tauri.prompt.md" ]] || return 1
  [[ -f "${d}/.github/instructions/rust.instructions.md" ]] || return 1
  [[ -f "${d}/.github/instructions/typescript.instructions.md" ]] || return 1
  [[ -f "${d}/.github/instructions/reactjs.instructions.md" ]] || return 1
  return 0
}

function test-apply-playwright-python-copies-both-instructions() {

  local d="${PLAYWRIGHT_PY_DEST}"
  [[ -f "${d}/.github/instructions/playwright-python.instructions.md" ]] || return 1
  [[ -f "${d}/.github/prompts/enforce.playwright-python.prompt.md" ]] || return 1
  return 0
}

function test-apply-playwright-without-lang-fails() {

  local dest="${TEMP_DIR}/playwright-no-lang"
  playwright=true ./scripts/apply.sh "${dest}" > /dev/null 2>&1 && return 1
  [[ ! -f "${dest}/.github/copilot-instructions.md" ]] || return 1
  return 0
}

# ==============================================================================
# Clean / revert / skip behaviour

function test-apply-clean-removes-previous-tech-files() {

  local d="${CLEAN_DEST}"
  [[ ! -f "${d}/.github/instructions/python.instructions.md" ]] || return 1
  [[ -f "${d}/.github/instructions/shell.instructions.md" ]] || return 1
  return 0
}

function test-apply-template-destination-installs-loadout-extension() {

  local d="${MAKE_PATCH_DEST}"
  local exclude_file
  exclude_file="$(destination-exclude-file "${d}")"
  grep -qxF "# loadout-managed: scripts/loadout.ext.mk" "${d}/scripts/loadout.ext.mk" || return 1
  [[ ! -e "${d}/scripts/loadout.mk" ]] || return 1
  # The template's init.mk loads the extension, so the Makefile stays untouched
  git -C "${d}" diff --quiet -- Makefile scripts/init.mk || return 1
  grep -qxF "scripts/loadout.ext.mk" "${exclude_file}" || return 1
  make -C "${d}" -n workflow-status > /dev/null 2>&1 || return 1
  # The installed script reads the installed modes
  (cd "${d}" && ./scripts/hooks/workflow-mode.sh status) | grep -qxF "Workflow mode: superpowers (default)" || return 1
  return 0
}

function test-apply-module-loader-destination-installs-loadout-extension() {

  local d="${MAKE_MODULES_DEST}"
  grep -qxF "# loadout-managed: scripts/loadout.ext.mk" "${d}/scripts/loadout.ext.mk" || return 1
  # The template's module loader loads the extension, so neither file changes
  git -C "${d}" diff --quiet -- Makefile scripts/init.mk || return 1
  make -C "${d}" -n workflow-status > /dev/null 2>&1 || return 1
  return 0
}

function test-apply-template-destination-keeps-template-owned-files() {

  local d="${MAKE_PATCH_DEST}"
  local exclude_file
  exclude_file="$(destination-exclude-file "${d}")"
  # The template's upper-case pull request template is not duplicated
  local f
  for f in "${d}/.github"/*; do
    [[ "${f##*/}" != "pull_request_template.md" ]] || return 1
  done
  grep -qxF "template-pr-template" "${d}/.github/PULL_REQUEST_TEMPLATE.md" || return 1
  grep -qF "# .github/PULL_REQUEST_TEMPLATE.md" "${exclude_file}" || return 1
  grep -qF "# .github/pull_request_template.md" "${exclude_file}" || return 1
  grep -qxF "template-adr-template" "${d}/docs/adr/ADR-nnn_Any_Decision_Record_Template.md" || return 1
  grep -qxF "template-technology-recommendations" "${d}/docs/adr/Technology_Recommendations.md" || return 1
  grep -qF "# docs/adr/Technology_Recommendations.md" "${exclude_file}" || return 1
  # The tracked copilot-instructions.md is overwritten, and not ignored
  grep -qF "## Workflow mode" "${d}/.github/copilot-instructions.md" || return 1
  grep -qF "# .github/copilot-instructions.md" "${exclude_file}" || return 1
  ! grep -qxF ".github/copilot-instructions.md" "${exclude_file}" || return 1
  return 0
}

function test-apply-reapply-is-idempotent-on-template-destination() {

  local d="${MAKE_REAPPLY_DEST}"
  local exclude_file
  exclude_file="$(destination-exclude-file "${d}")"
  git -C "${d}" diff --quiet -- Makefile scripts/init.mk || return 1
  cmp -s "${exclude_file}" "${exclude_file}.first" || return 1
  [[ "$(grep -cF "loadout managed content - DO NOT EDIT BELOW" "${exclude_file}")" -eq 1 ]] || return 1
  return 0
}

function test-apply-migrates-legacy-loadout-make-integration() {

  local d="${MAKE_LEGACY_DEST}"
  [[ ! -e "${d}/scripts/loadout.mk" ]] || return 1
  [[ -f "${d}/scripts/loadout.ext.mk" ]] || return 1
  git -C "${d}" diff --quiet -- Makefile || return 1
  make -C "${d}" -n workflow-status > /dev/null 2>&1 || return 1
  return 0
}

function test-apply-skips-loadout-extension-without-ext-mk-support() {

  local d="${MAKE_UNSUPPORTED_DEST}"
  [[ ! -e "${d}/scripts/loadout.ext.mk" ]] || return 1
  git -C "${d}" diff --quiet -- Makefile || return 1
  return 0
}

function test-revert-removes-all-managed-artefacts() {

  local d="${REVERT_DEST}"
  [[ ! -d "${d}/.github/agents" ]] || return 1
  [[ ! -d "${d}/.github/hooks" ]] || return 1
  [[ ! -d "${d}/.github/instructions" ]] || return 1
  [[ ! -d "${d}/.github/prompts" ]] || return 1
  [[ ! -d "${d}/.github/skills" ]] || return 1
  [[ ! -d "${d}/.specify" ]] || return 1
  [[ ! -d "${d}/.copilot" ]] || return 1
  [[ ! -d "${d}/scripts/hooks" ]] || return 1
  [[ ! -f "${d}/.github/copilot-instructions.md" ]] || return 1
  [[ ! -f "${d}/docs/adr/Technology_Recommendations.md" ]] || return 1
  [[ ! -f "${d}/hooks.json" ]] || return 1
  local exclude_file
  exclude_file="$(destination-exclude-file "${d}")"
  ! grep -qF "loadout managed content" "${exclude_file}" || return 1
  if [[ -f "${d}/.gitignore" ]]; then
    ! grep -qF "loadout managed content" "${d}/.gitignore" || return 1
  fi
  return 0
}

function test-revert-restores-template-destination-to-clean-state() {

  local d="${MAKE_REVERT_DEST}"
  [[ ! -e "${d}/scripts/loadout.ext.mk" ]] || return 1
  grep -qxF "# template-copilot-instructions" "${d}/.github/copilot-instructions.md" || return 1
  [[ -z "$(git -C "${d}" status --porcelain --untracked-files=all)" ]] || return 1
  return 0
}

function test-apply-skips-existing-singletons() {

  local d="${SKIP_SINGLETONS_DEST}"
  grep -qx "custom-pr-template" "${d}/.github/pull_request_template.md" || return 1
  # A lower-case template from an older loadout is not duplicated
  [[ "$(list-pr-templates "${d}/.github")" == "pull_request_template.md" ]] || return 1
  return 0
}

function test-apply-migrates-legacy-gitignore-managed-section() {

  local d="${GITIGNORE_DEST}"
  local exclude_file
  exclude_file="$(destination-exclude-file "${d}")"
  ! grep -q "old-managed-content" "${d}/.gitignore" || return 1
  grep -q "Custom rules" "${d}/.gitignore" || return 1
  ! grep -qF "loadout managed content" "${d}/.gitignore" || return 1
  grep -qF "loadout managed content" "${exclude_file}" || return 1
  return 0
}

function test-apply-respects-git-tracked-destination-owned-files() {

  local d="${OWNED_FILES_DEST}"
  local exclude_file
  exclude_file="$(destination-exclude-file "${d}")"
  # Pre-existing, git-tracked files are left untouched, not overwritten.
  grep -q "custom-owned-pr-template" "${d}/.github/pull_request_template.md" || return 1
  grep -q "custom-owned-adr-template" "${d}/docs/adr/ADR-nnn_Any_Decision_Record_Template.md" || return 1
  # Their .gitignore entries are commented out for this destination only.
  grep -qF "# .github/pull_request_template.md" "${exclude_file}" || return 1
  grep -qF "# .github/PULL_REQUEST_TEMPLATE.md" "${exclude_file}" || return 1
  grep -qF "# docs/adr/ADR-nnn_Any_Decision_Record_Template.md" "${exclude_file}" || return 1
  grep -qx "custom-owned-technology-recommendations" "${d}/docs/adr/Technology_Recommendations.md" || return 1
  grep -qF "# docs/adr/Technology_Recommendations.md" "${exclude_file}" || return 1
  grep -qx '{"hooks":{"team":true}}' "${d}/.github/hooks/workflow-mode.json" || return 1
  grep -qF "# .github/hooks/workflow-mode.json" "${exclude_file}" || return 1
  # A skill directory the destination tracks is its own, even under a
  # retired loadout skill name
  grep -qx "team-owned-skill" "${d}/.github/skills/repository-template/SKILL.md" || return 1
  # An owned lower-case template is not duplicated
  [[ "$(list-pr-templates "${d}/.github")" == "pull_request_template.md" ]] || return 1
  # Tech_Radar.md is not in the conditionally-owned set, so it stays managed.
  [[ -f "${d}/docs/adr/Tech_Radar.md" ]] || return 1
  grep -qF "docs/adr/Tech_Radar.md" "${exclude_file}" || return 1
  ! grep -qF "# docs/adr/Tech_Radar.md" "${exclude_file}" || return 1
  return 0
}

function test-revert-respects-destination-owned-adr-template() {

  local d="${OWNED_REVERT_DEST}"
  # Owned files survive revert; Tech_Radar.md (unowned) is removed as usual.
  grep -q "custom-owned-pr-template" "${d}/.github/pull_request_template.md" || return 1
  grep -q "custom-owned-adr-template" "${d}/docs/adr/ADR-nnn_Any_Decision_Record_Template.md" || return 1
  grep -qx "custom-owned-technology-recommendations" "${d}/docs/adr/Technology_Recommendations.md" || return 1
  grep -qx '{"hooks":{"team":true}}' "${d}/.github/hooks/workflow-mode.json" || return 1
  [[ ! -f "${d}/docs/adr/Tech_Radar.md" ]] || return 1
  return 0
}

function test-apply-removes-legacy-hook-files() {

  local d="${LEGACY_HOOKS_DEST}"
  # Untracked hook files from an older loadout are removed
  [[ ! -e "${d}/.github/hooks/quality-gates.json" ]] || return 1
  [[ ! -e "${d}/scripts/hooks/stop-gate.sh" ]] || return 1
  [[ ! -e "${d}/scripts/hooks/workflow-mode.lib.sh" ]] || return 1
  # A tracked hook file and other hook files belong to the destination
  grep -q "team-owned-prompt-hook" "${d}/scripts/hooks/user-prompt-record.sh" || return 1
  [[ -f "${d}/.github/hooks/team.json" ]] || return 1
  [[ -x "${d}/scripts/hooks/workflow-mode.sh" ]] || return 1
  # The untracked, retired repository-template skill is removed
  [[ ! -e "${d}/.github/skills/repository-template" ]] || return 1
  [[ -f "${d}/.github/skills/code-review/SKILL.md" ]] || return 1
  return 0
}

function test-revert-removes-legacy-hook-files() {

  local d="${LEGACY_REVERT_DEST}"
  [[ ! -e "${d}/.github/hooks" ]] || return 1
  return 0
}

# Git refuses to look into a repository another user owns, as when loadout runs
# as root, so it cannot tell which files are tracked and none may be removed.
function test-legacy-hook-cleanup-keeps-files-git-cannot-check() {

  local d="${TEMP_DIR}/_legacy_git_refuses" stubs="${TEMP_DIR}/_legacy_git_refuses_bin"
  seed-legacy-hook-files "${d}"
  mkdir -p "${stubs}"
  printf '#!/bin/bash\necho "fatal: detected dubious ownership in repository" >&2\nexit 128\n' > "${stubs}/git"
  chmod +x "${stubs}/git"
  PATH="${stubs}:${PATH}" bash -c 'source ./scripts/common.lib.sh && remove-legacy-hook-files "$1"' _ "${d}" > /dev/null 2>&1 || return 1
  [[ -f "${d}/.github/hooks/quality-gates.json" ]] || return 1
  [[ -f "${d}/scripts/hooks/stop-gate.sh" ]] || return 1
  return 0
}

# A linked '.github/hooks' points outside the destination, whose files are not
# loadout's.
function test-legacy-hook-cleanup-keeps-files-behind-a-link() {

  local d="${TEMP_DIR}/_legacy_linked" outside="${TEMP_DIR}/_legacy_outside"
  mkdir -p "${d}/.github" "${outside}"
  echo '{"hooks":{}}' > "${outside}/quality-gates.json"
  ln -s "${outside}" "${d}/.github/hooks"
  bash -c 'source ./scripts/common.lib.sh && remove-legacy-hook-files "$1"' _ "${d}" > /dev/null 2>&1 || return 1
  [[ -f "${outside}/quality-gates.json" ]] || return 1
  return 0
}

# A mode chosen with an older loadout moves to where the hook script reads it.
function test-apply-moves-legacy-workflow-mode() {

  local d="${LEGACY_MODE_DEST}"
  [[ "$(cat "${d}/.git/workflow-mode")" == "speckit" ]] || return 1
  [[ ! -e "${d}/.copilot/workflow-mode.json" ]] || return 1
  return 0
}

function test-apply-keeps-a-chosen-workflow-mode() {

  local d="${TEMP_DIR}/_chosen_mode"
  seed-legacy-workflow-mode "${d}" speckit
  echo "superpowers" > "${d}/.git/workflow-mode"
  ./scripts/apply.sh "${d}" > /dev/null 2>&1 || return 1
  [[ "$(cat "${d}/.git/workflow-mode")" == "superpowers" ]] || return 1
  [[ ! -e "${d}/.copilot/workflow-mode.json" ]] || return 1
  return 0
}

# ==============================================================================
# Subset selector

function test-apply-subset-agents-only() {

  local d="${SUBSET_AGENTS_DEST}"
  [[ -d "${d}/.github/agents" ]] || return 1
  [[ -f "${d}/.github/agents/README.md" ]] || return 1
  [[ ! -d "${d}/.github/prompts" ]] || return 1
  [[ ! -d "${d}/.github/skills" ]] || return 1
  [[ ! -f "${d}/.github/copilot-instructions.md" ]] || return 1
  return 0
}

function test-apply-subset-prompts-and-agents() {

  local d="${SUBSET_PROMPTS_AGENTS_DEST}"
  [[ -d "${d}/.github/agents" ]] || return 1
  [[ -f "${d}/.github/agents/README.md" ]] || return 1
  [[ -d "${d}/.github/prompts" ]] || return 1
  [[ -f "${d}/.github/prompts/enforce.shell.prompt.md" ]] || return 1
  [[ ! -d "${d}/.github/skills" ]] || return 1
  [[ ! -d "${d}/.github/instructions" ]] || return 1
  return 0
}

function test-apply-subset-instructions-only-with-python-tech() {

  local d="${SUBSET_INSTR_PY_DEST}"
  [[ -f "${d}/.github/instructions/python.instructions.md" ]] || return 1
  [[ -f "${d}/.github/instructions/shell.instructions.md" ]] || return 1
  [[ ! -d "${d}/.github/prompts" ]] || return 1
  [[ ! -d "${d}/.github/skills" ]] || return 1
  return 0
}

function test-apply-subset-invalid-value-fails-with-helpful-message() {

  local dest="${TEMP_DIR}/subset-invalid"
  mkdir -p "${dest}"
  local output
  output=$(subset=bogus ./scripts/apply.sh "${dest}" 2>&1) && return 1
  echo "${output}" | grep -qF "Valid values:" || return 1
  echo "${output}" | grep -qF "bogus" || return 1
  return 0
}

function test-apply-subset-speckit-only-narrows-prompts() {

  local d="${SUBSET_SPECKIT_DEST}"
  [[ ! -d "${d}/.github/skills" ]] || return 1
  [[ -f "${d}/.github/prompts/review.speckit-code.prompt.md" ]] || return 1
  [[ ! -f "${d}/.github/prompts/enforce.shell.prompt.md" ]] || return 1
  [[ ! -f "${d}/.github/prompts/enforce.docker.prompt.md" ]] || return 1
  [[ ! -f "${d}/.github/prompts/util.git-commit-message.prompt.md" ]] || return 1
  [[ -d "${d}/.specify/memory" ]] || return 1
  [[ -d "${d}/.specify/templates" ]] || return 1
  [[ ! -d "${d}/.github/instructions" ]] || return 1
  [[ ! -d "${d}/.github/agents" ]] || return 1
  return 0
}

function test-apply-subset-docs-only() {

  local d="${SUBSET_DOCS_DEST}"
  [[ -f "${d}/docs/adr/ADR-nnn_Any_Decision_Record_Template.md" ]] || return 1
  [[ -f "${d}/docs/adr/Tech_Radar.md" ]] || return 1
  [[ -f "${d}/docs/adr/Technology_Recommendations.md" ]] || return 1
  [[ "$(find "${d}/docs" -maxdepth 1 -mindepth 1 -type d | wc -l | tr -d ' ')" -eq 1 ]] || return 1
  [[ ! -d "${d}/.copilot" ]] || return 1
  [[ ! -d "${d}/.github/agents" ]] || return 1
  [[ ! -d "${d}/.github/prompts" ]] || return 1
  return 0
}

function test-apply-subset-project-only() {

  local d="${SUBSET_PROJECT_DEST}"
  local exclude_file
  exclude_file="$(destination-exclude-file "${d}")"
  [[ ! -e "${d}/.gitignore" ]] || return 1
  grep -qF "loadout managed content" "${exclude_file}" || return 1
  [[ -f "${d}/.copilot/analysis/.gitignore" ]] || return 1
  [[ -f "${d}/.github/copilot-instructions.md" ]] || return 1
  [[ "$(list-pr-templates "${d}/.github")" == "PULL_REQUEST_TEMPLATE.md" ]] || return 1
  [[ ! -d "${d}/.github/agents" ]] || return 1
  [[ ! -d "${d}/.github/prompts" ]] || return 1
  [[ ! -d "${d}/.github/instructions" ]] || return 1
  [[ ! -d "${d}/.github/skills" ]] || return 1
  return 0
}

# Print the resolved info/exclude path for a destination Git repository.
# Arguments:
#   $1=[destination directory path]
function destination-exclude-file() {

  local destination="$1"
  local exclude_file exclude_dir

  exclude_file="$(git -C "${destination}" rev-parse --git-path info/exclude)" || return "$?"
  if [[ "${exclude_file}" != /* ]]; then
    exclude_file="${destination}/${exclude_file}"
  fi
  exclude_dir="$(cd "$(dirname "${exclude_file}")" && pwd -P)" || return "$?"
  exclude_file="${exclude_dir}/$(basename "${exclude_file}")"
  printf '%s\n' "${exclude_file}"

  return 0
}

function seed-destination-owned-files() {

  local dest="$1"

  mkdir -p "${dest}/.github" "${dest}/docs/adr"
  echo "custom-owned-pr-template" > "${dest}/.github/pull_request_template.md"
  echo "custom-owned-adr-template" > "${dest}/docs/adr/ADR-nnn_Any_Decision_Record_Template.md"
  echo "custom-owned-technology-recommendations" > "${dest}/docs/adr/Technology_Recommendations.md"
  mkdir -p "${dest}/.github/skills/repository-template"
  echo "team-owned-skill" > "${dest}/.github/skills/repository-template/SKILL.md"
  mkdir -p "${dest}/.github/hooks"
  echo '{"hooks":{"team":true}}' > "${dest}/.github/hooks/workflow-mode.json"

  git -C "${dest}" init -q
  git -C "${dest}" -c core.excludesfile=/dev/null add -A
  git -C "${dest}" -c user.email="test@example.com" -c user.name="Loadout Test" -c commit.gpgsign=false commit -q -m "seed destination-owned files"

  return 0
}

function seed-legacy-hook-files() {

  local dest="$1"

  mkdir -p "${dest}/.github/hooks" "${dest}/scripts/hooks"
  echo '{"hooks":{}}' > "${dest}/.github/hooks/quality-gates.json"
  echo '{"hooks":{}}' > "${dest}/.github/hooks/team.json"
  echo "# old loadout stop gate" > "${dest}/scripts/hooks/stop-gate.sh"
  echo "# old loadout workflow mode library" > "${dest}/scripts/hooks/workflow-mode.lib.sh"
  echo "# team-owned-prompt-hook" > "${dest}/scripts/hooks/user-prompt-record.sh"
  mkdir -p "${dest}/.github/skills/repository-template/assets"
  echo "# Retired skill" > "${dest}/.github/skills/repository-template/SKILL.md"
  echo "generated" > "${dest}/.github/skills/repository-template/assets/x.txt"

  git -C "${dest}" init -q
  git -C "${dest}" add scripts/hooks/user-prompt-record.sh
  git -C "${dest}" -c user.email="test@example.com" -c user.name="Loadout Test" -c commit.gpgsign=false commit -q -m "track a hook script"

  return 0
}

# Create a git repository with the mode file that older loadout versions wrote.
# Arguments:
#   $1=[destination directory path]
#   $2=[mode]
function seed-legacy-workflow-mode() {

  local dest="$1"

  mkdir -p "${dest}/.copilot"
  printf '{"active":"%s"}\n' "$2" > "${dest}/.copilot/workflow-mode.json"
  git -C "${dest}" init -q

  return 0
}

# Print the names of the pull request templates in a '.github' directory, in
# the case they have on disk, whatever the file system's case sensitivity.
# Arguments:
#   $1=[directory path]
function list-pr-templates() {

  local f
  shopt -s nocaseglob nullglob
  for f in "$1"/pull_request_template.m[d]; do
    printf '%s\n' "${f##*/}"
  done
  shopt -u nocaseglob nullglob

  return 0
}

# Create a git repository shaped like a repository-template destination.
# Arguments (provided as function parameters):
#   $1=[destination directory path]
#   $2=[scripts/init.mk loader: 'ext-mk' for the '*.ext.mk' include of older
#       templates, 'modules' for the '*.mk' module loader], default is 'ext-mk'
function create-template-destination() {

  local dest="$1"
  local loader="${2:-ext-mk}"

  mkdir -p "${dest}/scripts" "${dest}/.github" "${dest}/docs/adr"

  {
    printf '%s\n' 'include scripts/init.mk'
    printf '\n'
    printf '%s\n' 'project-help: # Example project target @Others'
    printf '\t%s\n' "printf 'project help\\n'"
  } > "${dest}/Makefile"

  {
    printf '%s\n' 'help: # Print help @Others'
    printf '\t%s\n' "printf 'shared help\\n'"
    printf '\n'
    if [[ "${loader}" == "modules" ]]; then
      printf '%s\n' "INIT_MK_DIR := \$(patsubst %/,%,\$(dir \$(lastword \$(MAKEFILE_LIST))))"
      printf '%s\n' "include-once = \$(if \$(filter \$1,\$(INCLUDED_ONCE)),,\$(eval INCLUDED_ONCE += \$1)\$(eval include \$(INIT_MK_DIR)/\$1))"
      printf '%s\n' "\$(foreach module,\$(patsubst \$(INIT_MK_DIR)/%,%,\$(sort \$(shell find \"\$(INIT_MK_DIR)\" \\( -type f -o -type l \\) -name '*.mk' ! -name '*.lib.mk' ! -path \"\$(INIT_MK_DIR)/init.mk\"))),\$(call include-once,\$(module)))"
    else
      printf '%s\n' "include \$(sort \$(shell find scripts \\( -type f -o -type l \\) -name '*.ext.mk'))"
    fi
  } > "${dest}/scripts/init.mk"

  printf '%s\n' '.version' '*.code-workspace' > "${dest}/.gitignore"
  echo "# template-copilot-instructions" > "${dest}/.github/copilot-instructions.md"
  echo "template-pr-template" > "${dest}/.github/PULL_REQUEST_TEMPLATE.md"
  echo "template-adr-template" > "${dest}/docs/adr/ADR-nnn_Any_Decision_Record_Template.md"
  echo "template-technology-recommendations" > "${dest}/docs/adr/Technology_Recommendations.md"

  git -C "${dest}" init -q
  git -C "${dest}" add -A
  git -C "${dest}" -c user.email="test@example.com" -c user.name="Loadout Test" -c commit.gpgsign=false commit -q -m "seed template destination"

  return 0
}

# Add the untracked Makefile integration that older loadout versions installed.
function seed-legacy-loadout-make-integration() {

  local dest="$1"

  printf '%s\n' '# loadout-managed: scripts/loadout.mk' 'legacy-target: ; @true' > "${dest}/scripts/loadout.mk"
  sed -i.bak '/^include scripts\/init\.mk$/a\
# >>> loadout managed makefile include - DO NOT EDIT BELOW THIS LINE >>>\
include scripts/loadout.mk\
# <<< loadout managed makefile include - DO NOT EDIT ABOVE THIS LINE <<<
' "${dest}/Makefile"
  rm -f "${dest}/Makefile.bak"

  return 0
}

# ==============================================================================

function is-arg-true() {

  if [[ "$1" =~ ^(true|yes|y|on|1|TRUE|YES|Y|ON)$ ]]; then
    return 0
  else
    return 1
  fi
}

# ==============================================================================

is-arg-true "${VERBOSE:-false}" && set -x

if main "$@"; then
  exit 0
fi

exit 1
