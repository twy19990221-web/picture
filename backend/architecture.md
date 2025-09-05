# 网页扫码上传图片系统架构设计

## 1. 整体架构概览

```mermaid
graph TD
    A[桌面网页] -->|1. 请求生成二维码| B(后端服务)
    B -->|2. 返回 session_id| A
    A -->|3. 显示含 session_id 的二维码| C[手机]
    C -->|4. 扫描访问 /upload?session_id=xxx| B
    B -->|5. 通过 WebSocket 通知桌面端| A
    C -->|6. 上传图片| B
    B -->|7. 验证 session_id| D[Redis]
    B -->|8. 上传图片到 COS| E[腾讯云 COS]
    B -->|9. 通知上传结果| A
```

## 2. 文件与文件夹结构

```bash
project-root/
├── backend/                # 后端服务
│   ├── config/             # 配置文件
│   │   ├── index.js        # 主配置
│   │   ├── cos.config.js   # 腾讯云COS配置
│   │   └── redis.config.js # Redis配置
│   ├── controllers/        # 业务逻辑层
│   │   ├── qr.controller.js # 二维码生成逻辑
│   │   ├── upload.controller.js # 上传处理逻辑
│   │   └── socket.controller.js # WebSocket事件处理
│   ├── middlewares/        # 中间件
│   │   ├── auth.middleware.js # 会话验证
│   │   ├── error.middleware.js # 错误处理
│   │   └── session.middleware.js # 会话管理
│   ├── routes/             # 路由定义
│   │   ├── api.routes.js   # API路由
│   │   └── socket.events.js # WebSocket事件路由
│   ├── services/           # 服务层
│   │   ├── cos.service.js  # COS上传服务
│   │   ├── redis.service.js # Redis操作服务
│   │   └── session.service.js # 会话管理服务
│   ├── utils/              # 工具类
│   │   ├── id-generator.js # ID生成工具
│   │   └── logger.js       # 日志工具
│   ├── .env                # 环境变量
│   ├── server.js           # 服务入口
│   └── package.json        # 依赖管理
├── frontend/               # 前端资源
│   ├── desktop/            # 桌面网页
│   │   ├── index.html      # 主页面
│   │   ├── main.js         # 桌面端业务逻辑
│   │   └── style.css       # 样式
│   ├── mobile/             # 手机上传页面
│   │   ├── upload.html     # 上传页面
│   │   ├── uploader.js     # 上传业务逻辑
│   │   └── style.css       # 适配手机样式
│   ├── lib/                # 第三方库
│   │   ├── socket.io.min.js
│   │   └── qrcode.min.js
│   └── assets/             # 静态资源
│       └── logo.png        # 项目logo
├── docker-compose.yml      # 容器编排配置
├── nginx/                  # Nginx配置
│   └── default.conf        # 反向代理配置
└── README.md               # 项目说明
```

## 3. 核心组件详细说明

### 3.1 后端服务 (backend/)

#### 3.1.1 配置层 (config/)
| 文件 | 作用 | 关键配置项 |
|------|------|------------|
| `cos.config.js` | 腾讯云COS配置 | `SecretId`, `SecretKey`, `Bucket`, `Region` |
| `redis.config.js` | Redis连接配置 | `host`, `port`, `password`, `ttl` (会话有效期) |
| `index.js` | 主配置入口 | 集成所有配置，处理环境变量 |

#### 3.1.2 服务层 (services/)
| 文件 | 作用 | 关键接口 |
|------|------|------------|
| `cos.service.js` | 腾讯云COS操作 | `uploadFile(fileBuffer, fileName)` |
| `redis.service.js` | Redis会话存储 | `createSession()`, `getSession(id)`, `updateSession(id, data)` |
| `session.service.js` | 会话业务逻辑 | `validateSession(id)`, `expireSession(id)` |

#### 3.1.3 控制器层 (controllers/)
| 文件 | 作用 | 关键逻辑 |
|------|------|------------|
| `qr.controller.js` | 二维码会话管理 | 生成唯一session_id，创建二维码URL |
| `upload.controller.js` | 文件上传处理 | 验证session_id，处理文件上传，调用COS服务 |
| `socket.controller.js` | WebSocket事件处理 | 管理会话房间，触发扫描/上传事件通知 |

#### 3.1.4 路由层 (routes/)
| 文件 | 作用 | 关键路由 |
|------|------|------------|
| `api.routes.js` | REST API路由 | `POST /api/generate-qr`, `POST /api/upload` |
| `socket.events.js` | WebSocket事件路由 | `on('scan')`, `on('upload-success')` |

#### 3.1.5 其他组件
- **中间件 (middlewares/)**: 处理会话验证、错误处理、请求日志
- **工具类 (utils/)**: 提供ID生成、文件类型验证等工具函数
- **环境变量 (.env)**: 存储敏感信息（COS密钥、Redis密码等）

