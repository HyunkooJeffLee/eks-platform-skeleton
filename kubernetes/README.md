# kubernetes

클러스터에 직접 올라가는 매니페스트. 실제 운영에서는 이들도 Argo CD로 동기화하지만,
여기서는 각 리소스의 스키마와 설계 의도를 명확히 보여주기 위해 원본으로 둔다.

## 디렉터리

| 경로 | 리소스 | apiVersion |
|---|---|---|
| `karpenter/nodepool.yaml` | NodePool | `karpenter.sh/v1` |
| `karpenter/ec2nodeclass.yaml` | EC2NodeClass | `karpenter.k8s.aws/v1` |
| `keda/scaledobject.yaml` | ScaledObject | `keda.sh/v1alpha1` |
| `workload/deployment.yaml` | Deployment + Service | `apps/v1`, `v1` |
| `workload/hpa.yaml` | HorizontalPodAutoscaler | `autoscaling/v2` |
| `workload/ingress.yaml` | Ingress(ALB) | `networking.k8s.io/v1` |
| `workload/pdb.yaml` | PodDisruptionBudget | `policy/v1` |

## 설계 포인트

- **Karpenter v1 스키마.** NodePool의 `nodeClassRef`는 v1부터 `apiVersion`이 아니라 `group`을 쓴다. EC2NodeClass는 `amiSelectorTerms`가 필수이며 `alias: al2023@latest`로 AMI 계열을 지정한다.
- **노드 교체 정책.** `expireAfter: 720h`로 30일마다 노드를 새 AMI로 교체(패치 drift 방지), `terminationGracePeriod`로 드레이닝 무한 대기를 차단한다.
- **오토스케일러는 워크로드당 하나.** `web-api`는 HPA(CPU/메모리), `checkout-consumer`는 KEDA(이벤트)를 쓴다. KEDA가 내부적으로 HPA를 만들기 때문에 한 Deployment에 둘을 겹치지 않는다.
- **PDB와 통합의 균형.** `maxUnavailable: 1`로 통합·드레이닝이 항상 진행될 여지를 남긴다. `minAvailable`을 레플리카 수와 같게 두면 노드 통합이 영원히 막힌다.
- **워크로드 하드닝.** requests/limits, 3종 프로브(readiness/liveness/startup), 비루트·읽기전용 루트FS·캡 제거, AZ/노드 분산(topologySpreadConstraints)을 기본값으로 담았다.

## 검증

```bash
# 스키마 없이 문법만:
python3 -c "import yaml,sys; [list(yaml.safe_load_all(open(f))) for f in sys.argv[1:]]" \
  karpenter/*.yaml keda/*.yaml workload/*.yaml

# CRD 포함 스키마 검증(설치돼 있으면):
kubeconform -strict -ignore-missing-schemas \
  -schema-location default \
  -schema-location 'https://raw.githubusercontent.com/datreeio/CRDs-catalog/main/{{.Group}}/{{.ResourceKind}}_{{.ResourceAPIVersion}}.json' \
  karpenter/ keda/ workload/
```

## 플레이스홀더 교체

- `ec2nodeclass.yaml`의 `role`, `subnet/securityGroupSelectorTerms` 태그 값 → 실제 클러스터명.
- `ingress.yaml`의 `certificate-arn`, `host` → 실제 ACM ARN, 도메인.
