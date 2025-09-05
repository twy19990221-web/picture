## 阶段0：环境准备（3个任务）

### 任务0.1：创建项目基础结构
**目标**：建立空项目框架  
**输入**：无  
**处理**：
```bash
mkdir image-uploader-mvp
cd image-uploader-mvp
mkdir -p backend/{config,controllers,services,utils} frontend/{desktop,mobile,lib}
touch backend/{server.js,package.json} frontend/{desktop/index.html,mobile/upload.html}
```
**输出**：基础目录结构  
**验证**：
```bash
tree -L 2
# 应显示创建的目录结构
```
**结束标志**：目录结构正确创建

---

### 任务0.2：初始化后端Node.js项目
**目标**：配置基础Node.js环境  
**输入**：空`backend/`目录  
**处理**：
```json
// backend/package.json
{
  "name": "image-uploader-backend",
  "version": "1.0.0",
  "type": "module",
  "scripts": {
    "start": "node server.js"
  },
  "dependencies": {
    "express": "^4.18.2",
    "socket.io": "^4.7.2",
    "uuid": "^9.0.1"
  }
}
```
**输出**：可运行的Node.js项目  
**验证**：
```bash
cd backend
npm install
echo "console.log('Backend initialized')" > server.js
npm start
# 应输出 "Backend initialized"
```
**结束标志**：`npm start`成功执行

---

### 任务0.3：创建基础Express服务器
**目标**：启动HTTP服务器  
**输入**：初始化的Node.js项目  
**处理**：
```javascript
// backend/server.js
import express from 'express';
import { createServer } from 'http';

const app = express();
const server = createServer(app);
const PORT = 3000;

app.get('/', (req, res) => {
  res.send('Backend is running');
});

server.listen(PORT, () => {
  console.log(`Server running on http://localhost:${PORT}`);
});

export default server;
```
**输出**：可访问的HTTP服务器  
**验证**：
```bash
npm start
# 在新终端执行:
curl http://localhost:3000
# 应返回 "Backend is running"
```
**结束标志**：`curl`返回成功消息

---

## 阶段1：会话管理（4个任务）

### 任务1.1：实现会话ID生成器
**目标**：创建唯一会话ID  
**输入**：无  
**处理**：
```javascript
// backend/utils/id-generator.js
import { v4 as uuidv4 } from 'uuid';

export const generateSessionId = () => {
  return uuidv4().replace(/-/g, '').substring(0, 16);
};
```
**输出**：16字符随机ID  
**验证**：
```javascript
// 在server.js顶部添加测试
import { generateSessionId } from './utils/id-generator.js';
console.log('Generated session ID:', generateSessionId());
// 应输出类似: "Generated session ID: 7b8e3a9c1d2f4e5a"
```
**结束标志**：日志显示16字符ID

---

### 任务1.2：创建内存会话存储
**目标**：实现临时会话存储  
**输入**：会话ID生成器  
**处理**：
```javascript
// backend/services/session.service.js
const sessions = new Map();

export const createSession = () => {
  const sessionId = generateSessionId();
  sessions.set(sessionId, {
    status: 'pending',
    createdAt: Date.now()
  });
  return sessionId;
};

export const getSession = (sessionId) => {
  return sessions.get(sessionId);
};
```
**输出**：会话CRUD功能  
**验证**：
```javascript
// 在server.js测试
import { createSession, getSession } from './services/session.service.js';

const testSession = createSession();
console.log('Created session:', testSession);
console.log('Retrieved session:', getSession(testSession));
// 应显示新创建的会话对象
```
**结束标志**：成功创建并检索会话

---

### 任务1.3：添加会话状态API
**目标**：提供会话状态查询  
**输入**：内存会话存储  
**处理**：
```javascript
// backend/controllers/session.controller.js
import { getSession } from '../services/session.service.js';

export const getSessionStatus = (req, res) => {
  const { session_id } = req.params;
  const session = getSession(session_id);
  
  if (!session) {
    return res.status(404).json({ error: 'Session not found' });
  }
  
  res.json({
    session_id,
    status: session.status,
    created_at: session.createdAt
  });
};
```
**输出**：`/api/sessions/:session_id`端点  
**验证**：
```javascript
// 在server.js添加路由
import { getSessionStatus } from './controllers/session.controller.js';
app.get('/api/sessions/:session_id', getSessionStatus);

