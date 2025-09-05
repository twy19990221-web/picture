import { getPresignedUrl } from '../services/cos.service.js';

async function getImage(req, res) {
  const { userId, questionId } = req.query;

  if (!userId || !questionId) {
    return res.status(400).json({ error: 'userId and questionId are required' });
  }

  // 默认尝试.jpg，您可以根据实际情况扩展或修改
  const objectName = `${userId}-${questionId}.jpg`;

  try {
    const url = await getPresignedUrl(objectName);
    // 重定向到预签名URL，浏览器将直接显示图片
    res.redirect(url);
  } catch (error) {
    console.error('Error getting presigned URL:', error);
    if (error.code === 'NoSuchKey') {
      return res.status(404).json({ error: 'Image not found' });
    }
    res.status(500).json({ error: 'Failed to retrieve image' });
  }
}

export default {
  getImage,
};