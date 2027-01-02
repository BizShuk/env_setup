# env_setup

`env_setup` 是一個 framework 層級的機器初始化與開發者工具箱 (developer toolbox) repo：負責在 macOS / Ubuntu 新機器上安裝 OS 與開發工具 (Go, Node, brew, ctags, openssl, git-secret)，把 bash / vim / ssh / vscode 等 dotfiles 透過 `run.sh` 軟連結到使用者家目錄，並透過 `scripts/<domain>/` 純 Shell 腳本與 `package.json` 的 pnpm scripts 提供 install、uninstall、dump、system、io、cleanup、backup 與 network 任務；`bin/` 保留 macOS 稽核與開發者 helpers，pm2 負責 cron 排程。

## 業務領域 (Business Domains)

### 機器初始化與開發工具安裝 (Machine Bootstrap & Tooling Install)

`scripts/` 下的作業系統級安裝腳本，在新機上一次性建立工具鏈 (Homebrew、Go、Node、ctags、openssl、git-secret)，並由 `config/bash/settings.sh` 提供 `USER_BIN` / `REPO_SCRIPTS` / `ARCH` 等共用變數。

`領域流程 (Domain Flow):`

1. 使用者在新機器 clone repo 並執行 `pnpm run run:install`（依 OS 分派 `install:mac` / `install:ubuntu`，依序執行 `install:<package>`）或 `./scripts/setup/bootstrap.sh`（依 OS 分派 `bootstrap.mac.sh` / `bootstrap.ubuntu.sh`）。
2. `bootstrap.mac.sh` 內部 `source ../settings.sh`，再依序呼叫 `dotfiles.sh`、`brew.sh`（含 `curl`, `wget`, `jq`）、`go.sh`、`uv.sh`。
3. `brew.mac.sh` 安裝指定版本 Homebrew 並輸出 `~/.bash_plugin`；`go.sh` 下載 `go1.26.12` tarball 解到 `~/.local/`，同時把 `go` 軟連結到 `~/bin/`。

`核心實體 (Key Entities):` `安裝腳本 (Install Script)`, `Homebrew`, `Go Toolchain`, `Brewfile`

`相關處理器 (Related Handlers):` [scripts/setup/bootstrap.sh](scripts/setup/bootstrap.sh), [scripts/setup/bootstrap.mac.sh](scripts/setup/bootstrap.mac.sh), [scripts/setup/bootstrap.ubuntu.sh](scripts/setup/bootstrap.ubuntu.sh), [scripts/setup/brew.sh](scripts/setup/brew.sh), [scripts/setup/go.sh](scripts/setup/go.sh), [scripts/setup/dotfiles.sh](scripts/setup/dotfiles.sh)

---

### 使用者與 IDE 設定軟連結 (User Config & IDE Symlink Bootstrap)

`scripts/run.sh` 把全機設定 (`/etc/fstab`、`/etc/hosts`、`/etc/sysctl.conf`、`/var/log/auth.log`) 與使用者層級 dotfiles (`~/.config`、`~/.ssh`、`~/.vscode`、`~/.screenrc`、`~/.bash_plugin`、`~/lib`) 軟連結到 repo 內 `./tmp/`；同時依 OS (Darwin / Linux) 把 `config/vscode/{settings,keybindings,tasks}.json` 與 `snippets` 套用到 VSCode 的 `User/` 目錄。

`領域流程 (Domain Flow):`

1. `scripts/run.sh` 先執行 `scripts/setup/go_tools.sh`，確保後續腳本依賴的工具 (pm2 等) 存在。
2. 讀取 `SYMLINKS` 陣列 (`/etc/*` + `~/.config` 等 17 條)，把已存在的普通檔案跳過、symlink 重新指向。
3. 呼叫 `link_ide_config()`，依 `uname` 結果把 `config/vscode/` 內容連結到 `${HOME}/Library/Application Support/Code/User` (mac) 或 `${HOME}/.config/Code/User` (linux)。

`核心實體 (Key Entities):` `系統設定檔 (System Config File)`, `使用者 dotfiles (User Dotfile)`, `IDE User 目錄 (IDE User Directory)`

