# 腾讯云服务器部署指南

本指南将帮助您将项目完整部署到腾讯云服务器上。

## 📋 前置要求

### 腾讯云服务器配置建议
- **系统**: Ubuntu 20.04 LTS 或 CentOS 8+
- **配置**: 2核4GB内存（最低1核2GB）
- **磁盘**: 20GB以上
- **网络**: 公网IP，开放80和443端口

### 必要软件
- Docker 20.10+
- Docker Compose 1.29+
- Git
- curl

## 🚀 快速部署

### 1. 服务器环境准备

#### Ubuntu/Debian系统
```bash
# 更新系统
sudo apt update && sudo apt upgrade -y

# 安装必要工具
sudo apt install -y curl git vim

# 安装Docker
curl -fsSL https://get.docker.com -o get-docker.sh
sudo sh get-docker.sh
sudo usermod -aG docker $USER

# 安装Docker Compose
sudo curl -L "https://github.com/docker/compose/releases/latest/download/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose
sudo chmod +x /usr/local/bin/docker-compose

# 重新登录以使用户组生效
exit
```

#### CentOS/RHEL系统
```bash
# 更新系统
sudo yum update -y

# 安装必要工具
sudo yum install -y curl git vim

# 安装Docker
sudo yum install -y yum-utils
sudo yum-config-manager --add-repo https://download.docker.com/linux/centos/docker-ce.repo
sudo yum install -y docker-ce docker-ce-cli containerd.io
sudo systemctl start docker
sudo systemctl enable docker
sudo usermod -aG docker $USER

# 安装Docker Compose
sudo curl -L "https://github.com/docker/compose/releases/latest/download/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose
sudo chmod +x /usr/local/bin/docker-compose

# 重新登录以使用户组生效
exit
```

### 2. 项目部署

#### 上传项目文件
方式一：使用Git（推荐）
```bash
# 克隆项目（如果有Git仓库）
git clone <your-repository-url>
cd paper

# 或者手动上传项目文件到服务器
```

方式二：手动上传
- 使用SCP、SFTP或其他工具将项目文件上传到服务器
- 确保所有文件（包括新创建的配置文件）都已上传

#### 配置环境变量
```bash
# 编辑生产环境配置
nano .env.production

# 修改以下关键配置：
# PUBLIC_URL=http://YOUR_SERVER_IP  # 替换为您的实际服务器IP或域名
# 其他配置保持不变
```

#### 执行部署
```bash
# 给部署脚本执行权限
chmod +x deploy.sh

# 执行一键部署
./deploy.sh deploy
```

### 3. 验证部署

#### 检查服务状态
```bash
# 查看服务状态
./deploy.sh status

# 查看服务日志
./deploy.sh logs
```

#### 访问测试
```bash
# 获取服务器IP
curl ifconfig.me

# 测试健康检查
curl http://YOUR_SERVER_IP/health

# 测试主页
curl http://YOUR_SERVER_IP/
```

#### 功能测试
1. **桌面端访问**: `http://YOUR_SERVER_IP/?userId=test&questionId=q001`
2. **二维码生成测试**:
   ```bash
   curl -X POST http://YOUR_SERVER_IP/api/generate-qr \
     -H "Content-Type: application/json" \
     -d '{"userId":"test","questionId":"q001"}'
   ```
3. **移动端上传**: 扫描生成的二维码或直接访问移动端URL

## 🔧 高级配置

### SSL证书配置（HTTPS）

#### 1. 获取免费SSL证书（Let's Encrypt）
```bash
# 安装Certbot
sudo apt install -y certbot

# 生成证书（替换为您的域名）
sudo certbot certonly --standalone -d your-domain.com

# 证书位置
# /etc/letsencrypt/live/your-domain.com/fullchain.pem
# /etc/letsencrypt/live/your-domain.com/privkey.pem
```

#### 2. 配置HTTPS Nginx
创建SSL配置文件：
```bash
# 创建HTTPS配置
cat > nginx/conf.d/ssl.conf << 'EOF'
server {
    listen 443 ssl http2;
    server_name your-domain.com;

    ssl_certificate /etc/nginx/ssl/fullchain.pem;
    ssl_certificate_key /etc/nginx/ssl/privkey.pem;
    
    ssl_protocols TLSv1.2 TLSv1.3;
    ssl_ciphers ECDHE-RSA-AES128-GCM-SHA256:ECDHE-RSA-AES256-GCM-SHA384;
    ssl_prefer_server_ciphers off;

    # 其他配置与default.conf相同...
    location / {
        proxy_pass http://app:3000;
        # ... 其他proxy配置
    }
}

# HTTP重定向到HTTPS
server {
    listen 80;
    server_name your-domain.com;
    return 301 https://$server_name$request_uri;
}
EOF
```

#### 3. 更新Docker Compose SSL挂载
编辑 `docker-compose.prod.yml`：
```yaml
nginx:
  volumes:
    - /etc/letsencrypt/live/your-domain.com:/etc/nginx/ssl:ro
```

### 域名配置

#### 1. 更新环境变量
```bash
# 编辑 .env.production
PUBLIC_URL=https://your-domain.com  # 使用您的域名
```

