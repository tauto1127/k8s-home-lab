# CrowdSec 自宅サーバー導入 — TODO / 引き継ぎメモ

最終更新: 2026-11-11
状態: **Phase 1 完了（検知＋Discord通知が稼働中）**

---

## 現在の構成（稼働中）

| 項目 | 値 |
|---|---|
| LXC | **101 `crowdsec`**（Proxmox、Debian 12、1core/512MB/2GB、unprivileged、自動起動ON） |
| IP | `192.168.11.154`（DHCP。固定化は未実施） |
| CrowdSec | v1.8.2-debian-pragmatic-amd64 |
| モード | **検知のみ**（bouncer無し＝遮断しない） |
| 監視対象 | CT100 ReverseProxy の nginx access.log |
| 通知先 | Discord Webhook（`Captain Hook`） |
| Console | 未登録 |

### ログ経路

```
CT100 nginx access.log
  → rsyslog imfile (Tag="nginx")
  → UDP 514
  → CT101 rsyslog（template %msg% でプレフィックス除去）
  → /var/log/nginx-access.log
  → CrowdSec (acquis type: nginx)
  → シナリオ判定
  → profiles.yaml: default_ip_remediation → discord_default
  → Discord
```

実測遅延 **約0.6秒**。CT100への負荷はCPU 0.0% / RSS 5.2MB。

### 主要ファイル（CT101内）

| パス | 内容 |
|---|---|
| `/etc/crowdsec/acquis.yaml` | `type: nginx`、`/var/log/nginx-access.log` |
| `/etc/crowdsec/notifications/discord.yaml` | Discord通知（`format: >-` が必須） |
| `/etc/crowdsec/discord-webhook.url` | Webhook URL（0600、root のみ） |
| `/etc/crowdsec/profiles.yaml` | `notifications: - discord_default` |
| `/etc/rsyslog.d/30-nginx-access.conf` | UDP 514 受信＋`%msg%`テンプレート |

### 主要ファイル（CT100内）

| パス | 内容 |
|---|---|
| `/etc/rsyslog.d/30-crowdsec.conf` | imfile で access.log を読み UDP 転送 |

### スクリプト置き場

`~/k8s-home-lab/apps/crowdsec/` に構築・検証用スクリプト一式。

---

## 完了済み（Phase 0–1）

- [x] Phase 0: リソース・ログ棚卸し、既存構成の調査
- [x] LXC 101 作成（Debian 12、unprivileged）
- [x] CrowdSec v1.8.2 インストール
- [x] CT100 → CT101 ログ転送（rsyslog UDP 514）
- [x] nginx パーサー適用（`crowdsecurity/nginx`）
- [x] シナリオ発火確認（http-probing / http-admin-interface-probing / http-technology-probing）
- [x] Discord Webhook 通知の実受信確認
- [x] whitelist 復元・テストデータ削除

---

## TODO

### 優先度：高

- [ ] **CT101 の IP を固定化**
  - 現在 DHCP（`192.168.11.154`）。リース変更でログ転送が止まるリスク
  - Proxmox の `pct set 101 -net0 ...ip=192.168.11.154/24,gw=...` か DHCP 予約
  - **CT100 の rsyslog 設定も同時に更新が必要**

- [ ] **Proxmox 本体の SSH ログを追加**
  - `journalctl -u ssh` を CT101 へ転送
  - ブルートフォース検知（`crowdsecurity/sshd`）
  - 方法：Proxmox ホストの rsyslog から UDP 転送、または CT101 から SSH で `journalctl -f` を読む
  - **注意**：ホスト側の rsyslog 設定変更は Proxmox 全体に影響するため要承認

- [ ] **1〜2週間の誤検知観察**
  - Discord に何が届くか記録
  - 誤検知が多いシナリオは whitelist で除外

### 優先度：中

- [ ] **Cloudflare Tunnel 公開経路の棚卸し**
  - 現在 56 ingress rules
  - どのドメインが外部公開されているか、攻撃面の把握
  - 非 Cloudflare 経路（直接公開ポート）の有無確認

- [ ] **UDP → TCP 転送の検討**
  - UDP 514 はパケットロス時にログが欠ける
  - 攻撃集中時に取りこぼす可能性
  - `@@`（TCP）に変えるか判断

- [ ] **CrowdSec Console 登録の検討**
  - 送信情報を確認した上で判断（未着手）
  - 現状は未登録で問題なし

### 優先度：低 / 別プロジェクト

- [ ] **自動遮断（bouncer）導入**
  - 別プロジェクト扱い
  - 誤検知観察後に、高確度シナリオのみ対象
  - 対象・例外・解除方法を提示して別途承認

- [ ] **監視対象の拡大**
  - Kubernetes ingress
  - OpenWrt
  - 他 VM/LXC
  - ※全VM導入は前提としない。入口ごとに判断

- [ ] **CrowdSec メモリ増加の監視**
  - 現在 158MB / 512MB（30%）
  - バケット増加でメモリ使用量が増える可能性
  - 必要なら 1GB に増設

---

## ハマりどころ（再構築時用）

1. **バインドマウント不可**
   CT100 の rootfs は LVM thin で読み取り専用マウントできない → rsyslog 転送を採用

2. **rsyslog の Tag と filter は両方直す**
   `Tag="nginx"` に変えたら `if $programname == 'nginx'` も直す。片方だけだと転送されない

3. **syslog プレフィックスを除去する**
   nginx パーサーは行頭マッチなので、`template(name="rawmsg" ... string="%msg%\n")` で本文のみ出力する

4. **Discord の `format` は `>-` を使う**
   `format: |` だと末尾改行が入り、Discord が **HTTP 400** を返す。`got response` は出るので気づきにくい

5. **profiles.yaml のインデント**
   `notifications:` のインデントを間違えると CrowdSec が起動しない（`value is not allowed in this context`）

6. **whitelist を一時無効化する方法**
   - ❌ ファイルを空にする → YAML スキーマエラーで起動不能
   - ❌ `cscli collections disable` → v1.8.2 に存在しない
   - ✅ `cscli parsers remove crowdsecurity/whitelists` → 戻すとき `install --force`
   - ⚠️ whitelist ファイルは hub へのシンボリックリンク。バックアップは `cp -a` では実体を守れない

7. **テスト時の注意**
   LAN 内 IP からスキャンしても whitelist で除外される。検知テストには whitelist の一時削除が必要

---

## 確認コマンド

```bash
# Proxmox ホストから
ssh root@192.168.11.9 'pct exec 101 -- bash -c "systemctl is-active crowdsec"'

# アラート・判定
ssh root@192.168.11.9 'pct exec 101 -- bash -c "cscli alerts list; cscli decisions list"'

# パイプライン健全性
ssh root@192.168.11.9 'pct exec 101 -- bash -c "cscli metrics"'

# 通知プラグインの状態
ssh root@192.168.11.9 'pct exec 101 -- bash -c "cscli notifications list"'

# 通知テスト（ダミーアラート）
ssh root@192.168.11.9 'pct exec 101 -- bash -c "cscli notifications test discord_default"'
```

---

## 未検証・注意事項

- **Discord Webhook URL は秘密情報**。`/etc/crowdsec/discord-webhook.url`（0600）に保存。漏れたら Discord 側で再生成
- **CT101 は DHCP**。IP 変更でログ転送が止まる
- **Proxmox ホストの SSH ログは未収集**。現状ホストへのブルートフォースは検知できない
- **UDP 転送のため取りこぼし可能性あり**
- **bouncer 未導入**のため遮断は行わない（意図通り）
