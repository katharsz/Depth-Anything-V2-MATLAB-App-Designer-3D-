> 历史部署与排错文档（旧版 README）。当前项目入口、使用方式和许可说明请以根目录 [README.md](../README.md) 为准。

# Depth Anything V2 × MATLAB App Designer

一个面向低功耗 CPU 的深度估计 App：输入照片/文件夹，输出 16 位深度图、彩色深度图、ROI/剖面/测距/景深模拟，以及 PLY/OBJ/STL 三维模型。

模型 `Depth Anything V2 Small`（int8 ONNX，27.5 MB）已经压缩内联进
`depth_infer_embedded.py`，运行时不需要额外的 `.onnx` 文件。

> **MATLAB 版本与 Python（多版本）**：本发布包支持 **MATLAB R2020b 及更新版本**，
> 并按 MATLAB 版本自动选择合适的 Python。R2020b 使用内置 **64 位 Python 3.8.10**；
> R2023a–R2024a 使用内置 **64 位 Python 3.10.11**；R2024b 及更新版本使用内置
> **64 位 Python 3.12.8**（也保留了上一版的 3.12 环境）。界面左侧“Python 推理”
> 下拉框可选 `自动（推荐）`、3.8、3.9、3.10、3.11、3.12，并会显示“内置 / 本机 /
> 未安装 / 不兼容 / 缺依赖”等状态。依赖版本固定为 `onnxruntime 1.19.2`、
> `numpy 1.24.4`（3.8）或 `1.26.4`（3.9+）、`Pillow 10.4.0`。

> **重要：`.mlapp` 不是脚本，不能 `run('DepthAppStudio.mlapp')`，也不要在 MATLAB 当前文件夹里双击它。**
>
> 直接运行会报 `文件: DepthAppStudio.mlapp 行: 5 列: 17 运算符的使用无效`，因为 MATLAB 把 zip 容器当成脚本文本读取。
>
> 正确启动方式只有两种：
> - 双击 `start_depthapp.bat`（推荐，自动设路径、Python 和缓存）；
> - 或在命令行执行 `appdesigner('...\DepthAppStudio.mlapp')` 打开 App Designer，再点“运行”。
>
> 只想直接跑界面时，用 `DepthAppFinal` 类名启动，不要带 `.mlapp` 后缀。

---

## 1. 换电脑后怎么启动（推荐）

### 第一次使用

1. 把整个 `DepthApp_Final` 文件夹复制到新电脑（路径尽量不含空格/特殊符号）。
2. 目标机不需要预先安装 Python。离线包已经带有 `runtime`（3.8.10）、
   `runtime310`（3.10.11）和 `runtime312`（3.12.8）三套便携运行时；普通 zip 首次使用时直接运行
   `setup_python.bat` 即可，它会自动读取本机 MATLAB 版本并选择对应 Python：
   R2020b–R2022b 使用 3.8，R2023a–R2024a 使用 3.10，R2024b 及更新版本使用 3.12。
   也可以显式指定版本，例如 `setup_python.bat 3.12`、`setup_python.bat 3.10`
   或 `setup_python.bat 3.8`。
3. 双击（或先选好版本）：

```text
setup_python.bat
```

它会：

- 按目标版本自动查找 64 位 Python（`DEPTH_PYTHON` / `DEPTH_PYTHON_310` →
  `python_path*.txt` → 本目录 `runtime` / `runtime310` / `runtime312` → `py -3.10`
  → `where python` → 常见安装目录）；
- 把路径写入 `python_path_310.txt`（3.8 写入 `python_path.txt`，3.12 写入
  `python_path_312.txt`）；
- 把对应版本的 `onnxruntime / numpy / Pillow` 安装到 `deps310` / `deps312`
  （3.8 使用 `deps`）；
- 如果找不到目标版本，就用 PowerShell 下载对应便携版到 `runtime310` / `runtime312`
  （3.8 到 `runtime`），
  再安装依赖。
  > Microsoft Store 的 `WindowsApps\python.exe` 只是别名，脚本会跳过它。

