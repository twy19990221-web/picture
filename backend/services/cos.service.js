/**
 * 腾讯云COS服务
 * 真实的腾讯云对象存储服务上传功能
 */
import COS from 'cos-nodejs-sdk-v5';

// 创建 COS 实例
if (!process.env.COS_SECRET_ID || !process.env.COS_SECRET_KEY) {
  throw new Error('COS credentials not configured. Please set COS_SECRET_ID and COS_SECRET_KEY environment variables.');
}

const cos = new COS({
  SecretId: process.env.COS_SECRET_ID,
  SecretKey: process.env.COS_SECRET_KEY
});

/**
 * 获取文件的预签名URL
 * @param {string} objectName - 对象名称
 * @returns {Promise<string>} 返回预签名URL
 */
export const getPresignedUrl = (objectName) => {
  return new Promise((resolve, reject) => {
    cos.getObjectUrl({
      Bucket: process.env.COS_BUCKET || 'photosave-1374717378',
      Region: process.env.COS_REGION || 'ap-chengdu',
      Key: objectName,
      Sign: true,
      Expires: 3600 // 1小时有效期
    }, (err, data) => {
      if (err) {
        reject(err);
      } else {
        resolve(data.Url);
      }
    });
  });
};

/**
 * 上传文件到腾讯云COS
 * @param {Buffer} fileBuffer - 文件数据缓冲区
 * @param {string} fileName - 文件名
 * @returns {Promise<string>} 返回COS文件URL
 */
export const uploadToCos = (fileBuffer, fileName) => {
  return new Promise((resolve, reject) => {
    // 根据文件扩展名确定ContentType
    const getContentType = (fileName) => {
      const ext = fileName.toLowerCase().split('.').pop();
      switch (ext) {
        case 'jpg':
        case 'jpeg':
          return 'image/jpeg';
        case 'png':
          return 'image/png';
        case 'gif':
          return 'image/gif';
        case 'webp':
          return 'image/webp';
        default:
          return 'application/octet-stream';
      }
    };

    cos.putObject({
      Bucket: process.env.COS_BUCKET || 'photosave-1374717378',
      Region: process.env.COS_REGION || 'ap-chengdu',
      Key: fileName,
      Body: fileBuffer,
      ContentType: getContentType(fileName)
    }, (err, data) => {
      if (err) {
        console.error('[COS上传失败]', err);
        reject(err);
      } else {
        // 生成带签名的临时访问URL（有效期24小时）
        const signedUrl = cos.getObjectUrl({
          Bucket: process.env.COS_BUCKET || 'photosave-1374717378',
          Region: process.env.COS_REGION || 'ap-chengdu',
          Key: fileName,
          Sign: true,
          Expires: 86400 // 24小时有效期
        });
        console.log(`[COS上传成功] 文件: ${fileName}, 签名URL: ${signedUrl}`);
        resolve(signedUrl);
      }
    });
  });
};