# MoonCalc answer-key batch driver (desktop Excel COM, headless).
#
# Opens <WorkDir>\excel\generator.xlsm, replaces the MoonCalcCorpus VBA module
# with the current corpus/excel/generate_corpus.bas, runs
# `Application.Run "GenerateCorpusBatch", <Batch>`, then closes the workbook.
# The generator reads <WorkDir>\spec\<Batch>.tsv and writes
# <WorkDir>\cases\<Batch>.json (+ <Batch>.skipped.txt).
#
# VBA project access needs HKCU:\...\Excel\Security\AccessVBOM=1. The value is
# recorded before the run and restored in finally (deleted if it was absent), on
# success and on every error path.
#
# Usage (from WSL):
#   PS=/mnt/c/Windows/System32/WindowsPowerShell/v1.0/powershell.exe
#   "$PS" -NoProfile -ExecutionPolicy Bypass -File corpus/excel/run_batch.ps1 \
#     -Batch refs -WorkDir 'C:\mooncalc_work_phase0'
#
# -BasPath defaults to <WorkDir>\excel\generate_corpus.bas.
# -AllowOtherExcel skips the single-instance check (default: refuse to run while
# another EXCEL.EXE is alive, per the one-instance COM hygiene rule).

param(
  [Parameter(Mandatory=$true)][string]$Batch,
  [Parameter(Mandatory=$true)][string]$WorkDir,
  [string]$BasPath = "",
  [switch]$AllowOtherExcel
)
$ErrorActionPreference = "Stop"

function Fail([string]$msg) {
  Write-Error $msg
  exit 1
}

if ([string]::IsNullOrWhiteSpace($Batch)) { Fail "batch name is empty" }
if ($Batch -match '[\\/:*?"<>|]') { Fail "batch name contains a path separator or invalid character: $Batch" }

$WorkDir = [System.IO.Path]::GetFullPath($WorkDir)
$xlsm = Join-Path $WorkDir "excel\generator.xlsm"
if ([string]::IsNullOrEmpty($BasPath)) { $BasPath = Join-Path $WorkDir "excel\generate_corpus.bas" }
$BasPath = [System.IO.Path]::GetFullPath($BasPath)
$specDir = Join-Path $WorkDir "spec"
$casesDir = Join-Path $WorkDir "cases"
$specPath = Join-Path $specDir ($Batch + ".tsv")
$outJson = Join-Path $casesDir ($Batch + ".json")

if (-not (Test-Path -LiteralPath $xlsm)) { Fail "generator workbook not found: $xlsm" }
if (-not (Test-Path -LiteralPath $BasPath)) { Fail "VBA module not found: $BasPath" }
if (-not (Test-Path -LiteralPath $specPath)) { Fail "spec file not found: $specPath" }
if (-not (Test-Path -LiteralPath $casesDir)) { New-Item -ItemType Directory -Path $casesDir -Force | Out-Null }

if (-not $AllowOtherExcel) {
  $running = @(Get-Process -Name EXCEL -ErrorAction SilentlyContinue)
  if ($running.Count -gt 0) {
    Fail ("another EXCEL.EXE is running (pid " + (($running | ForEach-Object { $_.Id }) -join ",") + "); close it or pass -AllowOtherExcel")
  }
}

$regPath = "HKCU:\Software\Microsoft\Office\16.0\Excel\Security"
$regName = "AccessVBOM"
$hadKey = Test-Path -LiteralPath $regPath
$hadValue = $false
$oldValue = $null
if ($hadKey) {
  $item = Get-ItemProperty -LiteralPath $regPath -ErrorAction SilentlyContinue
  if ($null -ne $item) {
    $prop = $item.PSObject.Properties[$regName]
    if ($null -ne $prop) { $hadValue = $true; $oldValue = $prop.Value }
  }
}

$xl = $null
$wb = $null
$version = ""
$build = ""
$records = $null
$skippedLines = $null
$startedUtc = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")
$status = "failed"
$failure = ""

