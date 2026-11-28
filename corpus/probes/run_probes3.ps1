# MoonCalc semantic probes v5.1 against real desktop Excel (COM, headless).
# Each probe gets a fresh workbook. The optional eighth TSV column is JSON:
# {sheets:[...],hostSheet:"...",names:[{scope:"*"|"S1",name,ref}],
#  date1904:bool,r1c1:bool,external:[{file,setup,open}],
#  iter:{max_iterations:N,max_change:C}}.
# v4 result encoding and fingerprint sidecars remain compatible. v5.1 adds an
# `evaluate` mode for host-only functions that Excel rejects in Range.Formula,
# and per-probe iterative-calculation options with finally restoration. Iterative
# probes use manual calculation until the single explicit Calculate call.
#
# TSV columns: id <TAB> anchor <TAB> mode <TAB> rows <TAB> cols <TAB> formula <TAB> setup
#   mode  : normal | dynamic | cse | evaluate
#   rows/cols : cse target range size (1 for normal/dynamic/evaluate)
#   setup : ADDR=spec;ADDR=spec  with spec n:1.5 t:abc b:1 e:#N/A f:=A1+1 blank
# Blank lines and lines starting with # are ignored.
param(
  [Parameter(Mandatory=$true)][string]$SpecPath,
  [Parameter(Mandatory=$true)][string]$OutPath
)
$ErrorActionPreference = "Stop"

$xl = New-Object -ComObject Excel.Application
$xl.Visible = $false
$xl.DisplayAlerts = $false
$xl.ScreenUpdating = $false
$xl.AutomationSecurity = 3   # msoAutomationSecurityForceDisable (no macros)
$xl.EnableEvents = $false
$wb = $null
$savedIteration = $null
$savedCalculation = $null
$results = New-Object System.Collections.ArrayList

function Err-Name([int]$code) {
  switch ($code) {
    -2146826281 { return "#DIV/0!" }
    -2146826246 { return "#N/A" }
    -2146826259 { return "#NAME?" }
    -2146826288 { return "#NULL!" }
    -2146826252 { return "#NUM!" }
    -2146826265 { return "#REF!" }
    -2146826273 { return "#VALUE!" }
    -2146826182 { return "#CONNECT!" }
    -2146826238 { return "#CALC!" }
    -2146826243 { return "#SPILL!" }
    -2146826237 { return "#BLOCKED!" }
    -2146826241 { return "#GETTING_DATA" }
    default { return ("#ERRCODE" + $code + "!") }
  }
}

function Read-Cell($cell) {
  $v = $cell.Value2
  if ($null -eq $v) { return @{ t = "blank" } }
  if ($v -is [System.Array]) { return (Read-Range $cell) }
  if ($v -is [System.Int32]) {
    $code = [int]$v
    if ($code -lt 0) { return @{ t = "error"; v = (Err-Name $code) } }
    return @{ t = "number"; v = [double]$code }
  }
  $ty = $v.GetType().Name
  if ($ty -eq "Boolean") { return @{ t = "bool"; v = [bool]$v } }
  if ($ty -eq "String") { return @{ t = "text"; v = [string]$v } }
  if ($ty -eq "Double" -or $ty -eq "Int64" -or $ty -eq "Decimal") {
    return @{ t = "number"; v = [double]$v }
  }
  if ($cell.Text -match '^#') { return @{ t = "error"; v = [string]$cell.Text } }
  return @{ t = "text"; v = [string]$v }
}

function Read-Range($rng) {
  $v = $rng.Value2
  if (-not ($v -is [System.Array])) { return (Read-Cell $rng) }
  $rows = $v.GetLength(0)
  $cols = $v.GetLength(1)
  $out = New-Object System.Collections.ArrayList
  for ($i = 1; $i -le $rows; $i++) {
    $row = New-Object System.Collections.ArrayList
    for ($j = 1; $j -le $cols; $j++) {
      $c = $rng.Cells.Item($i, $j)
      [void]$row.Add((Read-Cell $c))
    }
    [void]$out.Add($row)
  }
  return @{ t = "array"; rows = $rows; cols = $cols; v = $out }
}

function Read-Eval($v) {
  if ($null -eq $v) { return @{ t = "blank" } }
  if ($v -is [System.Int32]) {
    $code = [int]$v
    if ($code -lt 0) { return @{ t = "error"; v = (Err-Name $code) } }
    return @{ t = "number"; v = [double]$code }
  }
  $ty = $v.GetType().Name
  if ($ty -eq "Boolean") { return @{ t = "bool"; v = [bool]$v } }
  if ($ty -eq "String") { return @{ t = "text"; v = [string]$v } }
  if ($ty -eq "Double" -or $ty -eq "Int64" -or $ty -eq "Decimal") {
    return @{ t = "number"; v = [double]$v }
  }
  return @{ t = "text"; v = [string]$v }
}