#### 2. 更新Nginx配置
```bash
# 编辑 nginx/conf.d/default.conf
server_name your-domain.com;  # 替换为您的域名
```

### 性能优化

#### 1. 资源限制
编辑 `docker-compose.prod.yml` 添加资源限制：
```yaml
app:
  deploy:
    resources:
      limits:
        cpus: '1.0'
        memory: 512M
      reservations:
        cpus: '0.5'
        memory: 256M
```

#### 2. 日志轮转
```bash
# 创建日志轮转配置
sudo tee /etc/logrotate.d/docker-logs << 'EOF'
/var/lib/docker/containers/*/*.log {
    daily
    rotate 7
    compress
    delaycompress
    missingok
    notifempty
    copytruncate
}
EOF
```

## 🔄 运维管理

### 常用命令

```bash
# 查看状态
./deploy.sh status

# 重启服务
./deploy.sh restart

# 查看实时日志
./deploy.sh logs

# 只查看应用日志
./deploy.sh logs app

# 只查看Nginx日志
./deploy.sh logs nginx

# 更新应用
./deploy.sh update

# 停止服务
./deploy.sh stop

# 清理资源（谨慎使用）
./deploy.sh clean
```

### 监控和告警

#### 1. 基础监控脚本
```bash
# 创建监控脚本
cat > monitor.sh << 'EOF'
#!/bin/bash
while true; do
    if ! curl -f http://localhost/health > /dev/null 2>&1; then
        echo "$(date): Service is down!" >> monitor.log
        # 这里可以添加告警逻辑，如发送邮件或短信
    fi
    sleep 60
done
EOF

chmod +x monitor.sh
nohup ./monitor.sh &
```

#### 2. 日志监控
```bash
# 监控错误日志
tail -f logs/nginx/error.log
docker-compose -f docker-compose.prod.yml logs -f app | grep ERROR
```

### 备份策略

#### 1. 数据备份
```bash
# 备份脚本
cat > backup.sh << 'EOF'
#!/bin/bash
BACKUP_DIR="/home/backup/$(date +%Y%m%d)"
mkdir -p $BACKUP_DIR

# 备份应用数据
docker-compose -f docker-compose.prod.yml exec app tar czf - /app/data > $BACKUP_DIR/app-data.tar.gz

# 备份Redis数据（如果使用）
docker-compose -f docker-compose.prod.yml exec redis redis-cli BGSAVE
docker cp paper-redis:/data/dump.rdb $BACKUP_DIR/

# 备份配置文件
cp .env.production $BACKUP_DIR/
cp -r nginx/ $BACKUP_DIR/

echo "Backup completed: $BACKUP_DIR"
EOF

chmod +x backup.sh
```

#### 2. 定时备份
```bash
# 添加到crontab
(crontab -l 2>/dev/null; echo "0 2 * * * /path/to/backup.sh") | crontab -
```

## 🛠️ 故障排除

### 常见问题

#### 1. 容器启动失败
```bash
# 查看详细错误
docker-compose -f docker-compose.prod.yml logs

# 检查端口占用
sudo netstat -tlnp | grep :80
sudo netstat -tlnp | grep :3000

# 释放端口
sudo kill -9 <PID>
```

#### 2. 文件上传失败
```bash
# 检查文件权限
ls -la logs/
sudo chown -R $USER:$USER logs/

# 检查磁盘空间
df -h
```

#### 3. 内存不足
```bash
# 检查内存使用
free -h
docker stats

# 清理不必要的镜像
docker system prune -f
```

#### 4. 网络问题
```bash
# 检查防火墙
sudo ufw status
sudo iptables -L

# 开放端口
sudo ufw allow 80
sudo ufw allow 443
```

### 性能调优

#### 1. 应用层面
- 调整 `package.json` 中的内存限制
- 优化图片处理参数
- 启用缓存机制

#### 2. 系统层面
```bash
# 调整系统参数
echo 'net.core.somaxconn = 1024' | sudo tee -a /etc/sysctl.conf
echo 'net.ipv4.tcp_max_syn_backlog = 1024' | sudo tee -a /etc/sysctl.conf
sudo sysctl -p
```

## 📞 支持和维护

### 联系方式
- 遇到问题时，请先查看日志：`./deploy.sh logs`
- 检查健康状态：`./deploy.sh status`
- 查看资源使用：`docker stats`

### 更新流程
1. 备份当前数据：`./backup.sh`
2. 拉取最新代码：`git pull`
3. 更新服务：`./deploy.sh update`
4. 验证功能：访问健康检查和主要功能

### 安全建议
1. **定期更新**: 定期更新系统和Docker镜像
2. **访问控制**: 配置防火墙和安全组
3. **密钥管理**: 定期轮换COS访问密钥
4. **监控日志**: 关注异常访问和错误日志
5. **备份验证**: 定期测试备份恢复流程

---

🎉 **恭喜！您的应用已成功部署到腾讯云服务器！**

访问地址：`http://YOUR_SERVER_IP`
健康检查：`http://YOUR_SERVER_IP/health`