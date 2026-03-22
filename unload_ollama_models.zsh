#!/bin/zsh
#
# Ollama Unload
# Version: 0.1
#
# This script scans Ollama for models currently loaded into memory, lists them,
# stops each loaded model, and then runs a privileged `purge` to help reclaim
# inactive memory and clean up the loaded-model state left in memory.
#
# Important: the final purge step requires sudo privileges. The safest way to
# run this script is:
#   sudo ./unload_ollama_models.zsh

emulate -L zsh
setopt pipefail

print_section() {
  printf '\n== %s ==\n' "$1"
}

fail() {
  printf 'Error: %s\n' "$1" >&2
  exit 1
}

if ! command -v ollama >/dev/null 2>&1; then
  fail "Ollama CLI is not installed or not in PATH."
fi

if ! command -v sudo >/dev/null 2>&1; then
  fail "sudo is not available on this system."
fi

print_section "Checking Loaded Ollama Models"

ps_output="$(ollama ps 2>&1)"
ps_status=$?

if [[ $ps_status -ne 0 ]]; then
  printf '%s\n' "$ps_output" >&2
  fail "Unable to query running Ollama models."
fi

models=("${(@f)$(printf '%s\n' "$ps_output" | awk 'NR > 1 && $1 != "" { print $1 }')}")

if (( ${#models[@]} == 0 )); then
  printf 'No Ollama models are currently loaded.\n'
else
  printf 'Loaded models:\n'
  for model in "${models[@]}"; do
    printf ' - %s\n' "$model"
  done

  print_section "Stopping Loaded Models"

  failed_stops=()

  for model in "${models[@]}"; do
    printf 'Stopping %s...\n' "$model"
    if ! ollama stop "$model"; then
      failed_stops+=("$model")
    fi
  done

  if (( ${#failed_stops[@]} > 0 )); then
    printf '\nSome models could not be stopped:\n' >&2
    for model in "${failed_stops[@]}"; do
      printf ' - %s\n' "$model" >&2
    done
    exit 1
  fi

  printf '\nSuccess: all listed Ollama models have been unloaded and stopped.\n'
fi

print_section "Purging Inactive Memory"
printf 'Running sudo purge. You may be prompted for your password...\n'

if ! sudo purge; then
  fail "sudo purge failed."
fi

printf '\nSuccess: Ollama models are stopped and memory purge has completed.\n'
