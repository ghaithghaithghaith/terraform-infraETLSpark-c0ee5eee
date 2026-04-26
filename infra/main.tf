
# â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
# Remote backend â€” state stored in S3, locking via DynamoDB
# (Provisioned by the bootstrap/ folder)
# â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
terraform {
  backend "s3" {
    bucket         = "tfstate-infraetlspark-nvz1g71w"
    key            = "infra/terraform.tfstate"
    region         = "us-east-1"
    dynamodb_table = "tflock-infraetlspark-nvz1g71w"
    encrypt        = true
  }
}

terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}

provider "aws" {
  region     = var.aws_region
  access_key = var.aws_access_key_id
  secret_key = var.aws_secret_access_key
}

data "aws_availability_zones" "available" {
  state = "available"
}

resource "random_string" "suffix" {
  length  = 8
  upper   = false
  special = false
}

resource "aws_vpc" "this" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "data-pipeline-vpc-${random_string.suffix.result}"
  }
}

resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id

  tags = {
    Name = "data-pipeline-igw-${random_string.suffix.result}"
  }
}

resource "aws_subnet" "public_a" {
  vpc_id                  = aws_vpc.this.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = true

  tags = {
    Name = "data-pipeline-public-a-${random_string.suffix.result}"
  }
}

resource "aws_subnet" "public_b" {
  vpc_id                  = aws_vpc.this.id
  cidr_block              = "10.0.2.0/24"
  availability_zone       = data.aws_availability_zones.available.names[1]
  map_public_ip_on_launch = true

  tags = {
    Name = "data-pipeline-public-b-${random_string.suffix.result}"
  }
}

resource "aws_subnet" "private_a" {
  vpc_id            = aws_vpc.this.id
  cidr_block        = "10.0.11.0/24"
  availability_zone = data.aws_availability_zones.available.names[0]

  tags = {
    Name = "data-pipeline-private-a-${random_string.suffix.result}"
  }
}

resource "aws_subnet" "private_b" {
  vpc_id            = aws_vpc.this.id
  cidr_block        = "10.0.12.0/24"
  availability_zone = data.aws_availability_zones.available.names[1]

  tags = {
    Name = "data-pipeline-private-b-${random_string.suffix.result}"
  }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.this.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id  = aws_internet_gateway.this.id
  }

  tags = {
    Name = "data-pipeline-public-rt-${random_string.suffix.result}"
  }
}

resource "aws_route_table_association" "public_a" {
  subnet_id      = aws_subnet.public_a.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table_association" "public_b" {
  subnet_id      = aws_subnet.public_b.id
  route_table_id = aws_route_table.public.id
}

resource "aws_db_subnet_group" "this" {
  name       = "postgres-db-subnet-group-${random_string.suffix.result}"
  subnet_ids = [aws_subnet.private_a.id, aws_subnet.private_b.id]

  tags = {
    Name = "postgres-db-subnet-group-${random_string.suffix.result}"
  }
}

resource "aws_security_group" "glue" {
  name        = "glue-etl-sg-${random_string.suffix.result}"
  description = "Glue job network access"
  vpc_id      = aws_vpc.this.id

  egress {
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = [aws_vpc.this.cidr_block]
  }

  egress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "glue-etl-sg-${random_string.suffix.result}"
  }
}

resource "aws_security_group" "rds" {
  name        = "postgres-db-sg-${random_string.suffix.result}"
  description = "Allow PostgreSQL from Glue only"
  vpc_id      = aws_vpc.this.id

  ingress {
    description     = "PostgreSQL from Glue SG"
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [aws_security_group.glue.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = [aws_vpc.this.cidr_block]
  }

  tags = {
    Name = "postgres-db-sg-${random_string.suffix.result}"
  }
}

resource "aws_s3_bucket" "data_pipeline" {
  bucket        = "data-pipeline-${random_string.suffix.result}"
  force_destroy = true

  tags = {
    Name = "data-pipeline-${random_string.suffix.result}"
  }
}

resource "aws_s3_bucket_versioning" "data_pipeline" {
  bucket = aws_s3_bucket.data_pipeline.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "data_pipeline" {
  bucket = aws_s3_bucket.data_pipeline.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_object" "glue_test_script" {
  bucket       = aws_s3_bucket.data_pipeline.id
  key          = "scripts/api_to_postgres_etl.py"
  content      = <<-EOT
print("Hello from TEST script")
EOT
  content_type = "text/x-python"
}

resource "aws_iam_role" "glue" {
  name = "glue-api-to-postgres-role-${random_string.suffix.result}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        Service = "glue.amazonaws.com"
      }
    }]
  })
}

