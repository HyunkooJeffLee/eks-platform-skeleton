# terraform

VPC, EKS 컨트롤 플레인, Karpenter 지원 리소스(IAM 롤·인스턴스 프로파일·SQS 중단 큐)를 만든다.

## 왜 이렇게 나눴나

- **되돌리기 어려운 것만 Terraform.** VPC·컨트롤 플레인·IAM은 변경이 드물고 실수 비용이 크다. 자주 바뀌는 컨트롤러/워크로드는 GitOps로 뺐다.
- **접근 제어는 access entry(API).** `aws-auth` ConfigMap 수기 편집을 없애 EKS v20의 access entry 방식으로 통일했다(`enable_cluster_creator_admin_permissions`).
- **Karpenter 권한은 Pod Identity.** IRSA(OIDC) 대신 `create_pod_identity_association = true`로 부여한다. 신규 클러스터 권장 경로이며 롤 신뢰정책이 단순하다.
- **컨트롤러/CRD는 여기서 설치하지 않는다.** Terraform은 IAM·큐만 만들고, Karpenter 컨트롤러는 Argo CD(`gitops/apps/karpenter.yaml`)가 설치한다.

## 구성 파일

| 파일 | 역할 |
|---|---|
| `versions.tf` | Terraform/프로바이더 버전 고정, S3 백엔드 주석 |
| `variables.tf` | 리전·클러스터명·버전·CIDR·태그 입력 |
| `main.tf` | VPC + EKS(`~> 20.31`) + Karpenter 서브모듈 |
| `outputs.tf` | kubeconfig 명령, Karpenter 노드 롤/큐 이름 |
| `terraform.tfvars.example` | 변수 값 예시 |

## 사용

```bash
cp terraform.tfvars.example terraform.tfvars   # 값 수정
terraform init      # 백엔드 사용 시: -backend-config=...
terraform plan
terraform apply

# 배포 후: kubeconfig 갱신
$(terraform output -raw configure_kubectl)

# GitOps에 넣을 값 확인
terraform output karpenter_node_iam_role_name
terraform output karpenter_interruption_queue_name
```

## 검증

- `terraform fmt -check` — 포맷 확인.
- `terraform validate` — 문법/참조 검증(프로바이더 다운로드 위해 `terraform init` 필요, 자격 증명은 불필요).
- 원격 상태(S3 백엔드)는 `versions.tf`에 주석으로 있다. 팀/CI 사용 시 주석을 풀고 버킷·리전을 채운다.

## 알아둘 점

- `single_nat_gateway = true`는 비용 절감용이다. 상시 가용성이 필요하면 AZ별 NAT로 전환한다.
- `cluster_endpoint_public_access = true`는 관리 편의를 위한 것이다. 운영에서는 `cluster_endpoint_public_access_cidrs`로 접근 소스를 좁힌다.
- EKS 모듈은 `~> 20.31`로 고정했다. v21로 올릴 때는 업그레이드 가이드의 파괴적 변경을 먼저 확인한다.
