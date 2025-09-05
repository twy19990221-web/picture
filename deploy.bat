@echo off
REM Windows Server 2022 部署脚本
REM 使用方法: deploy.bat [action]
REM 支持: deploy, build, start, stop, restart, logs, status, clean, setup, help

setlocal enabledelayedexpansion

set PROJECT_NAME=paper-app
set COMPOSE_FILE=docker-compose.prod.yml
set ENV_FILE=.env.production
set LOG_DIR=logs

REM 颜色代码（在某些终端中工作）
set RED=[31m
set GREEN=[32m
set YELLOW=[33m
set BLUE=[34m
set NC=[0m

if "%1"=="" (
    call :show_help
    exit /b 1
)

if "%1"=="setup" call :setup_environment
if "%1"=="deploy" call :deploy
if "%1"=="build" call :build
if "%1"=="start" call :start
if "%1"=="stop" call :stop
if "%1"=="restart" call :restart
if "%1"=="logs" call :logs %2
if "%1"=="status" call :status
if "%1"=="clean" call :clean
if "%1"=="help" call :show_help

exit /b 0

:setup_environment
echo %BLUE%[INFO]%NC% 设置 Windows Server 2022 环境...

REM 检查是否以管理员身份运行
net session >nul 2>&1
if %errorlevel% neq 0 (
    echo %RED%[ERROR]%NC% 请以管理员身份运行此脚本
    pause
    exit /b 1
)

echo %BLUE%[INFO]%NC% 检查和安装必要组件...

REM 检查Docker
docker --version >nul 2>&1
if %errorlevel% neq 0 (
    echo %YELLOW%[WARNING]%NC% Docker 未安装，请手动安装
    echo 下载地址: https://desktop.docker.com/win/main/amd64/Docker%%20Desktop%%20Installer.exe
    pause
    exit /b 1
)

REM 检查Docker Compose
docker-compose --version >nul 2>&1
if %errorlevel% neq 0 (
    echo %RED%[ERROR]%NC% Docker Compose 未安装
    exit /b 1
)

REM 配置防火墙
echo %BLUE%[INFO]%NC% 配置防火墙规则...
powershell -Command "New-NetFirewallRule -DisplayName 'Allow HTTP' -Direction Inbound -Protocol TCP -LocalPort 80 -Action Allow -ErrorAction SilentlyContinue"
powershell -Command "New-NetFirewallRule -DisplayName 'Allow HTTPS' -Direction Inbound -Protocol TCP -LocalPort 443 -Action Allow -ErrorAction SilentlyContinue"
powershell -Command "New-NetFirewallRule -DisplayName 'Allow App Port' -Direction Inbound -Protocol TCP -LocalPort 3000 -Action Allow -ErrorAction SilentlyContinue"

REM 创建日志目录
if not exist "%LOG_DIR%\nginx" mkdir "%LOG_DIR%\nginx"

echo %GREEN%[SUCCESS]%NC% 环境设置完成
exit /b 0

:check_requirements
echo [INFO] 检查部署要求...
docker --version >nul 2>&1
if errorlevel 1 (
    echo [ERROR] Docker 未安装
    exit /b 1
)
docker-compose --version >nul 2>&1
if errorlevel 1 (
    echo [ERROR] Docker Compose 未安装
    exit /b 1
)
if not exist "%COMPOSE_FILE%" (
    echo [ERROR] 找不到 %COMPOSE_FILE% 文件
    exit /b 1
)
if not exist "%ENV_FILE%" (
    echo [ERROR] 找不到 %ENV_FILE% 文件
    exit /b 1
)
echo [SUCCESS] 所有要求检查通过
exit /b 0

:build
echo [INFO] 开始构建镜像...
docker-compose -f %COMPOSE_FILE% build --no-cache
if errorlevel 1 (
    echo [ERROR] 镜像构建失败
    exit /b 1
)
echo [SUCCESS] 镜像构建完成
exit /b 0

:start
echo %BLUE%[INFO]%NC% 启动服务...
REM 检查Docker服务状态
sc query docker >nul 2>&1
if %errorlevel% neq 0 (
    echo %YELLOW%[WARNING]%NC% Docker 服务未运行，正在启动...
    net start docker
    timeout /t 10 /nobreak >nul
)

if not exist "%LOG_DIR%\nginx" mkdir "%LOG_DIR%\nginx"
docker-compose -f %COMPOSE_FILE% up -d
if %errorlevel% neq 0 (
    echo %RED%[ERROR]%NC% 服务启动失败
    exit /b 1
)
echo %BLUE%[INFO]%NC% 等待服务启动...
timeout /t 15 /nobreak >nul
echo %GREEN%[SUCCESS]%NC% 服务启动成功
call :status
exit /b 0

:stop
echo [INFO] 停止服务...
docker-compose -f %COMPOSE_FILE% down
echo [SUCCESS] 服务已停止
exit /b 0

:restart
echo [INFO] 重启服务...
call :stop
timeout /t 5 /nobreak >nul
call :start
exit /b 0

:logs
if "%2"=="" (
    echo [INFO] 查看所有服务日志...
    docker-compose -f %COMPOSE_FILE% logs -f
) else (
    echo [INFO] 查看 %2 服务日志...
    docker-compose -f %COMPOSE_FILE% logs -f %2
)
exit /b 0

:status
echo %BLUE%[INFO]%NC% 服务状态:
docker-compose -f %COMPOSE_FILE% ps
echo.
echo %BLUE%[INFO]%NC% 健康检查:

REM 检查应用健康状态
for /f "tokens=*" %%i in ('docker inspect --format="{{.State.Health.Status}}" %PROJECT_NAME% 2^>nul') do set health_status=%%i
if "%health_status%"=="" set health_status=unknown
echo 应用健康状态: %health_status%

echo.
echo %BLUE%[INFO]%NC% 访问信息:

REM 获取服务器IP
for /f "tokens=*" %%i in ('powershell -Command "(Invoke-WebRequest -Uri 'https://ifconfig.me' -UseBasicParsing).Content" 2^>nul') do set server_ip=%%i
if "%server_ip%"=="" (
    for /f "tokens=*" %%i in ('powershell -Command "(Get-NetIPAddress -AddressFamily IPv4 -InterfaceAlias Ethernet* | Where-Object {$_.IPAddress -notlike '169.254.*'} | Select-Object -First 1).IPAddress" 2^>nul') do set server_ip=%%i
)
if "%server_ip%"=="" set server_ip=localhost

echo 服务器IP: %server_ip%
echo HTTP访问: http://%server_ip%
echo 健康检查: http://%server_ip%/health
echo 测试页面: http://%server_ip%/?userId=test^&questionId=q001
exit /b 0

:clean
echo [WARNING] 这将删除所有相关的容器、镜像和数据卷
set /p confirm=确定要继续吗? (y/N): 
if /i "!confirm!"=="y" (
    echo [INFO] 清理资源...
    docker-compose -f %COMPOSE_FILE% down -v --rmi all
    docker system prune -f
    echo [SUCCESS] 清理完成
) else (
    echo [INFO] 清理操作已取消
)
exit /b 0

:deploy
echo [INFO] 开始完整部署...
call :check_requirements
if errorlevel 1 exit /b 1
call :build
if errorlevel 1 exit /b 1
call :start
if errorlevel 1 exit /b 1
echo [SUCCESS] 部署完成!
exit /b 0

:show_help
echo 腾讯云 Windows Server 2022 部署脚本
echo.
echo 使用方法: %0 [action]
echo.
echo 可用操作:
echo   setup     - 设置 Windows Server 2022 环境
echo   deploy    - 完整部署（构建 + 启动）
echo   build     - 构建镜像
echo   start     - 启动服务
echo   stop      - 停止服务
echo   restart   - 重启服务
echo   logs      - 查看日志
echo   status    - 查看状态
echo   clean     - 清理资源
echo   help      - 显示帮助
echo.
echo 示例:
echo   %0 setup         # 设置环境（首次部署时运行）
echo   %0 deploy        # 完整部署
echo   %0 logs app      # 查看应用日志
echo   %0 logs nginx    # 查看 Nginx 日志
echo   %0 status        # 查看服务状态
echo.
echo 注意: 首次部署请先运行: %0 setup
exit /b 0