# Windows Server 2022 PowerShell 部署脚本
# 使用方法: .\deploy.ps1 [action]
# 支持: setup, deploy, build, start, stop, restart, logs, status, clean, help

param(
    [Parameter(Position=0)]
    [string]$Action = "help",
    
    [Parameter(Position=1)]
    [string]$Service = ""
)

# 项目配置
$ProjectName = "paper-app"
$ComposeFile = "docker-compose.prod.yml"
$EnvFile = ".env.production"
$LogDir = "logs"

# 颜色函数
function Write-ColorOutput([string]$Message, [string]$Color = "White") {
    switch ($Color) {
        "Red" { Write-Host $Message -ForegroundColor Red }
        "Green" { Write-Host $Message -ForegroundColor Green }
        "Yellow" { Write-Host $Message -ForegroundColor Yellow }
        "Blue" { Write-Host $Message -ForegroundColor Blue }
        default { Write-Host $Message }
    }
}

function Write-Info([string]$Message) {
    Write-ColorOutput "[INFO] $Message" "Blue"
}

function Write-Success([string]$Message) {
    Write-ColorOutput "[SUCCESS] $Message" "Green"
}

function Write-Warning([string]$Message) {
    Write-ColorOutput "[WARNING] $Message" "Yellow"
}

function Write-Error([string]$Message) {
    Write-ColorOutput "[ERROR] $Message" "Red"
}

