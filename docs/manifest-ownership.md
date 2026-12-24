# Flux移行時のマニフェスト所有権

最終確認日: 2026-09-07

この一覧は、どの定義をFluxの入力にできるかを示す。ここに記載したことは、
Fluxが現在そのリソースを所有していることを意味しない。PR #43は停止状態の
移行準備だった。bootstrapは別途適用済みで、2026-09-07の読み取り確認ではFluxの
4 controllerとrootが稼働している。PR #46のESO controller移行はReady確認まで完了済み。
Nextcloud は ESO に依存する設定とアプリの2パッケージに分けて同期する。
2026-12にシークレットの正本は1Password（`onepassword` ClusterSecretStore、vault `home-lab`）へ移行済み。GCP Secret Managerの`secret-store-provider`、Bitwarden SDK server、Secrets Store CSI DriverはGitから削除した。すべて`prune: false`のため、live側の残骸は手動で削除する。

## 分類

- `flux-managed`: Fluxでのreconciliationと実機Readyを確認済みの入力。
- `flux-candidate`: render結果とlive stateを比較したうえで、Fluxの
  `Kustomization`の管理下へ移せる宣言的な入力。
- `migration-pending`: 所有者、権限、またはHelmReleaseへの変換について、
  明示的なレビューがまだ必要なdesired configuration。
- `excluded`: 本番のreconciliation pathに入れてはならない診断用または
  テスト用のリソース。
- `generated`: controllerが生成する子リソース。Gitが所有するのはcontrollerの
  設定またはcustom resourceであり、生成された子リソースではない。

PVC、PV、namespace、CRD、privileged bindingは、初回移行時に
`prune: false`とし、削除の安全性を明示的にレビューする必要がある。

## リポジトリ内の定義

