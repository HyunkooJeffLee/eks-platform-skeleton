data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  # AZ 3개 고정: 컨트롤 플레인 HA와 스팟 용량 다양성을 동시에 확보한다.
  azs = slice(data.aws_availability_zones.available.names, 0, 3)
}

################################################################################
# VPC
################################################################################

module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 5.13"

  name = "${var.cluster_name}-vpc"
  cidr = var.vpc_cidr
  azs  = local.azs

  # 프라이빗을 /19로 크게(노드·파드 IP 고갈 예방), 퍼블릭은 /24(NAT·LB용)로 작게.
  # 프라이빗 /19 3개는 netnum 0~95(/24 환산)을 차지하므로, 퍼블릭은 100번대로 띄워
  # 대역이 겹치지 않게 한다(10.0.100.0/24, 10.0.101.0/24, 10.0.102.0/24).
  private_subnets = [for k, v in local.azs : cidrsubnet(var.vpc_cidr, 3, k)]
  public_subnets  = [for k, v in local.azs : cidrsubnet(var.vpc_cidr, 8, k + 100)]

  enable_nat_gateway = true
  single_nat_gateway = true # 비용 절감용. 상시 가용성이 필요하면 AZ별 NAT로 전환.

  # 서브넷 자동 발견 태그.
  public_subnet_tags = {
    "kubernetes.io/role/elb" = 1 # 인터넷 향 ALB/NLB
  }
  private_subnet_tags = {
    "kubernetes.io/role/internal-elb" = 1 # 내부 LB
    # Karpenter가 노드를 배치할 서브넷을 이 태그로 찾는다.
    "karpenter.sh/discovery" = var.cluster_name
  }
}

################################################################################
# EKS 컨트롤 플레인 + 시스템 노드 그룹
################################################################################

module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "~> 20.31"

  cluster_name    = var.cluster_name
  cluster_version = var.cluster_version

  # 퍼블릭 엔드포인트는 열되, 운영에서는 public_access_cidrs로 좁히는 것을 전제.
  cluster_endpoint_public_access = true

  # 접근 제어는 access entry(API) 방식. aws-auth ConfigMap 수기 편집을 없앤다.
  # apply를 실행한 주체에게 클러스터 관리자 권한을 access entry로 부여.
  enable_cluster_creator_admin_permissions = true

  # 핵심 애드온. vpc-cni는 노드가 뜨기 전에 준비돼야 하므로 before_compute로 순서 보장.
  cluster_addons = {
    coredns                = {}
    kube-proxy             = {}
    eks-pod-identity-agent = {} # Karpenter 등 컨트롤러 권한을 Pod Identity로 부여
    vpc-cni = {
      before_compute = true
    }
  }

  vpc_id                   = module.vpc.vpc_id
  subnet_ids               = module.vpc.private_subnets
  control_plane_subnet_ids = module.vpc.private_subnets

  # Karpenter가 노드에 붙일 보안그룹을 이 태그로 발견한다.
  node_security_group_tags = {
    "karpenter.sh/discovery" = var.cluster_name
  }

  # 최소 시스템 노드 그룹: Karpenter 컨트롤러 자신이 여기서 돌아야
  # "노드를 만드는 주체가 노드에 의존하는" 순환 부트스트랩 문제를 피한다.
  eks_managed_node_groups = {
    system = {
      instance_types = ["m6i.large"]
      min_size       = 2
      max_size       = 3
      desired_size   = 2

      labels = {
        "workload-type" = "system"
      }
    }
  }

  tags = var.tags
}

################################################################################
# Karpenter 지원 리소스(컨트롤러 IAM 롤 + 노드 IAM 롤/인스턴스 프로파일 + SQS 중단 큐)
# 컨트롤러/CRD 자체는 GitOps(Argo CD)로 설치한다. 여기서는 IAM·큐만 만든다.
################################################################################

module "karpenter" {
  source  = "terraform-aws-modules/eks/aws//modules/karpenter"
  version = "~> 20.31"

  cluster_name = module.eks.cluster_name

  # EKS Pod Identity로 컨트롤러에 권한 부여(IRSA 대비 신규 클러스터 권장).
  # 기본 대상은 kube-system 네임스페이스의 karpenter 서비스 어카운트.
  create_pod_identity_association = true

  # 노드에서 SSM 세션 매니저 접근 허용(SSH 키·베스천 없이 디버깅).
  node_iam_role_additional_policies = {
    AmazonSSMManagedInstanceCore = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
  }

  tags = var.tags
}
