@echo off
setlocal
pushd "%~dp0" || exit /b 1
set "out=live_forever_v1.23.0_windows_x64.zip"
if exist "%out%" goto verify
set "tempfile=%out%.%RANDOM%.%RANDOM%.tmp"
if exist "%tempfile%" goto fail
copy /b live_forever_v1.23.0_windows_x64.zip.part00+live_forever_v1.23.0_windows_x64.zip.part01+live_forever_v1.23.0_windows_x64.zip.part02+live_forever_v1.23.0_windows_x64.zip.part03+live_forever_v1.23.0_windows_x64.zip.part04+live_forever_v1.23.0_windows_x64.zip.part05+live_forever_v1.23.0_windows_x64.zip.part06+live_forever_v1.23.0_windows_x64.zip.part07+live_forever_v1.23.0_windows_x64.zip.part08+live_forever_v1.23.0_windows_x64.zip.part09+live_forever_v1.23.0_windows_x64.zip.part10 "%tempfile%" >nul
if errorlevel 1 goto fail
certutil -hashfile "%tempfile%" SHA256 | findstr /i "82b9d9fe7c81c161b9039568966d50812bddda1aa41522ba5dd2446c07430991" >nul
if errorlevel 1 goto fail
ren "%tempfile%" "%out%" || goto fail
:verify
certutil -hashfile "%out%" SHA256 | findstr /i "82b9d9fe7c81c161b9039568966d50812bddda1aa41522ba5dd2446c07430991" >nul
if errorlevel 1 goto fail
echo Verified. Extract all files from %out% and run LiveForever.exe.
popd
pause
exit /b 0
:fail
echo Cannot build or verify ZIP. Extract the entire download to a fresh folder and try again.
popd
pause
exit /b 1
