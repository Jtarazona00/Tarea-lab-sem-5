'use strict';

const { S3Client, GetObjectCommand, PutObjectCommand } = require('@aws-sdk/client-s3');
const sharp = require('sharp');

const s3 = new S3Client({ region: process.env.AWS_REGION || 'us-east-1' });

const CIRCLE_SVG = Buffer.from(
  '<svg xmlns="http://www.w3.org/2000/svg"><circle cx="20" cy="20" r="20"/></svg>'
);

exports.handler = async (event) => {
  const bucket = process.env.S3_BUCKET;
  const processedPrefix = process.env.PROCESSED_PREFIX || 'processed/';

  const batchItemFailures = [];

  for (const record of event.Records) {
    try {
      const s3Records = extractS3Records(record);

      for (const s3Record of s3Records) {
        const sourceKey = decodeURIComponent(s3Record.s3.object.key.replace(/\+/g, ' '));
        console.log(`Processing: ${sourceKey}`);

        const baseName = sourceKey.split('/').pop().replace(/\.[^.]+$/, '');
        const outputKey = `${processedPrefix}${baseName}_circular.png`;

        const getResp = await s3.send(new GetObjectCommand({ Bucket: bucket, Key: sourceKey }));
        const inputBuffer = await streamToBuffer(getResp.Body);

        const outputBuffer = await sharp(inputBuffer)
          .resize(40, 40, { fit: 'cover', position: 'centre' })
          .composite([{ input: CIRCLE_SVG, blend: 'dest-in' }])
          .png({ compressionLevel: 9 })
          .toBuffer();

        await s3.send(new PutObjectCommand({
          Bucket: bucket,
          Key: outputKey,
          Body: outputBuffer,
          ContentType: 'image/png',
          Metadata: { 'source-key': sourceKey },
        }));

        console.log(`Saved circular image: ${outputKey} (${outputBuffer.length} bytes)`);
      }
    } catch (err) {
      console.error(`Error processing record ${record.messageId}:`, err);
      batchItemFailures.push({ itemIdentifier: record.messageId });
    }
  }

  return { batchItemFailures };
};

function extractS3Records(sqsRecord) {
  try {
    const body = JSON.parse(sqsRecord.body);
    // S3 → SNS → SQS wrapping
    if (body.Message) {
      const inner = JSON.parse(body.Message);
      return inner.Records || [];
    }
    // S3 → SQS direct
    if (body.Records) return body.Records;
    return [];
  } catch {
    return [];
  }
}

function streamToBuffer(stream) {
  return new Promise((resolve, reject) => {
    const chunks = [];
    stream.on('data', (chunk) => chunks.push(chunk));
    stream.on('end', () => resolve(Buffer.concat(chunks)));
    stream.on('error', reject);
  });
}
