# gitops

Argo CD **app-of-apps** 패턴으로 플랫폼 구성요소를 선언적으로 배포한다.

## 왜 app-of-apps

- **단일 진입점.** 부트스트랩 시 `app-of-apps.yaml` 하나만 등록하면 `apps/` 아래 Application들이 따라 배포된다.
- **구성요소 목록이 곧 코드.** 무엇이 설치돼 있는지가 `gitops/apps/` 디렉터리로 드러난다. 추가/제거가 PR로 이뤄지고 `prune: true`로 Git과 클러스터가 항상 일치한다.
- **drift 자동 교정.** `selfHeal: true`로 수동 변경을 Git 상태로 되돌린다.

## 구성

| 파일 | 대상 | 소스 |
|---|---|---|
| `app-of-apps.yaml` | 루트 Application | 이 리포 `gitops/apps` |
| `apps/karpenter.yaml` | Karpenter 컨트롤러 | OCI 차트 `public.ecr.aws/karpenter` |
| `apps/keda.yaml` | KEDA | `kedacore.github.io/charts` |
| `apps/kube-prometheus-stack.yaml` | 관측 스택 | prometheus-community 차트 + 이 리포의 values(multi-source) |

## 설계 포인트

- **multi-source values.** `kube-prometheus-stack.yaml`은 차트는 Helm 리포에서, values는 이 Git 리포(`monitoring/`)에서 가져온다(`$values` ref). 관측 설정을 코드 리뷰 대상으로 만든다.
- **ServerSideApply.** Karpenter/Prometheus Operator의 CRD는 매우 커서 client-side apply의 annotation 크기 한계에 걸린다. `ServerSideApply=true`로 회피한다.
- **네임스페이스 정합성.** Karpenter는 `kube-system`에 설치한다 — Terraform Pod Identity association의 기본 대상 네임스페이스와 맞춘다.

## 알아둘 점

- **CRD 순서.** 일부 환경에서는 Karpenter/Prometheus CRD를 별도 sync wave 또는 별도 Application(예: `karpenter-crd` 차트)으로 먼저 적용하는 편이 안전하다. 스켈레톤에서는 `ServerSideApply`로 단순화했다.
- **repoURL 플레이스홀더.** `https://github.com/example-org/eks-platform-skeleton.git`는 예시다. 실제 리포 URL로 교체한다.
- **Application 프로젝트.** 모두 `default` 프로젝트를 쓴다. 운영에서는 AppProject로 소스 리포·대상 네임스페이스를 제한한다.
