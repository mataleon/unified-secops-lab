#!/usr/bin/env bash
# Creates the Lab 7.2 Conditional Access policies in Report-only mode. Run in Azure Cloud Shell (bash).
GID=$(az ad group show -g CA-Exclude-BreakGlass --query id -o tsv) || exit 1
echo "Break-glass group: found"
for f in CA00*.json; do
  sed "s/__BG_GROUP__/$GID/" "$f" > /tmp/body.json
  az rest --method post --url https://graph.microsoft.com/v1.0/identity/conditionalAccess/policies \
    --headers Content-Type=application/json --body @/tmp/body.json \
    --query "{policy:displayName, state:state}" -o table || echo "FAILED: $f"
done