# 检查管理员权限
function Test-Administrator {
    $currentUser = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($currentUser)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

# 设置环境
function Setup-Environment {
    Write-Info "设置 Windows Server 2022 环境..."
    
    # 检查管理员权限
    if (-not (Test-Administrator)) {
        Write-Error "请以管理员身份运行此脚本"
        Read-Host "按任意键退出"
        exit 1
    }
    
    Write-Info "检查和配置必要组件..."
    
    # 检查Docker
    try {
        $dockerVersion = docker --version
        Write-Success "Docker 已安装: $dockerVersion"
    }
    catch {
        Write-Warning "Docker 未安装，请手动安装 Docker Desktop for Windows Server"
        Write-Host "下载地址: https://desktop.docker.com/win/main/amd64/Docker%20Desktop%20Installer.exe"
        Read-Host "安装完成后按任意键继续"
        exit 1
    }
    
    # 检查Docker Compose
    try {
        $composeVersion = docker-compose --version
        Write-Success "Docker Compose 已安装: $composeVersion"
    }
    catch {
        Write-Error "Docker Compose 未安装"
        exit 1
    }
    
    # 启动Docker服务
    $dockerService = Get-Service -Name "docker" -ErrorAction SilentlyContinue
    if ($dockerService) {
        if ($dockerService.Status -ne "Running") {
            Write-Info "启动 Docker 服务..."
            Start-Service -Name "docker"
            Start-Sleep -Seconds 10
        }
    }
    
    # 配置防火墙规则
    Write-Info "配置防火墙规则..."
    try {
        New-NetFirewallRule -DisplayName "Allow HTTP" -Direction Inbound -Protocol TCP -LocalPort 80 -Action Allow -ErrorAction SilentlyContinue
        New-NetFirewallRule -DisplayName "Allow HTTPS" -Direction Inbound -Protocol TCP -LocalPort 443 -Action Allow -ErrorAction SilentlyContinue
        New-NetFirewallRule -DisplayName "Allow App Port" -Direction Inbound -Protocol TCP -LocalPort 3000 -Action Allow -ErrorAction SilentlyContinue
        Write-Success "防火墙规则配置完成"
    }
    catch {
        Write-Warning "防火墙规则配置失败，请手动配置"
    }
    
    # 创建日志目录
    if (-not (Test-Path "$LogDir\nginx")) {
        New-Item -ItemType Directory -Path "$LogDir\nginx" -Force | Out-Null
        Write-Info "创建日志目录: $LogDir\nginx"
    }
    
    # 检查必要文件
    if (-not (Test-Path $ComposeFile)) {
        Write-Error "找不到 $ComposeFile 文件"
        exit 1
    }
    
    if (-not (Test-Path $EnvFile)) {
        Write-Error "找不到 $EnvFile 文件"
        Write-Info "请确保已正确配置 $EnvFile 文件"
        exit 1
    }
    
    Write-Success "环境设置完成"
    Write-Info "现在可以运行: .\deploy.ps1 deploy"
}

# 检查要求
function Test-Requirements {
    Write-Info "检查部署要求..."
    
    # 检查Docker
    try {
        docker --version | Out-Null
    }
    catch {
        Write-Error "Docker 未安装或未运行"
        return $false
    }
    
    # 检查Docker Compose
    try {
        docker-compose --version | Out-Null
    }
    catch {
        Write-Error "Docker Compose 未安装"
        return $false
    }
    
    # 检查文件
    if (-not (Test-Path $ComposeFile)) {
        Write-Error "找不到 $ComposeFile 文件"
        return $false
    }
    
    if (-not (Test-Path $EnvFile)) {
        Write-Error "找不到 $EnvFile 文件"
        return $false
    }
    
    Write-Success "所有要求检查通过"
    return $true
}

# 构建镜像
function Build-Images {
    Write-Info "开始构建镜像..."
    
    try {
        docker-compose -f $ComposeFile build --no-cache
        Write-Success "镜像构建完成"
    }
    catch {
        Write-Error "镜像构建失败"
        throw
    }
}

# 启动服务
function Start-Services {
    Write-Info "启动服务..."
    
    # 检查Docker服务
    $dockerService = Get-Service -Name "docker" -ErrorAction SilentlyContinue
    if ($dockerService -and $dockerService.Status -ne "Running") {
        Write-Info "启动 Docker 服务..."
        Start-Service -Name "docker"
        Start-Sleep -Seconds 10
    }
    
    # 创建日志目录
    if (-not (Test-Path "$LogDir\nginx")) {
        New-Item -ItemType Directory -Path "$LogDir\nginx" -Force | Out-Null
    }
    
    try {
        docker-compose -f $ComposeFile up -d
        Write-Info "等待服务启动..."
        Start-Sleep -Seconds 15
        Write-Success "服务启动成功"
        Show-Status
    }
    catch {
        Write-Error "服务启动失败"
        docker-compose -f $ComposeFile logs
        throw
    }
}

# 停止服务
function Stop-Services {
    Write-Info "停止服务..."
    
    try {
        docker-compose -f $ComposeFile down
        Write-Success "服务已停止"
    }
    catch {
        Write-Error "停止服务失败"
        throw
    }
}

# 重启服务
function Restart-Services {
    Write-Info "重启服务..."
    Stop-Services
    Start-Sleep -Seconds 5
    Start-Services
}

# 查看日志
function Show-Logs {
    param([string]$ServiceName = "")
    
    if ($ServiceName) {
        Write-Info "查看 $ServiceName 服务日志..."
        docker-compose -f $ComposeFile logs -f $ServiceName
    }
    else {
        Write-Info "查看所有服务日志..."
        docker-compose -f $ComposeFile logs -f
    }
}

# 查看状态
function Show-Status {
    Write-Info "服务状态:"
    docker-compose -f $ComposeFile ps
    
    Write-Host ""
    Write-Info "健康检查:"
    
    # 检查应用健康状态
    try {
        $healthStatus = docker inspect --format="{{.State.Health.Status}}" $ProjectName 2>$null
        if (-not $healthStatus) { $healthStatus = "unknown" }
        Write-Host "应用健康状态: $healthStatus"
    }
    catch {
        Write-Host "应用健康状态: unknown"
    }
    
    Write-Host ""
    Write-Info "访问信息:"
    
    # 获取服务器IP
    try {
        $publicIP = (Invoke-WebRequest -Uri "https://ifconfig.me" -UseBasicParsing -TimeoutSec 5).Content.Trim()
    }
    catch {
        try {
            $publicIP = (Get-NetIPAddress -AddressFamily IPv4 -InterfaceAlias "Ethernet*" | Where-Object {$_.IPAddress -notlike "169.254.*"} | Select-Object -First 1).IPAddress
        }
        catch {
            $publicIP = "localhost"
        }
    }
    
    Write-Host "服务器IP: $publicIP"
    Write-Host "HTTP访问: http://$publicIP"
    Write-Host "健康检查: http://$publicIP/health"
    Write-Host "测试页面: http://$publicIP/?userId=test&questionId=q001"
    
    # 测试健康检查
    try {
        $response = Invoke-WebRequest -Uri "http://localhost/health" -UseBasicParsing -TimeoutSec 5
        if ($response.StatusCode -eq 200) {
            Write-Success "健康检查通过"
        }
    }
    catch {
        Write-Warning "健康检查失败，服务可能还在启动中"
    }
}

# 清理资源
function Clean-Resources {
    Write-Warning "这将删除所有相关的容器、镜像和数据卷"
    $confirm = Read-Host "确定要继续吗? (y/N)"
    
    if ($confirm -eq "y" -or $confirm -eq "Y") {
        Write-Info "清理资源..."
        try {
            docker-compose -f $ComposeFile down -v --rmi all
            docker system prune -f
            Write-Success "清理完成"
        }
        catch {
            Write-Error "清理失败"
            throw
        }
    }
    else {
        Write-Info "清理操作已取消"
    }
}

# 完整部署
function Deploy-Application {
    Write-Info "开始完整部署..."
    
    if (-not (Test-Requirements)) {
        Write-Error "环境检查失败，请先运行: .\deploy.ps1 setup"
        exit 1
    }
    
    try {
        Build-Images
        Start-Services
        Write-Success "部署完成!"
    }
    catch {
        Write-Error "部署失败"
        exit 1
    }
}

# 显示帮助
function Show-Help {
    Write-Host "腾讯云 Windows Server 2022 PowerShell 部署脚本" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "使用方法: .\deploy.ps1 [action] [service]" -ForegroundColor White
    Write-Host ""
    Write-Host "可用操作:" -ForegroundColor Yellow
    Write-Host "  setup     - 设置 Windows Server 2022 环境" -ForegroundColor White
    Write-Host "  deploy    - 完整部署（构建 + 启动）" -ForegroundColor White
    Write-Host "  build     - 构建镜像" -ForegroundColor White
    Write-Host "  start     - 启动服务" -ForegroundColor White
    Write-Host "  stop      - 停止服务" -ForegroundColor White
    Write-Host "  restart   - 重启服务" -ForegroundColor White
    Write-Host "  logs      - 查看日志" -ForegroundColor White
    Write-Host "  status    - 查看状态" -ForegroundColor White
    Write-Host "  clean     - 清理资源" -ForegroundColor White
    Write-Host "  help      - 显示帮助" -ForegroundColor White
    Write-Host ""
    Write-Host "示例:" -ForegroundColor Yellow
    Write-Host "  .\deploy.ps1 setup           # 设置环境（首次部署时运行）" -ForegroundColor Green
    Write-Host "  .\deploy.ps1 deploy          # 完整部署" -ForegroundColor Green
    Write-Host "  .\deploy.ps1 logs app        # 查看应用日志" -ForegroundColor Green
    Write-Host "  .\deploy.ps1 logs nginx      # 查看 Nginx 日志" -ForegroundColor Green
    Write-Host "  .\deploy.ps1 status          # 查看服务状态" -ForegroundColor Green
    Write-Host ""
    Write-Host "注意: 首次部署请先运行: .\deploy.ps1 setup" -ForegroundColor Red
}

# 主逻辑
try {
    switch ($Action.ToLower()) {
        "setup" { Setup-Environment }
        "deploy" { Deploy-Application }
        "build" { 
            if (Test-Requirements) { Build-Images }
            else { exit 1 }
        }
        "start" { 
            if (Test-Requirements) { Start-Services }
            else { exit 1 }
        }
        "stop" { Stop-Services }
        "restart" { Restart-Services }
        "logs" { Show-Logs -ServiceName $Service }
        "status" { Show-Status }
        "clean" { Clean-Resources }
        "help" { Show-Help }
        default { 
            Write-Error "未知操作: $Action"
            Show-Help 
            exit 1
        }
    }
}
catch {
    Write-Error "操作失败: $($_.Exception.Message)"
    exit 1
}