> **目标机没有 Python、也不能联网**：使用 `DepthAppFinal_Offline.zip`（比普通 zip 大，
> 内含 `runtime/`、`deps/`、`runtime310/`、`deps310/`、`runtime312/`、`deps312/`）。
> 解压后直接双击
> `start_depthapp.bat` 即可；脚本会发现本目录的便携 Python，不会下载。
> 普通 `DepthAppFinal.zip` 不含任何运行时，首次运行对应版本的 `setup_python.bat`
> 需要联网；在界面的“Python 推理”下拉框中选择目标版本即可。

4. 双击：

```text
start_depthapp.bat
```

它会查找 MATLAB，并按 MATLAB 版本选择默认 Python（R2020b–R2022b 用 3.8，
R2023a–R2024a 用 3.10，R2024b 及更新版本用 3.12）；若对应版本还没有可用配置，会自动运行
`setup_python.bat <目标版本>`。实际推理使用哪个 Python，仍可在界面左侧
“Python 推理”下拉框中覆盖（默认 `自动（推荐）`）。

> 本版本的 Python 多版本选择功能实现在代码型 App `DepthAppFinal.m` 中，启动脚本和
> 实际运行都使用它。`DepthAppStudio.mlapp` 保留为早先的 App Designer 设计器工程；
> 如果要在 App Designer 里编辑最新界面，需要把 `DepthAppFinal.m` 中新增的 Python
> 下拉框及对应回调同步到该工程中，或直接在 App Designer 中新建工程并导入 `DepthAppFinal.m`。

> 如果不想用 bat：在 MATLAB 中设置环境变量后启动即可：
>
> ```matlab
> setenv('DEPTH_PYTHON', 'C:\Python38\python.exe');
> setenv('DEPTH_PYTHONPATH', 'D:\depth_app\deps');
> addpath('D:\depth_app');
> addpath(fullfile('D:\depth_app', 'model'));
> rehash toolboxcache
> app = DepthAppFinal;
> ```
> 若使用 Python 3.10/3.12，把 `DEPTH_PYTHON` 指向对应版本的 `python.exe`，
> `DEPTH_PYTHONPATH` 指向 `deps310` / `deps312`（或直接在界面里选择
> “3.10.11 内置” / “3.12.8 内置”）。

### 已经装过 Python / 依赖

只运行 `start_depthapp.bat`。如果 MATLAB 已经打开，先关闭再运行，避免旧类缓存。

### 启动失败先跑诊断

```text
start_depthapp.bat check
```

会输出 `APP_DIR / MATLAB_RELEASE / PY_SETUP_TARGET / TARGET_PY / TARGET_DEPS /
PYTHON38 / PYTHON310 / MATLAB`，但不启动 MATLAB。把这段输出发回来即可快速定位。

常见的换电脑问题：

1. **复制了旧 `python_path*.txt`**：里面的 `E:\dshwork\...` 是上一台机器的绝对路径。
   新版 `start_depthapp.bat` 会发现路径失效并自动调用 `setup_python.bat` 重写；
   如果仍失败，删除 `python_path.txt` / `python_path_310.txt` 后重新运行。
2. **MATLAB 不在 PATH**：把 `MATLAB_EXE` 设为完整路径，例如
   `set MATLAB_EXE=C:\Program Files\MATLAB\R2020b\bin\matlab.exe`，再运行。
3. **Python 版本/位数不匹配**：`find_python.ps1` 只接受目标主次版本且 64 位的
   Python（3.8 / 3.9 / 3.10 / 3.11 / 3.12）；没有匹配版本时会下载对应便携版到
   本目录 `runtime` / `runtime310` / `runtime312` 等。WindowsApps 的 `python.exe` 是商店别名，
   会被跳过。
4. **首次安装需要网络**：默认发布 zip 不携带 Python 运行时和依赖；首次
   `setup_python.bat` 需要能访问 python.org 和 PyPI。离线机器需要提前把
   `runtime`、`deps`、`runtime310`、`deps310`、`runtime312`、`deps312`
   一起复制过去（或直接使用离线 zip）。
5. **MATLAB 里已经加载了另一个 Python**：重启 MATLAB 后再运行 bat，避免
   `pyenv` 已绑定旧解释器。