function Parse-Spec([string]$s) {
  if ($s.Length -ge 2 -and $s.Substring(0,2) -eq "n:") { return @{ kind="num"; v=[double]$s.Substring(2) } }
  if ($s.Length -ge 2 -and $s.Substring(0,2) -eq "t:") { return @{ kind="text"; v=$s.Substring(2) } }
  if ($s.Length -ge 2 -and $s.Substring(0,2) -eq "b:") { return @{ kind="bool"; v=($s.Substring(2) -eq "1") } }
  if ($s.Length -ge 2 -and $s.Substring(0,2) -eq "e:") { return @{ kind="err"; v=$s.Substring(2) } }
  if ($s.Length -ge 3 -and $s.Substring(0,3) -eq "f2:") { return @{ kind="formula2"; v=$s.Substring(3) } }
  if ($s.Length -ge 4 -and $s.Substring(0,4) -eq "cse:") { return @{ kind="formulaarray"; v=$s.Substring(4) } }
  if ($s.Length -ge 2 -and $s.Substring(0,2) -eq "f:") { return @{ kind="formula"; v=$s.Substring(2) } }
  if ($s -eq "blank") { return @{ kind="blank" } }
  throw ("bad setup spec: " + $s)
}

function Split-Setup([string]$s) {
  $items = New-Object System.Collections.ArrayList
  $buf = ""
  $depth = 0
  foreach ($ch in $s.ToCharArray()) {
    if ($ch -eq '{') { $depth++ }
    elseif ($ch -eq '}') { if ($depth -gt 0) { $depth-- } }
    if ($ch -eq ';' -and $depth -eq 0) {
      [void]$items.Add($buf)
      $buf = ""
    } else {
      $buf = $buf + $ch
    }
  }
  [void]$items.Add($buf)
  return $items
}

function Get-Sheet($wb, [string]$name) {
  foreach ($sheet in $wb.Worksheets) {
    if ($sheet.Name -eq $name) { return $sheet }
  }
  return $wb.Worksheets.Add()
}

function Resolve-Addr($wb, $defaultSheet, [string]$addr) {
  $bang = $addr.LastIndexOf("!")
  if ($bang -lt 0) { return @{ ws = $defaultSheet; addr = $addr } }
  $name = $addr.Substring(0, $bang).Trim()
  if ($name.StartsWith("'") -and $name.EndsWith("'")) {
    $name = $name.Substring(1, $name.Length - 2).Replace("''", "'")
  }
  return @{ ws = (Get-Sheet $wb $name); addr = $addr.Substring($bang + 1) }
}

function Apply-Setup($wb, $defaultSheet, [string]$setup) {
  if ([string]::IsNullOrEmpty($setup)) { return }
  foreach ($item in Split-Setup $setup) {
    if ([string]::IsNullOrEmpty($item)) { continue }
    $eq = $item.IndexOf("=")
    if ($eq -lt 1) { throw ("bad setup item: " + $item) }
    $target = Resolve-Addr $wb $defaultSheet $item.Substring(0, $eq)
    $spec = Parse-Spec $item.Substring($eq + 1)
    $rng = $target.ws.Range($target.addr)
    try {
      switch ($spec.kind) {
        "num"     { $rng.Value2 = [double]$spec.v }
        "text"    { $rng.Value2 = [string][char]39 + [string]$spec.v }
        "bool"    { $rng.Value2 = [bool]$spec.v }
        "blank"   { [void]$rng.ClearContents() }
        "err"     { $rng.Formula = "=" + $spec.v }
        "formula" { $rng.Formula = $spec.v }
        "formula2" { $rng.Formula2 = $spec.v }
        "formulaarray" { $rng.FormulaArray = $spec.v }
      }
    } catch {
      throw ("setup item failed [" + $item + "; range=" + $rng.GetType().FullName + " " + $rng.Address() + "]: " + $_.Exception.Message)
    }
  }
}

function Add-Result($rec) {
  [void]$results.Add([pscustomobject]$rec)
}

$lines = Get-Content -Path $SpecPath -Encoding UTF8

