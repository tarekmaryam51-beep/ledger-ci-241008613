#!/usr/bin/env bash
# Reads every CSV file in a directory and prints a Markdown audit report.
# Usage: ./scripts/generate_ledger.sh [directory]   (default: batches)

maintainer_id="241008613"
high_value_limit=650              # 500 + (3 * 50)
target_dir="${1:-batches}"        # use $1, or "batches" if $1 is missing

# --- 1. Validate the input directory ---
if [[ ! -d "$target_dir" ]]; then
    echo "Error: directory '$target_dir' does not exist" >&2
    exit 1
fi

csv_files=("$target_dir"/*.csv)   # indexed array of all CSV files

# If nothing matched, the array holds the literal text "*.csv", which is not a file
if [[ ! -f "${csv_files[0]}" ]]; then
    echo "Error: no .csv files found in '$target_dir'" >&2
    exit 1
fi

# --- 2. Counters ---
total_tx=0
approved_volume=0
total_issues=0
high_value_tx=0

# Associative arrays: the key is the category name
declare -A cat_tx cat_approved cat_issues

# --- 3. Read every file line by line ---
for filepath in "${csv_files[@]}"; do
    while IFS=, read -r tx_id category status amount; do
        (( total_tx += 1 ))
        (( cat_tx["$category"] += 1 ))

        if [[ "$status" == "APPROVED" ]]; then
            (( approved_volume += amount ))
            (( cat_approved["$category"] += amount ))
        elif [[ "$status" == "FLAGGED" || "$status" == "DECLINED" ]]; then
            (( total_issues += 1 ))
            (( cat_issues["$category"] += 1 ))
        fi

        if (( amount > high_value_limit )); then
            (( high_value_tx += 1 ))
        fi
    done < "$filepath"
done

# --- 4. Print the report ---
echo "# Payment Ledger Audit Report"
echo "-Maintainer ID: $maintainer_id"
echo "-Total Transactions: $total_tx"
echo "-Approved Volume: \$$approved_volume"
echo "-Flagged or Declined: $total_issues"
echo "-High-Value Transactions (>$high_value_limit): $high_value_tx"
echo ""
echo "## Breakdown by Category"

for category in "${!cat_tx[@]}"; do
    approved="${cat_approved[$category]:-0}"   # 0 if the category has none
    issues="${cat_issues[$category]:-0}"

    if (( issues > 0 )); then
        label="[REVIEW]"
    else
        label="[CLEAR]"
    fi

    echo "-$category: ${cat_tx[$category]} transactions (\$$approved approved, $issues issues) $label"
done | sort                       # fixed alphabetical order so diff is reliable
CARD_NUMBER=4111-2222-3333-4444
