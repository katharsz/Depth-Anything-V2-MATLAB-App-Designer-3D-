# Depth Anything V2 × MATLAB App Designer
## 算法与函数说明

本文对应发布包 `depth_app`，说明从一张照片到深度图、测量结果和三维模型的算法链，以及 Python、MATLAB 桥接层和 App Designer 回调函数的分工。

> 核心约定：模型输出的是**相对逆深度**，不是米制距离。
> `depth16.png` 的 0 表示“远”，65535 表示“近”；所有测距、标定、3D 和物体重建都是在这个相对尺度上做几何。

---

## 1. 系统分层

```text
DepthAppFinal.mlapp / DepthApp.m
        │  界面、鼠标/键盘交互、显示、导出
        ▼
DepthAppModel.m
        │  纯算法层：推理、ROI、剖面、测距、景深、3D、物体重建
        ▼
DepthAnythingV2.m
        │  MATLAB ↔ Python 持久会话、路径注入、JSON 解码
        ▼
depth_infer_embedded.py
        │  ONNX Runtime int8 推理、预处理、后处理、PNG/CSV/JSON
        ▼
ONNX Runtime CPUExecutionProvider
        │
        └─ Depth Anything V2 Small（int8，27.5 MB，模型已内联）
```

换电脑时：

- `setup_python.bat`：找 Python、写 `python_path.txt`、安装 `deps`；
- `start_depthapp.bat`：设置 `DEPTH_PYTHON` / `DEPTH_PYTHONPATH`，启动 MATLAB 并打开 `.mlapp`；
- `find_depth_python.m`：MATLAB 内部兜底查找。

---

## 2. 数据流与坐标约定

### 2.1 一次推理

```text
源图
 → EXIF 方向校正
 → 等比缩放到长边 size（392 或 518，且为 14 的倍数）
 → RGB / 255，减 ImageNet mean，除 std
 → NCHW float32
 → ONNX Runtime
 → predicted_depth (H×W float32)
 → 每图 min/max 归一化
 → uint16 深度矩阵 + inferno 彩色预览
 → depth16.png + depth_vis.png + index.csv + run_info.json
```

### 2.2 图像坐标与 3D 坐标

- 图像坐标 `(x, y)`：`x` 向右，`y` 向下，原点在左上角。
- 深度值 `z`：先转成 `0..1`，数值越大越近。
- 反投影采用**归一化针孔模型**：`f = max(h, w)`，主点在图像中心。
- 3D 坐标中 `Y` 取负，使“上”为正方向；单位仍是相对单位，除非显式标定。

---

## 3. 算法说明

### 3.1 图像解码与预处理

**函数：** `_open_rgb`、`_model_dims`、`DepthEstimator.infer`

1. 读取 JPEG 时使用 Pillow `draft` 降低解码分辨率，既保留原始显示尺寸，又明显加快 12–50 MP 手机照片。
2. 读取 EXIF `Orientation`，用 `ImageOps.exif_transpose` 转正；最终深度图按转正后的原始尺寸输出。
3. 等比缩放：

```text
scale = long_side / max(W, H)
tw = round(W * scale / 14) * 14
th = round(H * scale / 14) * 14
```

Depth Anything V2 的 patch size 是 14，所以 H、W 都必须是 14 的倍数。

4. 归一化：

```text
x = (RGB / 255 - mean) / std
mean = [0.485, 0.456, 0.406]
std  = [0.229, 0.224, 0.225]
```

5. 转成 `1×3×H×W` 的 float32 NCHW tensor。

### 3.2 ONNX Runtime 推理

**函数：** `DepthEstimator.__init__`、`infer`、`_load_ort`

- Provider：`CPUExecutionProvider`；
- `intra_op_num_threads = threads`；`inter_op_num_threads = 1`；
- `ORT_SEQUENTIAL`、`ORT_ENABLE_ALL`；
- `session.intra_op.allow_spinning = 0`：两次调用之间不让 CPU 空转，适合低功耗设备；
- 首次创建后用一个全零 tensor 做 warm-up，避免第一张图把加载时间算进去；
- 模型默认内联在 `depth_infer_embedded.py`，不需要外部 `.onnx`。

### 3.3 输出归一化与 16 位量化

**函数：** `infer`、`_squeeze_depth`

对每张图独立计算：

