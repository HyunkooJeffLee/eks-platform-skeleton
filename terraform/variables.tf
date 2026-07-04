variable "region" {
  description = "클러스터를 배포할 AWS 리전"
  type        = string
  default     = "ap-northeast-2"
}

variable "cluster_name" {
  description = "EKS 클러스터 이름. Karpenter 서브넷/보안그룹 디스커버리 태그 값으로도 재사용된다."
  type        = string
  default     = "platform-eks"
}

variable "cluster_version" {
  description = "EKS 컨트롤 플레인 버전"
  type        = string
  default     = "1.33"
}

variable "vpc_cidr" {
  description = "VPC CIDR. /16이면 서브넷 분할과 파드 IP 확보에 여유가 있다."
  type        = string
  default     = "10.0.0.0/16"
}

variable "tags" {
  description = "모든 리소스에 공통 적용할 태그(provider default_tags로도 전파)"
  type        = map(string)
  default = {
    Project   = "eks-platform-skeleton"
    ManagedBy = "terraform"
  }
}