| パス | 分類 | 備考 |
| --- | --- | --- |
| `apps/dashboard/dashboard-ingress.yaml`, `dashboard-user-root.yaml`, `kustomization.yaml` | flux-candidate | DashboardのroutingとServiceAccount。 |
| `apps/dashboard/crb-user-root.yaml` | migration-pending | `cluster-admin`を付与する。reconciliationの前にleast privilegeへ置き換える。 |
| `apps/dashboard/helmfile.yaml` | migration-pending | Dashboard のみ手動管理。Kong と一括で適用しない。 |
| `clusters/home/packages/kong/` | flux-managed | 既存の `kong/kong` release とプロキシ IP を維持。Webhook の鍵は既存 Secret を再利用する。Dashboard 内蔵 Kong は対象外。 |
| `apps/immich/*.yaml`, `clusters/home/packages/immich/` | flux-managed | パッケージは既存のアプリ定義を直接参照する。ESO に依存し、静的 PV 3件は Retain、`prune`・`force` は無効。ML の `release` タグは再起動を伴うため別途固定する。 |
| `apps/audiobookshelf/` | flux-managed | 設定は `k8s-worker-node-2` のローカルディスク、ライブラリは NFS。どちらも静的 PV で Retain。 |
| `apps/mau-relay/`, `apps/taskschuter-mcp/` | flux-managed | Namespace・Deployment・Service が対象。非公開の ConfigMap と Secret は管理外。 |
| `apps/jellyfin/jellyfin-pvc.yaml`, `kustomization.yaml` | flux-candidate | 正本は `clusters/home/packages/jellyfin/pvc.yaml`。media claim と static PV。 |
| `apps/jellyfin/helmfile.yaml` | migration-pending | 正本は Flux HelmRelease。helmfile は Ready 後の別PRで archive する。 |
| `clusters/home/packages/jellyfin/*`, `clusters/home/flux-system/sync.yaml` | migration-pending | Jellyfin app-active package。外側Kustomizationと内側HelmReleaseは両方`suspend: false`、`prune: false`。chart `jellyfin` 3.2.0。既存 Helm release を `disableTakeOwnership: true` で adopt する。 |
| `apps/memos/chart/**`, `apps/memos/helmfile.yaml` | migration-pending | local chartはCIでlintとrenderを行っている。正本はFlux HelmRelease。helmfileはReady後の別PRでarchiveする。 |
| `clusters/home/packages/memos/*`, `clusters/home/flux-system/sync.yaml` | migration-pending | Memos app-active package。外側Kustomizationと内側HelmReleaseは両方`suspend: false`、`prune: false`。chartは`GitRepository/flux-system`の`./apps/memos/chart`。既存Helm releaseを`disableTakeOwnership: true`でadoptする。helmfile archiveはReady後の別PR。 |
| `apps/n8n/test-pvc.yaml`, `kustomization.yaml` | flux-candidate | ファイル名に反して、Helm releaseが参照するliveのn8n PVC 3個を定義している。正本は `clusters/home/packages/n8n/pvc.yaml`。 |
| `apps/n8n/helmfile.yaml` | migration-pending | 正本は Flux HelmRelease。helmfile は Ready 後の別PRで archive する。 |
| `clusters/home/packages/n8n/*`, `clusters/home/flux-system/sync.yaml` | migration-pending | n8n app-active package。外側Kustomizationと内側HelmReleaseは両方`suspend: false`、`prune: false`。chart は OCI `8gears` `n8n` 1.0.7。既存 Helm release を `disableTakeOwnership: true` で adopt する。 |
| `clusters/home/packages/nextcloud-config/` | flux-managed | ESO に依存し、既存の `nextcloud-db-secret` ExternalSecret のみを管理する。生成される Secret は ESO が管理する。 |
| `clusters/home/packages/nextcloud/` | flux-managed | `nextcloud-config` の Ready を待ち、既存の Helm release を管理する。 |
| `clusters/home/packages/hindsight/`, `apps/hindsight/values.yaml`, `apps/hindsight/runtime/` | flux-managed | HelmRelease は既存 values から生成する ConfigMap を参照。ESO と OAuth PVC は Kustomization、モデルキャッシュ PVC は Helm が管理する。アクセスゲートウェイは別管理。 |
| `apps/hindsight/database/` | flux-candidate | 専用の role、database、`hindsight-role-auth` ExternalSecret。手動適用で稼働中。 |
| `apps/wordpress/external-secret.yaml`, `wordpress-deployment.yaml`, `wordpress-pvc.yaml`, `kustomization.yaml` | flux-candidate | WordPress workloadの入力。現時点ではpackageからMySQLを意図的に除外している。 |
| `apps/wordpress/mysql-deployment.yaml` | migration-pending | Gitで追跡していたroot passwordは削除済み。credentialをrotateして検証するまで、暫定的なExternalSecret参照をreconciliationしてはならない。 |
| `clusters/home/packages/cert-manager/` | flux-managed | 既存の Helm release を管理する。6件の CRD は chart のテンプレートなので `values.crds.enabled: true` を維持する。旧 `middlewares/cert-manager/helmfile.yaml` を手動適用しない。 |
| `middlewares/couchdb/*.yaml` | flux-candidate | workload、PVC、ConfigMap、ExternalSecret、package Kustomization。 |
| `clusters/home/packages/eso-config/clustersecretstore.yaml` | migration-pending | `onepassword` ClusterSecretStoreのGit owner。ESO controllerのReadyを依存条件として有効化。`external-secrets/onepassword-sa-token`は手動作成でGitに取り込まない。 |
| `middlewares/grafana/grafana-external-secrets.yaml`, `kustomization.yaml` | flux-candidate | 正本は `clusters/home/packages/grafana/external-secret.yaml`。secret materialは外部に保持する。 |
| `middlewares/grafana/helmfile.yaml` | migration-pending | 正本は Flux HelmRelease。OTLP 名は live `gc-otlp-endpoint`。helmfile は Ready 後の別PRで archive する。 |
| `clusters/home/packages/grafana/*`, `clusters/home/flux-system/sync.yaml` | migration-pending | Grafana k8s-monitoring app-active。外側Kustomizationと内側HelmReleaseは両方`suspend: false`、`prune: false`。親 chart `k8s-monitoring` 3.5.3 のみ。既存 Helm release を `disableTakeOwnership: true` で adopt する。alloy 4本は Alloy CR の子で、alloy-operator が管理する。helmfile は Ready 後の別PRで archive する。 |
| `middlewares/metallb-native/*.yaml`, `clusters/home/packages/metallb/` | flux-managed | controller、speaker、IP プールと L2 広告を管理。Webhook Secret と変換用 CA は MetalLB が更新するため除外。既存の再起動日時は次回計画更新まで維持する。 |
| `middlewares/metrics-server/*.yaml`, `clusters/home/packages/metrics-server/` | flux-managed | 既存の Deployment、Service、ServiceAccount、RBAC、APIService のみを管理する。`kube-system` Namespace は対象外。 |
| `clusters/home/packages/nfs-subdir-external-provisioner/` | flux-managed | `nfs-client` は既存のパス規則と `archiveOnDelete: true` を維持。PV・PVC はパッケージ対象外。旧 `middlewares/nfs-subdir-external-provisioner/helmfile.yaml` を手動適用しない。 |
| `middlewares/pg-operator/**` | flux-candidate | operatorとBarman pluginの入力。生成されるresourceはGitの直接の入力ではない。 |
| `middlewares/pg/*.yaml` | flux-candidate | CloudNativePG custom resourceとExternalSecrets。以前inlineで定義していたapp-user Secretは、liveと一致するExternalSecret spec（2026-09-05時点で`Ready=True`、`SecretSynced`）に置き換えた。 |
| `middlewares/redis/helmfile.yaml` | migration-pending | render結果と比較してから変換する。以前あった空のYAML placeholderは削除済み。 |
| `pv/pv-md0.yaml`, `pv/kustomization.yaml` | flux-candidate | static PV。最初は削除保護と`prune: false`が必要。 |
| `pv/storageTest.yaml` | excluded | test Pod。liveには存在しない。 |
| `pv/test-pvc.yaml` | excluded | test PVCは現在もBoundのため、cleanupは別途storageの判断が必要。 |
| `clusters/home/flux-system/gotk-components.yaml` | bootstrap | Flux `v2.9.3`のCRD/controller/RBAC。生成物とupstream bytesのSHA256をpolicyで検証し、公式bundleの`cluster-admin`付与を含むcluster適用は別承認とする。 |
| `clusters/home/flux-system/gotk-sync.yaml` | bootstrap | public GitRepositoryとactive root Kustomization。rootは`flux-system/`だけをcomposeし、`packages/`を直接所有しない。 |
| `clusters/home/flux-system/sync.yaml` | flux-managed | パッケージの同期と依存関係を定義。全パッケージ `prune: false`。 |
| `clusters/home/packages/newspicks-to-reader/*`, `clusters/home/flux-system/sync.yaml` | migration-pending | newspicks-to-reader app-active package。新規 workload。外側Kustomizationは`suspend: false`、`prune: false`。raw Deployment 2本（ingest / fulltext）、PVC、ExternalSecret、Ingress。imageは`ghcr.io/tauto1127/newspicks-to-reader:0.1.0@sha256:917378f6244b9d8b15f41d3ed28319cd9155da2f62cc9ea1ca5e05b8b849b360`。GHCR private のため imagePullSecret と remote key 3 件が前提。 |
| `clusters/home/packages/eso-controller/helmrelease.yaml` | flux-managed | PR #46で移行済み。初回upgrade成功、Ready、chart artifact digest一致を確認済み。 |

