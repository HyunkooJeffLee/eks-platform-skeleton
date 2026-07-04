output "cluster_name" {
  description = "EKS 클러스터 이름"
  value       = module.eks.cluster_name
}

output "cluster_endpoint" {
  description = "EKS API 서버 엔드포인트"
  value       = module.eks.cluster_endpoint
}

output "configure_kubectl" {
  description = "로컬 kubeconfig 갱신 명령"
  value       = "aws eks update-kubeconfig --region ${var.region} --name ${module.eks.cluster_name}"
}

# 아래 두 값은 Karpenter GitOps 구성에 그대로 들어간다.
# - node_iam_role_name  -> kubernetes/karpenter/ec2nodeclass.yaml 의 spec.role
# - queue_name          -> gitops/apps/karpenter.yaml 의 settings.interruptionQueue
output "karpenter_node_iam_role_name" {
  description = "EC2NodeClass.spec.role 에 넣을 Karpenter 노드 IAM 롤 이름"
  value       = module.karpenter.node_iam_role_name
}

output "karpenter_interruption_queue_name" {
  description = "Karpenter Helm values 의 settings.interruptionQueue 값(스팟 중단 처리 SQS)"
  value       = module.karpenter.queue_name
}