```text
D16 = round(65535 * (D - Dmin) / (Dmax - Dmin))
```

- `Dmin / Dmax` 保存在 `run_info.json` 的 `raw_min / raw_max`；
- `depth16.png` 是数值矩阵，不是可视化图片；
- 16 位量化在**模型分辨率**完成，再 resize 到输出尺寸，比先放大 float 再量化快很多；
- 彩色预览也在模型分辨率生成 LUT，再 resize。

### 3.4 inferno 色标

**函数：** `_build_inferno_lut`、`_overlay_colorbar`、`_colorbar_unit`、`_format_tick`

- 用 9 个控制点线性插值近似 matplotlib `inferno`，不依赖 matplotlib；
- 归一化值 `0..1` 映射到 256 级 LUT；
- 彩色预览左上角绘制一条竖直色标：
  - 顶部 = 近（1.0），底部 = 远（0.0）；
  - 5 个数值刻度；
  - 默认 `相对深度`；
  - 设置 `--scale-m` 后自动切换 `mm / cm / m / km`。

单位选择：

```text
max < 0.01 m  → mm
max < 1 m     → cm
max < 1000 m  → m
否则           → km
```

> 色标只画在 `depth_vis.png` 上；`depth16.png` 不受影响。
> `--scale-m` 是“一个归一化深度单位对应多少米”的标定值，不等于相机到物体的绝对距离。

### 3.5 MATLAB 显示：gamma、反色、colormap

**函数：** `showDepth`、`applyDepthDisplay`、`applyColorDisplay`、`getDisplayColormap`、`showSurface`、`showPointCloud`

显示逻辑：

```text
D1 = 65535 * (D16 / 65535) ^ gamma
D2 = 65535 - D1          % invert
RGB = cmap(D2 / 65535)
```

- `gamma < 1` 提亮暗部，`gamma > 1` 压暗中间调；
- `invert` 只改变显示，不改 `DepthMatrix`；
- 彩色深度图可直接显示 Python 生成的 `depth_vis.png`；
- 16 位图用 `imagesc` + `turbo`/`parula` 显示，并带 MATLAB `colorbar`；
- 3D 点阵和点云使用 `scatter3`，点大小、Z 夸张和着色方式可调。

### 3.6 悬停读数与十字线

**函数：** `bindDepthHitTest`、`createCrosshair`、`updateCrosshair`、`MouseMove`、`updateReadout`、`DepthAxesButtonDown`

- 鼠标在深度图上移动时，把 `CurrentPoint` 四舍五入成像素坐标；
- 十字线分别绘制在输入图和深度图上；
- 读数显示：

```text
x, y
16位值
相对深度 = 16位 / 65535
```

- 十字线和测量文字都设置 `HitTest='off'`、`PickableParts='none'`，避免覆盖层拦截点击；
- 图片对象的 `ButtonDownFcn` 会转发到 `DepthAxesButtonDown`，这样点击能进入统一交互分发器。

### 3.7 两点测距与标定

**函数：** `point3D`、`handleMeasureClick`、`drawMeasurement`、`CalibrateButtonPushed`、`applyCalibration`

反投影：

```text
z = D16 / 65535
f = max(h, w)
X = (x - (w + 1) / 2) * z / f
Y = -(y - (h + 1) / 2) * z / f
Z = z
```

两点距离：

```text
d_3D = ||P2 - P1||
```

如果已经标定：

```text
d_m = d_3D * MetersPerUnit
```

标定输入“已知实际距离”，用当前两点的相对距离反算：

```text
MetersPerUnit = known_meters / d_3D
```

> 这只是一个全局尺度；它不能恢复真实焦距、镜头畸变或绝对深度。

### 3.8 ROI 统计

**函数：** `handleRoiClick`、`drawRoi`、`toRelative`、`showRoiDialog`、`applyRoi`

1. 两次点击确定矩形，坐标先 `round` 并 clamp 到图像范围；
2. 对矩形内 16 位值统计：

```text
count, min, max, mean, median, std
P05, P25, P75, P95
```

3. 分位数在排序后的 16 位值上计算，避免浮点误差；
4. 相对深度再通过 `toRelative` 换算：

```text
rel = D16 / 65535 * (raw_max - raw_min) + raw_min
```

5. 弹窗显示统计，可导出 CSV。

### 3.9 深度剖面