すべてのraw `flux-candidate` packageには`kustomization.yaml`がある。Helm chartの
templateは`helm template`後にのみ検証し、raw Kubernetes YAMLとしてはparseしない。

これらのKustomizationはCI用のrender packageであり、最終的なFlux reconciliation
boundaryではない。後続の移行PRでは、controllerとCRDを依存するcustom resource
から分離し、`dependsOn`とhealth checkで順序を表現する。Dashboardのcluster-admin
bindingは意図的にpackageから除外している。

## 移行前のライブ差分とPR2のゲート

以下は2026-09-05に読み取り専用で確認した事項であり、PR1ではクラスターへ
適用していない。

- ESOのGit定義はPR #43から`clusters/home/packages/eso-controller/helmrelease.yaml`に存在し、PR #46で既存Helm release（chart `external-secrets-0.14.4`）のFlux管理への移行を完了した。2026-09-07の読み取り確認でもHelmReleaseはReadyだった。このPRはcontrollerを再度有効化するものではなく、既存の`ClusterSecretStore`だけをESO config packageでFlux管理へ移す。旧`middlewares/external-secrets-operator/helmfile.yaml`が管理していたのはESO本体ではなくSecrets Store CSI Driverである。
- Secrets Store CSI Driverは2026-12に使用Podがないことを確認して廃止した。
- Nextcloud は chart `9.1.3`、`35.0.2-apache` を維持する。旧 Helmfile は設定の一部しか含まないため使わない。認証情報は 1Password から同期する `nextcloud-db-secret` を参照し、chart が生成する `nextcloud-db` は使わない。Helm 4 の空の hooks 設定による再起動を防ぐため、既知のハッシュだけを従来値に変換する。hooks や chart の更新時は再レンダリングし、計画再起動時に変換を外す。
- Apache の `nextcloud-apache-tuning` は Nextcloud パッケージが管理する。更新時は外部 MySQL と NFS の復元手段、外部 Redis、Secret 参照を確認する。データと追加アプリは PVC ではなく NFS を直接マウントする。webroot は `emptyDir` のため、初期化コンテナのイメージと `custom.config.php` 内の DB スキーマバージョンにも注意する。
- `nextcloud-config` の Ready と Secret の同期を確認する。停止する場合は外側の Kustomization だけでなく、既に作成された HelmRelease も停止する。
- activationはCLI resumeではなく、外側Kustomizationと内側HelmReleaseを同一Git commitでfalseにする別PRで行う。activation PRマージ前のliveは既存Helm ownerのままで、成功後のdesired/runtime境界だけがFlux HelmReleaseになる。root reconciliationはGitのsuspend:trueを戻り先とする。特に、親Kustomizationが子Kustomizationを取り込む構造を自動検出で二重登録しない。controllers、CRDs、PVC/PV、Secret生成物、依存するカスタムリソースは境界と`dependsOn`を分け、初回は`prune: false`とする。

