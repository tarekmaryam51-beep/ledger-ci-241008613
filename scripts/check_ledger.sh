#!/usr/bin/env bash
# 5-phase CI quality gate. Exit 0 = everything passed, exit 1 = something failed.

failures=0                        # global counter shared by all functions

pass() { echo "[PASS] $1"; }
fail() { echo "[FAIL] $1"; (( failures += 1 )); }

# Phase 1: required directories and files exist
check_structure() {
    echo "== Phase 1: Structure =="
    local dir
    for dir in batches scripts tests/sample_batches; do
        if [[ -d "$dir" ]]; then
            pass "directory $dir exists"
        else
            fail "directory $dir is missing"
        fi
    done

    if [[ -f tests/expected_output.txt ]]; then
        pass "tests/expected_output.txt exists"
    else
        fail "tests/expected_output.txt is missing"
    fi
}

# Phase 2: shebang, executable permission, and syntax of every script
check_scripts() {
    echo "== Phase 2: Script Hygiene & Syntax =="
    local script first_line
    for script in scripts/*.sh; do
        first_line=$(head -n 1 "$script")
        if [[ "$first_line" == "#!/usr/bin/env bash" || "$first_line" == "#!/bin/bash" ]]; then
            pass "$script has a valid shebang"
        else
            fail "$script has a bad shebang: $first_line"
        fi

        if [[ -x "$script" ]]; then
            pass "$script is executable"
        else
            fail "$script is not executable"
        fi

        if bash -n "$script"; then    # -n = check syntax without running
            pass "$script has no syntax errors"
        else
            fail "$script has syntax errors"
        fi
    done
}

# Phase 3: no leaked secrets
check_secrets() {
    echo "== Phase 3: Secret Scan =="
    # grep succeeds when it FINDS a match, so success here means a leak.
    # check_ledger.sh is excluded because it contains the pattern itself.
    if grep -rnE --exclude="check_ledger.sh" "CARD_NUMBER=|CVV=|SECRET_KEY=" batches/ scripts/; then
        fail "possible secret found (see the line above)"
    else
        pass "no secrets found"
    fi
}

# Phase 4: every CSV row has the correct format
check_batches() {
    echo "== Phase 4: CSV Schema Validation =="
    local file tx_id category status amount extra line_num before
    for file in batches/*.csv; do
        if [[ ! -s "$file" ]]; then
            fail "$file is missing or empty"
            continue
        fi

        line_num=0
        before=$failures
        while IFS=, read -r tx_id category status amount extra; do
            (( line_num += 1 ))

            if [[ -z "$tx_id" || -z "$category" || -n "$extra" ]]; then
                fail "$file line $line_num: row must have exactly 4 columns"
            fi
            if [[ ! "$status" =~ ^(APPROVED|DECLINED|FLAGGED)$ ]]; then
                fail "$file line $line_num: invalid status '$status'"
            fi
            if [[ ! "$amount" =~ ^[0-9]+$ ]]; then
                fail "$file line $line_num: invalid amount '$amount'"
            fi
        done < "$file"

        if (( failures == before )); then
            pass "$file: all $line_num rows are valid"
        fi
    done
}

# Phase 5: the generator output matches the expected report exactly
check_functional_test() {
    echo "== Phase 5: Functional Test =="
    if diff -u <(./scripts/generate_ledger.sh tests/sample_batches) tests/expected_output.txt; then
        pass "report matches tests/expected_output.txt"
    else
        fail "report does not match tests/expected_output.txt"
    fi
}

check_structure
check_scripts
check_secrets
check_batches
check_functional_test

echo ""
if (( failures == 0 )); then
    echo "RESULT: ALL CHECKS PASSED!"
    exit 0
else
    echo "RESULT: $failures CHECK(S) FAILED!" >&2
    exit 1
fi