`相關處理器 (Related Handlers):` [scripts/run.sh](scripts/run.sh), [config/vscode/settings.json](config/vscode/settings.json), [config/vscode/keybindings.json](config/vscode/keybindings.json)

---

### 硬體與系統狀態偵測 (Hardware & System Probe)

`scripts/system/` 是硬體與系統狀態的統一探測工具集；`system/show.sh` 聚合全部 10 個 probes，每種 information 也有獨立的探測腳本（如 `cpu.sh`、`memory.sh`、`disk.sh`、`network.sh` 等）。`system/disk_verify.sh` 在 macOS 以 `diskutil`、`f3write` 與 `f3read` 驗證 removable media 的容量與資料完整性。由 `package.json` 的 `pnpm run run:system:*` 提供統一任務入口。

`領域流程 (Domain Flow):`

1. 使用者執行 `pnpm run run:system:show` (或 `./scripts/system/show.sh`) 查看聚合報告，亦可指定單一 probe 如 `pnpm run run:system:cpu` 查看特定資訊。
2. 腳本依 runtime platform 執行 `system_profiler` / `sysctl`（macOS）或對應 Linux commands (`lshw`, `lscpu` 等)，格式化後輸出至 stdout。
3. 使用者執行 `pnpm run run:system:disk-verify -- /Volumes/<name>` (或 `./scripts/system/disk_verify.sh /Volumes/<name>`)，確認 F3 write/read 操作後驗證 removable media；`--yes` 可略過互動確認。

`核心實體 (Key Entities):` `硬體元件 (Hardware Component)`, `系統工具輸出 (System Probe Output)`

`相關處理器 (Related Handlers):` [scripts/system/show.sh](scripts/system/show.sh), [scripts/system/disk_verify.sh](scripts/system/disk_verify.sh), [scripts/system/](scripts/system/), `pnpm run run:system:*`

---

### 裝置層 I/O 探測 (Device I/O Probe)

`scripts/io/probe.sh` 以磁碟為單位回答「這顆碟扛不扛得住 fsync 密集的工作（docker、registry、資料庫）」：每顆實體磁碟一列，欄位 `DEV / TRAN / ID / MODEL / SIZE / LINK / DRIVER / QD / WCACHE / ROTA / MOUNTS`。Linux 由 `lsblk` 與 sysfs 取得（USB 會顯示 vendor:product、link 速率、`uas` 或 `usb-storage`、queue depth 與 write cache），macOS 由 `diskutil` 取得。`scripts/io/bench.sh` 進行循序寫入與延遲測試。由 `pnpm run run:io:*` 提供統一任務入口。

`領域流程 (Domain Flow):`

1. 使用者執行 `pnpm run run:io:probe` (或 `./scripts/io/probe.sh`)，先看表格判斷瓶頸來源（例如 `usb-storage` + `QD 2` + `write through` 就是隨身碟等級）。
2. 需要數字時執行 `pnpm run run:io:bench -- /Volumes/target` (或 `./scripts/io/bench.sh --dir DIR`)：在指定目錄寫暫存檔量測循序寫入與讀取速度，略過 page cache，測完自動刪檔。
3. 以同步寫入 IOPS 判斷：數十 IOPS 只能放冷資料，上千 IOPS 才適合 container / DB。

`核心實體 (Key Entities):` `區塊裝置 (Block Device)`, `延遲樣本 (Latency Sample)`

`相關處理器 (Related Handlers):` [scripts/io/probe.sh](scripts/io/probe.sh), [scripts/io/bench.sh](scripts/io/bench.sh), `pnpm run run:io:*`

---

### 開發環境清單同步 (Development Manifest Sync)

`scripts/backup/` 將目前機器的 Homebrew 與 VSCode extension 狀態寫回 repo 內的 canonical manifests：`brew.sh` 更新 `scripts/Brewfile`；`vscode.sh` 更新 `config/vscode/vscode_extension_list.txt`。`scripts/setup/vscode.sh` 則依 tracked manifest 安裝 VSCode extensions，並在移除未列管 extensions 前要求明確確認。由 `pnpm run run:dump:*` 與 `pnpm run install:vscode` 提供統一任務入口。