resource "aws_iam_role_policy" "glue" {
  name = "glue-api-to-postgres-policy-${random_string.suffix.result}"
  role = aws_iam_role.glue.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:PutObject",
          "s3:ListBucket"
        ]
        Resource = [
          aws_s3_bucket.data_pipeline.arn,
          "${aws_s3_bucket.data_pipeline.arn}/*"
        ]
      },
      {
        Effect = "Allow"
        Action = [
          "ec2:CreateNetworkInterface",
          "ec2:DeleteNetworkInterface",
          "ec2:DescribeNetworkInterfaces",
          "ec2:DescribeSubnets",
          "ec2:DescribeSecurityGroups",
          "ec2:DescribeVpcs"
        ]
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = "*"
      }
    ]
  })
}

resource "aws_db_instance" "postgres" {
  identifier                     = "postgres-db-${random_string.suffix.result}"
  engine                         = "postgres"
  engine_version                 = "16.3"
  instance_class                 = var.db_instance_class
  allocated_storage              = 20
  db_name                        = "landing"
  username                       = var.db_username
  password                       = var.db_password
  port                           = 5432
  db_subnet_group_name           = aws_db_subnet_group.this.name
  vpc_security_group_ids         = [aws_security_group.rds.id]
  publicly_accessible            = false
  multi_az                       = false
  storage_encrypted              = true
  auto_minor_version_upgrade     = true
  backup_retention_period        = 0
  deletion_protection            = false
  skip_final_snapshot            = true
  apply_immediately              = true
  enabled_cloudwatch_logs_exports = ["postgresql"]

  tags = {
    Name = "postgres-db-${random_string.suffix.result}"
  }
}

resource "aws_glue_connection" "postgres" {
  name = "postgres-connection-${random_string.suffix.result}"

  connection_properties = {
    JDBC_CONNECTION_URL = "jdbc:postgresql://${aws_db_instance.postgres.address}:${aws_db_instance.postgres.port}/${aws_db_instance.postgres.db_name}"
    USERNAME            = var.db_username
    PASSWORD            = var.db_password
  }

  physical_connection_requirements {
    subnet_id              = aws_subnet.private_a.id
    security_group_id_list = [aws_security_group.glue.id]
    availability_zone      = data.aws_availability_zones.available.names[0]
  }
}

resource "aws_glue_job" "api_to_postgres_etl" {
  name              = "api-to-postgres-etl-${random_string.suffix.result}"
  role_arn          = aws_iam_role.glue.arn
  glue_version      = "5.0"
  worker_type       = "G.1X"
  number_of_workers = 2
  timeout           = 60
  max_retries       = 0
  connections       = [aws_glue_connection.postgres.name]
  execution_class   = "STANDARD"

  command {
    name            = "glueetl"
    script_location = "s3://${aws_s3_bucket.data_pipeline.bucket}/scripts/api_to_postgres_etl.py"
    python_version  = "3"
  }

  default_arguments = {
    "--job-language"                    = "python"
    "--TempDir"                         = "s3://${aws_s3_bucket.data_pipeline.bucket}/temp/"
    "--enable-continuous-cloudwatch-log" = "true"
    "--enable-continuous-log-filter"     = "true"
    "--enable-metrics"                  = ""
    "--enable-auto-scaling"             = "true"
    "--additional-python-modules"       = "psycopg2-binary"
    "--output_path"                     = "s3://${aws_s3_bucket.data_pipeline.bucket}/output/"
    "--db_host"                         = aws_db_instance.postgres.address
    "--db_port"                         = tostring(aws_db_instance.postgres.port)
    "--db_name"                         = aws_db_instance.postgres.db_name
    "--db_user"                         = var.db_username
    "--db_password"                     = var.db_password
  }

  execution_property {
    max_concurrent_runs = 1
  }

  depends_on = [
    aws_s3_object.glue_test_script,
    aws_db_instance.postgres
  ]
}
