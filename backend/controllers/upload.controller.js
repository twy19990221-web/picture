import { getSession, updateSession } from '../services/session.service.js';
import fs from 'fs';
import path from 'path';
import { uploadToCos } from '../services/cos.service.js';
import sharp from 'sharp';

export const handleFileUpload = (io, req, res) => {
  // 从FormData中获取session_id
  const session_id = req.body.session_id;
  const uploadedFile = req.file;
  
  if (!session_id) {
    return res.status(400).json({ error: 'Session ID required' });
  }
  
  if (!uploadedFile) {
    return res.status(400).json({ error: 'No file uploaded' });
  }
  
  const session = getSession(session_id);
  if (!session) {
    return res.status(404).json({ error: 'Session not found' });
  }
  
  if (session.data.status !== 'scanned') {
    return res.status(400).json({ error: 'Session not ready for upload' });
  }
  
  try {
    // 从会话中获取userId和questionId
    const { userId, questionId } = session.data;
    
    // 生成文件名：优先使用userId-questionId格式，否则使用原有格式
    let fileName;
    if (userId && questionId) {
      fileName = `${userId}-${questionId}.jpg`; // 统一使用.jpg扩展名
      console.log(`Using custom filename format: ${fileName}`);
    } else {
      // 回退到原有命名方式
      const fileExtension = path.extname(uploadedFile.originalname);
      fileName = `${session_id}_${Date.now()}${fileExtension}`;
      console.log(`Using fallback filename format: ${fileName}`);
    }
    
    console.log(`Starting upload for session ${session_id}: ${fileName}`);
    
    // 模拟上传进度
    let progress = 0;
    const interval = setInterval(() => {
      progress += 10;
      if (progress >= 100) {
        clearInterval(interval);
        
        (async () => {
          try {
            // 使用 sharp 压缩图片
            const compressedBuffer = await sharp(uploadedFile.buffer)
              .resize({ width: 1920, withoutEnlargement: true }) // 调整图片大小，但不放大
              .jpeg({ quality: 80 }) // 设置JPEG压缩质量
              .toBuffer();

            // 使用压缩后的文件缓冲区上传到COS
            const cosUrl = await uploadToCos(compressedBuffer, fileName);
            
            // 更新会话状态
            updateSession(session_id, { 
              status: 'uploaded',
              uploadedFile: {
                originalName: uploadedFile.originalname,
                fileName: fileName,
                originalSize: uploadedFile.size,
                fileSize: compressedBuffer.length,
                mimeType: uploadedFile.mimetype,
                uploadedAt: new Date().toISOString(),
                cosUrl: cosUrl
              }
            });
            
            // 通知桌面端上传成功
            io.to(`session:${session_id}`).emit('upload-success', { 
              session_id,
              message: 'Upload completed!',
              filename: uploadedFile.originalname,
              filesize: compressedBuffer.length,
              cos_url: cosUrl
            });
            
            return res.json({ 
              status: 'success', 
              message: 'File uploaded successfully',
              filename: uploadedFile.originalname,
              filesize: compressedBuffer.length,
              cos_url: cosUrl
            });
          } catch (error) {
            console.error('Image compression or COS upload error:', error);
            io.to(`session:${session_id}`).emit('upload-error', { 
              session_id,
              error: 'Failed to compress or upload image'
            });
            return res.status(500).json({ error: 'Image compression or COS upload failed' });
          }
        })();
      }
      
      // 发送上传进度
      io.to(`session:${session_id}`).emit('upload-progress', { progress });
    }, 200);
    
  } catch (error) {
    console.error('File upload error:', error);
    res.status(500).json({ error: 'File upload failed' });
  }
};