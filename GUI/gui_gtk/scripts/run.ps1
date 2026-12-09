param(
    [switch]$CheckOnly
)

$ErrorActionPreference = "Stop"

$Root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
Set-Location $Root

if (-not (Get-Command alr -ErrorAction SilentlyContinue)) {
    Write-Error "Required command missing: alr"
    exit 1
}

Write-Host "`nBuilding and testing SPARK packages"
Push-Location "packages\inventory_domain"
alr -n exec -- gprbuild -P inventory_tests.gpr -f -cargs:Ada -gnatwa -gnatwe
alr -n exec -- .\bin\test_inventory_domain.exe
Pop-Location

Push-Location "packages\inventory_application"
alr -n exec -- gprbuild -P inventory_tests.gpr -f -cargs:Ada -gnatwa -gnatwe
alr -n exec -- .\bin\test_inventory_application.exe
Pop-Location

Write-Host "`nBuilding and testing CSV persistence"
Push-Location "apps\inventory_gtk"
alr -n exec -- gprbuild -P inventory_gtk_tests.gpr -f -cargs:Ada -gnatwa -gnatwe
alr -n exec -- .\bin\test_inventory_csv.exe

Write-Host "`nBuilding GtkAda application"
alr -n build
Pop-Location

if ($CheckOnly) {
    Write-Host "`nBuild and tests succeeded (-CheckOnly)."
    exit 0
}

Write-Host "`nLaunching Inventory Manager"
Push-Location "apps\inventory_gtk"
alr -n exec -- .\bin\inventory_gtk.exe --data "$Root\inventory_data.csv"
Pop-Location
