#!/usr/bin/env bash
# Deploys the Lab 7.1 Sentinel analytics rules. Run in Azure Cloud Shell (bash).
set -e
SUB=$(az account show --query id -o tsv)
BASE="https://management.azure.com/subscriptions/$SUB/resourceGroups/rg-secops-lab/providers/Microsoft.OperationalInsights/workspaces/law-secops-lab/providers/Microsoft.SecurityInsights/alertRules"
for f in rule-breakglass-signin.json rule-breakglass-group-change.json; do
  id=$(cat /proc/sys/kernel/random/uuid)
  az rest --method put --url "$BASE/$id?api-version=2024-09-01" --body @"$f" --query "{name:properties.displayName, enabled:properties.enabled}" -o table
done