`領域流程 (Domain Flow):`

1. 使用者在 repo 內執行 `pnpm run run:dump:brew` 或 `pnpm run run:dump:vscode` (或直接執行 `scripts/backup/{brew,vscode}.sh`)。
2. 腳本先驗證 repo root 與必要 CLI，再執行 `brew bundle dump` 或 `code --list-extensions`。
3. IDE manifests 會排序、去重並以原子覆寫方式寫入，external command 失敗時保留舊檔。
4. 使用者執行 `pnpm run install:vscode` (或直接執行 `scripts/setup/vscode.sh`) 時，逐項安裝 manifest entries；未列管的 extensions 只有在回答 `y` 確認後才會被移除。

`核心實體 (Key Entities):` `Mac Manifest`, `IDE Extension Manifest`, `Extension Sync`, `Repository Root`

`相關處理器 (Related Handlers):` [scripts/backup/brew.sh](scripts/backup/brew.sh), [scripts/backup/vscode.sh](scripts/backup/vscode.sh), [scripts/setup/vscode.sh](scripts/setup/vscode.sh), `pnpm run run:dump:*`, `pnpm run install:vscode`

---

### macOS 設定備份 (macOS Defaults Backup)

`scripts/backup/` 以 macOS `defaults` / `plutil` 匯出 tracked domains 的偏好設定為 `.plist` snapshot，供重灌或換機後還原：`list.sh` 顯示最近一次快照時間與每個 domain 的狀態，`import.sh` 還原，`init.sh` 建立預設的 domain manifest，`backup.sh` 執行備份快照。由 `pnpm run run:backup:*` 提供統一任務入口。

`領域流程 (Domain Flow):`

1. 使用者執行 `pnpm run run:backup:init` (或 `./scripts/backup/init.sh`) 建立預設的 domain manifest `~/.config/env_setup/mac_backup_domains.json`。
2. 使用者執行 `pnpm run run:backup:export` (或 `./scripts/backup/export.sh`) 匯出 tracked domains；每個 domain 寫成一份 `.plist`，並更新 metadata 的 snapshot timestamp。
3. 使用者執行 `pnpm run run:backup:list` (或 `./scripts/backup/list.sh`) 檢視 latest backup date 與 domain status；缺少 metadata 的 legacy backup 才 fallback 到最新 `.plist` 的 modification time，完全沒有 backup 時顯示 `-`。
4. 使用者在新機執行 `pnpm run run:backup:import` (或 `./scripts/backup/import.sh`) 把 snapshot 寫回 macOS defaults；預設先顯示 diff 再逐一確認，`--yes` 全部同意、`--no-diff` 不顯示 diff。

`核心實體 (Key Entities):` `Backup Domain`, `Backup Manifest`, `Backup Snapshot`

`相關處理器 (Related Handlers):` [scripts/backup/export.sh](scripts/backup/export.sh), [scripts/backup/list.sh](scripts/backup/list.sh), [scripts/backup/import.sh](scripts/backup/import.sh), [scripts/backup/init.sh](scripts/backup/init.sh), `pnpm run run:backup:*`

---

### macOS Codex 移除 (macOS Codex Uninstall)

`scripts/setup/uninstall/codex.uninstall.sh` 以 preview-first workflow 管理 Codex desktop app、per-user CLI、`~/.codex`、Library data 與 matching user launchd services。預設只列出 targets；只有加上 `--apply` 才逐項詢問 `[y/N]` 並移除明確同意的 target。由 `pnpm run run:uninstall:codex` 提供統一任務入口；`pnpm run run:uninstall` 則提供互動式 uninstall wizard 掃描可移除項目並逐項詢問 `[y/N]`。

`領域流程 (Domain Flow):`

1. 使用者先執行 `pnpm run run:uninstall:codex` (或 `./scripts/setup/uninstall/codex.uninstall.sh`)，查看 app、CLI、configuration、cache、preferences、containers 與 launchd targets；此時不會 quit app 或修改檔案。
2. `--with-codexbar` 將 `/Applications/CodexBar.app` 納入 scope；`--purge-system` 將 matching `/Library` launchd files 與 `/etc/codex` 納入需要 `sudo` 的 scope。
3. 使用者加上 `--apply` 後，每個 available target 都必須個別確認後始執行移除。

