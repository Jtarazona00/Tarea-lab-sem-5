'use strict';

const { S3Client, PutObjectCommand } = require('@aws-sdk/client-s3');
const busboy = require('busboy');
const { v4: uuidv4 } = require('uuid');

const s3 = new S3Client({ region: process.env.AWS_REGION || 'us-east-1' });

const ALLOWED_TYPES = ['image/jpeg', 'image/png', 'image/gif', 'image/webp'];
const MAX_SIZE_BYTES = 10 * 1024 * 1024; // 10 MB

exports.handler = async (event) => {
  console.log('Upload event received', JSON.stringify({ method: event.requestContext?.http?.method, path: event.rawPath }));

  const bucket = process.env.S3_BUCKET;
  const prefix = process.env.UPLOAD_PREFIX || 'uploads/';
  const contentType = (event.headers?.['content-type'] || event.headers?.['Content-Type'] || '').toLowerCase();

  try {
    let fileBuffer, fileName, fileMime;

    if (contentType.includes('multipart/form-data')) {
      const parsed = await parseMultipart(event, contentType);
      fileBuffer = parsed.buffer;
      fileName = parsed.filename || `image-${uuidv4()}`;
      fileMime = parsed.mimeType;
    } else if (contentType.includes('application/json')) {
      const body = JSON.parse(event.body || '{}');
      if (!body.file) return respond(400, { error: 'Missing "file" field (base64)' });
      fileBuffer = Buffer.from(body.file, 'base64');
      fileName = body.filename || `image-${uuidv4()}`;
      fileMime = body.contentType || 'image/jpeg';
    } else {
      return respond(415, { error: 'Content-Type must be multipart/form-data or application/json' });
    }

    if (!ALLOWED_TYPES.includes(fileMime)) {
      return respond(400, { error: `File type "${fileMime}" not allowed. Allowed: jpg, png, gif, webp` });
    }

    if (fileBuffer.length > MAX_SIZE_BYTES) {
      return respond(413, { error: 'File exceeds maximum size of 10 MB' });
    }

    const fileId = uuidv4();
    const ext = getExtension(fileMime);
    const key = `${prefix}${fileId}.${ext}`;

    await s3.send(new PutObjectCommand({
      Bucket: bucket,
      Key: key,
      Body: fileBuffer,
      ContentType: fileMime,
      Metadata: { 'original-filename': encodeURIComponent(fileName) },
    }));

    console.log(`Uploaded ${key} (${fileBuffer.length} bytes) to ${bucket}`);
    return respond(200, { message: 'Upload successful', fileId, key });

  } catch (err) {
    console.error('Upload error:', err);
    return respond(500, { error: 'Internal server error' });
  }
};

function parseMultipart(event, contentType) {
  return new Promise((resolve, reject) => {
    const bb = busboy({ headers: { 'content-type': contentType } });
    let fileBuffer = Buffer.alloc(0);
    let filename = '';
    let mimeType = '';

    bb.on('file', (_name, file, info) => {
      filename = info.filename;
      mimeType = info.mimeType;
      const chunks = [];
      file.on('data', (chunk) => chunks.push(chunk));
      file.on('end', () => { fileBuffer = Buffer.concat(chunks); });
    });
    bb.on('close', () => resolve({ buffer: fileBuffer, filename, mimeType }));
    bb.on('error', reject);

    const body = event.isBase64Encoded
      ? Buffer.from(event.body, 'base64')
      : Buffer.from(event.body || '');
    bb.write(body);
    bb.end();
  });
}

function getExtension(mime) {
  const map = { 'image/jpeg': 'jpg', 'image/png': 'png', 'image/gif': 'gif', 'image/webp': 'webp' };
  return map[mime] || 'bin';
}

function respond(statusCode, body) {
  return {
    statusCode,
    headers: { 'Content-Type': 'application/json', 'Access-Control-Allow-Origin': '*' },
    body: JSON.stringify(body),
  };
}
