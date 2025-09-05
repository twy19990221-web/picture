# 图片下载API文档

## 概述

本API用于从腾讯云COS（对象存储）下载已上传的图片。API会根据用户ID和问题ID生成预签名URL，并重定向到图片资源。

## API端点

### 获取图片

**GET** `/api/images`

#### 描述
根据用户ID和问题ID获取对应的图片。API会自动重定向到腾讯云COS的预签名URL，浏览器将直接显示图片。

#### 请求参数

| 参数名 | 类型 | 必填 | 描述 |
|--------|------|------|------|
| userId | string | 是 | 用户唯一标识符 |
| questionId | string | 是 | 问题唯一标识符 |

#### 请求示例

```bash
# 基本请求
GET /api/images?userId=test123&questionId=q001

# 使用curl
curl -X GET "http://localhost:80/api/images?userId=test123&questionId=q001"

# 浏览器访问
http://localhost:80/api/images?userId=test123&questionId=q001
```

#### 响应

##### 成功响应 (302 Found)

当图片存在时，API会返回302重定向状态码，并重定向到腾讯云COS的预签名URL。

**响应头：**
```
HTTP/1.1 302 Found
Location: https://photosave-1374717378.cos.ap-chengdu.myqcloud.com/test123-q001.jpg?q-sign-algorithm=sha1&q-ak=xxx&q-sign-time=xxx&q-key-time=xxx&q-header-list=host&q-url-param-list=&q-signature=xxx
```

**说明：**
- 浏览器会自动跟随重定向，直接显示图片
- 预签名URL有效期为1小时
- 图片文件名格式：`{userId}-{questionId}.jpg`

##### 错误响应

**400 Bad Request - 参数缺失**
```json
{
  "error": "userId and questionId are required"
}
```

**404 Not Found - 图片不存在**
```json
{
  "error": "Image not found"
}
```

**500 Internal Server Error - 服务器错误**
```json
{
  "error": "Failed to retrieve image"
}
```

## 技术实现

### 文件命名规则

- 图片在COS中的存储格式：`{userId}-{questionId}.jpg`
- 例如：用户ID为`test123`，问题ID为`q001`的图片存储为`test123-q001.jpg`

### 预签名URL

- 使用腾讯云COS SDK生成预签名URL
- 有效期：1小时（3600秒）
- 支持HTTPS安全访问
- 包含访问签名，确保安全性

### 支持的图片格式

当前API主要支持JPG格式，但COS存储支持多种图片格式：
- JPEG/JPG
- PNG
- GIF
- WebP
- SVG

## 使用场景

### 1. 网页直接显示图片

```html
<!-- 直接在img标签中使用API端点 -->
<img src="/api/images?userId=test123&questionId=q001" alt="用户上传的图片" />
```

### 2. JavaScript获取图片

```javascript
// 获取图片URL（会自动重定向）
const imageUrl = `/api/images?userId=${userId}&questionId=${questionId}`;

// 在图片元素中使用
document.getElementById('userImage').src = imageUrl;
```

### 3. 移动端应用

```javascript
// React Native或其他移动端框架
const imageUri = `http://your-server.com/api/images?userId=${userId}&questionId=${questionId}`;

<Image source={{ uri: imageUri }} />
```

## 安全考虑

1. **预签名URL有效期**：限制为1小时，防止长期滥用
2. **参数验证**：严格验证userId和questionId参数
3. **错误处理**：不暴露敏感的系统信息
4. **访问控制**：通过文件命名规则确保用户只能访问自己的图片

## 错误排查

### 常见问题

1. **图片不存在**
   - 检查userId和questionId是否正确
   - 确认图片已成功上传
   - 验证文件命名格式是否为`{userId}-{questionId}.jpg`

2. **访问被拒绝**
   - 检查COS配置是否正确
   - 验证环境变量COS_SECRET_ID和COS_SECRET_KEY
   - 确认COS存储桶权限设置

3. **预签名URL过期**
   - 预签名URL有效期为1小时
   - 需要重新请求API获取新的URL

## 环境配置

确保以下环境变量已正确配置：

```bash
# 腾讯云COS配置
COS_SECRET_ID=YOUR_ACTUAL_SECRET_ID
COS_SECRET_KEY=YOUR_ACTUAL_SECRET_KEY
COS_BUCKET=YOUR_BUCKET_NAME
COS_REGION=YOUR_REGION
```

## 性能优化建议

1. **CDN加速**：建议为COS存储桶配置CDN加速
2. **缓存策略**：客户端可以缓存图片URL（注意有效期）
3. **图片压缩**：上传时进行适当的图片压缩
4. **懒加载**：在网页中实现图片懒加载机制

---

**版本**：v1.0  
**更新时间**：2024年1月  
**维护者**：开发团队