`核心實體 (Key Entities):` `Codex Uninstall Plan`, `Exact Target`, `Optional Uninstall Scope`, `launchd Label`

`相關處理器 (Related Handlers):` [scripts/setup/uninstall/wizard.sh](scripts/setup/uninstall/wizard.sh), [scripts/setup/uninstall/codex.uninstall.sh](scripts/setup/uninstall/codex.uninstall.sh), `pnpm run run:uninstall`, `pnpm run run:uninstall:codex`

---

### macOS 系統稽核與清理 (macOS Audit & Cleanup)

`scripts/cleanup/` 提供系統與快取清理；預設為 safe-by-default preview，加上 `--apply` 才進行確認清理。`scripts/mac/` 保留三個安全稽核腳本 (`launch_audit-mac.sh`、`login_audit-mac.sh`、`network_security_audit-mac.sh`)，產出 markdown 報告寫入 `$HOME/.config/env_setup/data/audit/` (可由 `AUDIT_REPORT_DIR` 覆寫)。由 `pnpm run run:cleanup` 與 `pnpm run run:cleanup:<target>` 提供統一任務入口。

`領域流程 (Domain Flow):`

1. 使用者先執行 `pnpm run run:cleanup` (或 `./scripts/cleanup/all.sh`)，查看每個 cleanup item 的 size 與 description；preview 不修改檔案。亦可透過 `pnpm run run:cleanup:<target>` 針對特定類別 (如 `docker`, `brew`, `node` 等) 檢視。
2. 使用者執行 `pnpm run run:cleanup -- --apply` (或腳本加上 `--apply`) 後，才逐項顯示 `[y/N]` confirmation，且只套用明確同意的 item。
3. pm2 依分散排程 (週五 04:00~04:30、週六 05:00) 觸發 audit scripts 與 cleanup preview；稽核腳本檢查 `LaunchAgents/LaunchDaemons`、登入帳戶、開啟通訊埠與敏感目錄權限，再寫出帶時間戳的報告。

`核心實體 (Key Entities):` `稽核報告 (Audit Report)`, `磁碟垃圾 (Disk Junk)`, `LaunchAgent`, `開啟通訊埠 (Open Port)`

`相關處理器 (Related Handlers):` [scripts/cleanup/all.sh](scripts/cleanup/all.sh), [scripts/mac/launch_audit-mac.sh](scripts/mac/launch_audit-mac.sh), [scripts/mac/login_audit-mac.sh](scripts/mac/login_audit-mac.sh), [scripts/mac/network_security_audit-mac.sh](scripts/mac/network_security_audit-mac.sh), [scripts/cleanup/](scripts/cleanup/), `pnpm run run:cleanup:*`

---

### 網路拓撲與設備掃描 (Network Topology & Device Scan)

`scripts/network/` 提供網路掃描任務：`lanroute` 以 `traceroute` + `nmap` 分析本機所連私有網段並產出 `network.topo`；`lanhosts` 對指定 IPv4 CIDR 執行 host discovery。由 `pnpm run run:network:lanroute` 與 `pnpm run run:network:lanhosts` 提供統一任務入口。

`領域流程 (Domain Flow):`

1. 執行 `pnpm run run:network:lanroute` (或 `./scripts/network/lanroute.sh`) 先檢查 `traceroute` 與 `nmap`；`pnpm run run:network:lanhosts` (或 `./scripts/network/lanhosts.sh`) 優先使用 `nmap`，缺少時只對 `/24` 或更小的 IPv4 network 使用 bounded ping fallback。
2. 腳本判斷每個 hop 是否位於 RFC1918 / CGNAT (`100.64/10`) 段；持續 traceroute 直到遇見公網 IP。
3. `nmap` 對私有 subnet 進行 host / port discovery；`lanroute` 寫入 topology file，`lanhosts` 將 live hosts 印到 stdout。

`核心實體 (Key Entities):` `私有 IP (Private IP)`, `Hop 節點`, `通訊埠掃描結果 (Port Scan Result)`, `網路拓樸報告 (Network Topology Report)`

