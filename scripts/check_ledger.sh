#!/usr/bin/env bash

failures=0

check_structure() {
  local d
  for d in batches scripts tests/sample_batches; do
    if [[ ! -d "$d" ]]; then
      echo "[FAIL] Missing directory: $d" >&2
      ((failures++))
    fi
  done
  if [[ ! -f tests/expected_output.txt ]]; then
    echo "[FAIL] Missing tests/expected_output.txt" >&2
    ((failures++))
  fi
}

check_scripts() {
  local script first
  for script in scripts/*.sh; do
    first=$(head -n 1 "$script")
    if [[ "$first" != "#!/usr/bin/env bash" && "$first" != "#!/bin/bash" ]]; then
      echo "[FAIL] Bad shebang: $script" >&2
      ((failures++))
    fi
    if [[ ! -x "$script" ]]; then
      echo "[FAIL] Not executable: $script" >&2
      ((failures++))
    fi
    if ! bash -n "$script"; then
      echo "[FAIL] Syntax error: $script" >&2
      ((failures++))
    fi
  done
}

check_secrets() {
  if grep -rnE --exclude="check_ledger.sh" "CARD_NUMBER=|CVV=|SECRET_KEY=" batches/ scripts/; then
    echo "[FAIL] Secret found in batches/ or scripts/" >&2
    ((failures++))
  fi
}

check_batches() {
  local file tx_id category status amount extra line=0
  for file in batches/*.csv; do
    if [[ ! -s "$file" ]]; then
      echo "[FAIL] Empty file: $file" >&2
      ((failures++))
      continue
    fi
    line=0
    while IFS=, read -r tx_id category status amount extra; do
      ((line++))
      if [[ -z "$tx_id" || -z "$category" || -n "$extra" ]]; then
        echo "[FAIL] $file:$line wrong column count" >&2
        ((failures++))
      fi
      if [[ ! "$status" =~ ^(APPROVED|DECLINED|FLAGGED)$ ]]; then
        echo "[FAIL] $file:$line bad status '$status'" >&2
        ((failures++))
      fi
      if [[ ! "$amount" =~ ^[0-9]+$ ]]; then
        echo "[FAIL] $file:$line bad amount '$amount'" >&2
        ((failures++))
      fi
    done < "$file"
  done
}

check_functional_test() {
  if ! diff -u <(./scripts/generate_ledger.sh tests/sample_batches) tests/expected_output.txt; then
    echo "[FAIL] Functional test: output differs from expected" >&2
    ((failures++))
  fi
}

check_structure
check_scripts
check_secrets
check_batches
check_functional_test

if (( failures == 0 )); then
  echo "RESULT: ALL CHECKS PASSED!"
  exit 0
else
  echo "RESULT: $failures CHECK(S) FAILED!" >&2
  exit 1
fi
