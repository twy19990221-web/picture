#!/bin/bash

# 腾讯云服务器部署脚本
# 使用方法: ./deploy.sh [action]
# Actions: build, start, stop, restart, logs, status, clean

set -e

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# 项目配置
PROJECT_NAME="paper-app"
COMPOSE_FILE="docker-compose.prod.yml"
ENV_FILE=".env.production"

# 日志函数
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# 检查必要文件
check_requirements() {
    log_info "检查部署要求..."
    
    # 检查Docker
    if ! command -v docker &> /dev/null; then
        log_error "Docker 未安装，请先安装 Docker"
        exit 1
    fi
    
    # 检查Docker Compose
    if ! command -v docker-compose &> /dev/null; then
        log_error "Docker Compose 未安装，请先安装 Docker Compose"
        exit 1
    fi
    
    # 检查必要文件
    if [[ ! -f "$COMPOSE_FILE" ]]; then
        log_error "找不到 $COMPOSE_FILE 文件"
        exit 1
    fi
    
    if [[ ! -f "$ENV_FILE" ]]; then
        log_error "找不到 $ENV_FILE 文件"
        exit 1
    fi
    
    log_success "所有要求检查通过"
}

# 构建镜像
build() {
    log_info "开始构建镜像..."
    docker-compose -f $COMPOSE_FILE build --no-cache
    log_success "镜像构建完成"
}

# 启动服务
start() {
    log_info "启动服务..."
    
    # 创建必要的目录
    mkdir -p logs/nginx
    
    # 启动服务
    docker-compose -f $COMPOSE_FILE up -d
    
    # 等待服务启动
    log_info "等待服务启动..."
    sleep 10
    
    # 检查服务状态
    if docker-compose -f $COMPOSE_FILE ps | grep -q "Up"; then
        log_success "服务启动成功"
        show_status
    else
        log_error "服务启动失败"
        docker-compose -f $COMPOSE_FILE logs
        exit 1
    fi
}

# 停止服务
stop() {
    log_info "停止服务..."
    docker-compose -f $COMPOSE_FILE down
    log_success "服务已停止"
}

# 重启服务
restart() {
    log_info "重启服务..."
    stop
    sleep 5
    start
}

# 查看日志
logs() {
    local service=${2:-}
    if [[ -n "$service" ]]; then
        log_info "查看 $service 服务日志..."
        docker-compose -f $COMPOSE_FILE logs -f $service
    else
        log_info "查看所有服务日志..."
        docker-compose -f $COMPOSE_FILE logs -f
    fi
}

# 查看状态
show_status() {
    log_info "服务状态:"
    docker-compose -f $COMPOSE_FILE ps
    
    # 检查健康状态
    log_info "健康检查:"
    local app_status=$(docker inspect --format='{{.State.Health.Status}}' ${PROJECT_NAME} 2>/dev/null || echo "unknown")
    echo "应用健康状态: $app_status"
    
    # 显示访问信息
    log_info "访问信息:"
    local server_ip=$(curl -s ifconfig.me 2>/dev/null || echo "获取失败")
    echo "服务器IP: $server_ip"
    echo "HTTP访问: http://$server_ip"
    echo "健康检查: http://$server_ip/health"
}

# 清理资源
clean() {
    log_warning "这将删除所有相关的容器、镜像和数据卷"
    read -p "确定要继续吗? (y/N): " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        log_info "清理资源..."
        docker-compose -f $COMPOSE_FILE down -v --rmi all
        docker system prune -f
        log_success "清理完成"
    else
        log_info "清理操作已取消"
    fi
}

# 部署（构建 + 启动）
deploy() {
    log_info "开始完整部署..."
    check_requirements
    build
    start
    log_success "部署完成!"
}

# 更新应用
update() {
    log_info "更新应用..."
    
    # 拉取最新代码（如果使用Git）
    if [[ -d ".git" ]]; then
        log_info "拉取最新代码..."
        git pull
    fi
    
    # 重新构建和启动
    build
    restart
    log_success "更新完成"
}

# 显示帮助信息
show_help() {
    echo "腾讯云服务器部署脚本"
    echo ""
    echo "使用方法: $0 [action]"
    echo ""
    echo "可用操作:"
    echo "  deploy    - 完整部署（构建 + 启动）"
    echo "  build     - 构建镜像"
    echo "  start     - 启动服务"
    echo "  stop      - 停止服务"
    echo "  restart   - 重启服务"
    echo "  update    - 更新应用"
    echo "  logs      - 查看日志"
    echo "  status    - 查看状态"
    echo "  clean     - 清理资源"
    echo "  help      - 显示帮助"
    echo ""
    echo "示例:"
    echo "  $0 deploy        # 完整部署"
    echo "  $0 logs app      # 查看应用日志"
    echo "  $0 logs nginx    # 查看Nginx日志"
}

# 主函数
main() {
    local action=${1:-help}
    
    case $action in
        deploy)
            deploy
            ;;
        build)
            check_requirements
            build
            ;;
        start)
            check_requirements
            start
            ;;
        stop)
            stop
            ;;
        restart)
            restart
            ;;
        update)
            update
            ;;
        logs)
            logs $@
            ;;
        status)
            show_status
            ;;
        clean)
            clean
            ;;
        help|--help|-h)
            show_help
            ;;
        *)
            log_error "未知操作: $action"
            show_help
            exit 1
            ;;
    esac
}

# 执行主函数
main $@