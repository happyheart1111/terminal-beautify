@echo off
rem ===========================================================================
rem  CMD beautify launcher (One Dark theme) - version 1.1.0
rem  Invoked automatically by HKCU\Software\Microsoft\Command Processor\AutoRun
rem  Only applies to interactive windows; "cmd /c ..." callers are skipped.
rem  Revert: run revert-console-beautify.ps1
rem ===========================================================================

rem ---- skip non-interactive invocations ------------------------------------
echo %CMDCMDLINE% | findstr /i /c:"/c" >nul && goto :psbeautify_skip
echo %CMDCMDLINE% | findstr /i /c:"/r" >nul && goto :psbeautify_skip

rem ---- acrylic blur background (silent skip if helper missing) --------------
rem  -watch: blur off while dragging (smooth move), auto-restore when settled
if exist "%USERPROFILE%\conhost-acrylic.exe" (
    start "" /b "%USERPROFILE%\conhost-acrylic.exe" -watch >nul 2>&1
)

rem ---- UTF-8 code page (so Chinese text renders correctly) ------------------
chcp 65001 >nul 2>&1

rem ---- colour palette: white on One Dark background ------------------------
color 07

rem ---- prompt: purple path, grey clock, green caret -------------------------
prompt $E[38;2;198;120;221m$P$E[0m $E[38;2;92;99;112m$T$E[0m $E[38;2;152;195;121m$G$E[0m 

rem ---- handy macros ---------------------------------------------------------
doskey ll=dir /a /-c $*
doskey la=dir /a $*
doskey ls=dir $*
doskey ..=cd ..
doskey ...=cd ..\..
doskey gs=git status $*
doskey ga=git add $*
doskey gc=git commit -m $*
doskey gp=git push $*
doskey gl=git log --oneline --graph --decorate -n 20 $*
doskey gd=git diff $*
doskey gco=git checkout $*
doskey myip=curl -s https://myip.ipip.net
doskey ports=netstat -ano ^| findstr LISTENING
doskey ps=tasklist $*
doskey kill=taskkill /f /pid $*

rem ---- first-run hint ------------------------------------------------------
if defined PSBEAUTIFY_SHOWN goto :psbeautify_skip
set "PSBEAUTIFY_SHOWN=1"
echo.
echo   CMD ready  ^|  ll list  .. up  gs/ga/gc/gp git  myip ip
echo.

:psbeautify_skip