try {
  if (-not $hadKey) { New-Item -Path $regPath -Force | Out-Null }
  Set-ItemProperty -LiteralPath $regPath -Name $regName -Value 1 -Type DWord

  $xl = New-Object -ComObject Excel.Application
  $xl.Visible = $false
  $xl.DisplayAlerts = $false
  $xl.ScreenUpdating = $false
  # Low: macros stay enabled (the corpus generator itself is the macro we run).
  $xl.AutomationSecurity = 1
  $xl.EnableEvents = $false

  $wb = $xl.Workbooks.Open($xlsm, 0, $false)
  $version = [string]$xl.Version
  $build = [string]$xl.Build

  # Replace the module so the workbook always runs the checked-in .bas.
  $components = @($wb.VBProject.VBComponents)
  foreach ($comp in $components) {
    if ($comp.Name -eq "MoonCalcCorpus") {
      $wb.VBProject.VBComponents.Remove($comp)
    }
  }
  [void]$wb.VBProject.VBComponents.Import($BasPath)

  $xl.Run("GenerateCorpusBatch", $Batch)
  $status = "ok"
} catch {
  $failure = $_.Exception.Message
  $status = "error"
} finally {
  if ($null -ne $wb) {
    try { $wb.Close($false) } catch {}
    [System.Runtime.InteropServices.Marshal]::ReleaseComObject($wb) | Out-Null
    $wb = $null
  }
  if ($null -ne $xl) {
    try { $xl.Quit() } catch {}
    [System.Runtime.InteropServices.Marshal]::ReleaseComObject($xl) | Out-Null
    $xl = $null
  }
  [GC]::Collect()
  [GC]::WaitForPendingFinalizers()

  # Restore the VBA project access setting exactly as found.
  try {
    if ($hadValue) {
      Set-ItemProperty -LiteralPath $regPath -Name $regName -Value $oldValue -Type DWord
    } else {
      Remove-ItemProperty -LiteralPath $regPath -Name $regName -ErrorAction SilentlyContinue
    }
    if (-not $hadKey -and (Test-Path -LiteralPath $regPath)) {
      Remove-Item -LiteralPath $regPath -ErrorAction SilentlyContinue
    }
  } catch {
    Write-Warning ("could not restore AccessVBOM: " + $_.Exception.Message)
  }
}

$specSha = ""
if (Test-Path -LiteralPath $specPath) { $specSha = (Get-FileHash -Algorithm SHA256 -LiteralPath $specPath).Hash.ToLower() }
$outSha = ""
$recCount = 0
if (Test-Path -LiteralPath $outJson) {
  $outSha = (Get-FileHash -Algorithm SHA256 -LiteralPath $outJson).Hash.ToLower()
  $records = (Get-Content -LiteralPath $outJson -Raw -Encoding UTF8 | ConvertFrom-Json).records
  if ($null -ne $records) { $recCount = @($records).Count }
}
$skipCount = 0
$skippedPath = Join-Path $casesDir ($Batch + ".skipped.txt")
if (Test-Path -LiteralPath $skippedPath) {
  $skipCount = @(Get-Content -LiteralPath $skippedPath -Encoding UTF8 | Where-Object { $_.Trim().Length -gt 0 }).Count
}

# Machine-readable run record (not part of the corpus schema).
$run = [ordered]@{
  batch                  = $Batch
  status                 = $status
  failure                = $failure
  work_dir               = $WorkDir
  spec_file              = $specPath
  spec_sha256            = $specSha
  bas_file               = $BasPath
  bas_sha256             = (Get-FileHash -Algorithm SHA256 -LiteralPath $BasPath).Hash.ToLower()
  output_json            = $outJson
  output_sha256          = $outSha
  records                = $recCount
  skipped                = $skipCount
  excel_version          = $version
  excel_build            = $build
  started_at_utc         = $startedUtc
  finished_at_utc        = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")
}
$runJson = ($run | ConvertTo-Json -Depth 4) -replace "`r`n", "`n"
$runPath = Join-Path $casesDir ($Batch + ".run.json")
[System.IO.File]::WriteAllText($runPath, $runJson, (New-Object System.Text.UTF8Encoding($false)))

if ($status -ne "ok") {
  Fail ("batch failed: " + $failure + " (run record: " + $runPath + ")")
}

Write-Output ("batch " + $Batch + " ok: " + $run.records + " records, " + $run.skipped + " skipped; excel " + $version + " build " + $build)
Write-Output ("output: " + $outJson)
Write-Output ("run record: " + $runPath)
