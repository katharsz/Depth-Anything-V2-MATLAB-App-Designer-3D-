# DepthApp

**Depth Anything V2 × MATLAB App Designer · 单目深度估计与 3D 交互分析工具**

[![License](https://img.shields.io/badge/License-Apache%202.0-blue.svg)](LICENSE)
[![MATLAB](https://img.shields.io/badge/MATLAB-R2020b%2B-orange)](https://www.mathworks.com/products/matlab.html)
[![Python](https://img.shields.io/badge/Python-3.8%20%7C%203.10%20%7C%203.12-blue)](https://www.python.org/)

DepthApp 是一个主要面向 Windows、低功耗 CPU 环境的 MATLAB App。输入一张照片或一个文件夹，即可得到深度图，并继续完成深度显示、测距、ROI 统计、深度剖面、景深模拟、3D 点云/网格导出和多视角物体重建。

模型采用 **Depth Anything V2 Small**，导出为 int8 ONNX 格式并经 ONNX Runtime 在 CPU 上执行。MATLAB 负责界面、状态和几何交互，Python 负责图像预处理与模型推理。

![DepthApp 界面](DepthAppFinal_screenshot.png)

## 功能特性

- **单张/批量深度估计**：支持 JPG、PNG、BMP、TIFF、WebP 等常见图像格式。
- **16 位深度图**：输出 `uint16` 深度矩阵（`0 = 最远`，`65535 = 最近`）及彩色深度可视化。
- **多视图显示**：彩色深度、16 位深度、3D 点阵、点云、景深模拟。
- **测量与统计**：两点测距、测距标定、ROI 统计、深度剖面、角度、面积、平面测量。
- **景深模拟**：根据深度差异生成多级虚化效果，不修改原始深度矩阵。
- **3D 导出**：点云/网格可导出为 PLY、OBJ、STL；支持 3D 视图截图。
- **多视角物体重建**：用 2–8 张照片生成近似的物体点云。
- **多版本 Python 管理**：界面提供 Python 推理版本下拉框，启动脚本会按 MATLAB 版本自动选择兼容的 Python。

## 环境要求

- **Windows 10/11（64 位）**：`start_depthapp.bat` / `setup_python.bat` 为 Windows 批处理脚本。
- **MATLAB R2020b 或更新版本**。
- **仅需 CPU**，不要求独立显卡；首次推理会加载模型，之后复用会话。
- Python 无需手动预装；使用普通发布包时首次配置需要联网，使用离线包或已带运行时的目录时可直接离线运行。

## 快速开始

### 1. 直接运行（推荐）

在项目目录中双击：

```text
start_depthapp.bat
```

启动脚本会查找 MATLAB，读取本机 MATLAB 版本，并选择对应的 Python：

| MATLAB 版本 | 自动选择的 Python |
| --- | --- |
| R2020b – R2022b | Python 3.8.10 |
| R2023a – R2024a | Python 3.10.11 |
| R2024b 及以上 | Python 3.12.8 |

界面左侧的“Python 推理”下拉框可以选择 `自动（推荐）` 或手动指定 3.8 / 3.9 / 3.10 / 3.11 / 3.12。不可用或不兼容的版本会显示“未安装 / 不兼容 / 缺依赖”。

### 2. 如果目录中还没有 Python 运行时

普通发布包（或仅克隆源码）需要先准备对应版本的 Python 和依赖：

```text
setup_python.bat
```

也可以显式指定版本：

```text
setup_python.bat 3.10
setup_python.bat 3.12
```

该脚本会查找本机 64 位 Python、在需要时下载便携版运行时，并安装固定版本的依赖：

```text
onnxruntime 1.19.2
numpy 1.24.4（Python 3.8）/ 1.26.4（Python 3.9+）
Pillow 10.4.0
```

配置完成后再次运行 `start_depthapp.bat`。

### 3. 完整离线使用

如果目标电脑不能联网，可使用离线发布包 `DepthAppFinal_Offline.zip`，或确保目录里同时存在：

```text
runtime/       # Python 3.8.10
deps/          # 3.8 依赖
runtime310/    # Python 3.10.11
deps310/       # 3.10 依赖
runtime312/    # Python 3.12.8
deps312/       # 3.12 依赖
```

解压后直接运行 `start_depthapp.bat` 即可，无需下载。

### 4. 手动在 MATLAB 中启动

```matlab
addpath(pwd);
addpath(fullfile(pwd, 'model'));
rehash toolboxcache;
DepthAppFinal
```

> 注意：`DepthAppStudio.mlapp` 是早期保留的 App Designer 工程文件，不是当前主要入口，也不能用 `run('*.mlapp')` 执行。当前推荐的入口是代码型 App `DepthAppFinal.m`。

## 界面与使用流程

典型流程：

```text
选择图片 → 选择模型尺寸/显示方式 → 选择 Python 版本（默认“自动”）→ 开始推理
        → 查看深度结果 → 测量 / ROI / 剖面 / 景深 / 3D → 保存或导出
```

左侧控制区包含：

| 区块 | 内容 |
| --- | --- |
| 输入 / 推理 | 选择图片、开始推理、保存深度图、Python 推理版本、模型尺寸 392/518/1024 |
| 显示 | 彩色深度、16 位深度、3D 点阵、点云图、景深模拟；colormap、gamma、反色、复位 |
| 交互 | ROI 统计、深度剖面、两点测距、测距标定、3D 拾取 |
| 扩展 | 景深模拟、导出 3D、测量套件（角度/面积/平面）、3D 控制、物体 3D |

快捷操作：

- 鼠标悬停深度图：显示十字线和深度读数；
- 单击：两点测距；双击：复位视角；右键：清除标注 / 复制读数 / 保存当前视图；
- 键盘：`1` 彩色、`2` 16 位、`3` 3D、`4` 景深、`5` 点云；`R` 复位；`C` 清除；`Esc` 回到测距；`Enter` 完成多边形面积。

## 输出格式

```text
输入文件夹/
  照片.jpg
输出文件夹/
  photo_depth16.png      % uint16 深度矩阵，0=远，65535=近
  photo_depth_vis.png    % inferno 彩色预览 + 色标
  index.csv
  run_info.json
```

- 每张图独立做 min/max 归一化，**不同图片的 0–65535 不能直接比较**。
- 彩色图默认显示相对深度 `0–1`；标定后可按 `mm/cm/m/km` 显示，但仍是相对几何的标定值。
- 3D 导出：PLY（带色点云）、OBJ（四边形网格）、STL（三角面片）。

## 技术架构

```text
MATLAB App (DepthAppFinal.m)
  ├─ 界面、回调、状态、缓存、几何交互
  └─ DepthAnythingV2.m
        └─ pyenv 调用 Python
              └─ depth_infer_embedded.py
                    ├─ PIL：读取图片 / 归一化 / 缩放
                    ├─ ONNX Runtime：int8 ONNX 推理
                    └─ 后处理：深度归一化、16 位 PNG、JSON 摘要
```

- **ONNX**：开放神经网络交换格式，用来保存计算图和权重；把模型与 PyTorch 等训练框架解耦。
- **ONNX Runtime**：高性能推理引擎，本项目的 ONNX 模型在 CPU 上执行。
- **Python 桥接**：MATLAB 的 `pyenv` 调用 Python 推理脚本。这样不必依赖 MATLAB 版本绑定的 ONNX 导入能力，也更容易兼容 R2020b 及之后的版本。
- 推理结果会缓存到 `DepthMatrix`；后续 ROI、测距、景深、3D 等交互不再重复调用 Python。

## 项目文件

| 文件 / 目录 | 作用 |
| --- | --- |
| `DepthAppFinal.m` | 当前主 App（代码型 App Designer 结构），包含界面、回调和 Python 版本选择 |
| `DepthAnythingV2.m` | MATLAB ↔ Python 桥接类，管理 `pyenv` 会话与推理参数 |
| `depth_infer_embedded.py` | 单文件推理引擎，模型已内联 |
| `model/DepthAppModel.m` | 无 UI 推理/几何层，可供二次开发或脚本调用 |
| `depth_python_versions.m` | 界面支持的 Python 版本列表 |
| `depth_python_compatible.m` | 按 MATLAB 版本判断 Python 兼容性 |
| `depth_python_probe.m` | 查询 Python 版本号和位数 |
| `find_depth_python.m` | MATLAB 侧 Python 查找器 |
| `depthapp_pick_python.ps1` | 根据 MATLAB 版本自动选择默认 Python |
| `setup_python.bat` | 查找/下载 Python 并安装依赖 |
| `start_depthapp.bat` | 设置环境并启动 MATLAB App |
| `find_python.ps1` | PowerShell 侧 Python 查找与下载 |
| `requirements.txt` / `requirements-py39plus.txt` | Python 依赖固定版本 |
| `DepthAppStudio.mlapp` | 早期 `.mlapp` 工程文件（保留，不是主入口） |
| `ALGORITHMS.md` | 算法、公式与函数索引 |
| `DepthApp_Test_Report.md` | 测试记录 |
| `docs/DEPLOYMENT.md` | 历史部署与排错说明 |
| `LICENSE` | Apache License 2.0 |
| `NOTICE` | 模型与第三方组件归属说明 |

> GitHub 仓库默认的 `.gitignore` 会忽略 `runtime*/`、`deps*/`、`*.zip` 等大体积文件，建议把 `DepthAppFinal.zip` / `DepthAppFinal_Offline.zip` 作为 Releases 资产发布。若希望克隆仓库即可离线运行，也可以移除 `.gitignore` 中对应的忽略规则并提交运行时目录。

## 性能与限制

- 24 MP 照片、`MaxOutput=1024` 时，单张约 0.6–1.0 秒（4 线程 CPU）；首次加载模型约 2–6 秒。
- 模型输出是**相对逆深度**，不是米制深度；测距、标定和 3D 重建都在这个相对尺度上进行。
- 单图 3D 只能恢复可见表面；物体 3D 是 2–8 张转台照片的近似反投影，不做 ICP/稠密重建。
- STL 默认是开放曲面（2.5D 深度没有背面/侧面），3D 打印前需要补洞或加厚。
- 置信度低的图片（大面积天空、逆光、无纹理等）不建议用于测量或 3D。

## 排错

先运行诊断：

```text
start_depthapp.bat check
```

它会输出 `APP_DIR / MATLAB_RELEASE / PY_SETUP_TARGET / TARGET_PY / TARGET_DEPS / MATLAB` 等信息。

常见问题：

- **找不到 Python**：运行 `setup_python.bat`，或使用离线包；也可以设置 `DEPTH_PYTHON` 后重启 MATLAB。
- **`No module named onnxruntime`**：依赖没有安装到所选版本的 `deps*` 目录，重新运行 `setup_python.bat <版本>`。
- **提示“无法使用 Python，请改用 64-bit Python”**：确认选择的是 64 位且与当前 MATLAB 兼容的 Python（R2020b–R2022b 选 3.8，R2023a–R2024a 选 3.10，R2024b+ 选 3.12）。
- **MATLAB 已加载另一个 Python**：MATLAB 不支持热切换 `pyenv`，关闭 MATLAB 后重新运行 `start_depthapp.bat`。
- **旧版 MATLAB 报 `uifigure ... 不支持该功能`**：确认使用的是当前目录的 `DepthAppFinal.m`（已移除旧版 `HighlightColor` 并处理 `BorderColor` / `BorderType` 兼容性）。
- **中文路径**：项目已按 UTF-8 处理，已测试中文和空格路径；如仍异常，可先放到纯英文路径验证。

更多历史部署细节见 [docs/DEPLOYMENT.md](docs/DEPLOYMENT.md)。

## 许可与归属

本项目源代码采用 **Apache License 2.0** 许可，详见 [LICENSE](LICENSE)。

内联模型为 **Depth Anything V2 Small**（int8 ONNX 量化版）。根据上游项目说明，Depth Anything V2 Small 模型采用 Apache-2.0 许可；Base/Large/Giant 模型采用 CC-BY-NC-4.0。本项目仅使用 Small 模型，不包含后三者。

- Depth Anything V2: <https://github.com/DepthAnything/Depth-Anything-V2>
- 模型页面: <https://huggingface.co/depth-anything/Depth-Anything-V2-Small-hf>

第三方组件包括 Python（PSF License）、ONNX Runtime（MIT）、NumPy（BSD-3-Clause）、Pillow（HPND）等；完整的归属说明见 [NOTICE](NOTICE)。本项目与 MathWorks、ONNX Runtime 或 Depth Anything V2 作者没有官方关联。

## 致谢

- [Depth Anything V2](https://github.com/DepthAnything/Depth-Anything-V2)：单目深度估计模型与论文工作。
- [ONNX Runtime](https://onnxruntime.ai/)：跨平台 CPU 推理引擎。
- MATLAB App Designer 与 `pyenv` 提供的 MATLAB–Python 接口。
