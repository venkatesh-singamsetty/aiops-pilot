<#
.SYNOPSIS
  JenkinsPilot Windows Setup Script — installs & verifies all required local tools with pinned versions.
.DESCRIPTION
  Uses winget (built into Windows 10/11) and Python venv.
  Recommended: Run PowerShell as Administrator if using -ConfigureHosts.
  Note: Ansible and bash helper scripts run best inside WSL2 (Ubuntu) on Windows.
.EXAMPLE
  .\scripts\setup-tools-windows.ps1
  .\scripts\setup-tools-windows.ps1 -ConfigureHosts
#>
[CmdletBinding()]
param(
  [switch]$ConfigureHosts,
  [switch]$CheckOnly,
  [string]$Domain = ""
)

$ErrorActionPreference = "Stop"

# Auto-load DOMAIN_NAME from jenkinspilot.env (or jenkinspilot.env.local) if -Domain not passed
if (-not $Domain) {
  $repoRoot = Split-Path -Parent $PSScriptRoot
  foreach ($envFile in @("$repoRoot\jenkinspilot.env.local", "$repoRoot\jenkinspilot.env")) {
    if (Test-Path $envFile) {
      $match = Select-String -Path $envFile -Pattern '^DOMAIN_NAME="?([^"\r\n]+)"?' | Select-Object -First 1
      if ($match) { $Domain = $match.Matches.Groups[1].Value; break }
    }
  }
  if (-not $Domain) { $Domain = "example.com" }
}

# Pinned tool catalog (winget package ID -> display name -> target version)
$Tools = @(
  @{ Id = "Docker.DockerDesktop";    Name = "Docker Desktop"; Cmd = "docker";    Version = "" }
  @{ Id = "Kubernetes.kind";         Name = "Kind";           Cmd = "kind";      Version = "0.26.0" }
  @{ Id = "Kubernetes.kubectl";      Name = "kubectl";        Cmd = "kubectl";   Version = "1.31.4" }
  @{ Id = "Helm.Helm";               Name = "Helm";           Cmd = "helm";      Version = "3.17.0" }
  @{ Id = "Hashicorp.Terraform";     Name = "Terraform";      Cmd = "terraform"; Version = "1.9.8" }
  @{ Id = "TerraformLinters.tflint"; Name = "TFLint";         Cmd = "tflint";    Version = "" }
  @{ Id = "Gitleaks.Gitleaks";       Name = "Gitleaks";       Cmd = "gitleaks";  Version = "" }
  @{ Id = "Python.Python.3.12";      Name = "Python 3.12";    Cmd = "python";    Version = "" }
  @{ Id = "Amazon.AWSCLI";           Name = "AWS CLI v2";     Cmd = "aws";       Version = "" }
)

Write-Host "=== JenkinsPilot Windows Tool Setup ===" -ForegroundColor Cyan

if (-not $CheckOnly) {
  if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
    Write-Error "winget is required (install 'App Installer' from Microsoft Store) and re-run."
  }

  foreach ($t in $Tools) {
    if (Get-Command $t.Cmd -ErrorAction SilentlyContinue) {
      Write-Host "[OK] $($t.Name) already installed." -ForegroundColor Green
      continue
    }
    Write-Host "[INSTALL] $($t.Name) ($($t.Id))..." -ForegroundColor Yellow
    $args = @("install", "--id", $t.Id, "-e", "--accept-package-agreements", "--accept-source-agreements", "--silent")
    if ($t.Version -ne "") { $args += @("--version", $t.Version) }
    winget @args
  }

  # Python virtualenv for Checkov (static Terraform security scanner)
  if (Get-Command python -ErrorAction SilentlyContinue) {
    if (-not (Test-Path ".venv")) {
      Write-Host "[SETUP] Creating Python .venv and installing checkov..." -ForegroundColor Yellow
      python -m venv .venv
    }
    & .\.venv\Scripts\pip.exe install --quiet --upgrade pip checkov==3.2.345
  }
}

if ($ConfigureHosts) {
  $hostsPath = "$env:SystemRoot\System32\drivers\etc\hosts"
  $entries = @(
    "127.0.0.1 jenkins-local.$Domain"
    "127.0.0.1 argocd-local.$Domain"
    "127.0.0.1 grafana-local.$Domain"
    "127.0.0.1 prometheus-local.$Domain"
    "127.0.0.1 aiops-local.$Domain"
  )
  $existing = Get-Content $hostsPath -Raw
  foreach ($entry in $entries) {
    if ($existing -notmatch [regex]::Escape($entry)) {
      Add-Content -Path $hostsPath -Value $entry
      Write-Host "[HOSTS] Added: $entry" -ForegroundColor Green
    } else {
      Write-Host "[HOSTS] Already present: $entry" -ForegroundColor DarkGray
    }
  }
}

Write-Host ""
Write-Host "=== Installed Tool Versions ===" -ForegroundColor Cyan
$checks = @(
  @{ Name = "docker";    Cmd = { docker --version } }
  @{ Name = "kind";      Cmd = { kind version } }
  @{ Name = "kubectl";   Cmd = { kubectl version --client --short 2>$null; if ($LASTEXITCODE -ne 0) { kubectl version --client } } }
  @{ Name = "helm";      Cmd = { helm version --short } }
  @{ Name = "terraform"; Cmd = { (terraform version | Select-Object -First 1) } }
  @{ Name = "tflint";    Cmd = { (tflint --version | Select-Object -First 1) } }
  @{ Name = "gitleaks";  Cmd = { gitleaks version } }
  @{ Name = "python";    Cmd = { python --version } }
  @{ Name = "aws";       Cmd = { aws --version } }
)

foreach ($c in $checks) {
  if (Get-Command $c.Name -ErrorAction SilentlyContinue) {
    $ver = (& $c.Cmd) 2>$null | Select-Object -First 1
    Write-Host ("{0,-12}: {1}" -f $c.Name, $ver) -ForegroundColor Green
  } else {
    Write-Host ("{0,-12}: NOT INSTALLED" -f $c.Name) -ForegroundColor Yellow
  }
}

Write-Host ""
Write-Host "Tip (Windows): Run bash scripts (./scripts/local-up.sh, Ansible backup/restore) inside WSL2 (Ubuntu) with Docker Desktop WSL2 integration enabled." -ForegroundColor DarkCyan
