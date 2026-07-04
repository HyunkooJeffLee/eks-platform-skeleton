# eks-platform-skeleton

> A production-shaped skeleton for running application workloads on AWS EKS: Terraform for the cluster, Karpenter for nodes, KEDA/HPA for pods, Argo CD for delivery, kube-prometheus-stack for observability.

## 설계 의도

- **관심사 분리.** 인프라(Terraform)와 애플리케이션/플랫폼 구성요소(GitOps)를 나눈다. Terraform은 되돌리기 어렵고 변경이 드문 것(VPC, 컨트롤 플레인, IAM)만 만들고, 자주 바뀌는 것(컨트롤러, 워크로드, 관측 설정)은 Argo CD가 Git에서 동기화한다.
- **노드는 선언적으로, 즉시.** 노드 그룹을 손으로 늘리는 대신 Karpenter가 스케줄 불가 파드에 맞춰 필요한 만큼만 프로비저닝한다. 스팟 우선 + 온디맨드 폴백, 계열·세대·코어 수를 넓게 열어 스팟 풀 다양성을 확보한다.
- **오토스케일링은 두 층.** 파드는 부하 지표(HPA CPU/메모리, KEDA 이벤트)로, 노드는 Karpenter로 각각 확장한다. 파드가 늘면 노드가 따라 붙고, 부하가 빠지면 노드 통합으로 비용을 회수한다.
- **부트스트랩 순환 회피.** Karpenter 컨트롤러 자신은 관리형 시스템 노드에서 돌린다. "노드를 만드는 주체가 노드에 의존하는" 교착을 없앤다.
- **권한은 최소로.** 컨트롤러 권한은 IRSA가 아니라 EKS Pod Identity로 부여한다. 노드는 IMDSv2 강제 + hop-limit 1로 파드의 크리덴셜 탈취 경로를 막는다.
- **모든 설정에 '왜'를 남긴다.** 각 파일의 주석은 값의 근거다. 값 자체보다 트레이드오프(비용 vs 가용성, 지연 vs 스로틀링)를 기록하는 데 무게를 뒀다.

이 저장소는 **바로 배포하는 완성품이 아니라 골격**이다. 계정 ID·도메인·ARN·인증서는 모두 플레이스홀더이며, 실제 사용 시 자기 환경 값으로 교체한다.

## 구조

```
terraform/    VPC + EKS(v20 모듈) + Karpenter IAM/SQS. 클러스터의 토대.
kubernetes/   클러스터에 직접 올라가는 매니페스트(참조/문서용).
  karpenter/    NodePool(karpenter.sh/v1), EC2NodeClass(karpenter.k8s.aws/v1)
  keda/         ScaledObject(keda.sh/v1alpha1, Prometheus 트리거)
  workload/     Deployment/Service, HPA(v2), Ingress(ALB), PDB(policy/v1)
gitops/       Argo CD app-of-apps + 플랫폼 구성요소 Application 들.
monitoring/   kube-prometheus-stack Helm values(관측 스택 설정).
```

## 배포 흐름(개념)

1. **Terraform apply** — VPC, EKS 컨트롤 플레인, 시스템 노드 그룹, Karpenter IAM/큐 생성.
2. **Argo CD 설치 후 app-of-apps 등록** — `gitops/app-of-apps.yaml` 하나만 적용하면 Karpenter·KEDA·kube-prometheus-stack이 따라 배포된다.
3. **Terraform 출력값을 GitOps에 반영** — `karpenter_node_iam_role_name`, `karpenter_interruption_queue_name`을 각각 `kubernetes/karpenter/ec2nodeclass.yaml`, `gitops/apps/karpenter.yaml`의 플레이스홀더에 넣는다.
4. **워크로드 배포** — `kubernetes/workload/`의 매니페스트(또는 각자의 앱 리포)를 Argo CD로 동기화.

각 디렉터리의 `README.md`에 세부 사항과 검증 방법을 적어 두었다.

## API 버전(고정)

| 리소스 | apiVersion |
|---|---|
| Karpenter NodePool | `karpenter.sh/v1` |
| Karpenter EC2NodeClass | `karpenter.k8s.aws/v1` |
| KEDA ScaledObject | `keda.sh/v1alpha1` |
| Argo CD Application | `argoproj.io/v1alpha1` |
| HPA | `autoscaling/v2` |
| PDB | `policy/v1` |

## 주의

- 민감정보는 커밋하지 않는다. 계정 ID는 `111122223333`, 도메인은 `example.com`, ARN·인증서는 플레이스홀더다.
- Helm 차트 `targetRevision`은 예시 고정값이다. 실제로는 Renovate 등으로 최신 stable을 추적한다.
