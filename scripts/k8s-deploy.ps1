# Deploy FlowBoard to the local Kubernetes cluster using images from Docker Hub.
#   powershell -ExecutionPolicy Bypass -File scripts/k8s-deploy.ps1 -DockerUser <name> [-Tag latest]
param(
  [Parameter(Mandatory)][string]$DockerUser,
  [string]$Tag = 'latest',
  [string]$Context = 'docker-desktop'
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent

function Invoke-Kubectl {
  & kubectl --context $Context @args
  if ($LASTEXITCODE -ne 0) { throw "kubectl $args failed" }
}
function New-Secret { [guid]::NewGuid().ToString('N') }

Invoke-Kubectl apply -f "$root/k8s/namespace.yaml"

# Create the passwords once. Changing them later would lock the API out of the
# existing database volume.
$existing = Invoke-Kubectl -n flowboard get secret flowboard-secrets --ignore-not-found -o name
if (-not $existing) {
  Invoke-Kubectl -n flowboard create secret generic flowboard-secrets `
    "--from-literal=DB_PASSWORD=$(New-Secret)" `
    "--from-literal=REDIS_PASSWORD=$(New-Secret)" `
    "--from-literal=JWT_SECRET=$(New-Secret)$(New-Secret)"
}

# Copy the manifests and point the image names at Docker Hub
$work = Join-Path ([IO.Path]::GetTempPath()) "flowboard-k8s-$(New-Secret)"
Copy-Item "$root/k8s" $work -Recurse
$images = "images:`n"
foreach ($name in 'flowboard-api', 'flowboard-web', 'flowboard-db') {
  $images += "  - name: $name`n    newName: $DockerUser/$name`n    newTag: `"$Tag`"`n"
}
Add-Content "$work/kustomization.yaml" $images
try {
  Invoke-Kubectl apply -k $work
} finally {
  Remove-Item $work -Recurse -Force
}

foreach ($d in 'db', 'redis', 'api', 'worker', 'web') {
  Invoke-Kubectl -n flowboard rollout status "deployment/$d" --timeout=300s
}
Invoke-Kubectl -n flowboard get pods
Invoke-Kubectl -n flowboard get svc
Write-Host 'FlowBoard is at http://localhost:8080'
