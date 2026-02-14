#!/bin/bash
set -euo pipefail

CLUSTER_NAME="$1"
CAPACITY_PROVIDER_NAME="$2"

ensure_capacity_provider_exists() {
  local name="$1" attempts=20 delay=5
  for ((i=1; i<=attempts; i++)); do
    # Check if the capacity provider exists and is ACTIVE
    local status
    status=$(aws ecs describe-capacity-providers --region us-east-1 --capacity-providers "$name" --output json | jq -r '.capacityProviders[0].status' 2>/dev/null || echo "NOT_FOUND")
    
    if [[ "$status" == "ACTIVE" ]]; then
      return 0
    fi
    
    echo "Waiting for capacity provider '$name' to become ACTIVE (current status: ${status:-"CREATING"})... Attempt $i/$attempts"
    sleep "$delay"
  done
  
  echo "Capacity provider '$name' was not found or did not become ACTIVE after waiting." >&2
  return 1
}

get_cluster_json() {
  aws ecs describe-clusters --region us-east-1 --clusters "$CLUSTER_NAME" --output json
}

echo "Ensuring capacity provider ${CAPACITY_PROVIDER_NAME} exists and is ACTIVE..."
ensure_capacity_provider_exists "$CAPACITY_PROVIDER_NAME"

CLUSTER_JSON="$(get_cluster_json)"

EXISTING_PROVIDERS="$(echo "$CLUSTER_JSON" | jq -r '.clusters[0].capacityProviders[]?')"
if ! grep -qx "$CAPACITY_PROVIDER_NAME" <<<"${EXISTING_PROVIDERS:-}"; then
  # Build provider list (append new one)
  ALL_PROVIDERS=(${EXISTING_PROVIDERS:-} "$CAPACITY_PROVIDER_NAME")
  PROVIDER_STRING="${ALL_PROVIDERS[*]}"

  # Preserve the existing default capacity provider strategy exactly as-is (compact JSON)
  DEFAULT_JSON="$(echo "$CLUSTER_JSON" | jq -c '.clusters[0].defaultCapacityProviderStrategy // []')"

  echo "Adding capacity provider $CAPACITY_PROVIDER_NAME to cluster $CLUSTER_NAME"
  aws ecs put-cluster-capacity-providers --region us-east-1 \
    --cluster "$CLUSTER_NAME" \
    --capacity-providers $PROVIDER_STRING \
    --default-capacity-provider-strategy "$DEFAULT_JSON" >/dev/null

  # Verify
  UPDATED_JSON="$(get_cluster_json)"
  if ! echo "$UPDATED_JSON" | jq -e --arg name "$CAPACITY_PROVIDER_NAME" '.clusters[0].capacityProviders[]? | select(.==$name)' >/dev/null; then
    echo "Failed to attach capacity provider '$CAPACITY_PROVIDER_NAME' to cluster '$CLUSTER_NAME'." >&2
    exit 1
  fi
  echo "Attached capacity provider $CAPACITY_PROVIDER_NAME to cluster $CLUSTER_NAME"
else
  echo "Capacity provider $CAPACITY_PROVIDER_NAME already attached to cluster $CLUSTER_NAME"
fi