## Helm の差分検出

稼働中の HelmRelease は `driftDetection.mode: warn`。Helm の保存済みマニフェストと実環境の差分はイベントで報告し、差分検出による自動修復は行わない。`kubectl describe helmrelease -n <namespace> <name>` で確認する。

## アプリ復元時に別途必要な設定

`home-lab` の `flux-hindsight-gateway`、`flux-mau-relay`、`flux-taskschuter-mcp` は ESO が各アプリの名前空間に同期する。既存設定との一致を確認してから参照を切り替える。

Secret 本体や private overlay は公開リポジトリに含めない。mau-relay と taskschuter-mcp は復元時に namespace と下記の依存リソースを先に用意する。

| パス | 前提 |
| --- | --- |
| `apps/mau-relay/` | `mau-relay-config` ConfigMap と `mau-relay-token`、`mau-relay-tunnel` Secret を先に用意する。 |
| `apps/taskschuter-mcp/` | `taskschuter-mcp-config` ConfigMap と `taskschuter-mcp-ghcr`、`taskschuter-mcp-runtime`、`taskschuter-mcp-tunnel` Secret が必要。 |
| `apps/hindsight/runtime/` | `hindsight` namespace、ESO と `onepassword`、`nfs-client` が必要。既存の OAuth PVC とその内容を保持する。 |
| `apps/hindsight/database/` | 共有の `my-pgsql-cluster` と `onepassword` が必要。`apps/hindsight/runtime/` より先に適用する。既存 DB は `retain`。 |
| `apps/hindsight/oauth-proxy/` | Cloudflare Worker。Worker の secret 4件（`SESSION_SECRET`、`PROXY_SECRET`、`HINDSIGHT_API_TOKEN`、`ALLOWED_EMAIL`）は Cloudflare 側で設定する。 |
| `apps/hindsight/access-gateway/` | コードの ConfigMap は `kubectl create configmap -n hindsight hindsight-access-gateway-code-22m69fhf4t --from-file=gateway.cjs` で復元する。稼働中は Cloudflare 設定を直接指定しているが、公開定義では `hindsight-access-gateway` Secret の `CF_ACCESS_AUD`、`CF_ACCESS_ISS`、`CF_ACCESS_JWKS_URL` を参照する。適用前に作成すること。 |

## generated resource

次のlive objectをGitへ戻してはならない。

- Helm-generated Deployment、Service、release Secretなどの子resource
- External Secretsまたはcert-managerが生成するSecret
- CloudNativePGが生成するPod、Service、certificate
- MetalLB、Percona、その他のoperatorが生成するchild resource

## 現在のtreeから削除したもの

移行baselineでは、未使用のArgo CD bundleと、Gitで追跡していたlocal credential
artifactを削除した。Git historyには以前のvalueが残っているため、credentialのrotate
とhistory rewriteは別のsecurity operationとして扱う。