6. **旧版 MATLAB 报“通过 uifigure 函数创建的图窗不支持该功能”**（`DepthAppFinal/applyTheme` 中的 `HighlightColor`）：
   `uifigure` 面板在旧版 MATLAB 中不支持 `HighlightColor`。当前目录中的
   `DepthAppFinal.m` 已移除该属性，并对 `BorderColor` / `BorderType` 做了版本兼容处理。
   如果仍看到此报错，说明运行的还是旧的 `DepthAppFinal.m`：请关闭所有 MATLAB 窗口，
   重新解压覆盖更新后的文件后再运行 `start_depthapp.bat`。可用 `start_depthapp.bat check`
   确认实际启动的 `MATLAB` 路径。
7. **启动或推理时弹窗“模型加载失败 / 无法使用 Python。请改用 64-bit Python。”**：
   这说明选中的 Python 不是 64 位，或版本与当前 MATLAB 不兼容
    （例如 R2020b 不能用 Python 3.10/3.12；R2023a+ 现在自动优先使用 3.10/3.12）。
   先运行 `start_depthapp.bat check`，确认 `PYTHON38` / `PYTHON310` 指向本目录的
   64 位 `runtime\python.exe` / `runtime310\python.exe` / `runtime312\python.exe`。然后在界面“Python 推理”
   下拉框里选择标有“内置”的版本（R2020b–R2022b 选 3.8，R2023a–R2024a 选 3.10，
   R2024b+ 选 3.12），或使用
   `DepthAppFinal_Offline.zip` 直接解压运行。如果仍失败，删除旧的 `python_path*.txt`，
   并确认环境变量 `DEPTH_PYTHON` / `DEPTH_PYTHON_310` 没有指向 32 位 Python。

### 手动运行 `.mlapp`

```matlab
addpath('D:\depth_app');
addpath(fullfile('D:\depth_app', 'model'));
rehash toolboxcache
appdesigner('D:\depth_app\DepthAppStudio.mlapp');
```

---

## 2. 文件说明（精简后）

| 文件 | 作用 |
| --- | --- |
| `DepthAppStudio.mlapp` | **主界面**，App Designer 工程，20 行控制区 + 双视图 |
| `DepthAppFinal.m` | 同功能的代码型 App，`.mlapp` 打不开时的备用入口 |
| `DepthAnythingV2.m` | 持久化 Python/ONNX 会话的桥接类 |
| `depth_infer_embedded.py` | 单文件推理引擎，模型已内联 |
| `depth_python_versions.m` | 界面支持的 Python 主次版本列表（3.8–3.12） |
| `depth_python_probe.m` | 运行 Python 解释器，返回版本、位数和主次版本 |
| `depth_python_compatible.m` | 按 MATLAB 版本判断 Python 兼容性 |
| `find_depth_python.m` | Python 查找器（bat 之外的 MATLAB 兜底） |
| `depthapp_pick_python.ps1` | 根据本机 MATLAB 版本自动选择默认 Python 版本（R2020b–R2022b→3.8，R2023a–R2024a→3.10，R2024b+→3.12） |
| `setup_python.bat` | 查找 Python、写路径、安装依赖 |
| `start_depthapp.bat` | 读取路径、设置环境变量、启动 MATLAB |
| `model\DepthAppModel.m` | 无 UI 推理/几何层，供二次开发或脚本调用 |
| `requirements.txt` | Python 3.8 依赖固定版本（onnxruntime 1.19.2 / numpy 1.24.4 / Pillow 10.4.0） |
| `requirements-py39plus.txt` | Python 3.9+ 依赖固定版本（onnxruntime 1.19.2 / numpy 1.26.4 / Pillow 10.4.0） |
| `ALGORITHMS.md` | 算法、公式和函数索引 |
| `README.md` | 本文件 |
| `DepthAppFinal_screenshot.png` | 界面截图（可选） |

开发用文件（`depth_infer.py`、`build_embedded.py`、迁移文档、旧 `.mlapp`、截图等）已移到
`depth_app` 之外的 `_dev` 目录，不进入发布包。

---

## 3. Python 路径规则

`DepthAppFinal` 的“Python 推理”下拉框包含 `自动（推荐）`、3.8、3.9、3.10、3.11、
3.12，并会调用 `find_depth_python(root, requested)` 按所选主次版本查找 Python：

