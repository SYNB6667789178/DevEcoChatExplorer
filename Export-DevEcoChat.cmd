@echo off
if "%~1"=="--utf8" goto main
chcp 65001 >nul 2>&1
cmd /c ""%~f0" --utf8 %*"
exit /b

:main
setlocal
set "SCRIPT_DIR=%~dp0"
set "DROP_ARG=%~2"
cd /d "%SCRIPT_DIR%"
title DevEco Code 聊天记录导出器
set "PYTHONIOENCODING=utf-8"

if not "%DROP_ARG%"=="" (
    set "FROMDROP=1"
    echo 正在导出工作区：%DROP_ARG%
    echo.
    powershell -NoProfile -ExecutionPolicy Bypass -File "%SCRIPT_DIR%Export-DevEcoChat.ps1" -Workspace "%DROP_ARG%"
    goto done
)

:menu
cls
echo ==========================================
echo   DevEco Code 聊天记录导出器
echo ==========================================
echo.
echo   1. 列出工作区和会话
echo   2. 导出指定工作区
echo   3. 导出全部工作区
echo   0. 退出
echo.
echo   提示：可以把工作区文件夹直接拖到这个 .cmd 文件上导出。
echo.
set "choice="
set /p "choice=请选择 [0-3]："
if not defined choice goto quit
if "%choice%"=="" goto quit
set "choice=%choice: =%"
if not defined choice goto quit
if "%choice%"=="1" goto list
if "%choice%"=="2" goto export
if "%choice%"=="3" goto all
if "%choice%"=="0" goto quit
echo.
echo 输入无效，请重新选择。
ping -n 3 127.0.0.1 >nul 2>&1
goto menu

:list
echo.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Export-DevEcoChat.ps1" -List
goto done

:export
echo.
set "ws="
set /p "ws=工作区路径（例如 D:\MyApplication11）："
if not defined ws goto menu
if "%ws%"=="" goto menu
echo.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Export-DevEcoChat.ps1" -Workspace "%ws%"
goto done

:all
echo.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Export-DevEcoChat.ps1" -All
goto done

:done
echo.
if defined FROMDROP goto done_drop
echo 完成。按任意键返回菜单。
pause >nul
goto menu

:done_drop
echo 完成。按任意键关闭窗口。
pause >nul

:quit
endlocal
exit /b 0
