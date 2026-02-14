Param(
  [Parameter(Mandatory=$true)][string]$ClusterName,
  [Parameter(Mandatory=$true)][string]$CapacityProviderName
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

function Ensure-CapacityProviderExists {
  param(
    [Parameter(Mandatory=$true)][string]$Name,
    [int]$MaxAttempts = 20,
    [int]$DelaySeconds = 5
  )
  for ($i = 1; $i -le $MaxAttempts; $i++) {
    try {
      $cp = aws ecs describe-capacity-providers --capacity-providers "$Name" --region us-east-1 --output json | ConvertFrom-Json
      if ($cp.capacityProviders -and $cp.capacityProviders.Count -gt 0) {
        if ($cp.capacityProviders[0].status -eq 'ACTIVE') { return }
      }
    } catch { }
    Start-Sleep -Seconds $DelaySeconds
  }
  throw "Capacity provider '$Name' was not found or not ACTIVE after waiting."
}

function Get-ClusterJson {
  param([string]$Name)
  return (aws ecs describe-clusters --region us-east-1 --clusters "$Name" --output json)
}

Write-Host "Ensuring capacity provider $CapacityProviderName exists..."
Ensure-CapacityProviderExists -Name $CapacityProviderName

$clusterJson = Get-ClusterJson -Name $ClusterName
$cluster = $clusterJson | ConvertFrom-Json

if (-not $cluster.clusters -or $cluster.clusters.Count -eq 0) {
  throw "Cluster '$ClusterName' not found."
}
$clusterInfo = $cluster.clusters[0]

$existingProviders = @()
if ($clusterInfo.capacityProviders) {
  $existingProviders = @($clusterInfo.capacityProviders)
}

if ($existingProviders -notcontains $CapacityProviderName) {
  $allProviders = @($existingProviders + $CapacityProviderName)

  # Preserve the existing default capacity provider strategy by serializing the JSON object
  $defaultJson = '[]'
  if ($clusterInfo.PSObject.Properties.Name -contains 'defaultCapacityProviderStrategy' -and
      $clusterInfo.defaultCapacityProviderStrategy) {
    # Convert the object back to a compact JSON string
    $defaultJson = $clusterInfo.defaultCapacityProviderStrategy | ConvertTo-Json -Compress
  }

  Write-Host "Adding capacity provider $CapacityProviderName to cluster $ClusterName"
  aws ecs put-cluster-capacity-providers --region us-east-1 `
    --cluster "$ClusterName" `
    --capacity-providers $allProviders `
    --default-capacity-provider-strategy $defaultJson | Out-Null

  # Verify
  $verifyJson = Get-ClusterJson -Name $ClusterName
  $verify = $verifyJson | ConvertFrom-Json
  if ($verify.clusters[0].capacityProviders -notcontains $CapacityProviderName) {
    throw "Failed to attach capacity provider '$CapacityProviderName' to cluster '$ClusterName'."
  }
  Write-Host "Attached capacity provider $CapacityProviderName to cluster $ClusterName"
} else {
  Write-Host "Capacity provider $CapacityProviderName already attached to cluster $ClusterName"
}