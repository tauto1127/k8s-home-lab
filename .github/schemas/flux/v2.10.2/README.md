# Flux v2.10.2 offline schemas

`v1.36.0-standalone-strict/`のJSONはFlux `v2.10.2` release asset `crd-schemas.tar.gz`から、現在Gitで使用する`GitRepository`、`Kustomization`、`HelmRepository`、`HelmRelease`と共通definitionsだけを抽出したもの。

- Source: <https://github.com/fluxcd/flux2/releases/download/v2.10.2/crd-schemas.tar.gz>
- Archive SHA256: `7bebdc9ede9e64ab06b36e87ea3b9cae7f4f7841680e8c5853db9845b127dccb`
- Kubeconform Kubernetes schema directory: `v1.36.0-standalone-strict`

各JSONのSHA256と完全なfile inventoryは`.github/manifest-policy.yaml`で固定する。`scripts/validate-flux-ownership.rb`は固定URLのarchiveを実取得してarchive SHA256を確認し、選択した各JSONをメモリ上で展開したupstream bytesとbyte比較する。これはFlux CRのoffline schema検証を提供するが、admission webhook、controller runtime、live API server compatibilityを証明するものではない。
