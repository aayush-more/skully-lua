@echo off
setlocal
cd /d "%~dp0"
if errorlevel 1 exit /b 1
where curl.exe >nul 2>nul
if errorlevel 1 (
  echo Windows curl.exe was not found. No images downloaded.
  pause
  exit /b 1
)
if not exist "VehicleCollectorImages" mkdir "VehicleCollectorImages"
if not exist "VehicleCollectorImages\" (
  echo Could not create the preview folder. Check folder permissions.
  pause
  exit /b 1
)
for %%M in (adder autarch banshee bullet cheetah) do (
  echo Downloading %%M...
  curl.exe --fail --location --proto =https --proto-redir =https --silent --show-error --retry 2 --connect-timeout 15 --max-time 60 "https://raw.githubusercontent.com/MericcaN41/gta5carimages/main/images/%%M.png" --output "VehicleCollectorImages\%%M.tmp"
  if errorlevel 1 (
    del /q "VehicleCollectorImages\%%M.tmp" 2>nul
    echo Download failed for %%M. Run this file again to retry.
    pause
    exit /b 1
  )
  move /y "VehicleCollectorImages\%%M.tmp" "VehicleCollectorImages\%%M.png" >nul
  if errorlevel 1 (
    echo Could not save %%M. Check folder permissions.
    pause
    exit /b 1
  )
)
echo All five preview PNGs are ready. Click Reload previews in Vehicle Collector.
echo Or run VehicleCollector_v1.lua if the collector is not running yet.
pause
exit /b 0