foreach ($line in $lines) {
  if ([string]::IsNullOrWhiteSpace($line)) { continue }
  if ($line.StartsWith("#")) { continue }
  $parts = $line.Split("`t")
  if ($parts.Count -eq 6) { $parts += "" }
  if ($parts.Count -lt 7) { throw ("bad probe line: " + $line) }
  $id = $parts[0]; $anchor = $parts[1]; $mode = $parts[2]
  $nrows = [int]$parts[3]; $ncols = [int]$parts[4]
  $formula = $parts[5]; $setup = $parts[6]
  $opts = $null
  if ($parts.Count -ge 8 -and -not [string]::IsNullOrWhiteSpace($parts[7])) {
    $opts = $parts[7] | ConvertFrom-Json
  }
  $rec = @{ id = $id; anchor = $anchor; mode = $mode; formula = $formula; setup = $setup }
  if ($null -ne $opts) { $rec.options = $opts }
  $stage = "workbook"
  $extBooks = New-Object System.Collections.ArrayList
  $extPaths = @{}
  try {
    $wb = $xl.Workbooks.Add()
    if ($null -ne $opts -and $null -ne $opts.iter) {
      if ($null -eq $savedCalculation) { $savedCalculation = [int]$xl.Calculation }
      $xl.Calculation = -4135
    }
    if ($null -eq $savedIteration) {
      $savedIteration = @{
        enabled = [bool]$xl.Iteration
        max_iterations = [int]$xl.MaxIterations
        max_change = [double]$xl.MaxChange
      }
    }
    $xl.Iteration = $false
    if ($null -ne $opts -and $null -ne $opts.iter) {
      $xl.Iteration = $true
      $xl.MaxIterations = [int]$opts.iter.max_iterations
      $xl.MaxChange = [double]$opts.iter.max_change
    }
    $ws = $wb.Worksheets.Item(1)
    $sheetNames = @()
    if ($null -ne $opts -and $null -ne $opts.sheets) { $sheetNames = @($opts.sheets) }
    if ($sheetNames.Count -eq 0) { $sheetNames = @("Probe") }
    $ws.Name = $sheetNames[0]
    for ($i = 1; $i -lt $sheetNames.Count; $i++) {
      $added = $wb.Worksheets.Add()
      $added.Name = $sheetNames[$i]
    }
    $defaultSheet = $ws
    if ($null -ne $opts -and $null -ne $opts.hostSheet) {
      $defaultSheet = Get-Sheet $wb ([string]$opts.hostSheet)
    }
    if ($null -ne $opts -and $null -ne $opts.date1904) {
      $wb.Date1904 = [bool]$opts.date1904
    }
    if ($null -ne $opts -and $null -ne $opts.external) {
      $caseDir = Join-Path (Split-Path $OutPath) ("probe_" + $id)
      if (Test-Path $caseDir) { Remove-Item -LiteralPath $caseDir -Recurse -Force }
      New-Item -ItemType Directory -Path $caseDir -Force | Out-Null
      foreach ($ext in @($opts.external)) {
        $extWb = $xl.Workbooks.Add()
        $extWs = $extWb.Worksheets.Item(1)
        $extWs.Name = "Data"
        Apply-Setup $extWb $extWs ([string]$ext.setup)
        $xl.Calculate()
        $extPath = Join-Path $caseDir ([string]$ext.file)
        $extPaths[[string]$ext.file] = $extPath
        $extWb.SaveAs($extPath, 51)
        if ([bool]$ext.open) {
          [void]$extBooks.Add($extWb)
        } else {
          $extWb.Close($false)
          [System.Runtime.InteropServices.Marshal]::ReleaseComObject($extWb) | Out-Null
        }
      }
      $wb.SaveAs((Join-Path $caseDir "Probe.xlsx"), 51)
    }
    $stage = "names"
    if ($null -ne $opts -and $null -ne $opts.names) {
      foreach ($entry in @($opts.names)) {
        $nameRef = [string]$entry.ref
        if (-not $nameRef.StartsWith("=")) { $nameRef = "=" + $nameRef }
        if ([string]$entry.scope -eq "*") {
          [void]$wb.Names.Add([string]$entry.name, $nameRef)
        } else {
          $scopeSheet = Get-Sheet $wb ([string]$entry.scope)
          [void]$scopeSheet.Names.Add([string]$entry.name, $nameRef)
        }
      }
    }
    $stage = "setup"
    [void]$ws.Cells.Clear()
    Apply-Setup $wb $defaultSheet $setup
    $stage = "formula"
    $target = Resolve-Addr $wb $defaultSheet $anchor
    $rng = $target.ws.Range($target.addr)
    $enteredRange = $null
    $r1c1 = $null -ne $opts -and $null -ne $opts.r1c1 -and [bool]$opts.r1c1
    $excelFormula = $formula
    foreach ($fileName in $extPaths.Keys) {
      if (Test-Path -LiteralPath $extPaths[$fileName]) {
        $extDir = Split-Path $extPaths[$fileName]
        $pattern = "\[" + [regex]::Escape($fileName) + "\]([^!]+)!"
        $excelFormula = [regex]::Replace($excelFormula, $pattern, {
          param($m)
          "'" + $extDir + "\[" + $fileName + "]" + $m.Groups[1].Value + "'!"
        })
      }
    }
    if ($mode -eq "evaluate") {
      $wb.Activate()
      $defaultSheet.Activate()
      $rng.Select()
      $rec.entered = $excelFormula
      $rec.hasArray = $false
      $rec.hasSpill = $false
      $rec.value = Read-Eval ($xl.Evaluate($excelFormula))
    } else {
      if ($mode -eq "cse") {
        if ($nrows -gt 1 -or $ncols -gt 1) {
          $end = $target.ws.Cells.Item($rng.Row + $nrows - 1, $rng.Column + $ncols - 1)
          $rng = $target.ws.Range($target.ws.Cells.Item($rng.Row, $rng.Column), $end)
        }
        $enteredRange = $rng
        if ($r1c1) { $rng.FormulaArrayR1C1 = $excelFormula } else { $rng.FormulaArray = $excelFormula }
      } elseif ($mode -eq "dynamic") {
        if ($r1c1) { $rng.Formula2R1C1 = $excelFormula } else { $rng.Formula2 = $excelFormula }
      } else {
        if ($r1c1) { $rng.FormulaR1C1 = $excelFormula } else { $rng.Formula = $excelFormula }
      }
      $stage = "calculate"
      $xl.Calculate()
      $stage = "read"
      $anchorCell = $target.ws.Range($target.addr)
      if ($r1c1) { $rec.entered = $anchorCell.FormulaR1C1 } else { $rec.entered = $anchorCell.Formula }
      $rec.hasArray = [bool]$anchorCell.HasArray
      $rec.hasSpill = [bool]$anchorCell.HasSpill
      if ($anchorCell.HasSpill) {
        try { $rec.spillRange = $anchorCell.SpillingToRange.Address($false, $false) } catch { $rec.spillRange = "?" }
        try { $rec.value = Read-Range $anchorCell.SpillingToRange } catch { $rec.value = Read-Cell $anchorCell }
      } else {
        if ($null -ne $enteredRange) { $rec.value = Read-Range $enteredRange }
        else { $rec.value = Read-Range $anchorCell }
      }
      if ($null -ne $opts -and $null -ne $opts.capture_now -and [bool]$opts.capture_now) {
        $rec.now = [double]$xl.Evaluate("=NOW()")
      }
    }
  } catch {
    $rec.entered = $null
    $rec.stage = $stage
    $rec.error = $_.Exception.Message
    try { $rec.excelError = $xl.GetType().InvokeMember("Error", "GetProperty", $null, $xl, @($true)) } catch {}
  } finally {
    foreach ($extWb in $extBooks) {
      try { $extWb.Close($false) } catch {}
      [System.Runtime.InteropServices.Marshal]::ReleaseComObject($extWb) | Out-Null
    }
    if ($null -ne $wb) {
      try { $wb.Close($false) } catch {}
      [System.Runtime.InteropServices.Marshal]::ReleaseComObject($wb) | Out-Null
      $wb = $null
    }
    if ($null -ne $savedCalculation) {
      try { $xl.Calculation = [int]$savedCalculation } catch {}
      $savedCalculation = $null
    }
  }
  Add-Result $rec
}

