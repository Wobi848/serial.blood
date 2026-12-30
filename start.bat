@echo off
cd /d "%~dp0"
echo The COM ports of this computer:
echo.
wintrial.exe
if errorlevel 1 goto failed
echo.
echo WARNING: the test SENDS on both ports. Only with two adapters joined to
echo each other, never on a plant. Close this window to stop here.
echo.
set /p A=First port, for example COM3: 
set /p B=Second port, for example COM4: 
echo Running, about one minute at most ...
wintrial.exe > result.txt
wintrial.exe %A% %B% >> result.txt
type result.txt
echo.
echo The output is also in result.txt beside this file.
pause
exit /b
:failed
echo.
echo wintrial.exe did not start. If a file VCRUNTIME140.dll is missing, install the
echo Microsoft Visual C++ Redistributable (x64) from microsoft.com and try again.
pause
