terraform {
  # 모듈(EKS v20)이 요구하는 하한을 만족하는 선에서 고정.
  required_version = ">= 1.5.7"

  required_providers {
    aws = {
      source = "hashicorp/aws"
      # EKS v20 모듈이 access entry/pod identity를 쓰므로 최신 5.x 계열로 고정.
      version = "~> 5.79"
    }
  }

  # 원격 상태: S3 + DynamoDB(또는 S3 native lock)로 팀/CI 간 상태 충돌을 막는다.
  # 값은 환경마다 다르므로 주석으로 남기고 `terraform init -backend-config=...`로 주입한다.
  # backend "s3" {
  #   bucket       = "REPLACE_ME-terraform-state"
  #   key          = "eks-platform/terraform.tfstate"
  #   region       = "ap-northeast-2"
  #   encrypt      = true
  #   use_lockfile = true # S3 native locking (Terraform 1.10+; DynamoDB 대체)
  # }
}

provider "aws" {
  region = var.region

  default_tags {
    tags = var.tags
  }
}
