# final_check.ps1 - pre-submission check for the CDEBite capstone repo.
# Run from the repo root in PowerShell:  powershell -ExecutionPolicy Bypass -File .\final_check.ps1
# It only READS your repo. It never prints secret values, only file names and line numbers.

$ErrorActionPreference = "Continue"
$fail = 0
function Ok($m)   { Write-Host "[PASS] $m" -ForegroundColor Green }
function Bad($m)  { Write-Host "[FAIL] $m" -ForegroundColor Red; $script:fail++ }
function Info($m) { Write-Host "[INFO] $m" -ForegroundColor Cyan }

if (-not (Test-Path .git)) { Write-Host "Run this from the repo root (the folder that contains .git)."; exit 1 }

# 1. Files that must never be tracked by git
Write-Host "`n== 1. Forbidden files tracked by git =="
$tracked = git ls-files
$patterns = @('(^|/)\.env$', '(^|/)secrets/', '\.tfstate', '\.tfvars$', '(^|/)logs/', '\.pem$', 'service[_-]?account.*\.json$', 'credentials.*\.json$')
$hits = @()
foreach ($p in $patterns) { $hits += $tracked | Where-Object { $_ -match $p -and $_ -notmatch 'example' } }
if ($hits.Count -eq 0) { Ok "No .env, secrets/, tfstate, tfvars, logs/ or key files are tracked." }
else { $hits | Sort-Object -Unique | ForEach-Object { Bad "Tracked: $_" } }

# 2. Secret-looking strings inside tracked files (values are never printed)
Write-Host "`n== 2. Secret patterns inside tracked files =="
$rules = @{
  'AWS access key id'      = 'AKIA[0-9A-Z]{16}'
  'AWS secret-looking key' = '(?i)aws_secret_access_key\s*[=:]\s*[A-Za-z0-9/+=]{30,}'
  'Private key block'      = '-----BEGIN (RSA |EC )?PRIVATE KEY-----'
  'Hard-coded password'    = '(?i)(password|passwd|pwd)\s*[=:]\s*["'']?(?!\$|\{|<|changeme|example|your|xxx|\*)[^\s"'']{6,}'
  'Slack webhook'          = 'hooks\.slack\.com/services/[A-Z0-9/]+'
}
$found = 0
foreach ($f in $tracked) {
  if ($f -match '\.(png|jpg|jpeg|gif|pdf|parquet|zip|ico)$') { continue }
  if (-not (Test-Path $f)) { continue }
  foreach ($name in $rules.Keys) {
    $m = Select-String -Path $f -Pattern $rules[$name] -AllMatches -ErrorAction SilentlyContinue
    foreach ($x in $m) {
      if ($x.Line -match 'os\.environ|getenv|creds\[|secret\[|\$\{|POSTGRES_PASSWORD: airflow') { continue }
      Bad "$name in $f (line $($x.LineNumber))"; $found++
    }
  }
}
if ($found -eq 0) { Ok "No secret-looking strings found in tracked files." }

# 3. Git history check for a committed .env or key file
Write-Host "`n== 3. Git history =="
$hist = git log --all --name-only --pretty=format: | Where-Object { $_ -match '(^|/)\.env$|\.tfstate|\.pem$|service[_-]?account.*\.json$' } | Sort-Object -Unique
if (-not $hist) { Ok "No .env, tfstate or key files in any commit." }
else { $hist | ForEach-Object { Bad "In history: $_  (rotate any secret it held, then clean history)" } }

# 4. Required deliverables exist
Write-Host "`n== 4. Required deliverables =="
$need = @('README.md', '.gitignore', 'Dockerfile', '.github/workflows/ci.yml', '.github/workflows/cd.yml', 'infra/platform', 'infra/bootstrap', 'docs/architecture/cdebite_blueprint.html', 'docs/architecture/cdebite_architecture.png')
foreach ($n in $need) { if (Test-Path $n) { Ok "$n" } else { Bad "Missing: $n" } }

# 5. .gitignore covers the dangerous things
Write-Host "`n== 5. .gitignore coverage =="
$gi = if (Test-Path .gitignore) { Get-Content .gitignore -Raw } else { "" }
foreach ($e in @('.env', 'secrets', '*.tfstate', '*.tfvars', 'logs')) {
  if ($gi -match [regex]::Escape($e)) { Ok ".gitignore has $e" } else { Bad ".gitignore is missing $e" }
}

# 6. Docker image is publicly pullable (proves CD worked)
Write-Host "`n== 6. Docker Hub image =="
if (Get-Command docker -ErrorAction SilentlyContinue) {
  docker pull pranadot/cdebite-pipeline:latest 2>&1 | Out-Null
  if ($LASTEXITCODE -eq 0) { Ok "docker pull pranadot/cdebite-pipeline:latest works." } else { Bad "Could not pull pranadot/cdebite-pipeline:latest" }
} else { Info "Docker not found; skipped." }

# 7. Terraform formatting (same check CI runs)
Write-Host "`n== 7. Terraform format =="
if (Get-Command terraform -ErrorAction SilentlyContinue) {
  terraform fmt -check -recursive infra | Out-Null
  if ($LASTEXITCODE -eq 0) { Ok "terraform fmt is clean." } else { Bad "Run: terraform fmt -recursive infra  then commit." }
} else { Info "Terraform not found; skipped." }

# 8. Working tree clean and pushed
Write-Host "`n== 8. Git state =="
if (-not (git status --porcelain)) { Ok "Working tree is clean." } else { Bad "Uncommitted changes (git status)." }
git fetch -q 2>$null
$ahead = git rev-list --count '@{u}..HEAD' 2>$null
if ($ahead -eq 0) { Ok "Everything is pushed." } else { Bad "$ahead commit(s) not pushed." }

Write-Host ""
if ($fail -eq 0) { Write-Host "ALL CHECKS PASSED. Last step: clone fresh into a temp folder and follow the README (see below)." -ForegroundColor Green }
else { Write-Host "$fail check(s) failed. Fix them, then re-run." -ForegroundColor Red }
