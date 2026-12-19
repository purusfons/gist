@echo off
setlocal EnableExtensions DisableDelayedExpansion

echo 1. Add firewall rules
echo 2. Remove firewall rules
"%SystemRoot%\System32\choice.exe" /c 12 /n /m "Select [1/2]: " 2>nul
if errorlevel 3 exit /b 1
if not errorlevel 1 exit /b 0
set "action=%errorlevel%"

pushd "%SystemRoot%\System32" || exit /b 1
set "PATH=%SystemRoot%\System32;%SystemRoot%"
set "result=1"
fltmc.exe filters >nul 2>&1 || (
    echo Run as administrator.
    goto finish
)
if not defined ProgramFiles goto failed
if not defined LocalAppData goto failed
netsh.exe advfirewall show allprofiles state >nul 2>&1 || goto failed

rem Block all remote addresses except 127.0.0.0/8, :: and ::1.
set "outside=0.0.0.0-126.255.255.255,128.0.0.0-255.255.255.255,::2-ffff:ffff:ffff:ffff:ffff:ffff:ffff:ffff"
set "opts=action=block enable=yes profile=any protocol=any localip=any remoteip=%outside% interfacetype=any"
set "fw=netsh.exe advfirewall firewall"
set "result=0"

set "app=%ProgramFiles%\RustDesk\rustdesk.exe"
call :rule Machine-Out out || set "result=1"
call :rule Machine-In in || set "result=1"
set "app=%LocalAppData%\rustdesk\rustdesk.exe"
call :rule User-Out out || set "result=1"
call :rule User-In in || set "result=1"

if "%result%"=="0" (
    echo Done.
    goto finish
)
:failed
echo Operation failed.
:finish
pause >nul
popd
exit /b %result%

:rule
set "name=RustDesk-LoopbackOnly-%1"
set "match=name=%name% dir=%2"
%fw% show rule %match% 2>nul | findstr.exe /i /l /c:"%name%" >nul
if errorlevel 2 exit /b 1
if errorlevel 1 (
    if "%action%"=="2" exit /b 0
    %fw% add rule %match% program="%app%" %opts% >nul 2>&1
) else if "%action%"=="1" (
    %fw% set rule %match% program="%app%" new %opts% >nul 2>&1
) else (
    %fw% delete rule %match% program="%app%" >nul 2>&1
)
exit /b %errorlevel%
