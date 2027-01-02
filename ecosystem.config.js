module.exports = {
    apps: [
        // { // has problme with pm2
        //     namespace: "Local",
        //     name: "Infra Compose",
        //     script: "docker",
        //     args: ["compose", "up"]
        // },
        // ⚠️ Port Listenor / File Watcher 需先實作對應 bin/port_listenor 與 bin/file_watcher
        // 暫停常駐任務 (dead config), 待工具到位後改用 ./bin/<area>/<tool> 全路徑
        // {
        //     namespace: "Local",
        //     name: "Port Listenor",
        //     script: "port_listenor",
        //     args: ["monitor"]
        // },
        // {
        //     namespace: "Local",
        //     name: "File Watcher",
        //     script: "file_watcher",
        //     args: ["monitor"]
        // },
        // 專案同步 (每日 03:00)：對 ~/projects/* 與 ~/projects/*/* 的 git repo 執行 fast-forward pull master，跳過非 master、有未提交變更或無 upstream 的 repo
        {
            namespace: "Local",
            name: "Projects Git Pull - Daily",
            script: "./scripts/git/pull.sh",
            cron: "50 * * * *"
        },
        // 專案 Git 空間回收 (週日 04:00)：對 ~/projects/* 與 ~/projects/*/* 的 git repo 與遞迴 submodules 清除 30 天前的 reflog 並執行 git gc --prune=now
        {
            namespace: "Local",
            name: "Projects Git GC - Weekly",
            script: "./scripts/git/gc.sh",
            cron: "0 4 * * 0"
        },
        // 預設 Go 工具每日更新 (每日 18:30)：以 go install ...@master 重裝 scripts/setup/go_tools.sh 清單內所有 BizShuk Go CLI
        {
            namespace: "Local",
            name: "Golang Default Tools Update - Daily",
            script: "./scripts/setup/go_tools.sh",
            cron: "30 18 * * *"
        },
        // 系統健康探測 (週一 04:00)：每週一開工前聚合探測 CPU、記憶體、作業系統、GPU、螢幕、音訊與實體介面狀態
        {
            namespace: "Local",
            name: "EnvSetup Probe System Health - Weekly",
            script: "./scripts/system/show.sh",
            cron: "0 4 * * 1"
        },
        // 能耗與喚醒探測 (每日 10:00/14:00/18:00/22:00)：取樣耗能排行與喚醒風暴，找出低 CPU 卻高喚醒的耗電來源
        // 刻意排在工作時段而非其他稽核的凌晨時段：機器在 04:00 是閒置或睡眠狀態，量到的耗電排行沒有意義
        {
            namespace: "Local",
            name: "EnvSetup Probe Energy Wakeup - Daily",
            script: "./scripts/system/energy.sh",
            args: ["--interval", "10", "--top", "20"],
            cron: "0 10,14,18,22 * * *"
        },
        // 實體儲存裝置探測 (週一 05:00)：探測本機實體磁碟、NVMe/SATA/USB 傳輸介面、型號與掛載點
        {
            namespace: "Local",
            name: "EnvSetup Probe Storage Device - Weekly",
            script: "./scripts/io/probe.sh",
            cron: "0 5 * * 1"
        },
        // 備份狀態稽核 (週二 04:30)：檢查 macOS defaults 偏好設定之最新快照時間戳與備份檔案完整性
        {
            namespace: "Local",
            name: "EnvSetup Audit Backup Status - Weekly",
            script: "./scripts/backup/list.sh",
            cron: "30 4 * * 2"
        },
        // 私有路由拓撲掃描 (週三 04:00)：以 traceroute 探測公網第 1 跳並對沿途私有子網段執行 host discovery
        {
            namespace: "Local",
            name: "Network Private Route Topology - Weekly",
            script: "./scripts/network/lanroute.sh",
            cron: "0 4 * * 3"
        },
        // 網路安全稽核 (週四 04:00)：檢查 macOS 防火牆狀態、監聽通訊埠、網路共享服務並產出 markdown 報告
        {
            namespace: "Local",
            name: "EnvSetup Audit Network Security - Weekly",
            script: "./scripts/mac/network_security_audit-mac.sh",
            cron: "0 4 * * 4"
        },
        // 系統啟動項目稽核 (週五 04:00)：檢查 macOS LaunchDaemons 與 LaunchAgents 之設定、狀態與簽名並產出報告
        {
            namespace: "Local",
            name: "EnvSetup Audit Launch - Weekly",
            script: "./scripts/mac/launch_audit-mac.sh",
            cron: "0 4 * * 5"
        },
        // 使用者登入項目稽核 (週五 04:30)：檢查本機使用者登入自啟項目 (Login Items) 與背景背景程式並產出報告
        {
            namespace: "Local",
            name: "EnvSetup Audit Login - Weekly",
            script: "./scripts/mac/login_audit-mac.sh",
            cron: "30 4 * * 5"
        },
        // Go 建置快取清理 (週五 10:00)：清除 go build cache，回收編譯產物佔用的磁碟空間
        {
            namespace: "Local",
            name: "Golang Clean Cache - Weekly",
            script: "go",
            args: ["clean", "-cache"],
            cron: "0 10 * * 5"
        },
        // Go 模組快取清理 (週五 10:00)：清除 go module download cache，下次 build 時重新下載依賴
        {
            namespace: "Local",
            name: "Golang Clean ModCache - Weekly",
            script: "go",
            args: ["clean", "-modcache"],
            cron: "0 10 * * 5"
        },
        // 磁碟清理預覽 (週六 05:00)：週末前自動預覽系統日誌、暫存檔、Docker、套件快取等可回收磁碟空間 (safe preview，不執行刪除)
        {
            namespace: "Local",
            name: "Disk Cleanup Preview - Weekly",
            script: "./scripts/cleanup/all.sh",
            cron: "0 5 * * 6"
        },
        // 區域網路拓撲與主機服務 Web 視覺化控制台 (WebGL2)，監聽 127.0.0.1:8787
        {
            namespace: "Local",
            name: "Network Topology Web - Always",
            script: "./scripts/network/web/server.mjs",
            args: ["--port", "8787"]
        },
        // Docker buildkit cache 每日 04:00 回收, 保留 5GB LRU; optional: 只在有 Docker 的機器 (liva, mac-server) resume.
        {
            namespace: "Local",
            name: "Docker Build Cache Prune - Daily",
            script: "./scripts/cleanup/docker_build_cache.sh",
            optional: true,
            cron: "0 4 * * *",
            max_restarts: 1
        },
        // Docker dangling image 每週日 03:30 回收; optional: 只在有 Docker 的機器 (liva, mac-server) resume.
        {
            namespace: "Local",
            name: "Docker Image Prune - Weekly",
            script: "./scripts/cleanup/docker_images.sh",
            optional: true,
            cron: "30 3 * * 0",
            max_restarts: 1
        },
        // 每日 06:00 透過 backup CLI 將 ~/Documents 備份至 liva:/mnt/backup-sda1/ (exFAT 相容 rsync 參數); optional: 僅於需要備份的主機 resume.
        {
            namespace: "Backup",
            name: "Documents Backup Liva - Daily",
            script: "backup",
            args: [
                "--no-perms",
                "--no-owner",
                "--no-group",
                "--modify-window=2",
                "/Users/shuk/Documents",
                "liva:/mnt/backup-sda1/"
            ],
            instances: 1,
            cron: "0 6 * * *",
            optional: true
        }
    ]
};