1. 版本对应环境变量：`DEPTH_PYTHON` / `DEPTH_PYTHON_310` / `DEPTH_PYTHON_3_10` 等；
2. `depth_app\python_path.txt`（3.8）或 `python_path_310.txt`（3.10）等；
3. 应用目录下的 `runtime\python.exe`、`runtime310\python.exe` 等（或 `versions\...`）；
4. 已加载的 MATLAB `pyenv`；
5. `py -3.10 -c "..."`；
6. `where python`；
7. `%LOCALAPPDATA%\Programs\Python\Python3*`、`%ProgramFiles%\Python3*` 等常见目录。

依赖目录按所选版本和以下顺序查找：

1. `depth_app\deps`（3.8）或 `depth_app\deps310`（3.10）等版本对应目录；
2. 对应环境变量 `DEPTH_PYTHONPATH_310` / `DEPTH_PYTHON_DEPS_310` 等；
3. `depth_app\deps\3.10` / `deps\py310` 等子目录。

`自动（推荐）` 会先根据当前 MATLAB 版本过滤兼容版本，并按已安装/内置的版本自动选择：
R2020b–R2022b 优先 3.8；R2023a–R2024a 优先 3.10；R2024b 及更新版本优先 3.12。
已经由 MATLAB 加载过的 `pyenv` 也会被
复用（前提是版本兼容）。

所以换电脑只需要：

```text
setup_python.bat
start_depthapp.bat
```

---

## 4. 界面与功能

左侧控制区：

| 区块 | 功能 |
| --- | --- |
| 输入/推理 | 选图、开始推理、保存深度图、Python 推理版本选择、模型尺寸 392/518 |
| 显示 | 彩色、16 位、3D 点阵、点云图、景深模拟；colormap、gamma、反色、复位 |
| 交互 | ROI 统计、深度剖面、两点测距、测距标定、3D 拾取 |
| 扩展 | 景深模拟、导出 3D、测量套件（角度/面积/平面）、3D 控制、物体 3D |

### 本轮 P0 改进

- **标定同步色标**：完成“测距标定”后，彩色/16 位/3D/点云的色标会从相对
  `0–1` 切换为标定单位（`mm/cm/m/km` 自动选择），不会再出现“状态栏说已标定、
  图上还是相对色标”的矛盾。
- **置信度提示**：推理后状态栏显示 `置信度：高/中/低`，鼠标悬停可看
  `无效/天空比例、有效对比度、raw 范围`；低置信度会弹一次警告，提示不要
  用天空占比过高、逆光或无纹理的图做测量/3D。
- **视图状态**：手动切换彩色/16 位/3D/点云/景深后，状态栏会刷新为当前视图，
  并保留置信度等级，不再残留上一次“景深模拟/物体 3D”的旧文字。

### 本轮 P1 改进

- **批量文件夹**：深度图右键 →“批量处理文件夹...”，逐张推理并写入
  `<文件夹>\_depth_batch\<图片名>_depth`；程序化入口为 `app.runBatch(folder, outRoot)`。
- **会话报告**：右键 →“导出会话报告...”，输出 JSON（输入、深度路径、置信度、
  标定、ROI、剖面、测距、当前视图）；程序化入口为 `app.saveSession(filename)`。
- **缓存**：推理时同时缓存 `VisImage` 和 `DepthMatrix`，切换彩色/调 gamma 不再重复
  读取 1024 PNG；`InputWarning` 会记录 RGBA 透明合成和小图提示。
- **透明/小图**：RGBA 按白底合成，不再直接丢弃 alpha；最小边 <64 px 时状态栏提示
  结果仅供参考。PNG 不再触发 MATLAB 的 AutoOrient 警告。

### P2 说明与边界

- **STL** 默认仍是开放曲面（2.5D 深度没有背面/侧面），3D 打印前需补洞/加厚；
  `writeStl` 内部保留可选的底板/边墙实验，但零深度退化点仍可能产生非流形边，
  不能宣传为“可直接打印的水密实体”。
