@echo off
setlocal
set "SCRIPT_DIR=%~dp0"
set "NODE_BIN=node"
where node >nul 2>nul
if errorlevel 1 (
  if exist "%USERPROFILE%\.local\node\node.exe" (
    set "NODE_BIN=%USERPROFILE%\.local\node\node.exe"
  )
)
"%NODE_BIN%" "%SCRIPT_DIR%run_all_tests.mjs" %*
exit /b %ERRORLEVEL%