**函数：** `handleProfileClick`、`drawProfile`、`showProfileWindow`、`writeProfilePng`、`applyProfile`

1. 两点确定线段；
2. 采样点数：

```text
n = max(40, round(hypot(dx, dy)))
t = linspace(0, 1, n)
xs = x1 + t * dx
ys = y1 + t * dy
```

3. 用 `interp2(..., 'linear')` 在原始深度矩阵上采样，而不是逐像素取整；
4. 保存 `distance / depth16 / relative`；
5. 可导出 CSV，也可把当前曲线窗口导出为 PNG。

### 3.10 景深模拟（DOF）

**函数：** `DofButtonPushed`、`makeDof`、`applyDofEffect`

1. 对焦平面 `focus ∈ [0,1]`，光圈强度 `aperture ∈ [0,1]`；
2. 归一化弥散圆：

```text
coc = |z - focus|
coc = coc / max(coc)
```

3. 4 级模糊栈：

```text
level 1 = 原图
level 2 = 1/2 下采样再放大
level 3 = 1/4 下采样再放大
level 4 = 1/8 下采样再放大
```

4. 每像素选择模糊级别：

```text
q = 1 + min(3, floor(aperture * coc * 3 + 0.5))
out = sum(blurred{k} .* (q == k))
```

这是物理景深的离散近似：用深度差代替 CoC，用 4 级高斯/双三次模糊代替真实光圈卷积。只改预览图，不改深度矩阵。

### 3.11 2.5D 点云、PLY/OBJ/STL

**函数：** `get3DCloud`、`writePly`、`writeObj`、`writeStl`、`writeTriangle`、`export3DToFile`、`Export3DButtonPushed`

1. 深度矩阵按 `step = ceil(max(h,w)/256)` 降采样，控制点数；
2. 使用与 `point3D` 相同的归一化针孔反投影：

```text
z = D16 / 65535
X = (u - cx) * z / f
Y = -(v - cy) * z / f
Z = z
```

3. 如果已标定，XYZ 再乘 `MetersPerUnit`；
4. 颜色来自原图缩放到深度尺寸后的 RGB；
5. 输出：

- **PLY**：ASCII 顶点 + RGB，适合点云查看器；
- **OBJ**：四边形网格（`v` / `f`），适合通用 3D 软件；
- **STL**：每个四边形拆成两个三角形，写 ASCII `facet normal ... outer loop ...`；
- **PNG**：当前 3D 视图，`exportgraphics`，失败时回退到 `exportapp`。

> STL 是开放曲面，不是水密实体；3D 打印前需要补洞/加厚。

### 3.12 物体 3D：2–8 张转台照片

**函数：** `Object3DButtonPushed`、`objectViewPoints`、`reconstructObject`、`writeObjectPly`、`writeObjectObj`、`cleanupObjectTemp`

流程：

```text
2–8 张照片
 → 每张单独推理（长边 768）
 → 中心裁剪 cropFraction（默认 0.85）
 → 深度阈值 threshold（默认 0.25）去掉背景
 → 归一化针孔反投影
 → 按 360/n 绕 Y 轴旋转
 → 合并所有视角
 → 体素降采样
 → scatter3 显示 / PLY / OBJ
```

旋转公式（先减去点云中位数 `c`）：

```text
xr =  x*cos(th) + z*sin(th)
zr = -x*sin(th) + z*cos(th)
```

体素降采样：

```text
voxel = max(span) / 180
unique(round(P(:,1:3) / voxel), 'rows', 'stable')
```

OBJ 网格：

```text
alpha = 0.15 * norm(span)
shp = alphaShape(V, alpha)
[T, X] = alphaTriangulation(shp)
F = freeBoundary(triangulation(T, X))
```

失败时回退到 `convhull`；再失败则只输出点，不输出面。

> 这是“转台 + 固定相机 + 简单背景”的近似重建，不做特征匹配、ICP、稠密 MVS。
> 角度默认均匀 `360/n`，只适合课堂级演示。

### 3.13 测量套件：角度、面积、平面

**函数：** `MeasureKitButtonPushed`、`setMeasurementMode`、`handleAngleClick`、`drawAngle`、`handleAreaClick`、`finishArea`、`handlePlaneClick`、`drawPlane`

**三点角度**（顶点为 P2）：

```text
v1 = P1 - P2
v2 = P3 - P2
angle = acosd(dot(v1, v2) / (||v1|| * ||v2||))
```

