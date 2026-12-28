# 封锁区：余生 1.23.0「守夜」 · 桌面试玩版

[下载 Windows 和 Linux 合集（约 101 MiB）](https://github.com/hypetia/live_forever/archive/refs/heads/downloads-v1.23.0.zip)

先完整解压下载的合集，进入含有 `Windows.cmd` 和 `Linux.sh` 的目录。保留所有分卷的原名和位置。脚本仅在本地合并文件并检查 SHA-256，无需管理员权限。

- **Windows x64**　双击 `Windows.cmd`，看到 Verified 后，右键新生成的 `live_forever_v1.23.0_windows_x64.zip`，选择「全部解压」，打开解压后的 `LiveForever.exe`。
- **Linux x64**　在该目录运行 `sh Linux.sh`，校验成功后运行 `unzip live_forever_v1.23.0_linux_x64.zip -d game` 和 `./game/LiveForever.x86_64`。
- 也可手动合并对应系统的分卷。按编号从 00 开始依次二进制拼接，校验值见 `SHA256SUMS.txt`。Windows 共 11 卷，Linux 共 9 卷。

[对应源码](https://github.com/hypetia/live_forever/tree/f0ed89f3c314c8afd5ee1e2a904073abf4949728) · [游玩指南](https://github.com/hypetia/live_forever/blob/main/docs/night-shift/游玩指南.md)

Linux 版已运行测试。Windows 包已做结构及文件校验，尚未在 Windows 实机运行。两份游戏包均含引擎和字体许可。
