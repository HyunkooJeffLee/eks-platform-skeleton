# monitoring

kube-prometheus-stack(Prometheus + Alertmanager + Grafana + Prometheus Operator)의 Helm values.

이 파일은 `gitops/apps/kube-prometheus-stack.yaml`이 multi-source로 참조한다.
차트는 Helm 리포에서, 값은 이 파일에서 가져와 관측 설정을 코드로 관리한다.

## 설계 포인트

- **셀렉터 개방.** `serviceMonitorSelectorNilUsesHelmValues: false` 등으로 차트 밖에서 만든 ServiceMonitor/PodMonitor/PrometheusRule도 수집한다. 워크로드 리포가 자기 관측 설정을 소유할 수 있게 한다.
- **영속 스토리지.** Prometheus/Alertmanager/Grafana 모두 EBS gp3 PVC로 데이터를 보존한다. 재시작·재스케줄에도 지표/대시보드가 유지된다.
- **리텐션은 트레이드오프.** 로컬 15d/40GB로 잡았다. 장기 보관은 원격 쓰기(AMP/Thanos)로 분리하는 것을 전제한다.
- **비밀은 밖에서.** Grafana 관리자 비밀번호를 values에 두지 않는다(`admin.existingSecret`). External Secrets/SSM 또는 OIDC SSO로 주입한다.
- **노이즈 억제.** EKS에서 스크레이프가 실패하기 쉬운 `kubeProxy`는 꺼서 불필요한 target-down 알림을 줄였다.

## 검증

```bash
python3 -c "import yaml; yaml.safe_load(open('kube-prometheus-stack.values.yaml'))"

# 차트에 실제로 적용해 렌더링까지 확인(네트워크 필요):
helm template kps prometheus-community/kube-prometheus-stack \
  -f kube-prometheus-stack.values.yaml >/dev/null
```

## 교체 필요

- `grafana.admin.existingSecret` → 실제로 생성한 시크릿 이름.
- `storageClassName: gp3` → 클러스터에 gp3 StorageClass가 존재해야 한다(EBS CSI 드라이버 + StorageClass 정의).