`相關處理器 (Related Handlers):` [scripts/network/lanroute.sh](scripts/network/lanroute.sh), [scripts/network/lanhosts.sh](scripts/network/lanhosts.sh), `pnpm run run:network:*`

---

### 開發者輔助工具 (Developer Helpers)

`bin/` 根目錄與各子目錄的零碎小工具：`json` (pretty-print)、`git_signing` (GPG 簽章指引)、`find_symbolic_link` (找 symlink)、`iconv_big5_utf8` (編碼轉換)、`file_encoding` (編碼偵測)、`generate_https_cert` / `generator_pem.sh` (憑證)、`backup` / `backupSync` (備份)、`reverse_ln` (反向 symlink)、`ssoLogin.sh` / `ssoLogin_faas.sh` (SSO 登入)、`claudew` / `claudem` (Claude CLI 包裝, 帶 token 與 profile)、`ssh_keygen` / `ssh_key_compare`。

`領域流程 (Domain Flow):`

1. 使用者在 `${HOME}/bin` (symlink 指向 `bin/`) 內直接呼叫 `json < file` 或 `find_symbolic_link ~/bin`。
2. 各工具多為薄殼腳本：呼叫系統 CLI (`nmap` / `traceroute` / `openssl` / `git`) 並加入預設參數。
3. 與 LLM CLI alias (`claude*` / `codex*`) 連動：這組 alias 的唯一擁有者是 `~/projects/ai/cc-plugin/scripts/aliases.sh`，`config/bash/.bash_aliases` 只負責 source 它；基礎 `claudew` / `claudem` 為 `bin/claudew` / `bin/claudem` 實體 script file；alias 引用的 token 變數由 git-ignored 的 `~/.bash_local` 提供。

`核心實體 (Key Entities):` `Helper Script`, `Symlink 目標`, `Bash Alias`

`相關處理器 (Related Handlers):` [bin/json](bin/json), [bin/git_signing](bin/git_signing), [bin/find_symbolic_link](bin/find_symbolic_link), [scripts/mac/mac_keyboard_shortcuts_dump.sh](scripts/mac/mac_keyboard_shortcuts_dump.sh), [config/bash/.bash_aliases](config/bash/.bash_aliases)

---

### 觀測排程與稽核報告 (Observability Cron & Audit Reports)

`ecosystem.config.js` 透過 pm2 註冊一組 `Local` namespace 的非安裝類檢測任務：`Disk Cleanup Preview` (`./scripts/cleanup/all.sh`)、安全稽核 (`EnvSetup Audit Launch` / `EnvSetup Audit Login` / `EnvSetup Audit Network Security`)、`EnvSetup Probe System Health` (`./scripts/system/show.sh`)、`EnvSetup Probe Storage Device` (`./scripts/io/probe.sh`)、`EnvSetup Audit Backup Status` (`./scripts/backup/list.sh`)、`EnvSetup Probe Energy Wakeup` (`./scripts/system/energy.sh`) 與 `Network Private Route Topology` (`./scripts/network/lanroute.sh`)。

`領域流程 (Domain Flow):`

1. pm2 啟動時讀取 `ecosystem.config.js` 註冊任務；cron 任務依分散離峰時間 (週一至週六各時段) 由 pm2 內部排程週期性觸發，避免並行衝突。
2. 稽核類任務以 `./scripts/mac/<audit>-mac.sh` 全路徑執行，輸出 markdown 報告至 `$HOME/.config/env_setup/data/audit/<prefix>/`，並由 `run.sh` 軟連結至 `~/projects/default/tmp/reports/<script>`。
3. 檢測類任務以 `./scripts/<domain>/<tool>.sh` 全路徑執行，記錄健康狀態、儲存裝置規格與備份清單。

`核心實體 (Key Entities):` `pm2 App`, `Cron 排程`, `稽核報告 (Audit Report)`, `Cleanup Preview`

`相關處理器 (Related Handlers):` [ecosystem.config.js](ecosystem.config.js), [scripts/mac/launch_audit-mac.sh](scripts/mac/launch_audit-mac.sh), [scripts/cleanup/all.sh](scripts/cleanup/all.sh)

