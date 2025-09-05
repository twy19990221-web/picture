import sessionStore from '../services/session-store.js';

class SessionController {
  // 创建新会话
  createSession(req, res) {
    try {
      const session = sessionStore.createSession();
      res.json({
        success: true,
        sessionId: session.id,
        createdAt: session.createdAt
      });
    } catch (error) {
      res.status(500).json({
        success: false,
        error: 'Failed to create session'
      });
    }
  }

  // 获取会话状态
  getSession(req, res) {
    try {
      const { sessionId } = req.params;
      const session = sessionStore.getSession(sessionId);
      
      if (!session) {
        return res.status(404).json({
          success: false,
          error: 'Session not found'
        });
      }

      res.json({
        success: true,
        session: {
          id: session.id,
          createdAt: session.createdAt,
          lastAccessedAt: session.lastAccessedAt,
          data: session.data
        }
      });
    } catch (error) {
      res.status(500).json({
        success: false,
        error: 'Failed to get session status'
      });
    }
  }

  // 更新会话数据
  updateSession(req, res) {
    try {
      const { sessionId } = req.params;
      const updateData = req.body;
      
      const session = sessionStore.updateSession(sessionId, updateData);
      
      if (!session) {
        return res.status(404).json({
          success: false,
          error: 'Session not found'
        });
      }

      res.json({
        success: true,
        session: {
          id: session.id,
          lastAccessedAt: session.lastAccessedAt,
          data: session.data
        }
      });
    } catch (error) {
      res.status(500).json({
        success: false,
        error: 'Failed to update session'
      });
    }
  }

  // 删除会话
  deleteSession(req, res) {
    try {
      const { sessionId } = req.params;
      const deleted = sessionStore.deleteSession(sessionId);
      
      if (!deleted) {
        return res.status(404).json({
          success: false,
          error: 'Session not found'
        });
      }

      res.json({
        success: true,
        message: 'Session deleted successfully'
      });
    } catch (error) {
      res.status(500).json({
        success: false,
        error: 'Failed to delete session'
      });
    }
  }

  // 获取所有会话ID
  getAllSessions(req, res) {
    try {
      const sessionIds = sessionStore.getAllSessionIds();
      res.json({
        success: true,
        sessionIds: sessionIds,
        count: sessionIds.length
      });
    } catch (error) {
      res.status(500).json({
        success: false,
        error: 'Failed to get sessions'
      });
    }
  }
}

export default new SessionController();