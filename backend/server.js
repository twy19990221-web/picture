import 'dotenv/config';
import express from 'express';
import { createServer } from 'http';
import { Server } from 'socket.io';
import multer from 'multer';
import os from 'os';
import { generateSessionId } from './utils/id-generator.js';
import sessionStore from './services/session-store.js';
import sessionController from './controllers/session-controller.js';
import { handleFileUpload } from './controllers/upload.controller.js';
import { validateImageFile } from './middlewares/file-validator.js';
import imageController from './controllers/image.controller.js';

const app = express();
const server = createServer(app);
const io = new Server(server, {
  cors: {
    origin: "*",
    methods: ["GET", "POST"]
  }
});
const PORT = process.env.PORT || 3000;

// 配置multer用于文件上传
const upload = multer({
  storage: multer.memoryStorage(), // 使用内存存储，适合云托管
  limits: {
    fileSize: 10 * 1024 * 1024, // 10MB限制，与文件验证中间件保持一致
  }
});

// 中间件
app.use(express.json());
app.use(express.urlencoded({ extended: true }));
// 根据环境设置静态文件路径
const frontendPath = process.env.NODE_ENV === 'production' ? './frontend' : '../frontend';
app.use(express.static(frontendPath));

// 基础路由
app.get('/', (req, res) => {
  res.sendFile('desktop/index.html', { root: frontendPath });
});

// 支持动态路由：/mobile/upload/:userId/:questionId
app.get('/mobile/upload/:userId/:questionId', (req, res) => {
  res.sendFile('mobile/upload.html', { root: frontendPath });
});

// 健康检查路由
app.get('/health', (req, res) => {
  res.status(200).json({ status: 'ok', timestamp: new Date().toISOString() });
});

app.get('/healthz', (req, res) => {
  res.status(200).json({ status: 'healthy' });
});

// 会话API路由
app.post('/api/sessions', sessionController.createSession);
app.get('/api/sessions/:sessionId', sessionController.getSession);
app.put('/api/sessions/:sessionId', sessionController.updateSession);
app.delete('/api/sessions/:sessionId', sessionController.deleteSession);
app.get('/api/sessions', sessionController.getAllSessions);

// 图片获取API
app.get('/api/images', imageController.getImage);

// 模拟扫描API（用于测试）
app.post('/api/scan', (req, res) => {
  const { session_id } = req.body;
  
  if (!session_id) {
    return res.status(400).json({ error: 'Session ID required' });
  }
  
  const session = sessionStore.getSession(session_id);
  if (!session) {
    return res.status(404).json({ error: 'Session not found' });
  }
  
  // 更新会话状态为已扫描
  sessionStore.updateSession(session_id, { 
    status: 'scanned',
    scanned_at: new Date().toISOString()
  });
  
  res.json({ 
    status: 'success', 
    message: 'Session marked as scanned',
    session_id 
  });
});

// 二维码生成API
app.post('/api/generate-qr', (req, res) => {
  const { userId, questionId } = req.body;
  
  // 检查必要参数
  if (!userId || !questionId) {
    return res.status(400).json({
      error: 'userId and questionId are required'
    });
  }
  
  // 创建会话并存储用户和题目信息
  const session = sessionStore.createSession();
  const sessionId = session.id;
  
  // 将userId和questionId存储到会话中
  sessionStore.updateSession(sessionId, {
    userId: userId,
    questionId: questionId,
    status: 'ready'
  });
  
  // 优先使用环境变量，其次使用请求头中的host信息
  let publicUrl = process.env.PUBLIC_URL;
  if (!publicUrl) {
    const protocol = req.headers['x-forwarded-proto'] || (req.secure ? 'https' : 'http');
    const host = req.headers['x-forwarded-host'] || req.headers.host || `localhost:${process.env.PORT || 3000}`;
    publicUrl = `${protocol}://${host}`;
  }
  
  // 生成包含userId和questionId的URL
  const qrUrl = `${publicUrl}/mobile/upload/${userId}/${questionId}?session_id=${sessionId}`;
  
  res.json({
    sessionId,
    qrUrl
  });
});

// 文件上传API
app.post('/api/upload', upload.single('file'), validateImageFile, (req, res) => {
  handleFileUpload(io, req, res);
});

// Socket.IO连接处理
io.on('connection', (socket) => {
  console.log('Client connected:', socket.id);
  
  // 加入会话房间
  socket.on('join-session', (sessionId) => {
    // 加入特定格式的会话房间，与会话过期通知保持一致
    socket.join(`session:${sessionId}`);
    // 同时加入原始会话ID房间，保持向后兼容
    socket.join(sessionId);
    console.log(`Socket ${socket.id} joined session ${sessionId}`);
  });
  
  // 处理扫描事件
  socket.on('scan-qr', (data) => {
    const { session_id, timestamp, userId, questionId } = data;
    console.log(`QR code scanned for session ${session_id} at ${timestamp}`);
    
    // 准备更新数据
    const updateData = { 
      status: 'scanned',
      scanned_at: timestamp 
    };
    
    // 如果移动端提供了userId和questionId，更新到会话中
    if (userId && questionId) {
      updateData.userId = userId;
      updateData.questionId = questionId;
      console.log(`Updated session ${session_id} with userId: ${userId}, questionId: ${questionId}`);
    }
    
    // 更新会话状态
    sessionStore.updateSession(session_id, updateData);
    
    // 向该会话房间的所有客户端广播扫描事件
    const broadcastData = {
      session_id: session_id,
      status: 'scanned',
      timestamp: timestamp
    };
    
    // 如果有userId和questionId，也包含在广播数据中
    if (userId && questionId) {
      broadcastData.userId = userId;
      broadcastData.questionId = questionId;
    }
    
    io.to(session_id).emit('scan-event', broadcastData);
    
    console.log(`Scan event broadcasted to session ${session_id}`);
  });
  
  // 处理断开连接
  socket.on('disconnect', () => {
    console.log('Client disconnected:', socket.id);
  });
});

server.listen(PORT, '0.0.0.0', () => {
  console.log(`Server running on port ${PORT}`);
  
  // 设置Socket.IO实例到会话存储服务
  sessionStore.setSocketIO(io);
  console.log('Session expiration mechanism initialized');
  
  // 生产环境减少日志输出
  if (process.env.NODE_ENV !== 'production') {
    console.log('Development mode - additional logging enabled');
  }
});

export default server;
export { io };