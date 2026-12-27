@echo off
setlocal
cd /d D:\bureau\neko
docker compose up -d neko
for /l %%i in (1,1,30) do (
  powershell -NoProfile -Command "try { Invoke-WebRequest -UseBasicParsing -Uri 'http://127.0.0.1:8080/' -TimeoutSec 2 | Out-Null; exit 0 } catch { exit 1 }"
  if not errorlevel 1 goto open-brave
  timeout /t 2 /nobreak >nul
)
:open-brave
start "" "D:\bureau\edge\EdgeBrowser-fixed.exe" "http://100.79.23.4:8080/"
endlocal
