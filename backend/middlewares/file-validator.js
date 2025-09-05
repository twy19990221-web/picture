export const validateImageFile = (req, res, next) => {
  const file = req.file;
  
  if (!file) {
    return res.status(400).json({ error: 'No file uploaded' });
  }
  
  const allowedTypes = ['image/jpeg', 'image/png', 'image/gif', 'image/webp', 'image/svg+xml'];
  if (!allowedTypes.includes(file.mimetype)) {
    return res.status(400).json({ 
      error: 'Invalid file type. Only image files are allowed.', 
      allowed: allowedTypes,
      received: file.mimetype
    });
  }
  
  // 检查文件大小（额外的安全检查）
  const MAX_FILE_SIZE = 10 * 1024 * 1024; // 10MB
  if (file.size > MAX_FILE_SIZE) {
    return res.status(400).json({ 
      error: 'File too large', 
      maxSize: MAX_FILE_SIZE,
      receivedSize: file.size
    });
  }
  
  next();
};