**多边形面积**：

- 像素面积：`polyarea(x, y)`；
- 3D 面积：以 P1 为扇心，三角形面积求和：

```text
a3 = sum(||cross(Pk - P1, Pk+1 - P1)|| / 2)
```

- 标定后：`a_m2 = a3 * MetersPerUnit^2`。

**三点平面**：

```text
n = cross(P2 - P1, P3 - P1)
n = n / ||n||
```

显示平面片和法向量；单位仍是相对单位。

### 3.14 3D 拾取

**函数：** `Pick3DButtonPushed`、`pick3DCallback`、`handle3DPick`、`pick3DAt`

- 打开 MATLAB `datacursormode`，在 3D 点阵/点云上点两个点；
- 通过最近邻找到对应的深度像素；
- 把显示用的 Z 夸张除掉（`/ ZScale`）后再计算相对 3D 距离；
- 结果写回状态栏和测量文本。

> `ZScale` 只用于显示，不进入几何计算。

### 3.15 3D 视图控制

**函数：** `View3DButtonPushed`、`apply3DSettings`、`apply3DPreset`、`apply3DView`、`apply3DViewPreset`

- Z 夸张：20–300，默认 200；
- 点大小：1–10，默认 6；
- 着色：按深度 / 原图；
- 预设：等轴、前视、顶视、侧视；
- `ResetViewButtonPushed`：重置到 `view(-37.5, 55)`、`daspect([1 1 1])`。

### 3.16 Python 路径解析

**函数：** `find_depth_python`、`candidateFromEnv`、`accept`、`isValidPython`、`firstLine`

搜索顺序：

```text
1. DEPTH_PYTHON（文件或目录）
2. <root>\python_path.txt（setup_python.bat 写入）
3. <root>\python\python.exe / runtime\python.exe
4. MATLAB 已加载的 pyenv
5. py -3 -c "import sys; print(sys.executable)"
6. where python
7. %LOCALAPPDATA%\Programs\Python\Python3*
   %ProgramFiles%\Python3*
   C:\Python3*
```

每个候选都会执行：

```text
python.exe -c "import sys; print(sys.version_info[0])"
```

以排除 Windows Store 别名和失效路径；只接受 Python 3。

### 3.17 MATLAB Bridge 的 sys.path 处理

**函数：** `DepthAnythingV2.startPython`

`PYTHONPATH` 只对尚未启动的 Python 进程生效。如果 MATLAB 已经加载过 Python，桥接类还会在进程内执行：

```matlab
py.sys.path.append(root)
py.sys.path.append(deps)
```

这样即使之前有一次失败的导入，也能在不重启 MATLAB 的情况下修正模块搜索路径。

---

## 4. 函数索引

### 4.1 Python 推理层（`depth_infer_embedded.py`）

| 函数 / 方法 | 作用 |
| --- | --- |
| `_open_rgb` | 打开图片、EXIF 转正、JPEG draft、RGB 转换 |
| `_model_dims` | 计算 14 的倍数、保持长宽比 |
| `_output_dims` | 输出长边限制（`max_output_side`） |
| `_normalise_size` | 输入 size 对齐 14 |
| `_normalise_threads` | 线程数 0=自动，限制 1–64 |
| `_build_inferno_lut` | 生成 256 级 inferno LUT |
| `_overlay_colorbar` | 在彩色预览上画自适应色标 |
| `_colorbar_unit` | 自动选择 mm/cm/m/km |
| `_format_tick` | 色标刻度格式 |
| `_squeeze_depth` | 把模型输出压成 H×W |
| `_atomic_save_png` | 先写 `.tmp` 再原子替换，防止半截文件 |
| `DepthEstimator.__init__` | 创建 ORT session、加载内联模型、warm-up |
| `DepthEstimator.infer` | 单图：预处理 → 推理 → 16 位/彩色输出 |
| `DepthEstimator.process_folder` | 文件/文件夹批处理、index.csv、run_info.json |
| `DepthEstimator.process_folder_json` | 返回 JSON 字符串给 MATLAB |
| `run_folder` | 命令行入口的批处理封装 |
| `main` | 解析 CLI 参数并调用 `run_folder` |

### 4.2 MATLAB 桥接层

