# Strata 远程（strata_remote）

[English](README_en.md) | **简体中文**

Android 手机应用，远程操控 Strata 本地大模型推理服务：查看当前模型、测速、监控 GPU/CPU/内存占用、切换模型、远程开机（Wake-on-LAN）。

**本应用不含任何内置地址、端口或密钥**——所有接口信息由用户在「设置」页自行填写，适合作为开源通用工具分发。

## 界面截图

| 状态 | 模型 | 监控 | 电源 |
|---|---|---|---|
| ![状态页](docs/screenshots/status.jpg) | ![模型页](docs/screenshots/models.jpg) | ![监控页](docs/screenshots/monitor.jpg) | ![电源页](docs/screenshots/power.jpg) |

## 功能

| 页面 | 功能 | 依赖接口 |
|---|---|---|
| 状态 | 连接状态、当前已加载模型、一键测速（首字延迟 / token/秒） | 推理接口 |
| 模型 | 已装模型列表、切换/加载模型、卸载当前实例 | 管理接口 |
| 监控 | GPU 利用率/温度/显存/功耗、CPU 负载、内存、实时生成速度、最近请求记录（4 秒自动刷新） | 管理接口 |
| 电源 | WoL 唤醒包发送；Strata 启动/停止命令（可复制）；可选远程关机端点 | 设置项 |
| 设置 | 全部接口地址、WoL 参数、启动/停止命令、连接测试 | — |

## 两级接口设计

Strata 宿主服务监听两个端口：

1. **推理接口**（共享口，监听 `0.0.0.0`）：OpenAI 兼容的 `/v1/models`、`/v1/chat/completions`。局域网内手机可直连；外网通过反向代理（如 Lucky、Nginx、Cloudflare Tunnel）暴露即可。
2. **管理接口**（宿主口，Strata 默认只绑 `127.0.0.1`）：`/api/native`（模型列表/加载）、`/api/monitor`（实时遥测）。**默认情况下手机无法直连**，需要用户自行将其代理到局域网或外网（端口转发、反代、隧道均可）后，在设置中填写地址。未填写时，应用仍可正常显示当前模型并测速，仅模型切换与监控不可用。

鉴权密钥（可选）：若推理接口设置了 API key，在设置中填写后会以 `Authorization: Bearer <key>` 透传。

## 远程开机（WoL）

- 在设置中填写目标电脑的 MAC 地址、广播地址与端口（默认 9）。
- WoL 魔术包是局域网 UDP 广播。局域网内手机可直接发送并开机；**外网也能开机**——在路由器（或 NAS）上配一条 UDP 转发，把外网发来的包转到局域网广播地址即可，本应用只负责发出数据包。

## 参数填写示例

所有参数在「设置」页填写。下表给出每项示例（地址按你的实际环境替换）：

| 参数 | 示例 | 说明 |
|---|---|---|
| 推理接口地址 | `http://192.168.1.2:47832` | Strata 推理接口地址。局域网填直连地址，外网填反代地址。必填。 |
| 管理接口地址 | `http://192.168.1.2:47831` | Strata 管理接口地址（模型切换、监控用）。需自行代理到局域网/外网后手机才能访问。可选。 |
| API 密钥 | 留空 | 仅当推理接口设置了密钥才填写。可选。 |
| 目标 MAC 地址 | `AA:BB:CC:DD:EE:FF` | 电脑网卡 MAC 地址，用于远程开机。 |
| 广播地址 | `192.168.1.255` | 局域网广播地址；外网开机可填公网 IP/域名（需在路由器配 UDP 转发）。 |
| 端口 | `9` | WoL 端口，一般填 9。 |
| 电脑 SSH 地址 | `192.168.1.2:22` | 电脑的 SSH 地址，用于远程关机与启停 Strata。不填端口默认 22。 |
| SSH 用户名 | `your-pc-user` | 电脑上的登录用户名。 |
| SSH 密码 | （电脑登录密码） | 电脑的登录密码。 |
| 启动命令 | `powershell -Command "Start-Process strata-desktop.exe"` | 经 SSH 在电脑上执行的启动命令。 |
| 停止命令 | `taskkill /IM strata.exe /F` | 经 SSH 在电脑上执行的停止命令。 |

## 构建

```bash
export JAVA_HOME=<jdk-17 路径>
export ANDROID_HOME=<android-sdk 路径>
export PATH=<flutter bin>:$JAVA_HOME/bin:$ANDROID_HOME/platform-tools:$PATH
cd strata_remote
flutter pub get
flutter analyze
flutter test
flutter build apk --release
# 产物：build/app/outputs/flutter-apk/app-release.apk
```

## 技术栈

Flutter（Material 3，浅色冰川蓝主题）；依赖仅 `http` 与 `shared_preferences`。设置持久化于应用私有存储。测速通过流式 `/v1/chat/completions` 实测首字延迟与 `usage.completion_tokens` 计算生成速度。

## 已知限制

- 管理接口未代理时，模型切换与监控页不可用（应用内已明确提示）。
- WoL 外网开机需在路由器（或 NAS）配一条 UDP 转发；未配置时外网无法开机。
- Strata 宿主服务自身没有对外可用的关机 API，远程关机为可选项：用户可自填任意 HTTP 端点，应用向其发送 POST。