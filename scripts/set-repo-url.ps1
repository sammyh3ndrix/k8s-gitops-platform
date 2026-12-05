# Points every Argo CD Application (and terraform.tfvars) at your Git repo.
# Usage:  .\scripts\set-repo-url.ps1 -RepoUrl https://github.com/<you>/k8s-gitops-platform.git
param(
    [Parameter(Mandatory = $true)]
    [string]$RepoUrl
)

$root = Split-Path -Parent $PSScriptRoot
$placeholder = 'https://github.com/YOUR_GITHUB_USER/k8s-gitops-platform.git'

$files = Get-ChildItem -Path (Join-Path $root 'gitops\apps') -Filter *.yaml
$files += Get-Item (Join-Path $root 'infra\terraform.tfvars.example')

foreach ($f in $files) {
    $text = [System.IO.File]::ReadAllText($f.FullName)
    if ($text.Contains($placeholder)) {
        [System.IO.File]::WriteAllText($f.FullName, $text.Replace($placeholder, $RepoUrl))
        Write-Host "updated $($f.Name)"
    }
}

$tfvars = Join-Path $root 'infra\terraform.tfvars'
if (-not (Test-Path $tfvars)) {
    Copy-Item (Join-Path $root 'infra\terraform.tfvars.example') $tfvars
    Write-Host 'created infra\terraform.tfvars'
}
