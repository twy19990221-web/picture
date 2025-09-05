import { generateSessionId } from '../utils/id-generator.js';
import { Server } from 'socket.io';

// 会话过期时间（1小时）
const SESSION_TTL = 60 * 60 * 1000;

class SessionStore {
  constructor() {
    this.sessions = new Map();
    this.io = null;
    
    // 启动定期清理过期会话的定时器
    setInterval(() => this.cleanupExpiredSessions(), 60 * 1000); // 每分钟检查一次
  }
  
  // 设置Socket.IO实例
  setSocketIO(io) {
    this.io = io;
  }

  // 创建新会话
  createSession() {
    const sessionId = generateSessionId();
    const session = {
      id: sessionId,
      status: 'pending',
      createdAt: new Date(),
      lastAccessedAt: new Date(),
      data: {}
    };
    
    this.sessions.set(sessionId, session);
    return session;
  }

  // 获取会话
  getSession(sessionId) {
    const session = this.sessions.get(sessionId);
    if (session) {
      session.lastAccessedAt = new Date();
    }
    return session;
  }

  // 更新会话数据
  updateSession(sessionId, data) {
    const session = this.sessions.get(sessionId);
    if (session) {
      session.data = { ...session.data, ...data };
      session.lastAccessedAt = new Date();
      return session;
    }
    return null;
  }

  // 删除会话
  deleteSession(sessionId) {
    return this.sessions.delete(sessionId);
  }

  // 获取所有会话ID
  getAllSessionIds() {
    return Array.from(this.sessions.keys());
  }

  // 清理过期会话（超过1小时未访问）
  cleanupExpiredSessions() {
    const now = new Date();
    const expiredSessions = [];
    
    for (const [sessionId, session] of this.sessions) {
      const timeDiff = now - session.lastAccessedAt;
      if (timeDiff > SESSION_TTL) { // 1小时
        expiredSessions.push(sessionId);
      }
    }
    
    // 删除过期会话并通知客户端
    expiredSessions.forEach(sessionId => {
      // 如果Socket.IO实例存在，发送会话过期通知
      if (this.io) {
        this.io.to(`session:${sessionId}`).emit('session-expired', { 
          session_id: sessionId,
          message: 'Session expired'
        });
        console.log(`Session expired notification sent: ${sessionId}`);
      }
      
      this.sessions.delete(sessionId);
      console.log(`Expired session cleaned: ${sessionId}`);
    });
    
    if (expiredSessions.length > 0) {
      console.log(`Cleaned ${expiredSessions.length} expired sessions`);
    }
    
    return expiredSessions.length;
  }
}

// 创建单例实例
const sessionStore = new SessionStore();

export default sessionStore;