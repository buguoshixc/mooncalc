param(
  [Parameter(Mandatory=$true)][string]$SpecPath,
  [Parameter(Mandatory=$true)][string]$OutPath
)
$ErrorActionPreference = "Stop"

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
  if ($null -eq $v) { return @{ t="blank" } }
  if ($v -is [System.Int32]) {
    $code = [int]$v
    if ($code -lt 0) { return @{ t="error"; v=(Err-Name $code) } }
    return @{ t="number"; v=[double]$code }
  }
  $ty = $v.GetType().Name
  if ($ty -eq "Boolean") { return @{ t="bool"; v=[bool]$v } }
  if ($ty -eq "String") { return @{ t="text"; v=[string]$v } }
  if ($ty -eq "Double" -or $ty -eq "Int64" -or $ty -eq "Decimal") {
    return @{ t="number"; v=[double]$v }
  }
  return @{ t="text"; v=[string]$v }
}

$xl = New-Object -ComObject Excel.Application
$xl.Visible = $false
$xl.DisplayAlerts = $false
$xl.ScreenUpdating = $false
$xl.EnableEvents = $false
$wb = $null
$results = New-Object System.Collections.ArrayList
try {
  $lines = Get-Content -Path $SpecPath -Encoding UTF8 | Where-Object { $_ -and -not $_.StartsWith("#") }
  foreach ($line in $lines) {
    $parts = $line.Split("`t")
    $id = $parts[0]
    $formula = $parts[1]
    $wb = $xl.Workbooks.Add()
    $data = $wb.Worksheets.Item(1)
    $data.Name = "Data"
    $source = $data.Range("A1:C6")
    $values = [System.Array]::CreateInstance([object], 6, 3)
    $rows = @(
      @("Region", "Product", "Sales"),
      @("East", "Apple", 10),
      @("East", "Pear", 20),
      @("West", "Apple", 30),
      @("West", "Pear", 40),
      @("North", "Apple", 50)
    )
    for ($r = 0; $r -lt 6; $r++) {
      for ($c = 0; $c -lt 3; $c++) { $values.SetValue($rows[$r][$c], $r, $c) }
    }
    $source.Value2 = $values
    $report = $wb.Worksheets.Add()
    $report.Name = "Report"
    $cache = $wb.PivotCaches.Invoke().Create(1, $source)
    $table = $cache.CreatePivotTable($report.Range("E1"), "SalesPivot")
    $pivotFields = $table.PivotFields.Invoke()
    $pivotFields.Item("Region").Orientation = 1
    [void]$table.AddDataField($pivotFields.Item("Sales"), "Sum of Sales", -4157)
    $xl.Calculate()
    $target = $report.Range("J1")
    $rec = @{
      id=$id; anchor="J1"; mode="normal"; formula=$formula; setup=""
      options=@{ pivotCaches=@(@{
        anchor="E1"; rows=4; cols=2; source=$rows
        fields=@(@{name="Region";role="row"},@{name="Product";role="source"},@{name="Sales";role="data"})
        data_field="Sales";caption="Sum of Sales";aggregation="sum"
      }) }
    }
    try {
      $target.Formula = $formula
      $xl.Calculate()
      $rec.entered = $target.Formula
      $rec.value = Read-Cell $target
    } catch {
      $rec.entered = $null
      $rec.error = $_.Exception.Message
    } finally {
      $wb.Close($false)
      [System.Runtime.InteropServices.Marshal]::ReleaseComObject($wb) | Out-Null
      $wb = $null
    }
    [void]$results.Add([pscustomobject]$rec)
  }
  $json = ($results | ConvertTo-Json -Depth 8) -replace "`r`n", "`n"
  [System.IO.File]::WriteAllText($OutPath, $json, (New-Object System.Text.UTF8Encoding($false)))
  $exeInfo = (Get-Item (Join-Path $xl.Path "EXCEL.EXE")).VersionInfo
  $meta = [ordered]@{
    runner = "probe_pivot.ps1 v1.1"
    generated_at_utc = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")
    excel_version = [string]$xl.Version
    excel_build = [string]$xl.Build
    excel_file_version = [string]$exeInfo.FileVersion
    excel_product_version = [string]$exeInfo.ProductVersion
    excel_ui_language_id = [string]$xl.LanguageSettings.LanguageID(1)
    excel_operating_system = [string]$xl.OperatingSystem
    spec_file = $SpecPath
    spec_sha256 = (Get-FileHash -Algorithm SHA256 -Path $SpecPath).Hash.ToLower()
    results_file = $OutPath
    results_sha256 = (Get-FileHash -Algorithm SHA256 -Path $OutPath).Hash.ToLower()
    probes = $results.Count
  }
  $metaJson = ($meta | ConvertTo-Json -Depth 4) -replace "`r`n", "`n"
  [System.IO.File]::WriteAllText($OutPath + ".meta.json", $metaJson, (New-Object System.Text.UTF8Encoding($false)))
} finally {
  if ($null -ne $wb) {
    try { $wb.Close($false) } catch {}
    [System.Runtime.InteropServices.Marshal]::ReleaseComObject($wb) | Out-Null
  }
  $xl.Quit()
  [System.Runtime.InteropServices.Marshal]::ReleaseComObject($xl) | Out-Null
}
Write-Output ("wrote " + $OutPath)
