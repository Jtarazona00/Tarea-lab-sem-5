# Image Processor — AWS Serverless Architecture

Arquitectura serverless en AWS para recibir imágenes, almacenarlas en S3 y procesarlas (crop circular 40×40 px) de forma asíncrona mediante SQS + Lambda. Soporta 3 entornos: **dev**, **qa** y **prod**.

---

## Arquitectura

```
Client → API Gateway (HTTP API v2) → upload-lambda (VPC) → S3 (uploads/)
                                                                   ↓
                                                        SQS (image-queue)
                                                                   ↓
                                                       crop-lambda (VPC)
                                                                   ↓
                                                       S3 (processed/) → circular PNG 40x40
```

### Componentes principales

| Componente | Detalle |
|---|---|
| API Gateway HTTP v2 | `POST /upload` — HTTPS, TLS 1.2+, throttling 10k rps |
| upload-lambda | Node 20, 256 MB, 30s timeout — guarda imagen en `uploads/` |
| S3 Bucket | SSE AES-256, versioning, lifecycle (uploads 30d / processed 90d) |
| SQS Main Queue | Standard, visibility 360s, retención 1d, long-polling 20s |
| SQS DLQ | Retención 14d, alarma CloudWatch al recibir mensajes |
| crop-lambda | Node 20, 512 MB, 60s timeout — crop circular con sharp |
| VPC | 10.0.0.0/16, 2 AZ, NAT Gateways, SGs restrictivos |
| VPC Endpoints | S3 Gateway (gratis) + SQS Interface — tráfico privado |
| IAM | Least-privilege: PutObject solo en `uploads/`, etc. |
| CloudWatch | Log groups 14d, alarma DLQ → SNS |

---

## Requisitos previos

- [Terraform >= 1.7](https://developer.hashicorp.com/terraform/install)
- [Node.js >= 20](https://nodejs.org/) y npm
- [AWS CLI](https://aws.amazon.com/cli/) configurado con credenciales válidas
- Cuenta AWS con permisos para crear: Lambda, S3, SQS, API Gateway, VPC, IAM, CloudWatch

### Configurar credenciales AWS

```bash
aws configure
# AWS Access Key ID:     <tu-access-key>
# AWS Secret Access Key: <tu-secret-key>
# Default region:        us-east-1
# Default output format: json
```

O exportar variables de entorno:

```bash
export AWS_ACCESS_KEY_ID="tu-access-key"
export AWS_SECRET_ACCESS_KEY="tu-secret-key"
export AWS_DEFAULT_REGION="us-east-1"
```

---

## Despliegue paso a paso

### 1. Clonar el repositorio

```bash
git clone <URL-del-repo>
cd "Tarea lab sem 5"
```

### 2. Instalar dependencias Lambda (solo la primera vez)

```bash
cd lambda/upload && npm install && cd ../..
cd lambda/crop   && npm install && cd ../..
```

> Terraform ejecutará `npm install` automáticamente en cada `terraform apply`, pero tenerlas instaladas antes acelera el proceso.

### 3. Seleccionar el entorno a desplegar

```bash
# DEV
cd terraform/environments/dev

# QA
cd terraform/environments/qa

# PROD
cd terraform/environments/prod
```

### 4. Inicializar Terraform

```bash
terraform init
```

### 5. Planificar la infraestructura

```bash
terraform plan
```

Revisa el plan antes de aplicar. Verás ~40-45 recursos a crear.

### 6. Aplicar

```bash
terraform apply
```

Escribe `yes` cuando se solicite confirmación.

Al finalizar verás:

```
Outputs:
api_endpoint    = "https://xxxx.execute-api.us-east-1.amazonaws.com/upload"
s3_bucket_name  = "image-processor-dev-images-abcd1234"
sqs_queue_url   = "https://sqs.us-east-1.amazonaws.com/123456789/image-processor-dev-image-queue"
```

### 7. Probar el endpoint

```bash
# Con JSON + base64
IMAGE_B64=$(base64 -i tu-imagen.jpg)
curl -X POST https://xxxx.execute-api.us-east-1.amazonaws.com/upload \
  -H "Content-Type: application/json" \
  -d "{\"file\": \"$IMAGE_B64\", \"filename\": \"test.jpg\", \"contentType\": \"image/jpeg\"}"
```

Respuesta esperada:
```json
{"message":"Upload successful","fileId":"uuid-aqui","key":"uploads/uuid-aqui.jpg"}
```

Después de ~30 segundos la imagen circular aparece en S3 bajo `processed/`.

---

## Destruir los recursos

```bash
# Desde el directorio del entorno (ej. dev)
terraform destroy
```

Escribe `yes` para confirmar. Esto elimina **todos** los recursos del entorno.

> El bucket S3 tiene `force_destroy = true`, por lo que se elimina incluso si contiene objetos.

---

## Estructura del proyecto

```
.
├── README.md
├── .gitignore
├── lambda/
│   ├── upload/           # upload-lambda (Node.js 20)
│   │   ├── index.js
│   │   └── package.json
│   └── crop/             # crop-lambda (Node.js 20 + sharp)
│       ├── index.js
│       └── package.json
└── terraform/
    ├── modules/
    │   ├── vpc/          # VPC, subnets, NAT GWs, SGs, VPC endpoints
    │   ├── s3/           # S3 bucket + lifecycle + event notifications
    │   ├── sqs/          # Main queue + DLQ + queue policy
    │   ├── iam/          # upload-lambda-role + crop-lambda-role
    │   ├── lambda/       # Lambda functions + SQS ESM
    │   ├── api_gateway/  # HTTP API v2 + route + integration
    │   └── observability/# CloudWatch alarm + SNS topic
    └── environments/
        ├── dev/          # terraform init/plan/apply aquí para DEV
        ├── qa/           # terraform init/plan/apply aquí para QA
        └── prod/         # terraform init/plan/apply aquí para PROD
```

---

## Entornos

| Entorno | Propósito | Comando |
|---|---|---|
| dev | Desarrollo y pruebas locales | `cd terraform/environments/dev` |
| qa | Testing de integración | `cd terraform/environments/qa` |
| prod | Producción | `cd terraform/environments/prod` |

Cada entorno crea recursos completamente independientes con el prefijo `image-processor-{env}-*`.

---

## Notas de seguridad

- Las Lambdas corren dentro de una VPC en subnets **privadas** sin acceso público directo
- El tráfico a S3 y SQS usa **VPC Endpoints** — nunca sale a internet
- Los Security Groups de Lambda solo permiten egress en TCP 443
- El bucket S3 tiene **Block Public Access** habilitado completamente
- IAM sigue el principio de **mínimo privilegio**: cada Lambda solo puede hacer lo que necesita
- Credenciales AWS **nunca** se incluyen en el código

---

## Troubleshooting

**Error: `bucket already exists`**
El nombre S3 es global. El sufijo aleatorio debería evitarlo, pero si falla destruye y vuelve a aplicar.

**Lambda timeout en VPC**
Verifica que los NAT Gateways estén en las subnets públicas y que las rutas privadas apunten a ellos.

**SQS no recibe mensajes de S3**
Verifica que la policy de la queue permita al bucket enviar mensajes (`aws:SourceArn` correcto).

**sharp falla en Lambda**
Sharp tiene binarios nativos. Al hacer `npm install --omit=dev` en el entorno correcto (Linux x64 para Lambda), el binario debe ser el apropiado. Si usas Windows/Mac para desarrollar, considera usar Docker o Lambda Layers para sharp.
