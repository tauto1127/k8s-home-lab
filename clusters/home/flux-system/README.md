# home Flux bootstrap boundary

このdirectoryは、Flux `v2.10.2`のbootstrapとworkload activationに使うGit入力である。bootstrap未適用のclusterでは、このrepositoryのmergeだけでFluxは起動しない。一方、既存Fluxのcontrollerとroot KustomizationがReadyなclusterでは、activation commitのmergeをrootが通常reconcileするため、CLI `flux resume`は使わない。

root Kustomization `flux-system/flux-system`は`./clusters/home`を`prune: false`でreconcileする。`clusters/home/kustomization.yaml`が参照するのは`flux-system/`だけであり、`packages/`を直接renderしない。bootstrap直後の初期境界では4つのpackage Kustomizationを`suspend: true`、`prune: false`で作成する。現在のcumulative activation desiredではESO controller、ESO config、CSIが`suspend: false`、Nextcloudだけが`suspend: true`である。CSIの外側はESO configに依存し、内側HelmReleaseは`kube-system`の既存releaseを対象とする。Nextcloudは外側Kustomizationと内側HelmReleaseの両方で`flux.takutk.com/activation-blocked: "true"`を維持する。

## 固定した生成物

- Flux release: `v2.10.2`
- Release: <https://github.com/fluxcd/flux2/releases/tag/v2.10.2>
- Upstream `install.yaml`: <https://github.com/fluxcd/flux2/releases/download/v2.10.2/install.yaml>
- Upstream `install.yaml` SHA256: `428a968ef6b2bcb3c2b9b99ec03add8cf2384374c2df3fedb2e8c32e3c8fc374`
- Generated `gotk-components.yaml` SHA256: `9ad65e778a03b1b3ab7c103659923ba1fbbd9c88fc3a3094bf9272baa6c41ba0`
- CRD schema archive: <https://github.com/fluxcd/flux2/releases/download/v2.10.2/crd-schemas.tar.gz>
- CRD schema archive SHA256: `7bebdc9ede9e64ab06b36e87ea3b9cae7f4f7841680e8c5853db9845b127dccb`

`gotk-components.yaml`は、repository-pinned CLIを使う次のコマンドの出力である。

```bash
aqua exec -- flux install \
  --version=v2.10.2 \
  --components=source-controller,kustomize-controller,helm-controller,notification-controller \
  --namespace=flux-system \
  --export > clusters/home/flux-system/gotk-components.yaml
```

`gotk-sync.yaml`は次の2コマンドの`--export`出力を順番に連結したもので、credentialを含まない。

```bash
aqua exec -- flux create source git flux-system \
  --namespace=flux-system \
  --url=https://github.com/tauto1127/k8s-home-lab \
  --branch=main \
  --interval=1m \
  --export

aqua exec -- flux create kustomization flux-system \
  --namespace=flux-system \
  --source=GitRepository/flux-system \
  --path=./clusters/home \
  --prune=false \
  --interval=10m \
  --export
```

version、artifact URL/checksum、controller image、bootstrap source/root、offline schema inventoryは`.github/manifest-policy.yaml`と`scripts/validate-flux-ownership.rb`がfail-closedで検証する。validatorは固定HTTPS URLからupstream artifactを取得して記録したSHA256と照合し、repository-pinned Flux CLIで上記コマンドを再実行して`gotk-components.yaml`をbyte比較する。適用手順と停止条件は`docs/flux-bootstrap-runbook.md`を参照する。

## Activation boundary

bootstrap適用後もworkload activationは別PRと別承認で行う。公式bundleの`cluster-admin`付与はbootstrap承認時に明示確認し、workload activation前にはmulti-tenancy lockdown採用かsingle-tenant前提での継続を別レビューする。順序はESO controller → ESO config → CSIで、Nextcloudは完全なHelm values/render/adoption parityとSecret適用phaseの安全な設計が独立に証明されるまで対象外である。`activation-blocked` annotation自体をFluxは解釈しないため、CLI resumeや手動unsuspendは禁止する。activationの詳細は`docs/flux-pr2-activation-runbook.md`を参照する。