// 重启服务后:
curl http://localhost:3000/api/sessions/$(node -e "console.log(require('./utils/id-generator').generateSessionId())")
# 应返回404错误
```
**结束标志**：访问不存在的会话返回404

---

### 任务1.4：实现会话创建API
**目标**：提供会话创建接口  
**输入**：会话ID生成器  
**处理**：
```javascript
// backend/controllers/qr.controller.js
import { createSession } from '../services/session.service.js';

export const generateQrSession = (req, res) => {
  const sessionId = createSession();
  const qrUrl = `http://localhost:3000/upload?session_id=${sessionId}`;
  
  res.json({
    session_id: sessionId,
    qr_url: qrUrl
  });
};
```
**输出**：`/api/generate-qr`端点  
**验证**：
```javascript
// 在server.js添加路由
import { generateQrSession } from './controllers/qr.controller.js';
app.post('/api/generate-qr', generateQrSession);

// 重启服务后:
curl -X POST http://localhost:3000/api/generate-qr
# 应返回包含session_id和qr_url的JSON
```
**结束标志**：POST请求返回有效会话ID

---

## 阶段2：二维码功能（3个任务）

### 任务2.1：创建桌面网页基础
**目标**：实现桌面端HTML框架  
**输入**：空`frontend/desktop/`目录  
**处理**：
```html
<!-- frontend/desktop/index.html -->
<!DOCTYPE html>
<html>
<head>
  <meta charset="UTF-8">
  <title>Image Uploader</title>
  <style>
    body { font-family: Arial, sans-serif; text-align: center; margin-top: 50px; }
    #qrcode { margin: 30px auto; width: 200px; }
    .status { padding: 10px; margin-top: 20px; }
  </style>
</head>
<body>
  <h1>Scan to Upload Image</h1>
  <div id="qrcode"></div>
  <div id="status" class="status">Ready to generate QR code</div>
  <script src="/lib/id-generator.js"></script>
</body>
</html>
```
**输出**：基本UI框架  
**验证**：
```bash
# 在server.js添加静态资源服务
app.use(express.static('frontend'));

# 重启服务后访问:
http://localhost:3000/desktop/
# 应显示标题和空白二维码区域
```
**结束标志**：页面基础UI正确渲染

---

### 任务2.2：集成二维码生成库
**目标**：添加二维码生成功能  
**输入**：桌面网页基础  
**处理**：
```javascript
// frontend/lib/id-generator.js
// 简化版ID生成器（仅用于前端测试）
export const generateSessionId = () => {
  return Math.random().toString(36).substring(2, 10);
};
```
```html
<!-- frontend/desktop/index.html 中添加 -->
<script>
  function generateQr() {
    document.getElementById('status').innerText = 'Generating...';
    
    fetch('/api/generate-qr', { method: 'POST' })
      .then(response => response.json())
      .then(data => {
        document.getElementById('status').innerText = 'QR code generated';
        // 这里暂时用文本代替二维码
        document.getElementById('qrcode').innerText = data.qr_url;
      });
  }

  // 页面加载后自动调用
  window.onload = generateQr;