| 函数 | 作用 |
| --- | --- |
| `DepthAnythingV2` | 保持 Python/ONNX 会话的句柄类 |
| `DepthAnythingV2.resolvePython` | 解析 Python 路径 |
| `DepthAnythingV2.startPython` | 启动 pyenv、注入 sys.path |
| `DepthAnythingV2.predictFolder` | 调用 `process_folder_json` 并解码 JSON |
| `DepthAnythingV2.predict` | `predictFolder` 的别名 |
| `DepthAnythingV2.delete` | 关闭 Python estimator |
| `find_depth_python` | Python 解释器查找器 |
| `find_depth_python/candidateFromEnv` | 读取 `DEPTH_PYTHON` |
| `find_depth_python/accept` | 校验候选 exe |
| `find_depth_python/isValidPython` | 执行 Python 3 检查 |
| `find_depth_python/firstLine` | 取命令输出的第一行 |

### 4.3 `DepthAppModel.m`（无 UI 算法层）

| 方法 | 作用 |
| --- | --- |
| `DepthAppModel` | 构造：Python 路径、依赖目录、尺寸、线程 |
| `load` | 创建 `DepthAnythingV2` 会话 |
| `infer` | 单图推理并读取深度矩阵 |
| `getDepthMatrix` | 返回缓存的 `DepthMatrix` |
| `toRelative` | 16 位值 → raw_min/raw_max 下的相对深度 |
| `roiStats` | ROI 统计 |
| `profile` | 线段采样剖面 |
| `measure` | 两点相对 3D 距离 |
| `point3D` | 归一化针孔反投影 |
| `applyCalibration` | 已知距离 → `MetersPerUnit` |
| `makeDof` | 4 级模糊栈景深模拟 |
| `get3DCloud` | 2.5D 点云 |
| `writePly` / `writeObj` / `writeStl` | 点云/网格导出 |
| `reconstructObject` | 2–8 视角物体重建 |
| `resolvePaths` | 解析 Python / deps 路径 |
| `cloudColors` | 点云着色 |
| `objectViewPoints` | 单视角裁剪、阈值、反投影、旋转 |
| `writeObjectPly` / `writeObjectObj` | 物体点云/alphaShape 网格 |
| `cleanupFolder` | 清理临时目录 |

### 4.4 `DepthAppFinal.m` / `DepthAppFinal.mlapp` 回调

`DepthAppFinal.m` 共约 120 个函数。下面按功能列出关键入口；以 `clear*`、`deleteGraphics`、`disableHit` 为代表的清理辅助函数在最后统一列出。

#### 生命周期与路径

| 函数（行号） | 作用 |
| --- | --- |
| `createComponents` (96) | 创建 20 行控制面板、双 `UIAxes`、按钮/下拉/滑块 |
| `applyTheme` (338) | 深蓝/玻璃卡片配色、统一坐标区颜色 |
| `startupFcn` (400) | 加入 `model` 路径、预加载模型 |
| `loadModel` (423) | `find_depth_python` / env / pyenv + deps 解析，创建 `DepthAppModel` |
| `closeApp` (2411) | 释放模型并关闭窗口 |
| `delete` (3069) | 删除 App 对象 |

#### 输入、推理、保存

| 函数（行号） | 作用 |
| --- | --- |
| `InputButtonPushed` (512) | `uigetfile` 选图，清空旧状态 |
| `displayInput` (551) | 显示输入图，缓存 `InputImage` |
| `makeInputPreview` (584) | 生成 RGB 预览 |
| `RunButtonPushed` (600) | 调用 `DepthAppModel.infer`，加载 `depth16`，刷新 UI |
| `SaveButtonPushed` (670) | 保存 16 位深度 PNG 或 CSV |
| `SizeDropDownValueChanged` (699) | 392/518 重建模型 |
| `runOnFile` (2966) | 脚本/测试入口：设置路径、推理、返回 info |

#### 显示与视角

| 函数（行号） | 作用 |
| --- | --- |
| `ViewDropDownValueChanged` (711) | 彩色/16 位/3D/景深/点云切换 |
| `showDepth` (764) | 统一显示分发 |
| `showSurface` (849) | `surf` 3D 深度点阵 |
| `showPointCloud` (884) | `scatter3` 点云 |
| `getDepthMatrix` (932) | 读取/缓存 `depth16` |
| `applyDepthDisplay` (940) | gamma / invert / 16 位显示 |
| `applyColorDisplay` (957) | 显示 Python 彩色深度图 |
| `getDisplayColormap` (974) | turbo/parula 等 colormap |
| `ColormapDropDownValueChanged` (719) | 切换 colormap |
| `GammaSliderValueChanged` (726) | 调整 gamma |
| `InvertCheckBoxValueChanged` (733) | 反色 |
| `ResetViewButtonPushed` (740) | 复位 3D 视角 |