$json = ($results | ConvertTo-Json -Depth 12) -replace "`r`n", "`n"
[System.IO.File]::WriteAllText($OutPath, $json, (New-Object System.Text.UTF8Encoding($false)))
$exeInfo = (Get-Item (Join-Path $xl.Path "EXCEL.EXE")).VersionInfo
$meta = [ordered]@{
  runner                  = "run_probes3.ps1 v5.2"
  generated_at_utc        = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")
  excel_version           = [string]$xl.Version
  excel_build             = [string]$xl.Build
  excel_file_version      = [string]$exeInfo.FileVersion
  excel_product_version   = [string]$exeInfo.ProductVersion
  excel_ui_language_id    = [string]$xl.LanguageSettings.LanguageID(1)
  excel_operating_system  = [string]$xl.OperatingSystem
  powershell_version      = $PSVersionTable.PSVersion.ToString()
  spec_file               = $SpecPath
  spec_sha256             = (Get-FileHash -Algorithm SHA256 -Path $SpecPath).Hash.ToLower()
  results_file            = $OutPath
  results_sha256          = (Get-FileHash -Algorithm SHA256 -Path $OutPath).Hash.ToLower()
  probes                  = $results.Count
}
$metaJson = ($meta | ConvertTo-Json -Depth 4) -replace "`r`n", "`n"
try {
  [System.IO.File]::WriteAllText($OutPath + ".meta.json", $metaJson, (New-Object System.Text.UTF8Encoding($false)))
} finally {
  if ($null -ne $savedIteration) {
    try {
      $xl.Iteration = [bool]$savedIteration.enabled
      $xl.MaxIterations = [int]$savedIteration.max_iterations
      $xl.MaxChange = [double]$savedIteration.max_change
    } catch {}
  }
  $xl.Quit()
  [System.Runtime.InteropServices.Marshal]::ReleaseComObject($xl) | Out-Null
}
Write-Output ("wrote " + $OutPath)
