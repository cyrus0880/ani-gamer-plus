# aniGamerPlus 部署（Podman Compose + GitHub Actions 多架構打包）

巴哈姆特動畫瘋自動下載工具：[miyouzi/aniGamerPlus](https://github.com/miyouzi/aniGamerPlus)

> 📖 **上游官方說明（原作者 README 原文）→ [UPSTREAM-README.md](UPSTREAM-README.md)**
> 內容包含完整 `config.json` 每個欄位說明、命令行參數、`sn_list.txt` 格式、
> `aniGamer.db` 欄位、Cookie / ja3 / akamai 指紋設定、代理與 FTP 上傳等。
> 本檔案只講「這個 repo 的 Podman + CI 部署方式」。

本專案 = 部署設定（compose / 設定檔）+ 自製 Dockerfile + GitHub Actions 自動打包，
產出 **linux/amd64 + linux/arm64** 兩種架構的映像（官方 `tonypepe/anigamerplus` 只有 amd64，
在 arm64 機器上會 `no image found in image index for architecture arm64`）。

## 目錄結構

```
.
├── compose.yaml                  # Podman Compose 定義
├── Dockerfile                    # 本專案映像（ffmpeg + 無需編譯器的 pip 依賴）
├── docker-entrypoint.sh          # 啟動時生成設定檔 + symlink 到 /app/data
├── scripts/update-upstream.sh    # 取得/更新上游原始碼到 aniGamerPlus-src/
├── UPSTREAM-README.md            # 上游原作者 README 原文快照（完整功能／config 說明）
├── config.example.json           # 參考用（容器實際用官方 config-sample.json 生成）
├── data/                         # ★ 唯一的持久化目錄（bind mount，不進版控）
└── .github/workflows/build-image.yml  # CI：多架構打包並推到 GHCR
```

### data/ 內容（首次啟動自動生成）

compose 只掛一個目錄 `./data:/app/data`，容器內的程式路徑由 entrypoint 用 symlink 接回來：

| 檔案 / 目錄 | 來源 | 說明 |
| --- | --- | --- |
| `config.json` | 官方 `config-sample.json` | 自動把 `dashboard.host` 改為 `0.0.0.0`、`bangumi_dir`/`temp_dir` 留空 |
| `cookie.txt` | 空檔案 | 需要 1080P 時自行貼入 |
| `sn_list.txt` | 官方 `sn_list-sample.txt` | 番劇清單 |
| `aniGamer.db` | 空檔案 | 首次啟動自動建表 |
| `bangumi/` | 自動建立 | 下載的影片 |
| `logs/`、`temp/` | 自動建立 | 日誌與下載暫存 |

> 為什麼是 `/app/data` 而不是 `/app`：`/app` 是程式碼目錄，直接掛上去會蓋掉程式本身；
> 掛 `/app/data` 再由 entrypoint 建 symlink，效果等同「所有資料都在一個資料夾」。

## 本機部署

```bash
cd /mnt/linux_share/storage/Users/currentUser/Documents/Container/serv-ani-gamer-plus

# 啟動（預設直接拉 CI 打包好的 GHCR 映像；data/ 內的設定檔會自動生成）
podman-compose up -d

# 或：用本機原始碼自行建置（先抓上游原始碼）
./scripts/update-upstream.sh
ANIGAMER_IMAGE=localhost/anigamerplus:latest podman-compose up -d --build

# 狀態 / 日誌 / 重啟 / 停止
podman-compose ps
podman-compose logs -f
podman-compose restart
podman-compose down
```

Dashboard：<http://<本機IP>:5000>（本機目前是 <http://172.16.105.2:5000>）

### 改用 CI 打包好的映像

映像位置：`ghcr.io/cyrus0880/ani-gamer-plus:latest`
（manifest 已確認包含 `linux/amd64` 與 `linux/arm64`）

```bash
# compose.yaml 的預設 image 已經是它，直接啟動即可
podman-compose up -d

# 手動拉取
podman pull ghcr.io/cyrus0880/ani-gamer-plus:latest
```

本機已驗證：`podman pull` 成功、`arch=arm64`，容器以該映像啟動且 Dashboard 正常。

> **本機（172.16.105.2）到 ghcr.io 的大 blob 傳輸不可靠**：會出現 `unexpected EOF` /
> `connection reset by peer`（直連與走代理都試過，50 分鐘只下載 22 MB）。處理方式：
>
> - `compose.yaml` 設了 `pull_policy: missing` → 有本地映像就不會去 registry 拉
> - 本地建置的映像已 `podman tag localhost/anigamerplus:latest ghcr.io/cyrus0880/ani-gamer-plus:latest`
>   （同一份 Dockerfile/entrypoint，內容一致）
> - 網路正常的機器照常 `podman pull` 即可；若仍中斷，用 skopeo 重試：
>   ```bash
>   skopeo copy --retry-times 8 \
>     --src-authfile ~/.config/containers/auth.json \
>     docker://ghcr.io/cyrus0880/ani-gamer-plus:latest \
>     containers-storage:ghcr.io/cyrus0880/ani-gamer-plus:latest
>   ```
> - 若一直失敗，直接用本機建置：
>   `ANIGAMER_IMAGE=localhost/anigamerplus:latest podman-compose up -d --build`

> GHCR 新套件預設為 **private**，匿名 pull 會得到 `401/403`。
> 要免登入拉取：repo 頁面右側 → **Packages** → `ani-gamer-plus` →
> *Package settings* → *Danger zone* → **Change visibility → Public**。
> 維持 private 的話就必須 `podman login ghcr.io`。

## CI/CD：GitHub Actions

`.github/workflows/build-image.yml` 會在下列時機自動執行：

| 觸發 | 說明 |
| --- | --- |
| `push` 到 `main`/`master`（改到 Dockerfile 或 workflow） | 重新打包 |
| 每週一 03:00 UTC（cron） | 自動跟上上游 aniGamerPlus 更新 |
| `workflow_dispatch` | 手動觸發 |

首次執行結果：run `48689279970` ✅ success（全 21 步通過），
產出 tag：`latest`、`sha-6739be2`、`upstream-e8f1f56`。

流程：checkout → 抓上游 `miyouzi/aniGamerPlus@master` 原始碼 → 套用本專案 `Dockerfile`
→ QEMU + Buildx → `linux/amd64,linux/arm64` 建置 → 推到 `ghcr.io/<owner>/<repo>`。

產出的 tag：

- `latest`
- `sha-<短 commit>`（本 repo 的 commit）
- `upstream-<上游 commit sha>`（方便回滾到特定上游版本）

映像 metadata 會帶 `org.opencontainers.image.version`（上游版本，例如 `v25.2`）。

### 需要的設定

1. **Repo 權限**：Actions 預設有 `GITHUB_TOKEN`，workflow 已宣告
   `permissions: packages: write`，可直接推 GHCR，不需要額外 secret。
2. **首次推送後**：到 repo → *Packages* 把該 package 的可見度設為 public（若要公開 pull）。
3. **分支名稱**：workflow 監聽 `main` 與 `master`，兩者皆可。

### 手動觸發 / 查看

```bash
# 用 gh CLI
gh workflow run "Build and push container image"
gh run list --workflow=build-image.yml

# 或用網頁：repo → Actions → Build and push container image → Run workflow
```

## 設定重點

- `config.json` → `dashboard.host` 必須是 `0.0.0.0`，否則容器外連不到 5000 埠。
- `config.json` → `bangumi_dir` 保持 `""`，實際目錄由 volume 綁定到 `/app/bangumi`（`./downloads`）。
- 1080P / VIP 需要 `cookie.txt`：瀏覽器**無痕模式**登入動畫瘋（勾「保持登入狀態」）→ F12 複製 Cookie。
  同時要把該瀏覽器 UA 填到 `config.json` 的 `ua`（Dashboard 有「取得當前 UA」按鈕）。
- `sn_list.txt` 每行一個 sn，可加 `latest` / `all` / `largest-sn` 與 `#` 註解，`@分類名` 可分子資料夾。
- `use_dashboard: true`、`dashboard.port: 5000`，與 compose 的 port mapping 一致。

## 建置踩過的坑

1. **Podman 會把 host 代理帶進容器與建置流程。** host 代理是 `http://127.0.0.1:37627`，
   在容器內指向自己 → `Connection refused`（症狀：`檢查更新失敗`、`該 sn 下真的有動畫？`）。
   compose.yaml 已用 `environment:` 與 `build.args` 把 `*_proxy` 清空。若必須走代理，
   改用容器可達位址（例如 `http://10.0.2.2:37627` 或 `network_mode: host`）。

2. **Debian 官方源在該網路下只有約 130 KB/s**，`ffmpeg` 等套件會抓很久。
   Dockerfile 預設用 USTC 鏡像（實測約 3 MB/s），可用 build args 覆寫：
   `--build-arg APT_MIRROR=deb.debian.org --build-arg PIP_INDEX=https://pypi.org/simple`
   （workflow 在 GitHub runner 上就是這樣用官方源）。

3. **不需要編譯器**：`lxml 4.9.4`、`gevent 23.9.1` 都有 cp312 wheel（amd64/arm64），
   映像只裝 `ffmpeg`、`ca-certificates`、`tzdata`。

4. **時區**：映像與 compose 都設 `TZ=Asia/Taipei`，日誌/排程時間才正確。

5. **本機不要用 `podman build --platform linux/amd64` 測試**：本機的 x86_64 模擬
   （`mkeuler` binfmt）無法執行容器，會出現
   `exec container process (missing dynamic library?) /bin/sh: No such file or directory`；
   而且 `--platform` pull 會把 `python:3.12-slim` 這個 tag 換成 amd64 版本，之後本地 arm64
   建置也會跟著壞掉（修法：`podman pull --platform linux/arm64 python:3.12-slim`）。
   amd64 的驗證交給 CI；已確認所有原生依賴（lxml / gevent / greenlet / cffi / curl_cffi）
   在 amd64 都有 cp312 wheel。