#### 鼠标、读数、测距

| 函数（行号） | 作用 |
| --- | --- |
| `bindDepthHitTest` (992) | 把图片点击转发到坐标区 |
| `createCrosshair` (1005) | 创建十字线 |
| `updateCrosshair` (1029) | 更新十字线位置 |
| `hideCrosshair` (1055) | 隐藏十字线 |
| `clearOverlays` (1066) | 清理所有覆盖层 |
| `clearMeasurement` (1090) | 清理测距线/文本 |
| `MouseMove` (1102) | 悬停读数 |
| `updateReadout` (1141) | 更新 `ReadoutLabel` |
| `DepthAxesButtonDown` (1156) | 统一点击分发 |
| `handleMeasureClick` (1208) | 记录两点 |
| `drawMeasurement` (2737) | 画测距线、文本、像素/相对距离 |
| `point3D` (2727) | 归一化针孔反投影 |
| `CalibrateButtonPushed` (2694) | 输入已知距离 |
| `applyCalibration` (3024) | 计算 `MetersPerUnit` |

#### ROI / 剖面

| 函数（行号） | 作用 |
| --- | --- |
| `RoiButtonPushed` (1515) | 进入 ROI 模式 |
| `handleRoiClick` (1228) | 两次点击确定矩形 |
| `drawRoi` (1264) | 统计 + 画矩形 + 弹窗 |
| `toRelative` (1322) | 16 位 → 相对深度 |
| `showRoiDialog` (1334) | ROI 统计窗口 |
| `applyRoi` (3040) | 程序化 ROI |
| `ProfileButtonPushed` (1530) | 进入剖面模式 |
| `handleProfileClick` (1246) | 两点采样 |
| `drawProfile` (1390) | `interp2` 采样 + 曲线窗口 |
| `showProfileWindow` (1438) | 剖面窗口、CSV/PNG 导出 |
| `writeProfilePng` (1484) | 导出剖面 PNG |
| `applyProfile` (3051) | 程序化剖面 |

#### 测量套件

| 函数（行号） | 作用 |
| --- | --- |
| `MeasureKitButtonPushed` (1729) | 打开测量模式选择 |
| `setMeasurementMode` (2814) | 设置 angle/area/plane/measure |
| `handleAngleClick` (1790) | 三点角度 |
| `drawAngle` (1828) | `acosd` 角度 + 标注 |
| `handleAreaClick` (1851) | 追加多边形顶点 |
| `finishArea` (1886) | `polyarea` + 3D 三角形扇面积 |
| `handlePlaneClick` (1940) | 三点平面 |
| `drawPlane` (1978) | `cross` 法向量 + 平面片 |
| `finishAreaMeasurement` (2820) | 程序化完成面积 |

#### 3D 拾取、视图控制、导出

| 函数（行号） | 作用 |
| --- | --- |
| `Pick3DButtonPushed` (1545) | 开启 `datacursormode` |
| `pick3DCallback` (1642) | 读取 datacursor 位置 |
| `handle3DPick` (1660) | 最近邻点、除以 ZScale、计算距离 |
| `pick3DAt` (3061) | 程序化 3D 拾取 |
| `View3DButtonPushed` (2062) | Z 夸张/点大小/配色/预设对话框 |
| `apply3DSettings` (2139) | 应用 3D 设置 |
| `apply3DPreset` (2153) | 等轴/前视/顶视/侧视 |
| `apply3DView` (2826) | 程序化 3D 设置 |
| `Export3DButtonPushed` (2538) | 选择 PLY/OBJ/STL/PNG |
| `get3DCloud` (2564) | 2.5D 点云 |
| `writePly` (2600) | ASCII PLY |
| `writeObj` (2626) | 四边形 OBJ |
| `writeStl` (2650) | 三角面 STL |
| `writeTriangle` (2676) | 写一个 STL 三角面 |
| `export3DToFile` (2997) | 程序化导出 |