</script>
```
**输出**：自动显示二维码文本  
**验证**：
```bash
# 重启服务后访问页面
# 应自动显示类似 "http://localhost:3000/upload?session_id=..." 的URL
```
**结束标志**：页面自动显示会话URL

---

### 任务2.3：创建手机上传页面
**目标**：实现基础上传界面  
**输入**：空`frontend/mobile/`目录  
**处理**：
```html
<!-- frontend/mobile/upload.html -->
<!DOCTYPE html>
<html>
<head>
  <meta charset="UTF-8">
  <title>Upload Image</title>
  <style>
    body { font-family: Arial, sans-serif; padding: 20px; }
    #fileInput { width: 100%; margin: 20px 0; }
    .status { padding: 10px; background: #f0f0f0; }
  </style>
</head>
<body>
  <h1>Upload Image</h1>
  <input type="file" id="fileInput" accept="image/*">
  <div id="status" class="status">Select an image to upload</div>
  
  <script>
    // 从URL获取session_id
    const urlParams = new URLSearchParams(window.location.search);
    const sessionId = urlParams.get('session_id');
    
    if (!sessionId) {
      document.getElementById('status').innerText = 'Error: Missing session_id';
    } else {
      document.getElementById('status').innerText = `Session: ${sessionId.substring(0, 8)}...`;
    }
  </script>
</body>
</html>
```
**输出**：可访问的上传页面  
**验证**：
```bash
# 访问测试URL:
http://localhost:3000/mobile/upload.html?session_id=test123
# 应显示"Session: test123..."
```
**结束标志**：页面正确解析session_id

---

## 阶段3：实时通信（5个任务）

### 任务3.1：集成Socket.IO服务器
**目标**：建立WebSocket连接  
**输入**：基础Express服务器  
**处理**：
```javascript
// backend/server.js (修改)
import { Server } from 'socket.io';

const server = createServer(app);
const io = new Server(server, {
  cors: {
    origin: "*",
    methods: ["GET", "POST"]
  }
});

io.on('connection', (socket) => {
  console.log('A user connected:', socket.id);
  
  socket.on('disconnect', () => {
    console.log('User disconnected:', socket.id);
  });
});
```
**输出**：WebSocket服务器  
**验证**：
```bash
# 重启服务后:
curl "http://localhost:3000/socket.io/?EIO=4&transport=polling"
# 应返回类似 "0{"sid":"..." 的Socket.IO握手响应
```
**结束标志**：Socket.IO握手成功

---

### 任务3.2：实现桌面端WebSocket连接
**目标**：桌面网页连接WebSocket  
**输入**：桌面网页基础  
**处理**：
```html
<!-- frontend/desktop/index.html 中添加 -->
<script src="/socket.io/socket.io.js"></script>
<script>
  const socket = io();
  
  socket.on('connect', () => {
    console.log('Connected to WebSocket server');
    document.getElementById('status').innerText = 'Connected to server';
  });
  
  socket.on('connect_error', (err) => {
    console.error('Connection error:', err);
    document.getElementById('status').innerText = 'Connection error';
  });
</script>
```
**输出**：WebSocket连接状态  
**验证**：
```bash
# 访问桌面页面，打开浏览器开发者工具
# 控制台应显示 "Connected to WebSocket server"
# Network标签应显示WebSocket连接
```
**结束标志**：浏览器控制台显示连接成功

---

### 任务3.3：实现扫描事件通知
**目标**：手机访问时通知桌面端  
**输入**：Socket.IO服务器  
**处理**：
```javascript
// backend/controllers/session.controller.js (修改)
import { getSession, updateSession } from '../services/session.service.js';

export const handleScanEvent = (io) => (req, res) => {
  const { session_id } = req.query;
  const session = getSession(session_id);
  
  if (!session || session.status !== 'pending') {
    return res.status(400).send('Invalid session');
  }
  
  // 更新会话状态
  updateSession(session_id, { 
    status: 'scanned',
    scannedAt: Date.now()
  });
  
  // 通知桌面端
  io.to(`session:${session_id}`).emit('scan', { session_id });
  
  res.sendFile('frontend/mobile/upload.html', { root: '.' });
};
```
```javascript
// backend/services/session.service.js (修改)
export const updateSession = (sessionId, data) => {
  const session = sessions.get(sessionId);
  if (session) {
    sessions.set(sessionId, { ...session, ...data });
  }
};
```
**输出**：`/upload`路由处理  
**验证**：
```javascript
// 在server.js添加
import { handleScanEvent } from './controllers/session.controller.js';
app.get('/upload', handleScanEvent(io));

// 访问桌面页面获取session_id
// 在新标签访问: http://localhost:3000/upload?session_id=<获取到的ID>
// 桌面页面控制台应显示收到'scan'事件
```
**结束标志**：桌面端收到scan事件

---

### 任务3.4：实现桌面端扫描事件处理
**目标**：桌面端响应扫描事件  
**输入**：桌面网页WebSocket连接  
**处理**：
```html
<!-- frontend/desktop/index.html 中添加 -->
<script>
  // 在socket连接后添加
  socket.on('scan', (data) => {
    console.log('Scan event received:', data);
    document.getElementById('status').innerText = 
      `Scanned! Session: ${data.session_id.substring(0, 8)}...`;
  });
</script>
```
**输出**：UI更新显示扫描状态  
**验证**：
```bash
# 1. 访问桌面页面
# 2. 记下显示的session_id前8位
# 3. 访问 /upload?session_id=<完整ID>
# 4. 桌面页面状态应更新为"Scanned! Session: <前8位>..."
```
**结束标志**：UI正确显示"Scanned"状态

---

### 任务3.5：实现会话房间机制
**目标**：隔离不同会话的通信  
**输入**：扫描事件通知  
**处理**：
```javascript
// backend/controllers/qr.controller.js (修改)
export const generateQrSession = (req, res) => {
  const sessionId = createSession();
  const qrUrl = `http://localhost:3000/upload?session_id=${sessionId}`;
  
  // 新增：桌面端加入会话房间
  req.socketId = req.headers['x-socket-id'] || 'default';
  io.to(req.socketId).emit('session:created', { sessionId });
  
  res.json({ session_id: sessionId, qr_url: qrUrl });
};
```
```html
<!-- frontend/desktop/index.html 中修改 -->
<script>
  const socket = io();
  let currentSessionId = null;
  
  socket.on('session:created', (data) => {
    currentSessionId = data.sessionId;
    // 加入会话房间
    socket.emit('join-session', { sessionId: data.sessionId });
  });
  
  socket.on('join-session', () => {
    if (currentSessionId) {
      socket.emit('subscribe', { room: `session:${currentSessionId}` });
    }
  });
  
  // 在生成二维码后
  function generateQr() {
    fetch('/api/generate-qr', { 
      method: 'POST',
      headers: { 'x-socket-id': socket.id }
    })
    // ...其余代码不变
  }
</script>
```
**输出**：会话隔离通信  
**验证**：
```bash
# 1. 打开两个浏览器标签访问桌面页面
# 2. 两个页面应显示不同session_id
# 3. 扫描第一个页面的二维码
# 4. 只有第一个页面应显示"Scanned"状态
```
**结束标志**：多个会话互不干扰

---

## 阶段4：文件上传（5个任务）

### 任务4.1：实现基础文件上传API
**目标**：创建文件接收端点  
**输入**：Express服务器  
**处理**：
```javascript
// backend/controllers/upload.controller.js
export const handleFileUpload = (req, res) => {
  const session_id = req.body.session_id;
  
  if (!session_id) {
    return res.status(400).json({ error: 'Missing session_id' });
  }
  
  // 检查会话状态
  const session = getSession(session_id);
  if (!session || session.status !== 'scanned') {
    return res.status(400).json({ error: 'Invalid session state' });
  }
  
  // 模拟文件处理
  setTimeout(() => {
    console.log(`File uploaded for session ${session_id}`);
    res.json({ status: 'success', message: 'File received' });
  }, 500);
};
```
**输出**：`/api/upload`端点  
**验证**：
```javascript
// 在server.js添加
import { handleFileUpload } from './controllers/upload.controller.js';
app.post('/api/upload', express.urlencoded({ extended: true }), handleFileUpload);

// 测试上传:
curl -X POST -d "session_id=test123" http://localhost:3000/api/upload
# 应返回 { "status": "success", "message": "File received" }
```
**结束标志**：成功接收模拟文件上传

---

### 任务4.2：实现手机端文件上传功能
**目标**：手机页面选择并上传文件  
**输入**：手机上传页面  
**处理**：
```html
<!-- frontend/mobile/upload.html 中添加 -->
<script>
  document.getElementById('fileInput').addEventListener('change', function(e) {
    const file = e.target.files[0];
    if (!file) return;
    
    document.getElementById('status').innerText = 'Uploading...';
    
    const formData = new FormData();
    formData.append('session_id', sessionId);
    formData.append('image', file);
    
    fetch('/api/upload', {
      method: 'POST',
      body: formData
    })
    .then(response => response.json())
    .then(data => {
      document.getElementById('status').innerText = 'Upload successful!';
    })
    .catch(error => {
      document.getElementById('status').innerText = `Error: ${error.message}`;
    });
  });
</script>
```
**输出**：文件选择上传功能  
**验证**：
```bash
# 1. 访问 /upload?session_id=test123
# 2. 选择一张图片
# 3. 后端控制台应显示 "File uploaded for session test123"
# 4. 手机页面应显示 "Upload successful!"
```
**结束标志**：成功触发上传请求

---

### 任务4.3：添加文件类型验证
**目标**：限制只接收图片文件  
**输入**：文件上传API  
**处理**：
```javascript
// backend/middlewares/file-validator.js
export const validateImageFile = (req, res, next) => {
  const file = req.files?.image;
  
  if (!file) {
    return res.status(400).json({ error: 'No file uploaded' });
  }
  
  const allowedTypes = ['image/jpeg', 'image/png', 'image/gif'];
  if (!allowedTypes.includes(file.mimetype)) {
    return res.status(400).json({ 
      error: 'Invalid file type', 
      allowed: allowedTypes 
    });
  }
  
  next();
};
```
**输出**：文件类型验证中间件  
**验证**：
```javascript
// 在server.js中使用
import { validateImageFile } from './middlewares/file-validator.js';
app.post('/api/upload', 
  express.urlencoded({ extended: true }), 
  validateImageFile,
  handleFileUpload
);

// 测试:
curl -X POST -F "session_id=test" -F "image=@test.txt" http://localhost:3000/api/upload
# 应返回400错误，说明文件类型无效
```
**结束标志**：非图片文件被拒绝

---

### 任务4.4：实现上传进度通知
**目标**：实时通知上传进度  
**输入**：文件上传流程  
**处理**：
```javascript
// backend/controllers/upload.controller.js (修改)
export const handleFileUpload = (io, req, res) => {
  // ...会话验证代码
  
  // 模拟上传进度
  let progress = 0;
  const interval = setInterval(() => {
    progress += 10;
    if (progress >= 100) {
      clearInterval(interval);
      io.to(`session:${session_id}`).emit('upload-success', { 
        session_id,
        message: 'Upload completed!'
      });
      return res.json({ status: 'success' });
    }
    io.to(`session:${session_id}`).emit('upload-progress', { progress });
  }, 200);
};
```
**输出**：上传进度事件  
**验证**：
```javascript
// 在server.js中修改路由
app.post('/api/upload', (req, res) => 
  handleFileUpload(io, req, res)
);

// 在desktop/index.html添加
socket.on('upload-progress', (data) => {
  document.getElementById('status').innerText = 
    `Uploading: ${data.progress}%`;
});

socket.on('upload-success', () => {
  document.getElementById('status').innerText = 'Upload complete!';
});

// 测试上传，桌面页面应显示进度百分比
```
**结束标志**：桌面端显示上传进度

---

### 任务4.5：实现文件大小限制
**目标**：限制上传文件大小  
**输入**：文件上传API  
**处理**：
```javascript
// backend/middlewares/file-validator.js (修改)
const MAX_FILE_SIZE = 5 * 1024 * 1024; // 5MB

export const validateImageFile = (req, res, next) => {
  const file = req.files?.image;
  
  if (file && file.size > MAX_FILE_SIZE) {
    return res.status(400).json({ 
      error: 'File too large', 
      maxSize: MAX_FILE_SIZE 
    });
  }
  
  // ...其余验证代码
};
```
**输出**：文件大小验证  
**验证**：
```javascript
// 测试上传一个大于5MB的文件
# 应返回400错误，说明文件过大
```
**结束标志**：大文件被拒绝

---

## 阶段5：腾讯云集成（2个任务）

### 任务5.1：创建COS服务模拟器
**目标**：模拟腾讯云COS上传  
**输入**：无  
**处理**：
```javascript
// backend/services/cos.service.js
export const uploadToCos = (fileBuffer, fileName) => {
  return new Promise((resolve) => {
    // 模拟上传延迟
    setTimeout(() => {
      // 生成模拟的COS URL
      const cosUrl = `https://mock-cos.example.com/${fileName}?t=${Date.now()}`;
      resolve(cosUrl);
    }, 800);
  });
};
```
**输出**：模拟COS上传功能  
**验证**：
```javascript
// 测试调用
import { uploadToCos } from './services/cos.service.js';
uploadToCos(Buffer.from('test'), 'test.jpg').then(console.log);
# 应输出类似 "https://mock-cos.example.com/test.jpg?t=..."
```
**结束标志**：成功生成模拟COS URL

---

### 任务5.2：集成COS上传到流程
**目标**：替换模拟上传为COS上传  
**输入**：COS服务模拟器  
**处理**：
```javascript
// backend/controllers/upload.controller.js (修改)
import { uploadToCos } from '../services/cos.service.js';

export const handleFileUpload = (io, req, res) => {
  // ...会话验证
  
  // 模拟文件接收
  const file = {
    buffer: Buffer.from('mock-image-data'),
    mimetype: 'image/jpeg',
    name: `upload_${Date.now()}.jpg`
  };
  
  // 上传到COS
  uploadToCos(file.buffer, file.name)
    .then(cosUrl => {
      updateSession(session_id, { 
        status: 'uploaded',
        cosUrl 
      });
      
      io.to(`session:${session_id}`).emit('upload-success', { 
        session_id,
        cos_url: cosUrl
      });
      
      res.json({ status: 'success', cos_url: cosUrl });
    })
    .catch(error => {
      io.to(`session:${session_id}`).emit('upload-error', { 
        session_id,
        error: error.message 
      });
      res.status(500).json({ error: 'Upload failed' });
    });
};
```
**输出**：COS集成上传流程  
**验证**：
```javascript
// 在desktop/index.html添加
socket.on('upload-success', (data) => {
  document.getElementById('status').innerHTML = 
    `Upload complete! <a href="${data.cos_url}">View image</a>`;
});

// 测试上传，桌面页面应显示可点击的COS链接
```
**结束标志**：桌面端显示COS图片链接

---

## 阶段6：清理与优化（2个任务）

### 任务6.1：添加会话过期机制
**目标**：自动清理过期会话  
**输入**：内存会话存储  
**处理**：
```javascript
// backend/services/session.service.js (修改)
const SESSION_TTL = 5 * 60 * 1000; // 5分钟

// 定期清理过期会话
setInterval(() => {
  const now = Date.now();
  for (const [id, session] of sessions) {
    if (now - session.createdAt > SESSION_TTL) {
      sessions.delete(id);
      console.log(`Expired session cleaned: ${id}`);
    }
  }
}, 60 * 1000); // 每分钟检查

export const createSession = () => {
  // ...原有逻辑
  console.log(`Created session: ${sessionId}`);
  return sessionId;
};
```
**输出**：自动会话清理  
**验证**：
```bash
# 1. 生成一个会话
# 2. 等待5分钟以上
# 3. 尝试用该会话ID上传
# 应返回"Invalid session"
```
**结束标志**：过期会话无法使用

---

### 任务6.2：实现桌面端会话刷新
**目标**：过期后自动刷新二维码  
**输入**：桌面网页  
**处理**：
```html
<!-- frontend/desktop/index.html 中添加 -->
<script>
  socket.on('session-expired', (data) => {
    if (data.session_id === currentSessionId) {
      document.getElementById('status').innerText = 
        'Session expired. Refreshing...';
      setTimeout(generateQr, 2000);
    }
  });
  
  // 在generateQr函数开头添加
  function generateQr() {
    if (currentSessionId) {
      socket.emit('unsubscribe', { room: `session:${currentSessionId}` });
    }
    // ...其余代码
  }
</script>
```
**输出**：自动刷新过期会话  
**验证**：
```bash
# 1. 访问桌面页面
# 2. 等待5分钟以上（或修改SESSION_TTL为1分钟）
# 3. 页面应自动刷新并显示新二维码
```
**结束标志**：过期会话自动刷新

---

## 验证MVP完整流程

1. 访问`http://localhost:3000/desktop/`
2. 页面自动显示二维码URL
3. 用手机浏览器扫描二维码（或直接访问URL）
4. 手机端显示上传界面
5. 选择图片并上传
6. 桌面端实时显示上传进度
7. 上传完成后桌面端显示COS链接
8. 所有组件在5分钟后自动清理

**MVP完成标志**：以上流程完整走通，无错误