---

## 領域關聯 (Domain Relationships)

```mermaid
flowchart TD
    Bootstrap["機器初始化<br/>scripts/setup/bootstrap.sh"] -->|"export settings.sh"| Symlink["軟連結建立<br/>scripts/run.sh"]
    Bootstrap -->|"安裝開發環境"| Helpers["開發者輔助工具<br/>bin/<tool>"]
    Symlink -->|"~/.vscode -> config/vscode/"| IDE["IDE Profile"]
    Helpers -->|"audit script"| Cron["pm2 cron<br/>ecosystem.config.js"]
    Cron -->|"產出 markdown / 探測狀態"| Reports["稽核與狀態報告<br/>$AUDIT_REPORT_DIR"]
    Hardware["硬體與 I/O 探測<br/>scripts/system/ & scripts/io/"] --> Support["支援與自我診斷"]
    Uninstall["Codex 移除<br/>scripts/setup/uninstall/"] --> Support
    Network["網路掃描<br/>scripts/network/"] --> Reports
```

`機器初始化` 是上游入口，提供 `settings.sh` 共用變數給所有後續腳本；
`軟連結建立` 依賴初始化後的 `~/bin` (已 symlink 到 `bin/`)；
`硬體探測` 與 `網路掃描` 為 ad-hoc 工具，可單獨執行；
`pm2 cron` 把稽核與探測腳本定期化，產出供檢視的報告。

## 使用方式 (Usage)

### 1. 機器初始化

```bash
# 依當前 OS 自動顯示安裝清單並確認 [Y/n] 後執行 install:mac / install:ubuntu
pnpm run run:install

# 自動確認不詢問
YES=1 pnpm run run:install

# 單獨執行特定 package
pnpm run install:go

# 或直接執行 bootstrap 腳本（自動分派 macOS / Ubuntu）
./scripts/setup/bootstrap.sh
./scripts/setup/bootstrap.mac.sh
./scripts/setup/bootstrap.ubuntu.sh
```

### 2. 軟連結與 IDE Profile

```bash
./run.sh
```

### 3. 硬體 / 系統偵測

```bash
# pnpm run (推薦)
pnpm run run:system:show
pnpm run run:system:cpu
pnpm run run:system:network
pnpm run run:system:disk-verify -- /Volumes/backup

# 直接執行腳本
./scripts/system/show.sh
./scripts/system/cpu.sh
./scripts/system/disk_verify.sh /Volumes/backup
```

### 3.1 同步開發環境清單

```bash
# pnpm run (推薦)
pnpm run run:dump:brew
pnpm run run:dump:vscode
pnpm run install:vscode

# 直接執行腳本
./scripts/backup/brew.sh
./scripts/backup/vscode.sh
./scripts/setup/vscode.sh
```

### 3.2 macOS Codex 移除

```bash
# pnpm run (推薦)
pnpm run run:uninstall:codex                          # preview only
pnpm run run:uninstall:codex -- --apply               # 逐項確認

# 直接執行腳本
./scripts/setup/uninstall/wizard.sh                        # 互動式 uninstall wizard
./scripts/setup/uninstall/codex.uninstall.sh               # preview only
./scripts/setup/uninstall/codex.uninstall.sh --apply       # 逐項確認
./scripts/setup/uninstall/codex.uninstall.sh --with-codexbar # preview CodexBar scope
./scripts/setup/uninstall/codex.uninstall.sh --purge-system  # preview sudo scope
```

### 3.3 裝置層 I/O 探測

```bash
# pnpm run (推薦)
pnpm run run:io:probe
pnpm run run:io:bench -- /Volumes/backup

# 直接執行腳本
./scripts/io/probe.sh
./scripts/io/bench.sh --dir /Volumes/backup
```

### 4. macOS 稽核與清理

```bash
# pnpm run (推薦)
pnpm run run:cleanup                                  # preview all
pnpm run run:cleanup -- --apply                       # 逐項確認清理
pnpm run run:cleanup:docker

# 直接執行腳本
./scripts/cleanup/all.sh                             # preview all
./scripts/cleanup/all.sh --apply                     # 逐項確認清理
./scripts/cleanup/docker.sh

./scripts/mac/launch_audit-mac.sh
./scripts/mac/login_audit-mac.sh
```

