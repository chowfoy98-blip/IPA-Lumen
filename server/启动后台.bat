@echo off
chcp 65001 >nul
title 约会令牌 · 后台服务
cd /d "%~dp0"

echo ================================================
echo   约会令牌 后台服务
echo ================================================
echo.

if not exist node_modules (
  echo [1/2] 首次运行，正在安装依赖...
  call npm install
  if errorlevel 1 (
    echo.
    echo [错误] 依赖安装失败，请确认已安装 Node.js
    pause
    exit /b 1
  )
  echo.
)

echo [2/2] 启动服务...
echo.
echo   管理台地址: http://127.0.0.1:8787/admin/
echo   默认密码  : admin123
echo.
echo   关闭这个窗口 = 停止服务
echo ================================================
echo.

node server.js

echo.
echo 服务已停止。
pause