### 3.2 前端资源 (frontend/)

#### 3.2.1 桌面网页 (desktop/)
| 文件 | 作用 | 关键功能 |
|------|------|------------|
| `index.html` | 二维码展示页面 | 显示二维码，接收WebSocket通知 |
| `main.js` | 业务逻辑 | 生成二维码、建立WebSocket连接、处理事件 |
| `style.css` | 样式 | 响应式布局，状态提示样式 |

#### 3.2.2 手机上传页面 (mobile/)
| 文件 | 作用 | 关键功能 |
|------|------|------------|
| `upload.html` | 上传页面 | 解析session_id，提供图片选择界面 |
| `uploader.js` | 业务逻辑 | 文件选择、压缩、上传、进度显示 |
| `style.css` | 样式 | 适配手机屏幕，简化UI |

#### 3.2.3 公共资源
- **lib/**: 第三方库（Socket.IO客户端、QRCode生成器）
- **assets/**: 静态资源（logo、图标等）

## 4. 状态存储设计

### 4.1 会话状态生命周期

```mermaid
stateDiagram-v2
    [*] --> PENDING: 生成session_id
    PENDING --> SCANNED: 手机访问/upload
    SCANNED --> UPLOADED: 成功上传图片
    SCANNED --> EXPIRED: 超时未上传
    UPLOADED --> [*]: 任务完成
    EXPIRED --> [*]: 会话清理
```

### 4.2 存储位置与数据结构

#### Redis 存储 (会话状态)
- **存储位置**: Redis数据库（生产环境）
- **开发替代**: 内存Map（`backend/services/__mocks__/redis.service.js`）
- **数据结构**:
  ```javascript
  {
    "session:xyz123": {
      status: "scanned",       // 状态: pending/scanned/uploaded/expired
      createdAt: 1717020000000, // 创建时间戳
      scannedAt: 1717020030000, // 扫描时间戳
      socketId: "abc456",      // 关联的WebSocket连接ID
      cosUrl: "",              // 上传成功后的COS链接
      ip: "192.168.1.100"      // 创建者IP（防刷）
    }
  }
  ```
- **过期策略**: TTL = 5分钟（可配置）

#### 腾讯云COS (图片存储)
- **存储位置**: 腾讯云对象存储（COS）
- **存储路径**: `uploads/{session_id}/{timestamp}_{random}.jpg`
- **访问控制**: 
  - 上传时设置私有读写（`private`）
  - 通过后端生成临时访问URL（带签名）给前端展示

## 5. 服务间通信机制

### 5.1 通信流程图解

```mermaid
sequenceDiagram
    participant Desktop as 桌面网页
    participant Backend as 后端服务
    participant Redis as Redis
    participant COS as 腾讯云COS
    participant Mobile as 手机端

    Desktop->>Backend: POST /api/generate-qr
    Backend->>Redis: 创建session (status=pending)
    Backend-->>Desktop: {session_id, qr_url}
    
    Desktop->>Desktop: 显示二维码(qr_url)
    Mobile->>Backend: GET /upload?session_id=xyz123
    Backend->>Redis: 检查session状态
    Redis-->>Backend: status=pending
    Backend->>Backend: 更新status=scanned
    Backend->>Backend: 通过Socket.IO通知桌面端
    Backend-->>Mobile: 返回upload.html
    
    Mobile->>Backend: POST /api/upload (带文件)
    Backend->>Redis: 验证session状态
    Redis-->>Backend: status=scanned
    Backend->>COS: 上传文件
    COS-->>Backend: 返回COS URL
    Backend->>Redis: 更新status=uploaded, cosUrl=...
    Backend->>Backend: 通过Socket.IO通知上传成功
    Backend-->>Mobile: {cos_url}
```

### 5.2 详细通信协议

#### 5.2.1 REST API 接口

| 接口 | 方法 | 请求参数 | 响应 | 作用 |
|------|------|----------|------|------|
| `/api/generate-qr` | POST | - | `{session_id, qr_url}` | 生成新会话 |
| `/api/upload` | POST | `session_id`, `image` (file) | `{cos_url}` | 上传图片 |
| `/api/validate` | GET | `session_id` | `{status, cos_url?}` | 会话状态查询 |

#### 5.2.2 WebSocket 事件

| 事件名 | 触发条件 | 携带数据 | 接收方 |
|--------|----------|----------|--------|
| `scan` | 手机访问/upload | `{session_id}` | 生成该二维码的桌面端 |
| `upload-success` | 上传成功 | `{session_id, cos_url}` | 生成该二维码的桌面端 |
| `error` | 发生错误 | `{session_id, code, message}` | 相关桌面端 |
| `session-expired` | 会话过期 | `{session_id}` | 相关桌面端 |

#### 5.2.3 通信安全机制

1. **会话隔离**:
   - 桌面端连接WebSocket时自动加入`session:{id}`房间
   - 事件仅广播到对应房间：`io.to(`session:${session_id}`).emit('scan', data)`

2. **防刷机制**:
   - 每IP每分钟限1次会话生成
   - 会话有效期5分钟（Redis TTL）
   - 上传后会话立即失效

3. **数据验证**:
   - 所有上传文件检查MIME类型（仅允许`image/jpeg`, `image/png`）
   - 文件大小限制（前端+后端双重验证，≤5MB）

## 6. 部署架构

```mermaid
graph LR
    A[用户浏览器] -->|HTTP/HTTPS| B[Nginx]
    B -->|反向代理| C[后端服务]
    B -->|静态资源| D[前端资源]
    C --> E[Redis]
    C --> F[腾讯云COS]
    
    subgraph 云环境
        E[Redis]
        F[腾讯云COS]
    end
    
    subgraph 服务器
        B[Nginx]
        C[Node.js后端]
        D[前端静态文件]
    end
```

### 6.1 服务连接说明

| 服务 | 连接方式 | 配置要点 | 安全措施 |
|------|----------|----------|----------|
| 前端 ↔ Nginx | HTTP/HTTPS | 静态资源路径映射 | HTTPS强制重定向 |
| Nginx ↔ 后端 | WebSocket | 代理WebSocket连接 | 升级头设置 |
| 后端 ↔ Redis | TCP | 连接池配置 | VPC内网访问 |
| 后端 ↔ COS | HTTPS | 签名请求 | 临时密钥 |

### 6.2 关键配置示例

**Nginx配置 (nginx/default.conf)**
```nginx
server {
    listen 80;
    server_name your-domain.com;

    # 前端静态资源
    location / {
        root /app/frontend;
        try_files $uri $uri/ /index.html;
    }

    # WebSocket代理
    location /socket.io/ {
        proxy_pass http://backend:3000;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection "upgrade";
    }

    # 后端API
    location /api/ {
        proxy_pass http://backend:3000;
    }
}
```

**Redis连接 (backend/config/redis.config.js)**
```javascript
module.exports = {
  host: process.env.REDIS_HOST || 'redis',
  port: process.env.REDIS_PORT || 6379,
  password: process.env.REDIS_PASSWORD,
  // 会话有效期5分钟
  sessionTTL: 5 * 60, 
  // 连接池配置
  maxConnections: 10,
  retryStrategy: times => Math.min(times * 50, 2000)
};
```

## 7. 开发与部署流程

### 7.1 本地开发流程
```mermaid
graph LR
    A[启动Redis] --> B[配置.env]
    B --> C[启动后端]
    C --> D[启动前端]
    D --> E[手机访问本地IP]
```

### 7.2 生产部署流程
1. 构建Docker镜像
   - 前端：`docker build -t image-uploader-frontend . -f Dockerfile.frontend`
   - 后端：`docker build -t image-uploader-backend . -f Dockerfile.backend`
2. 配置环境变量
   - 设置COS密钥、Redis密码等敏感信息
3. 启动服务
   ```bash
   docker-compose up -d
   ```
4. 验证部署
   - 访问 `https://your-domain.com`
   - 扫描二维码测试全流程

## 8. 安全与监控

### 8.1 安全措施
- **会话安全**：UUIDv4生成session_id，避免可预测
- **传输安全**：全程HTTPS，WebSocket使用wss
- **文件安全**：COS私有桶+临时URL访问
- **防刷机制**：IP限流 + 会话时效控制

### 8.2 监控方案
| 监控项 | 工具 | 告警阈值 |
|--------|------|----------|
| 会话生成速率 | Prometheus | >10次/分钟/IP |
| 上传失败率 | ELK日志 | >5% |
| COS存储用量 | 腾讯云监控 | >80%容量 |
| WebSocket连接数 | 自定义监控 | >1000连接 |

## 9. 扩展性设计

1. **多平台支持**：
   - 通过URL参数区分来源（`/upload?platform=wechat`）
   - 后续可扩展微信小程序专用入口

2. **功能扩展点**：
   - `backend/controllers/qr.controller.js`：增加用户身份绑定
   - `backend/services/cos.service.js`：支持视频上传
   - `frontend/mobile/uploader.js`：集成图片编辑功能

3. **架构演进路径**：
   ```mermaid
   graph LR
       A[单体应用] --> B[微服务拆分]
       B --> C[Serverless化]
       C --> D[边缘计算优化]
   ```

此架构设计满足核心需求，同时具备生产级的安全性和扩展性，可作为开发实施的基准方案。