### 4.1 macOS 設定備份

```bash
# pnpm run (推薦)
pnpm run run:backup:export
pnpm run run:backup:list                              # 顯示 latest backup date 與 domain status
pnpm run run:backup:import
pnpm run run:backup:init

# 直接執行腳本
./scripts/backup/export.sh
./scripts/backup/list.sh
./scripts/backup/import.sh
./scripts/backup/init.sh
```

### 5. 網路掃描

```bash
# pnpm run (推薦)
pnpm run run:network:lanroute
pnpm run run:network:lanhosts -- 192.168.1.0/24

# 直接執行腳本
./scripts/network/lanroute.sh                        # traceroute 至 8.8.8.8，產出 ./network.topo
./scripts/network/lanhosts.sh 192.168.1.0/24
```

### 6. macOS 固定區域網路 IP

```bash
./scripts/mac/mac_static_ip.sh status
./scripts/mac/mac_static_ip.sh set 192.168.1.100 255.255.255.0 192.168.1.1 1.1.1.1 8.8.8.8
./scripts/mac/mac_static_ip.sh dhcp Wi-Fi
```

`status` 會依目前子網路 (subnet) 顯示 `25%-50%` 與 `75%-100%` 的建議 IP 範圍，隨機選出一個可複製的 `mac_static_ip.sh set ...` 指令，並在下一行顯示 `mac_static_ip.sh dhcp <service>` 還原指令；設定指令不含 `--yes`，套用前仍會要求確認。

優先在路由器設定 DHCP reservation，避免固定 IP 與 DHCP pool 內其他裝置衝突。

### 7. 開發者 helper

```bash
./bin/json < ./some.json
./bin/find_symbolic_link ~/bin
```

### 8. 啟動排程

```bash
pm2 apply
```

## 改善建議 (Improvement Suggestions)

依實際檔案系統分析（參照 `docs/specs/2027-01-02-Summary.md` 的整併結果）：

- [x] **移除 system shell adapter layer 並整合成純 Shell 領域腳本**：硬體與系統探測全面由 `scripts/system/*.sh` 提供，並以 `pnpm run run:system:*` 作為統一入口。
- [x] **移除 network shell adapter layer 並整合成純 Shell 領域腳本**：網路拓撲與目標網段掃描全面由 `scripts/network/*.sh` 提供，並以 `pnpm run run:network:*` 作為統一入口。
- [x] **合併舊 system link 邏輯**：`run.sh` 是唯一 symlink setup 入口，目標統一為 `./tmp/`。
- [x] **移除 vendored 與 dead code**：`git-secret` 改用 package manager，舊 Raspberry Pi / service one-liners 與其他 dead scripts 已移除。
- [x] **安全化 `config/bash/settings.sh`**：明文 `passwd` / `email` 已移除，改由 git-ignored `~/.config/env_setup/settings.private.sh` 提供；`.gitignore` 已含 `settings.private.sh`, `.bash_local`, `log/`, `tmp/`。
- [x] **補 `bin/README.md` 與 `docs/bin_index.md` 索引**：兩份索引皆已建立，`bin/<area>/_lib_*.sh` 共用 helper 慣例已寫入 `CLAUDE.md` 與 `bin/README.md`。

## 已淘汰功能 (Deprecated Features)

| 淘汰日期 | 功能 | 原始文件 | 說明 |
| -------- | ---- | -------- | ---- |
| 2027-01-02 | `bin/project_setup` `.agent` 目錄重命名 | `2026-02-17-agent-dir-rename.md` | 舊入口已移除, 現改用 `.agents` 與 `.claude`/`.grok` symlink |
| 2027-01-02 | `devops/` 監控系統整合 | `2026-02-18-monitoring-system-update.md` | OpenTSDB / Bosun / Grafana / CoreDNS 不在本 repo 範圍且目錄已移除 |
| 2027-01-02 | `docker/golang-scratch/` 範本 | `2026-07-21-golang-scratch-template-design.md` | 目錄已於 Go CLI 遷移期間移除, 無替代 |