- **物体 3D** 仍是 2–8 张转台近似反投影，没有特征匹配/ICP；自由拍摄精度有限。
- **相对逆深度**不是米制；标定只给全局比例，不能恢复焦距、镜头畸变或绝对距离。
  Metric 模型/相机内参需要接入 `Depth Anything V2 Metric` 或额外标定数据。
- **高质量**可用 `518` 档；当前 `MaxOutput=1024`，更高精度测量建议直接使用模型
  原始分辨率输出或后接引导滤波/多视融合。

### 测试库

本轮在原有 12 张主图 + 日落/站台 + 8 种格式变体之外，新增 17 张网络图
（玻璃/反光、夜景、雾、天空、微距水滴、室内、雪地、城市、人像、逆光等）。
Python 17/17、MATLAB App 批量 17/17 成功；逐图质量统计见
`DepthApp_Test_Report.md` 的“扩展测试库”章节。

鼠标：

- 深度图悬停：十字线 + 读数；
- 单击：两点测距；
- 双击：复位视角；
- 右键：清除标注 / 复制读数 / 保存当前视图。

键盘：

- `1` 彩色、`2` 16 位、`3` 3D、`4` 景深、`5` 点云；
- `R` 复位、`C` 清除、`Esc` 回到测距、`Enter` 完成多边形面积。

---

## 5. 输出格式

```text
输入文件夹/
  照片.jpg
输出文件夹/
  photo_depth16.png      % uint16 矩阵，0=远，65535=近
  photo_depth_vis.png    % inferno 彩色预览 + 可读数色标
  index.csv
  run_info.json
```

- 每张图独立 min/max 归一化，跨图 16 位数值不能直接比较。
- 彩色图色标默认相对深度 `0–1`；命令行加 `--scale-m` 可换算为 `mm/cm/m/km`，
  但它仍是相对几何的标定值，不是相机到物体的绝对距离。
- 3D 导出：PLY（点云）、OBJ（四边形网格）、STL（三角面片）；STL 是开放曲面，
  3D 打印前需要补洞/加厚。

---

## 6. 性能与限制

- 24 MP 照片，`MaxOutput=1024`：单张约 0.6–1.0 s（4 线程，CPU）。
- 首次加载模型约 2–6 s；之后复用同一个 Python/ONNX 会话。
- 低功耗设备可用 2 线程（约慢 10–15%）。
- 模型输出是**相对逆深度**，不是米制深度；测距/3D 都是在这个相对尺度上做几何。
- 单图 3D 只能恢复可见表面；物体 3D 采用 2–8 张转台照片的近似反投影，不做 ICP/稠密重建。
- “磨砂玻璃”是深色半透明卡片的视觉风格。App Designer 本身没有跨平台的系统级
  backdrop blur / acrylic；真正的 Windows 亚克力需要额外的系统合成层，不能只靠 `.mlapp` 实现。

---

## 7. 常见问题

**提示找不到 Python**

先运行 `setup_python.bat`；或设置：

```bat
set DEPTH_PYTHON=C:\Python38\python.exe
set DEPTH_PYTHONPATH=D:\depth_app\deps
```

然后重启 MATLAB。

**`No module named onnxruntime`**

依赖没装到 `deps`，或 `DEPTH_PYTHONPATH` 没指向它。重新运行 `setup_python.bat`。

**MATLAB 已加载了另一个 Python**

```matlab
pyenv
```

如果 `Executable` 不是 `DEPTH_PYTHON` 指向的解释器，必须重启 MATLAB；MATLAB 不支持热切换。

**`.mlapp` 打开报错**

先关闭旧 MATLAB，再运行 `start_depthapp.bat`。不要同时保留多个同名 `.mlapp`；
发布包只保留 `DepthAppStudio.mlapp`。

**中文路径**

Python 端和 MATLAB 端均按 UTF-8 处理；已测试中文/空格路径。若仍异常，先放到纯英文路径验证。

---

## 8. 模型与许可

内联模型为 `depth_anything_v2_small_quantized.onnx`（Depth Anything V2 Small，
ONNX Runtime int8 量化版）。使用、分发或商用前请确认上游 Depth Anything V2
模型/代码的许可条款；本目录只提供推理与界面封装。
