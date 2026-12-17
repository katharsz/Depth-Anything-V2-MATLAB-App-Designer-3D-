# DepthApp 发行说明

**发布日期：** 2026-12-17  
**建议 Release Tag：** `v2026.12.17`  
**下载文件：** `DepthAppFinal.zip`（标准版） / `DepthAppFinal_Offline.zip`（离线完整版）

本次发布提供两个压缩包。**两个版本的功能、App 代码和模型完全一致，区别只在是否打包了 Python 运行时和依赖。**

## 两个版本怎么选

| 对比项 | 标准版 `DepthAppFinal.zip` | 离线完整版 `DepthAppFinal_Offline.zip` |
| --- | --- | --- |
| 文件大小 | 23,185,635 字节（约 23.2 MB） | 164,545,473 字节（约 164.5 MB） |
| 是否包含 Python | **不包含** | **包含** Python 3.8.10 / 3.10.11 / 3.12.8 |
| 是否包含 Python 依赖 | **不包含**（onnxruntime / numpy / Pillow 等由 `setup_python.bat` 安装） | **包含** 三个版本各自对应的依赖 |
| 首次启动环境 | 需要联网自动下载安装；或本机已有兼容的 64 位 Python + 依赖 | 解压后无需联网即可运行 |
| 适用场景 | 有网络、希望下载体积更小 | 无网络电脑、机房、课堂演示、不想配置 Python 环境 |
| 推荐用户 | 普通联网用户 | 离线用户 / 部署环境不固定的用户 |

> **一句话选择：** 有网选 `DepthAppFinal.zip`，没网选 `DepthAppFinal_Offline.zip`。不要只下载到一半，也不需要两个都安装。

## 两个版本的共同点

- 支持 **MATLAB R2020b 及以上版本**，Windows 10/11 64 位。
- 同一个 App：单张/批量深度估计、16 位深度图、彩色深度图、测距、ROI、剖面、景深模拟、PLY/OBJ/STL 导出、物体 3D 重建。
- 同一个推理内核：**Depth Anything V2 Small**（int8 ONNX，约 27.5 MB），ONNX Runtime CPU 推理，不要求 GPU。
- 支持界面左侧的 **Python 推理**版本下拉框：`自动（推荐）`、3.8、3.9、3.10、3.11、3.12。
- 都包含完整的项目源码、启动脚本、README、LICENSE、NOTICE 和部署文档。
- 解压后顶层目录均为 `DepthApp_Final/`。

## 启动方式

### 标准版 `DepthAppFinal.zip`

首次使用需要能访问 python.org 和 PyPI：

```text
解压 DepthAppFinal.zip
双击 start_depthapp.bat
```

`start_depthapp.bat` 发现对应版本的 Python 尚未配置时，会自动调用 `setup_python.bat <目标版本>`。也可以手动先准备环境：

```text
setup_python.bat
setup_python.bat 3.10
setup_python.bat 3.12
```

如果启动脚本提示找不到 MATLAB，可先指定完整路径：

```bat
set MATLAB_EXE=C:\Program Files\MATLAB\R2024b\bin\matlab.exe
```

### 离线完整版 `DepthAppFinal_Offline.zip`

已经内置三套便携运行时及依赖，不需要网络：

```text
解压 DepthAppFinal_Offline.zip
双击 start_depthapp.bat
```

如需确认启动环境：

```text
start_depthapp.bat check
```

会输出 `MATLAB_RELEASE`、`PY_SETUP_TARGET`、`TARGET_PY` 等信息。

## Python 版本对应关系

| MATLAB 版本 | 自动选择的 Python | 说明 |
| --- | --- | --- |
| R2020b – R2022b | 3.8.10 | 兼容旧版 MATLAB |
| R2023a – R2024a | 3.10.11 | 自动匹配 |
| R2024b 及以上 | 3.12.8 | 自动匹配 |

界面中的“Python 推理”下拉框可以覆盖自动选择；不兼容或未安装的版本会显示相应提示。具体规则和排错方法见包内 `README.md` 与 `docs/DEPLOYMENT.md`。

## 本版更新

- 提供**标准版 / 离线完整版**两种发行包，功能一致、按网络环境选择。
- 支持 Python 3.8 / 3.10 / 3.12 随包分发，并按 MATLAB 版本自动选择兼容版本；界面支持手动切换。
- 提高与旧版 MATLAB 的 `uifigure` 兼容性，兼容旧版主题属性。
- 标准版保持轻量；离线版内置三套 Python 运行时和依赖，可直接离线部署。
- 同步更新项目 `README.md`、`LICENSE`（Apache-2.0）和 `NOTICE`（模型/第三方组件归属说明）。

## 文件校验

**`DepthAppFinal.zip`（标准版）**

```text
SHA-256: 04831A39916A90ED34022D9B95FE120BF1EF7060929AF775D10947BA4EEA174D
```

**`DepthAppFinal_Offline.zip`（离线完整版）**

```text
SHA-256: 636B76631493B06D3605A0C35EA6C7436D24A6C6018B4FA8435DB628B098E750
```

## 注意事项

- 从旧目录升级时，建议解压到新文件夹，避免旧 `python_path*.txt` 中的绝对路径或旧 `runtime` / `deps` 目录干扰。
- 如果之前已经运行过 App，切换 Python 版本前请先关闭 MATLAB；MATLAB 不支持在同一进程内热切换已加载的 Python。
- 模型首次加载约需 2–6 秒；之后复用会话，单张 24 MP 图片、`MaxOutput=1024` 在 4 线程 CPU 上约需 0.6–1.0 秒。
- 模型输出是**相对逆深度**，不是米制距离；不同图片之间的 16 位数值不能直接比较。STL 为开放曲面，3D 打印前需要补洞或加厚。
- 如果遇到启动、Python 或依赖问题，先运行 `start_depthapp.bat check`，再对照包内 `README.md` 的排错章节。

## 许可

本项目源码采用 **Apache License 2.0**。内联的 **Depth Anything V2 Small** 模型按上游说明采用 Apache-2.0；第三方组件归属见包内 `LICENSE` 与 `NOTICE`。

- Depth Anything V2 官方仓库：<https://github.com/DepthAnything/Depth-Anything-V2>
- 模型页面：<https://huggingface.co/depth-anything/Depth-Anything-V2-Small-hf>