#### 景深与物体 3D

| 函数（行号） | 作用 |
| --- | --- |
| `DofButtonPushed` (2418) | 对焦/光圈对话框 |
| `makeDof` (2497) | 4 级模糊栈 |
| `applyDofEffect` (2982) | 程序化景深 |
| `Object3DButtonPushed` (2172) | 选择 2–8 张照片 |
| `objectViewPoints` (2212) | 单视角前景点 + 旋转 |
| `reconstructObject` (2841) | 多视角合并、体素、PLY/OBJ |
| `writeObjectPly` (2275) | 物体点云 PLY |
| `writeObjectObj` (2294) | alphaShape/凸包 OBJ |
| `cleanupObjectTemp` (2331) | 删除临时目录 |

#### 键盘、右键菜单、辅助

| 函数（行号） | 作用 |
| --- | --- |
| `KeyPressed` (1584) | 1–5 视图、R 复位、C 清除、Esc 测距、Enter 完成面积 |
| `copyReadout` (1616) | 复制读数 |
| `saveView` (1626) | 保存当前视图 |
| `disableHit` (2005) | 覆盖层不拦截鼠标 |
| `deleteGraphics` (2053) | 批量删除图形句柄 |
| `clearAngle` / `clearArea` / `clearPlane` | 清理测量套件 |
| `clearRoi` / `clearProfile` / `clearPick3D` | 清理对应标注 |

> `DepthAppFinal.mlapp` 中的回调与 `DepthAppFinal.m` 同名同职责；`.mlapp` 是 App Designer 的界面容器，`.m` 是可读、可测试的等价备用入口。

---

## 5. 典型调用链

### 5.1 启动

```text
DepthAppFinal 构造
 → applyTheme
 → startupFcn
 → loadModel
 → find_depth_python
 → DepthAppModel('PythonExe', ..., 'DepsDir', ...)
 → DepthAnythingV2
 → pyenv / sys.path
 → DepthEstimator(DEPTH model, size, threads)
```

### 5.2 单图推理

```text
RunButtonPushed
 → DepthAppModel.infer
 → DepthAnythingV2.predictFolder
 → process_folder_json
 → DepthEstimator.process_folder
 → infer
 → depth16.png / depth_vis.png
 → imread(depth_png)
 → showDepth
```

### 5.3 测量

```text
鼠标点击
 → DepthAxesButtonDown
 → handleMeasureClick
 → drawMeasurement
 → point3D
 → norm(P2-P1)
 → 若已标定：乘以 MetersPerUnit
```

---

## 6. 限制与边界

1. **相对深度**：单目模型没有绝对尺度；`depth16` 是每图 min/max 归一化后的相对逆深度。
2. **跨图不可直接比较**：每张图的 0–65535 可能对应不同的 `raw_min/raw_max`；跨图比较需要固定归一化或原始浮点输出。
3. **单图 3D 只有可见表面**：没有背面、遮挡和绝对尺度；2.5D 点云不是完整物体。
4. **物体 3D 是近似**：2–8 张转台照片、均匀角度、固定相机、简单背景；不做 ICP/稠密重建。
5. **STL 是开放曲面**：3D 打印前要补洞/加厚。
6. **标定只是全局尺度**：`MetersPerUnit` 不能恢复真实焦距、畸变或绝对深度。
7. **磨砂玻璃是视觉风格**：App Designer 没有跨平台系统级 acrylic；真实 Windows 模糊需要额外系统合成层。
8. **首次加载慢**：ONNX 会话初始化约 2–6 s；之后复用同一个会话。低功耗 CPU 可用 2 线程。

---

## 7. 快速索引

| 想了解 | 看这里 |
| --- | --- |
| 预处理/尺寸 | §3.1、`_model_dims` |
| 16 位和色标 | §3.3–3.4、`_overlay_colorbar` |
| 测距公式 | §3.7、`point3D` |
| ROI | §3.8、`drawRoi` |
| 剖面 | §3.9、`drawProfile` |
| 景深 | §3.10、`makeDof` |
| 点云/STL | §3.11、`get3DCloud` / `writeStl` |
| 物体 3D | §3.12、`reconstructObject` |
| 角度/面积/平面 | §3.13 |
| 换电脑路径 | §3.16、`setup_python.bat` |
| 回调函数 | §4.4 |
