classdef DepthAppFinal < matlab.apps.AppBase
    %DEPTHAPPFINAL Programmatic MATLAB app for the inlined Depth Anything V2 model.
    %
    %   Run:
    %       addpath('E:\dshwork\depth_app');
    %       DepthApp
    %
    %   This is a code-only app (uifigure), not an App Designer .mlapp file.
    %   It uses the persistent DepthAnythingV2 wrapper and the embedded
    %   Python engine, so the ONNX model is loaded once and reused.

    properties (Access = public)
        UIFigure
        GridLayout
        LeftPanel
        ControlGrid
        InputButton
        RunButton
        SaveButton
        PythonLabel
        PythonDropDown
        SizeDropDown
        ViewDropDown
        ColormapDropDown
        GammaSlider
        InvertCheckBox
        ResetViewButton
        ReadoutLabel
        StatusLabel
        DofButton
        Export3DButton
        CalibrateButton
        RoiButton
        ProfileButton
        Pick3DButton
        ClearButton
        MeasureKitButton
        View3DButton
        Object3DButton
        RightGrid
        InputAxes
        DepthAxes
    end

    properties (Access = private)
        DepthModel = []
        InputPath = ''
        OutputDir = ''
        DepthPath = ''
        VisPath = ''
        VisImage = []
        LastInfo = []
        DepthMatrix = []
        RawMin = []
        RawMax = []
        InputSize = []
        InputWarning = ''
        CrosshairDepthX = []
        CrosshairDepthY = []
        CrosshairInputX = []
        CrosshairInputY = []
        MeasurePoints = []
        MeasureLine = []
        MeasureText = []
        InputImage = []
        DofImage = []
        DofParams = [0.5 0.6]
        MetersPerUnit = 0
        LastMeasure = []
        InteractionMode = 'measure'
        RoiPoints = []
        RoiRect = []
        LastRoi = []
        ProfilePoints = []
        ProfileLine = []
        LastProfile = []
        Pick3DPoints = []
        Pick3DLine = gobjects(1, 0)
        Pick3DText = gobjects(1, 0)
        LastPick3D = []
        DataCursor = []
        ZScale = 120
        CloudPointSize = 3
        CloudColorOriginal = false
        AnglePoints = []
        AngleHandles = gobjects(1, 0)
        LastAngle = []
        AreaPoints = []
        AreaHandles = gobjects(1, 0)
        LastArea = []
        PlanePoints = []
        PlaneHandles = gobjects(1, 0)
        LastPlane = []
        ObjectCloud = []
        LastObject = []
        DepthQuality = []
        QualityAlertEnabled = true
        ShowProgress = true
        PythonChoiceLabels = {}
        PythonChoiceVersions = {}
        PythonChoiceExe = {}
        PythonChoiceDeps = {}
        PythonAutoLabel = '自动（推荐）'
        PythonLastValid = '自动（推荐）'
        AutoPythonVersion = ''
        ActivePythonExe = ''
        ActivePythonVersion = ''
        ActivePythonDeps = ''
    end

    methods (Access = private)
        % 构建全部 UI 组件并绑定回调；所有句柄只在这里创建。
        function createComponents(app)
            app.UIFigure = uifigure('Visible', 'off');
            app.UIFigure.Name = 'Depth Anything V2 - 深度估计';
            app.UIFigure.Position = [80 50 1180 820];
            app.UIFigure.CloseRequestFcn = ...
                createCallbackFcn(app, @closeApp, true);

            app.GridLayout = uigridlayout(app.UIFigure, [1 2]);
            app.GridLayout.ColumnWidth = {270, '1x'};
            app.GridLayout.RowHeight = {'1x'};
            app.GridLayout.Padding = [10 10 10 10];
            app.GridLayout.ColumnSpacing = 10;

            % 左侧固定宽度控制区：所有按钮、下拉框、滑杆和状态文字。
            app.LeftPanel = uipanel(app.GridLayout);
            app.LeftPanel.Title = '控制';
            app.LeftPanel.Layout.Row = 1;
            app.LeftPanel.Layout.Column = 1;

            app.ControlGrid = uigridlayout(app.LeftPanel, [21 1]);
            app.ControlGrid.RowHeight = ...
                {34, 34, 34, 30, 30, 30, 30, 30, 28, 30, 42, ...
                 30, 30, 30, 30, 30, 30, 30, 30, 30, '1x'};
            app.ControlGrid.ColumnWidth = {'1x'};
            app.ControlGrid.Padding = [10 10 10 10];
            app.ControlGrid.RowSpacing = 6;

            app.InputButton = uibutton(app.ControlGrid, 'Text', '选择图片');
            app.InputButton.Layout.Row = 1;
            app.InputButton.Layout.Column = 1;
            app.InputButton.Tooltip = '选择单张图片';
            app.InputButton.ButtonPushedFcn = ...
                createCallbackFcn(app, @InputButtonPushed, true);

            app.RunButton = uibutton(app.ControlGrid, 'Text', '开始推理');
            app.RunButton.Layout.Row = 2;
            app.RunButton.Layout.Column = 1;
            app.RunButton.Tooltip = '运行 ONNX 深度估计';
            app.RunButton.ButtonPushedFcn = ...
                createCallbackFcn(app, @RunButtonPushed, true);

            app.SaveButton = uibutton(app.ControlGrid, 'Text', '保存深度图');
            app.SaveButton.Layout.Row = 3;
            app.SaveButton.Layout.Column = 1;
            app.SaveButton.Tooltip = '导出 16 位 PNG 或 CSV';
            app.SaveButton.ButtonPushedFcn = ...
                createCallbackFcn(app, @SaveButtonPushed, true);

            pyRow = uigridlayout(app.ControlGrid, [1 2]);
            pyRow.Layout.Row = 4;
            pyRow.Layout.Column = 1;
            pyRow.RowHeight = {'1x'};
            pyRow.ColumnWidth = {84, '1x'};
            pyRow.Padding = [0 0 0 0];
            pyRow.ColumnSpacing = 4;
            pyRow.BackgroundColor = [0.075 0.098 0.135];

            app.PythonLabel = uilabel(pyRow, 'Text', 'Python 推理');
            app.PythonLabel.Layout.Row = 1;
            app.PythonLabel.Layout.Column = 1;
            app.PythonLabel.FontSize = 11;
            app.PythonLabel.FontColor = [0.62 0.70 0.78];
            app.PythonLabel.Tooltip = '选择推理使用的 Python 版本';

            app.PythonDropDown = uidropdown(pyRow, ...
                'Items', {app.PythonAutoLabel}, 'Value', app.PythonAutoLabel);
            app.PythonDropDown.Layout.Row = 1;
            app.PythonDropDown.Layout.Column = 2;
            app.PythonDropDown.Tooltip = ...
                '自动或指定 Python 版本；需与当前 MATLAB 版本兼容';
            app.PythonDropDown.ValueChangedFcn = ...
                createCallbackFcn(app, @PythonDropDownValueChanged, true);

            app.SizeDropDown = uidropdown(app.ControlGrid, ...
                'Items', {'392', '518'}, 'Value', '392');
            app.SizeDropDown.Layout.Row = 5;
            app.SizeDropDown.Layout.Column = 1;
            app.SizeDropDown.Tooltip = '模型长边：392 快，518 质量高';
            app.SizeDropDown.ValueChangedFcn = ...
                createCallbackFcn(app, @SizeDropDownValueChanged, true);

            app.ViewDropDown = uidropdown(app.ControlGrid, ...
                'Items', {'彩色深度图', '16 位深度图', '3D 点阵', ...
                '点云图', '景深模拟'}, ...
                'Value', '彩色深度图');
            app.ViewDropDown.Layout.Row = 6;
            app.ViewDropDown.Layout.Column = 1;
            app.ViewDropDown.Tooltip = '深度图显示方式';
            app.ViewDropDown.ValueChangedFcn = ...
                createCallbackFcn(app, @ViewDropDownValueChanged, true);

            app.ColormapDropDown = uidropdown(app.ControlGrid, ...
                'Items', {'turbo', 'parula', 'hot', 'gray'}, ...
                'Value', 'turbo');
            app.ColormapDropDown.Layout.Row = 7;
            app.ColormapDropDown.Layout.Column = 1;
            app.ColormapDropDown.Tooltip = '16 位/3D 视图的 colormap';
            app.ColormapDropDown.ValueChangedFcn = ...
                createCallbackFcn(app, @ColormapDropDownValueChanged, true);

            app.GammaSlider = uislider(app.ControlGrid, ...
                'Limits', [0.4 2.5], 'Value', 1, ...
                'MajorTicks', [0.5 1 1.5 2 2.5]);
            app.GammaSlider.Layout.Row = 8;
            app.GammaSlider.Layout.Column = 1;
            app.GammaSlider.Tooltip = '显示 gamma；只影响显示，不改变深度数据';
            app.GammaSlider.ValueChangedFcn = ...
                createCallbackFcn(app, @GammaSliderValueChanged, true);

            app.InvertCheckBox = uicheckbox(app.ControlGrid, ...
                'Text', '反色显示', 'Value', false);
            app.InvertCheckBox.Layout.Row = 9;
            app.InvertCheckBox.Layout.Column = 1;
            app.InvertCheckBox.ValueChangedFcn = ...
                createCallbackFcn(app, @InvertCheckBoxValueChanged, true);

            app.ResetViewButton = uibutton(app.ControlGrid, 'Text', '复位视角');
            app.ResetViewButton.Layout.Row = 10;
            app.ResetViewButton.Layout.Column = 1;
            app.ResetViewButton.Tooltip = '复位 2D 缩放/平移或 3D 视角';
            app.ResetViewButton.ButtonPushedFcn = ...
                createCallbackFcn(app, @ResetViewButtonPushed, true);

            app.ReadoutLabel = uilabel(app.ControlGrid, ...
                'Text', '读数：—', 'WordWrap', 'on', ...
                'VerticalAlignment', 'top', 'FontSize', 10);
            app.ReadoutLabel.Layout.Row = 11;
            app.ReadoutLabel.Layout.Column = 1;

            app.DofButton = uibutton(app.ControlGrid, 'Text', '景深模拟');
            app.DofButton.Layout.Row = 12;
            app.DofButton.Layout.Column = 1;
            app.DofButton.Tooltip = '按深度生成景深虚化效果';
            app.DofButton.ButtonPushedFcn = ...
                createCallbackFcn(app, @DofButtonPushed, true);

            app.Export3DButton = uibutton(app.ControlGrid, 'Text', '导出 3D 模型');
            app.Export3DButton.Layout.Row = 13;
            app.Export3DButton.Layout.Column = 1;
            app.Export3DButton.Tooltip = '导出 PLY 点云、OBJ/STL 网格或 3D 视图 PNG';
            app.Export3DButton.ButtonPushedFcn = ...
                createCallbackFcn(app, @Export3DButtonPushed, true);

            app.CalibrateButton = uibutton(app.ControlGrid, 'Text', '测距标定');
            app.CalibrateButton.Layout.Row = 14;
            app.CalibrateButton.Layout.Column = 1;
            app.CalibrateButton.Tooltip = '用已知两点距离标定相对深度';
            app.CalibrateButton.ButtonPushedFcn = ...
                createCallbackFcn(app, @CalibrateButtonPushed, true);

            app.RoiButton = uibutton(app.ControlGrid, 'Text', 'ROI 统计');
            app.RoiButton.Layout.Row = 15;
            app.RoiButton.Layout.Column = 1;
            app.RoiButton.Tooltip = '在深度图上拉一个矩形，统计深度分布';
            app.RoiButton.ButtonPushedFcn = ...
                createCallbackFcn(app, @RoiButtonPushed, true);

            app.ProfileButton = uibutton(app.ControlGrid, 'Text', '深度剖面');
            app.ProfileButton.Layout.Row = 16;
            app.ProfileButton.Layout.Column = 1;
            app.ProfileButton.Tooltip = '沿两点画一条线，显示距离-深度曲线';
            app.ProfileButton.ButtonPushedFcn = ...
                createCallbackFcn(app, @ProfileButtonPushed, true);

            app.Pick3DButton = uibutton(app.ControlGrid, 'Text', '3D 拾取');
            app.Pick3DButton.Layout.Row = 17;
            app.Pick3DButton.Layout.Column = 1;
            app.Pick3DButton.Tooltip = '在 3D 曲面上点两个点，计算相对三维距离';
            app.Pick3DButton.ButtonPushedFcn = ...
                createCallbackFcn(app, @Pick3DButtonPushed, true);

            app.ClearButton = uibutton(app.ControlGrid, 'Text', '清除标注');
            app.ClearButton.Layout.Row = 18;
            app.ClearButton.Layout.Column = 1;
            app.ClearButton.Tooltip = '清除测量、ROI、剖面和 3D 拾取标记';
            app.ClearButton.ButtonPushedFcn = ...
                createCallbackFcn(app, @ClearButtonPushed, true);

            % 第 19 行放两个并排的高级功能按钮：测量套件、3D 控制。
            adv = uigridlayout(app.ControlGrid, [1 2]);
            adv.Layout.Row = 19;
            adv.Layout.Column = 1;
            adv.RowHeight = {'1x'};
            adv.ColumnWidth = {'1x', '1x'};
            adv.Padding = [0 0 0 0];
            adv.ColumnSpacing = 4;

            app.MeasureKitButton = uibutton(adv, 'Text', '测量套件');
            app.MeasureKitButton.Layout.Row = 1;
            app.MeasureKitButton.Layout.Column = 1;
            app.MeasureKitButton.Tooltip = '角度、面积和三点平面测量';
            app.MeasureKitButton.ButtonPushedFcn = ...
                createCallbackFcn(app, @MeasureKitButtonPushed, true);

            app.View3DButton = uibutton(adv, 'Text', '3D 控制');
            app.View3DButton.Layout.Row = 1;
            app.View3DButton.Layout.Column = 2;
            app.View3DButton.Tooltip = 'Z 夸张、点大小、着色和视角预设';
            app.View3DButton.ButtonPushedFcn = ...
                createCallbackFcn(app, @View3DButtonPushed, true);

            app.Object3DButton = uibutton(app.ControlGrid, 'Text', '物体 3D');
            app.Object3DButton.Layout.Row = 20;
            app.Object3DButton.Layout.Column = 1;
            app.Object3DButton.Tooltip = ...
                '选择 3–5 张转台照片，重建物体点云和网格';
            app.Object3DButton.ButtonPushedFcn = ...
                createCallbackFcn(app, @Object3DButtonPushed, true);

            app.StatusLabel = uilabel(app.ControlGrid, ...
                'Text', '就绪', 'WordWrap', 'on', ...
                'VerticalAlignment', 'top', 'FontSize', 10);
            app.StatusLabel.Layout.Row = 21;
            app.StatusLabel.Layout.Column = 1;

            % 右侧上下等分：上为输入图，下为深度/点云/3D 视图。
            app.RightGrid = uigridlayout(app.GridLayout, [2 1]);
            app.RightGrid.Layout.Row = 1;
            app.RightGrid.Layout.Column = 2;
            app.RightGrid.RowHeight = {'1x', '1x'};
            app.RightGrid.ColumnWidth = {'1x'};
            app.RightGrid.Padding = [0 0 0 0];
            app.RightGrid.RowSpacing = 8;

            app.InputAxes = uiaxes(app.RightGrid);
            app.InputAxes.Layout.Row = 1;
            app.InputAxes.Layout.Column = 1;
            app.InputAxes.XTick = [];
            app.InputAxes.YTick = [];
            app.InputAxes.Box = 'on';
            app.InputAxes.Title.String = '输入图像';

            app.DepthAxes = uiaxes(app.RightGrid);
            app.DepthAxes.Layout.Row = 2;
            app.DepthAxes.Layout.Column = 1;
            app.DepthAxes.XTick = [];
            app.DepthAxes.YTick = [];
            app.DepthAxes.Box = 'on';
            app.DepthAxes.Title.String = '深度图';
            app.DepthAxes.ButtonDownFcn = ...
                createCallbackFcn(app, @DepthAxesButtonDown, true);
            cm = uicontextmenu(app.UIFigure);
            uimenu(cm, 'Text', '清除标注', ...
                'MenuSelectedFcn', @(~, ~) app.ClearButtonPushed([]));
            uimenu(cm, 'Text', '复制读数', ...
                'MenuSelectedFcn', @(~, ~) app.copyReadout());
            uimenu(cm, 'Text', '保存当前视图', ...
                'MenuSelectedFcn', @(~, ~) app.saveView());
            uimenu(cm, 'Text', '批量处理文件夹...', ...
                'Separator', 'on', ...
                'MenuSelectedFcn', @(~, ~) app.batchFolder());
            uimenu(cm, 'Text', '导出会话报告...', ...
                'MenuSelectedFcn', @(~, ~) app.exportReport());
            app.DepthAxes.ContextMenu = cm;

            % 把鼠标移动、键盘和右键菜单绑定到坐标区交互。
            app.UIFigure.WindowButtonMotionFcn = ...
                createCallbackFcn(app, @MouseMove, true);
            app.UIFigure.KeyPressFcn = ...
                createCallbackFcn(app, @KeyPressed, true);

            try
                enableDefaultInteractivity(app.DepthAxes);
            catch
            end

            app.applyTheme();
            app.UIFigure.Visible = 'on';
        end

        % 深色磨砂玻璃风格的近似：纯 MATLAB UI 没有真正的系统级模糊，
        % 这里用低饱和深蓝底、半透明感的层级卡片和高亮描边来模拟。
        function applyTheme(app)
            bg = [0.035 0.048 0.070];
            panel = [0.075 0.098 0.135];
            card = [0.105 0.135 0.180];
            cardHi = [0.130 0.170 0.225];
            textMain = [0.88 0.92 0.97];
            textDim = [0.58 0.66 0.76];
            accent = [0.10 0.62 0.72];
            accent2 = [0.18 0.42 0.68];

            app.UIFigure.Color = bg;
            app.UIFigure.Pointer = 'arrow';
            app.GridLayout.BackgroundColor = bg;
            app.LeftPanel.BackgroundColor = panel;
            app.LeftPanel.ForegroundColor = textMain;
            % HighlightColor is not supported by uifigure panels in older
            % MATLAB releases. Use BorderColor (R2023a+) when available and
            % ignore border-style properties unsupported by this release.
            if isprop(app.LeftPanel, 'BorderColor')
                try
                    app.LeftPanel.BorderColor = [0.20 0.30 0.40];
                catch
                end
            end
            if isprop(app.LeftPanel, 'BorderType')
                try
                    app.LeftPanel.BorderType = 'none';
                catch
                end
            end
            app.ControlGrid.BackgroundColor = panel;
            app.RightGrid.BackgroundColor = bg;

            primary = [app.InputButton, app.RunButton, app.SaveButton];
            for k = 1:numel(primary)
                primary(k).BackgroundColor = accent2;
                primary(k).FontColor = [1 1 1];
                primary(k).FontWeight = 'bold';
            end
            app.RunButton.BackgroundColor = accent;

            secondary = [app.ResetViewButton, app.DofButton, app.Export3DButton, ...
                app.CalibrateButton, app.RoiButton, app.ProfileButton, ...
                app.Pick3DButton, app.ClearButton, app.MeasureKitButton, ...
                app.View3DButton, app.Object3DButton];
            for k = 1:numel(secondary)
                secondary(k).BackgroundColor = card;
                secondary(k).FontColor = textMain;
            end

            dropdowns = [app.PythonDropDown, app.SizeDropDown, ...
                app.ViewDropDown, app.ColormapDropDown];
            for k = 1:numel(dropdowns)
                dropdowns(k).BackgroundColor = cardHi;
                dropdowns(k).FontColor = textMain;
            end
            app.GammaSlider.FontColor = textDim;
            app.InvertCheckBox.FontColor = textMain;
            app.ReadoutLabel.FontColor = textDim;
            app.PythonLabel.FontColor = textDim;
            app.StatusLabel.FontColor = textDim;

            axesList = [app.InputAxes, app.DepthAxes];
            for k = 1:numel(axesList)
                ax = axesList(k);
                ax.Color = [0.012 0.018 0.030];
                ax.XColor = textDim;
                ax.YColor = textDim;
                ax.GridColor = [0.18 0.24 0.32];
                ax.GridAlpha = 0.35;
                ax.Title.Color = textMain;
                ax.Box = 'on';
            end
        end

        % 启动回调：把自身目录加入路径，并填充可选 Python 版本。
        function startupFcn(app)
            try
                here = fileparts(mfilename('fullpath'));
                if isfolder(here)
                    addpath(here);
                    modelDir = fullfile(here, 'model');
                    if isfolder(modelDir)
                        addpath(modelDir);
                    end
                end
            catch
            end
            cls = which('DepthAnythingV2');
            if ~isempty(cls)
                addpath(fileparts(cls));
            end

            app.StatusLabel.Text = '正在检测 Python 环境...';
            drawnow
            app.populatePythonChoices();
        end

        % 填充 Python 版本下拉框；自动识别内置/本机解释器及其依赖是否可用。
        function populatePythonChoices(app)
            root = fileparts(mfilename('fullpath'));
            versions = depth_python_versions();
            items = {app.PythonAutoLabel};
            labels = {app.PythonAutoLabel};
            chVersions = {''};
            chExe = {''};
            chDeps = {''};

            for k = 1:numel(versions)
                v = versions{k};
                [compatVer, ~, ~] = depth_python_compatible(v);
                if ~compatVer
                    label = sprintf('%s 不兼容', v);
                    exe = '';
                    deps = '';
                else
                    try
                        [exe, ~, fullVer, deps] = find_depth_python(root, v);
                    catch
                        exe = '';
                        fullVer = '';
                        deps = '';
                    end
                    if isempty(exe)
                        label = sprintf('%s 未安装', v);
                    elseif isempty(deps)
                        label = sprintf('%s 缺依赖', fullVer);
                    elseif strncmpi(exe, root, numel(root))
                        label = sprintf('%s 内置', fullVer);
                    else
                        label = sprintf('%s 本机', fullVer);
                    end
                end
                items{end+1} = label; %#ok<AGROW>
                labels{end+1} = label; %#ok<AGROW>
                chVersions{end+1} = v; %#ok<AGROW>
                chExe{end+1} = exe; %#ok<AGROW>
                chDeps{end+1} = deps; %#ok<AGROW>
            end

            app.PythonChoiceLabels = labels;
            app.PythonChoiceVersions = chVersions;
            app.PythonChoiceExe = chExe;
            app.PythonChoiceDeps = chDeps;

            try
                [autoExe, ~, autoVer] = find_depth_python(root, '');
            catch
                autoExe = '';
                autoVer = '';
            end
            if isempty(autoExe)
                app.AutoPythonVersion = '';
            else
                app.AutoPythonVersion = autoVer;
            end

            app.PythonDropDown.Items = items;
            app.PythonDropDown.Value = app.PythonAutoLabel;
            app.PythonLastValid = app.PythonAutoLabel;
            app.updatePythonStatus();
        end

        % 根据当前下拉框选择刷新就绪状态；模型加载后的状态由 loadModel 维护。
        function updatePythonStatus(app)
            if ~isempty(app.DepthModel)
                return
            end
            sel = app.PythonDropDown.Value;
            if strcmp(sel, app.PythonAutoLabel)
                if isempty(app.AutoPythonVersion)
                    app.StatusLabel.Text = ...
                        '就绪：未检测到兼容的 Python（点击“开始推理”查看安装提示）';
                else
                    app.StatusLabel.Text = sprintf( ...
                        '就绪：自动选择 Python %s（点击“开始推理”加载模型）', ...
                        app.AutoPythonVersion);
                end
                return
            end
            idx = find(strcmp(app.PythonChoiceLabels, sel), 1);
            if isempty(idx)
                return
            end
            ver = app.PythonChoiceVersions{idx};
            exe = app.PythonChoiceExe{idx};
            deps = app.PythonChoiceDeps{idx};
            if isempty(exe)
                app.StatusLabel.Text = sprintf('Python %s 不可用', ver);
            elseif isempty(deps)
                app.StatusLabel.Text = sprintf( ...
                    'Python %s 缺少依赖（运行 setup_python.bat %s）', ver, ver);
            else
                app.StatusLabel.Text = sprintf( ...
                    '已选择 Python %s（点击“开始推理”加载模型）', ver);
            end
        end

        % 取得下拉框当前选择对应的版本/解释器/依赖目录。
        function [ver, exe, deps] = selectedPythonChoice(app)
            ver = '';
            exe = '';
            deps = '';
            idx = find(strcmp(app.PythonChoiceLabels, ...
                app.PythonDropDown.Value), 1);
            if ~isempty(idx)
                ver = app.PythonChoiceVersions{idx};
                exe = app.PythonChoiceExe{idx};
                deps = app.PythonChoiceDeps{idx};
            end
        end

        % 加载/复用 ONNX 模型；按左侧选择的 Python 版本解析解释器与依赖。
        function loadModel(app)
            if ~isempty(app.DepthModel)
                return
            end

            app.StatusLabel.Text = '正在加载深度模型...';
            drawnow

            deps = '';
            py = '';
            pyVer = '';
            pySource = '';
            try
                root = fileparts(mfilename('fullpath'));
                [pyChoice, ~, ~] = app.selectedPythonChoice();
                [py, pySource, pyVer, deps] = find_depth_python(root, pyChoice);
                if isempty(py)
                    release = version('-release');
                    [~, allowed, ~] = depth_python_compatible('');
                    allowedText = strjoin(allowed, ' / ');
                    if isempty(allowedText)
                        allowedText = '无';
                    end
                    if isempty(pyChoice)
                        hint = 'Python';
                    else
                        hint = ['Python ' pyChoice];
                    end
                    error('DepthApp:NoPython', ...
                        ['未找到可用的 64 位 %s（MATLAB %s 支持：%s）。\n\n' ...
                         '请运行 setup_python.bat <版本> 安装兼容解释器，\n' ...
                         '或在左侧“Python 推理”中选择已安装的版本。'], ...
                        hint, release, allowedText);
                end
                pyMM = regexp(pyVer, '^\d+\.\d+', 'match', 'once');
                [okSelected, allowedVer, release] = ...
                    depth_python_compatible(pyMM);
                if ~okSelected
                    error('DepthApp:PythonVersion', ...
                        ['当前 MATLAB %s 不支持 Python %s（支持：%s）。\n' ...
                         '请在左侧“Python 推理”中选择其他版本。'], ...
                        release, pyVer, strjoin(allowedVer, ' / '));
                end
                if isempty(deps) || ~isfolder(fullfile(deps, 'onnxruntime'))
                    targetVer = pyMM;
                    if ~isempty(pyChoice)
                        targetVer = pyChoice;
                    end
                    error('DepthApp:NoDeps', ...
                        ['Python %s 缺少 onnxruntime 依赖。\n' ...
                         '请运行 setup_python.bat %s，\n' ...
                         '或设置 DEPTH_PYTHONPATH 后重启 MATLAB。'], ...
                        pyVer, targetVer);
                end

                app.DepthModel = DepthAnythingV2( ...
                    'PythonExe', py, ...
                    'DepsDir', deps, ...
                    'Size', str2double(app.SizeDropDown.Value), ...
                    'Threads', 0);

                app.ActivePythonExe = py;
                app.ActivePythonVersion = pyVer;
                app.ActivePythonDeps = deps;
                app.StatusLabel.Text = sprintf( ...
                    '模型已就绪（Python %s，%s）', pyVer, pySource);
            catch ME
                if contains(ME.message, 'onnxruntime', 'IgnoreCase', true)
                    app.StatusLabel.Text = '模型加载失败：缺少 onnxruntime';
                    msg = sprintf([ ...
                        '模型加载失败：当前 Python 找不到 onnxruntime。\n\n' ...
                         'Python：%s\n依赖目录：%s\n\n' ...
                         '修复方法（在 depth_app 目录执行）：\n' ...
                         'setup_python.bat <版本>\n\n' ...
                         '或设置 DEPTH_PYTHONPATH 指向已安装 onnxruntime 的目录，' ...
                         '然后重启 MATLAB。'], py, deps);
                    uialert(app.UIFigure, msg, '模型加载失败');
                else
                    app.StatusLabel.Text = ['模型加载失败：' ME.message];
                    msg = ME.message;
                    if ~isempty(py)
                        msg = sprintf('%s\n\nPython：%s', msg, py);
                    end
                    uialert(app.UIFigure, msg, '模型加载失败');
                end
            end
        end

        % “选择图片”回调：更新输入/输出路径，并清空上一次推理留下的派生状态和标注。
        function InputButtonPushed(app, ~)
            [file, path] = uigetfile( ...
                {'*.jpg;*.jpeg;*.png;*.bmp;*.tif;*.tiff;*.webp', '图像文件'}, ...
                '选择输入图片');

            if isequal(file, 0)
                return
            end

            app.InputPath = fullfile(path, file);
            [parent, name] = fileparts(app.InputPath);
            app.OutputDir = fullfile(parent, [name '_depth']);

            app.clearOverlays();
            app.DepthMatrix = [];
            app.InputImage = [];
            app.VisImage = [];
            app.LastInfo = [];
            app.RawMin = [];
            app.RawMax = [];
            app.MeasurePoints = [];
            app.DofImage = [];
            app.LastMeasure = [];
            app.MetersPerUnit = 0;
            app.ViewDropDown.Value = '彩色深度图';

            app.displayInput();

            app.DepthPath = '';
            app.VisPath = '';
            cla(app.DepthAxes);
            colorbar(app.DepthAxes, 'off');
            axis(app.DepthAxes, 'off');
            title(app.DepthAxes, '等待推理');
            app.ReadoutLabel.Text = '读数：—';

            % displayInput 已经写入“已选择/透明图/小图”提示，这里不再覆盖。
        end

        % 读取输入图（按 EXIF 自动定向）并显示；同时缓存缩放后的 RGB 预览供景深/点云复用。
        function displayInput(app)
            if isempty(app.InputPath) || ~isfile(app.InputPath)
                return
            end

            img = [];
            map = [];
            try
                [~, ~, ext] = fileparts(app.InputPath);
                if any(strcmpi(ext, {'.jpg', '.jpeg', '.tif', '.tiff'}))
                    [img, map] = imread(app.InputPath, 'AutoOrient', true);
                else
                    [img, map] = imread(app.InputPath);
                end
            catch
                try
                    [img, map] = imread(app.InputPath);
                catch
                    img = [];
                end
            end
            if isempty(img)
                % CMYK WebP 等 MATLAB 无法预览的格式：Python 侧仍可读取，
                % 因此只跳过输入预览，不阻止后续推理。
                app.InputImage = [];
                app.InputSize = [];
                app.InputWarning = '';
                cla(app.InputAxes);
                axis(app.InputAxes, 'off');
                title(app.InputAxes, '输入图像预览不可用');
                app.StatusLabel.Text = sprintf( ...
                    '已选择：%s\n输入预览不可用，仍可继续推理', app.InputPath);
                return
            end
            if ~isempty(map)
                img = ind2rgb(img, map);
            end
            app.InputWarning = '';
            if size(img, 3) == 4
                % RGBA: 透明区直接丢弃会把背景变成黑色，深度模型会误判。
                % 这里按白底合成，并保留一条状态提示。
                rgb = im2double(img(:, :, 1:3));
                alpha = im2double(img(:, :, 4));
                img = im2uint8(rgb .* alpha + (1 - alpha));
                app.InputWarning = 'RGBA 透明区已按白底合成';
            end

            app.InputSize = [size(img, 1), size(img, 2)];
            if min(app.InputSize) < 64
                app.InputWarning = sprintf( ...
                    '%s图像过小（%dx%d），深度结果仅供参考', ...
                    app.InputWarning, app.InputSize(2), app.InputSize(1));
            end
            app.InputImage = app.makeInputPreview(img);

            cla(app.InputAxes);
            if ismatrix(img)
                image(app.InputAxes, img);
                colormap(app.InputAxes, gray(256));
            else
                image(app.InputAxes, img);
            end
            axis(app.InputAxes, 'image');
            axis(app.InputAxes, 'off');
            title(app.InputAxes, '输入图像');
            if isempty(app.InputWarning)
                app.StatusLabel.Text = ['已选择：' app.InputPath];
            else
                app.StatusLabel.Text = sprintf('已选择：%s\n%s', ...
                    app.InputPath, app.InputWarning);
            end
        end

        % 把任意输入图统一成 0..1 RGB，并限制预览长边，避免大图占用过多内存。
        function out = makeInputPreview(~, img)
            if size(img, 3) == 1
                img = repmat(img, 1, 1, 3);
            end
            if size(img, 3) > 3
                img = img(:, :, 1:3);
            end
            maxSide = 1200;
            s = min(1, maxSide / max(size(img, 1), size(img, 2)));
            if s < 1
                img = imresize(img, s);
            end
            out = im2double(img);
        end

        % “开始推理”回调：懒加载模型、调用 Python 文件夹 API，并缓存 16 位深度和 raw 范围。
        function RunButtonPushed(app, ~)
            if isempty(app.InputPath)
                uialert(app.UIFigure, '请先选择图片。', '提示');
                return
            end

            if isempty(app.DepthModel)
                app.loadModel();
                if isempty(app.DepthModel)
                    return
                end
            end

            if isempty(app.OutputDir)
                [parent, name] = fileparts(app.InputPath);
                app.OutputDir = fullfile(parent, [name '_depth']);
            end

            % 推理期间显示进度框；onCleanup 保证异常时也会关闭。
            % 批处理/API 可关闭进度框，避免不可见 UI 造成 uiprogressdlg 失败。
            if app.ShowProgress
                dlg = uiprogressdlg(app.UIFigure, ...
                    'Title', '深度推理', ...
                    'Message', '正在运行 ONNX 模型...', ...
                    'Indeterminate', 'on');
                cleanup = onCleanup(@() delete(dlg));
            else
                cleanup = onCleanup(@() []);
            end

            try
                info = app.DepthModel.predictFolder( ...
                    app.InputPath, app.OutputDir, ...
                    'MaxOutput', 1024, ...
                    'Recursive', true, ...
                    'Overwrite', true, ...
                    'SaveVis', true);

                if isempty(info.files)
                    error('没有生成输出文件。');
                end

                % 缓存 16 位深度图和 raw 范围；后续交互不再调用 Python。
                f = info.files(1);
                app.DepthPath = f.depth_png;
                app.VisPath = f.vis_png;
                app.LastInfo = info;
                app.DepthMatrix = imread(app.DepthPath);
                app.VisImage = imread(app.VisPath);
                app.RawMin = [];
                app.RawMax = [];
                if isfield(f, 'raw_min') && ~isempty(f.raw_min) && isfinite(f.raw_min)
                    app.RawMin = double(f.raw_min);
                end
                if isfield(f, 'raw_max') && ~isempty(f.raw_max) && isfinite(f.raw_max)
                    app.RawMax = double(f.raw_max);
                end
                app.MeasurePoints = [];
                app.DofImage = [];
                app.LastMeasure = [];
                app.MetersPerUnit = 0;
                app.DepthQuality = [];
                if strcmp(app.ViewDropDown.Value, '景深模拟')
                    app.ViewDropDown.Value = '彩色深度图';
                end

                app.DepthQuality = app.assessDepthQuality();
                q = app.DepthQuality;
                if strcmp(q.level, '高')
                    app.StatusLabel.FontColor = [0.88 0.92 0.97];
                else
                    app.StatusLabel.FontColor = [0.96 0.68 0.28];
                end
                app.StatusLabel.Tooltip = q.message;
                app.StatusLabel.Text = sprintf( ...
                    '完成：%d/%d，用时 %.0f ms | 置信度：%s\n输出：%s', ...
                    info.ok_count, info.total, info.elapsed_ms, q.level, app.OutputDir);
                if ~isempty(app.InputWarning)
                    app.StatusLabel.Text = sprintf('%s\n提示：%s', ...
                        app.StatusLabel.Text, app.InputWarning);
                end

                app.showDepth();

                if strcmp(q.level, '低') && app.QualityAlertEnabled
                    uialert(app.UIFigure, sprintf( ...
                        '当前深度结果置信度低：%s\n\n建议换一张前景明确、光照均匀的照片，或不要用该图做测量/3D。', ...
                        q.message), '深度置信度低', 'Icon', 'warning');
                end
            catch ME
                app.StatusLabel.Text = ['推理失败：' ME.message];
                uialert(app.UIFigure, ME.message, '推理失败');
            end
        end

        % “保存深度图”回调：PNG 直接复制原文件，CSV 导出 uint16 深度矩阵。
        function SaveButtonPushed(app, ~)
            if isempty(app.DepthPath) || ~isfile(app.DepthPath)
                uialert(app.UIFigure, '还没有可保存的深度图。', '提示');
                return
            end

            [file, path] = uiputfile( ...
                {'*.png', '16 位深度图 (*.png)'; ...
                 '*.csv', '深度矩阵 (*.csv)'}, ...
                '保存深度结果');

            if isequal(file, 0)
                return
            end

            out = fullfile(path, file);
            if endsWith(lower(file), '.csv')
                if isempty(app.DepthMatrix)
                    app.DepthMatrix = imread(app.DepthPath);
                end
                writematrix(app.DepthMatrix, out);
            else
                copyfile(app.DepthPath, out);
            end

            app.StatusLabel.Text = ['已保存：' out];
        end

        % 模型尺寸切换：已加载时销毁旧会话并按新长边重新加载。
        function SizeDropDownValueChanged(app, ~)
            if isempty(app.DepthModel)
                app.StatusLabel.Text = sprintf( ...
                    '已选择模型尺寸 %s；点击“开始推理”加载模型', ...
                    app.SizeDropDown.Value);
                return
            end
            try
                delete(app.DepthModel);
            catch
            end
            app.DepthModel = [];
            app.loadModel();
        end

        % Python 版本切换：兼容性/可用性检查通过后才更改，并拒绝运行中切换。
        function PythonDropDownValueChanged(app, ~)
            label = app.PythonDropDown.Value;
            old = app.PythonLastValid;
            if strcmp(label, old)
                return
            end
            root = fileparts(mfilename('fullpath'));
            revert = false;
            msg = '';
            title = 'Python 版本';

            if ~isempty(app.DepthModel)
                revert = true;
                title = '需要重启 MATLAB';
                msg = ['模型已加载；更改 Python 版本需要先重启 MATLAB，' ...
                    '再重新打开本应用。'];
            else
                [ver, exe, deps] = app.selectedPythonChoice();
                if strcmp(label, app.PythonAutoLabel)
                    try
                        [exe, ~, ver, deps] = find_depth_python(root, '');
                    catch
                        exe = '';
                        ver = '';
                        deps = '';
                    end
                    if isempty(exe)
                        revert = true;
                        title = '未找到 Python';
                        release = version('-release');
                        [~, allowed, ~] = depth_python_compatible('');
                        msg = sprintf(['未找到兼容当前 MATLAB %s 的可用 Python。\n' ...
                            '支持版本：%s\n请运行 setup_python.bat <版本>。'], ...
                            release, strjoin(allowed, ' / '));
                    end
                elseif isempty(ver)
                    revert = true;
                    msg = '无效的 Python 版本选择。';
                else
                    [compat, allowed, release] = depth_python_compatible(ver);
                    if ~compat
                        revert = true;
                        title = 'Python 版本不兼容';
                        msg = sprintf(['MATLAB %s 不支持 Python %s。\n' ...
                            '可用版本：%s'], release, ver, strjoin(allowed, ' / '));
                    elseif isempty(exe)
                        revert = true;
                        title = '未找到 Python';
                        msg = sprintf(['未找到 Python %s。\n' ...
                            '可运行 setup_python.bat %s 自动下载并安装。'], ...
                            ver, ver);
                    elseif isempty(deps)
                        revert = true;
                        title = '缺少依赖';
                        msg = sprintf(['Python %s 已找到，但缺少 onnxruntime 依赖。\n' ...
                            '请运行 setup_python.bat %s。'], ver, ver);
                    end
                end

                if ~revert && ~isempty(exe)
                    try
                        pe = pyenv;
                        loadedExe = char(pe.Executable);
                        if strcmp(pe.Status, 'Loaded') && ...
                                ~isempty(loadedExe) && ...
                                ~strcmpi(loadedExe, exe)
                            revert = true;
                            title = '需要重启 MATLAB';
                            msg = sprintf(['MATLAB 已加载另一个 Python 进程：\n%s\n\n' ...
                                '切换 Python 版本需要重启 MATLAB。'], loadedExe);
                        end
                    catch
                    end
                end
            end

            if revert
                app.PythonDropDown.Value = old;
                uialert(app.UIFigure, msg, title);
                return
            end
            app.PythonLastValid = label;
            app.updatePythonStatus();
        end

        % 视图切换：清空测距点后按当前视图重绘。
        function ViewDropDownValueChanged(app, ~)
            app.MeasurePoints = [];
            if ~isempty(app.DepthPath)
                app.showDepth();
                app.setViewStatus();
            end
        end

        % colormap 切换只刷新显示，不重新推理。
        function ColormapDropDownValueChanged(app, ~)
            if ~isempty(app.DepthPath)
                app.showDepth();
            end
        end

        % gamma 滑块只影响显示；重绘当前视图。
        function GammaSliderValueChanged(app, ~)
            if ~isempty(app.DepthPath)
                app.showDepth();
            end
        end

        % 反色复选框只影响显示；重绘当前视图。
        function InvertCheckBoxValueChanged(app, ~)
            if ~isempty(app.DepthPath)
                app.showDepth();
            end
        end

        % 复位视角：2D 恢复 image/off，3D 恢复等轴视角并重新启用旋转。
        function ResetViewButtonPushed(app, ~)
            if any(strcmp(app.ViewDropDown.Value, {'3D 点阵', '点云图'}))
                axis(app.DepthAxes, 'tight');
                daspect(app.DepthAxes, [1 1 1]);
                pbaspect(app.DepthAxes, 'auto');
                view(app.DepthAxes, 3);
                view(app.DepthAxes, -37.5, 55);
                grid(app.DepthAxes, 'on');
                try
                    rotate3d(app.DepthAxes, 'on');
                catch
                end
            else
                view(app.DepthAxes, 2);
                axis(app.DepthAxes, 'image');
                axis(app.DepthAxes, 'off');
                try
                    rotate3d(app.DepthAxes, 'off');
                catch
                end
            end
        end

        % 按下拉框分派到彩色/16 位/景深/曲面/点云视图，并重建鼠标十字线。
        function showDepth(app)
            if isempty(app.DepthPath) || ~isfile(app.DepthPath)
                return
            end

            app.clearOverlays();
            cla(app.DepthAxes);
            colorbar(app.DepthAxes, 'off');

            % 所有视图共享同一个 DepthAxes，切换时先清空旧图形。
            switch app.ViewDropDown.Value
                case '彩色深度图'
                    if app.MetersPerUnit > 0
                        % 标定后不再使用 Python 预先烙进 PNG 的相对色标，
                        % 否则屏幕上的色标会和“已标定”状态矛盾。
                        app.showCalibrated2D('彩色深度图');
                        return
                    end
                    if isempty(app.VisPath) || ~isfile(app.VisPath)
                        return
                    end
                    img = app.applyColorDisplay(app.VisPath);
                    view(app.DepthAxes, 2);
                    h = image(app.DepthAxes, img);
                    app.bindDepthHitTest(h);
                    axis(app.DepthAxes, 'image');
                    axis(app.DepthAxes, 'off');
                    title(app.DepthAxes, '彩色深度图（越亮越近）');
                    try
                        rotate3d(app.DepthAxes, 'off');
                    catch
                    end
                    app.ensureCrosshair();

                case '16 位深度图'
                    if app.MetersPerUnit > 0
                        app.showCalibrated2D('16 位深度图');
                        return
                    end
                    d = app.getDepthMatrix();
                    if isempty(d)
                        return
                    end
                    x = app.applyDepthDisplay(d);
                    view(app.DepthAxes, 2);
                    h = imagesc(app.DepthAxes, x);
                    app.bindDepthHitTest(h);
                    axis(app.DepthAxes, 'image');
                    axis(app.DepthAxes, 'off');
                    colormap(app.DepthAxes, app.getDisplayColormap());
                    clim(app.DepthAxes, [0 65535]);
                    colorbar(app.DepthAxes);
                    title(app.DepthAxes, '16 位深度矩阵（0=远，65535=近）');
                    try
                        rotate3d(app.DepthAxes, 'off');
                    catch
                    end
                    app.ensureCrosshair();

                case '景深模拟'
                    if isempty(app.DofImage)
                        app.StatusLabel.Text = '请先点击“景深模拟”生成效果。';
                        return
                    end
                    view(app.DepthAxes, 2);
                    h = image(app.DepthAxes, app.DofImage);
                    app.bindDepthHitTest(h);
                    axis(app.DepthAxes, 'image');
                    axis(app.DepthAxes, 'off');
                    title(app.DepthAxes, sprintf( ...
                        '景深模拟（对焦 %.2f，强度 %.2f）', ...
                        app.DofParams(1), app.DofParams(2)));
                    try
                        rotate3d(app.DepthAxes, 'off');
                    catch
                    end
                    app.ensureCrosshair();

                case '3D 点阵'
                    d = app.getDepthMatrix();
                    if isempty(d)
                        return
                    end
                    app.showSurface(d);

                case '点云图'
                    d = app.getDepthMatrix();
                    if isempty(d)
                        return
                    end
                    app.showPointCloud(d);
            end
        end

        % 视图状态：手动切换后明确告诉用户当前显示的是哪一种视图，
        % 不再保留上一次“景深模拟/物体 3D/测量”的旧状态文字。
        function setViewStatus(app)
            if isempty(app.DepthPath)
                return
            end
            name = app.ViewDropDown.Value;
            if ~isempty(app.DepthQuality)
                app.StatusLabel.Text = sprintf('视图：%s | 置信度：%s', ...
                    name, app.DepthQuality.level);
            else
                app.StatusLabel.Text = ['视图：' name];
            end
        end

        % 把深度矩阵降采样后画成带垂直夸张的曲面；颜色仍使用 0..1 深度值。
        function showSurface(app, d)
            z = app.applyDepthDisplay(d) / 65535;
            % 降采样到约 320 像素长边，避免超大图的曲面渲染卡顿。
            step = max(1, ceil(max(size(z)) / 320));
            z = z(1:step:end, 1:step:end);

            [h, w] = size(z);
            [X, Y] = meshgrid(1:w, 1:h);

            % Scale only the geometry, not the colour data.  The 16-bit depth
            % is relative, so a fixed vertical exaggeration makes the relief
            % visible without changing the displayed relative values.
            zScale = app.ZScale;
            [cdata, clims, unit] = app.calibratedColorData(z);
            surf(app.DepthAxes, X, Y, z * zScale, 'CData', cdata, 'EdgeColor', 'none');
            axis(app.DepthAxes, 'tight');
            daspect(app.DepthAxes, [1 1 1]);
            pbaspect(app.DepthAxes, 'auto');
            view(app.DepthAxes, 3);
            view(app.DepthAxes, -37.5, 55);
            grid(app.DepthAxes, 'on');

            colormap(app.DepthAxes, app.getDisplayColormap());
            clim(app.DepthAxes, clims);
            colorbar(app.DepthAxes);
            xlabel(app.DepthAxes, 'x / pixel');
            ylabel(app.DepthAxes, 'y / pixel');
            if app.MetersPerUnit > 0
                zlabel(app.DepthAxes, sprintf('深度 / %s（显示放大 %d 倍）', unit, zScale));
                title(app.DepthAxes, '3D 深度点阵（已标定）');
            else
                zlabel(app.DepthAxes, sprintf('相对深度（显示放大 %d 倍）', zScale));
                title(app.DepthAxes, '3D 深度点阵（相对深度，非米制）');
            end
            try
                rotate3d(app.DepthAxes, 'on');
            catch
            end
        end

        % 把深度矩阵画成 scatter3 点云，可按深度或原图 RGB 着色。
        function showPointCloud(app, d)
            z = app.applyDepthDisplay(d) / 65535;
            % 点云限制在约 220 长边，避免 scatter3 点数过多。
            step = max(1, ceil(max(size(z)) / 220));
            z = z(1:step:end, 1:step:end);
            [h, w] = size(z);
            [X, Y] = meshgrid(1:w, 1:h);

            if app.CloudColorOriginal && ~isempty(app.InputImage)
                c = imresize(app.InputImage, [h w]);
                c = reshape(c, [], 3);
                hasColorbar = false;
                [~, clims, unit] = app.calibratedColorData(z);
            else
                [c, clims, unit] = app.calibratedColorData(z);
                c = c(:);
                hasColorbar = true;
            end

            scatter3(app.DepthAxes, X(:), Y(:), z(:) * app.ZScale, ...
                app.CloudPointSize, c, 'filled');
            axis(app.DepthAxes, 'tight');
            daspect(app.DepthAxes, [1 1 1]);
            pbaspect(app.DepthAxes, 'auto');
            view(app.DepthAxes, 3);
            view(app.DepthAxes, -37.5, 55);
            grid(app.DepthAxes, 'on');

            colormap(app.DepthAxes, app.getDisplayColormap());
            if hasColorbar
                clim(app.DepthAxes, clims);
                colorbar(app.DepthAxes);
            else
                colorbar(app.DepthAxes, 'off');
            end
            xlabel(app.DepthAxes, 'x / pixel');
            ylabel(app.DepthAxes, 'y / pixel');
            if app.MetersPerUnit > 0
                zlabel(app.DepthAxes, sprintf('深度 / %s（显示放大 %d 倍）', unit, app.ZScale));
                title(app.DepthAxes, '3D 点云图（已标定）');
            else
                zlabel(app.DepthAxes, sprintf('相对深度（显示放大 %d 倍）', app.ZScale));
                if hasColorbar
                    title(app.DepthAxes, '3D 点云图（按深度着色，非米制）');
                else
                    title(app.DepthAxes, '3D 点云图（按原图着色，非米制）');
                end
            end
            try
                rotate3d(app.DepthAxes, 'on');
            catch
            end
        end

        % 懒加载 16 位深度矩阵，避免重复读取同一个 PNG。
        function d = getDepthMatrix(app)
            if isempty(app.DepthMatrix) && ~isempty(app.DepthPath) && isfile(app.DepthPath)
                app.DepthMatrix = imread(app.DepthPath);
            end
            d = app.DepthMatrix;
        end

        % 对 16 位深度应用 gamma 和反色，返回 0..65535 的显示数据。
        function y = applyDepthDisplay(app, d)
            y = double(d);

            g = 1;
            if ~isempty(app.GammaSlider)
                g = app.GammaSlider.Value;
            end
            if abs(g - 1) > 1e-6
                y = 65535 * (y / 65535) .^ g;
            end

            if ~isempty(app.InvertCheckBox) && app.InvertCheckBox.Value
                y = 65535 - y;
            end
        end

        % 对 Python 生成的 inferno 彩色预览应用 gamma 和反色。
        function img = applyColorDisplay(app, path)
            % 推理完成时已经读入过 vis PNG，切换视图/调 gamma 时直接复用。
            if isempty(app.VisImage) && ~isempty(path) && isfile(path)
                app.VisImage = imread(path);
            end
            if isempty(app.VisImage)
                img = zeros(1, 1, 3);
                return
            end
            img = im2double(app.VisImage);

            g = 1;
            if ~isempty(app.GammaSlider)
                g = app.GammaSlider.Value;
            end
            if abs(g - 1) > 1e-6
                img = img .^ g;
            end

            if ~isempty(app.InvertCheckBox) && app.InvertCheckBox.Value
                img = 1 - img;
            end
        end

        % 把下拉框映射为 MATLAB colormap；turbo 不存在时回退 parula。
        function cmap = getDisplayColormap(app)
            switch lower(app.ColormapDropDown.Value)
                case 'parula'
                    cmap = parula(256);
                case 'hot'
                    cmap = hot(256);
                case 'gray'
                    cmap = gray(256);
                otherwise
                    try
                        cmap = turbo(256);
                    catch
                        cmap = parula(256);
                    end
            end
        end

        % 标定单位与换算：MetersPerUnit 表示“1 个归一化深度单位 = 多少米”。
        % 色标按量级自动切换 mm/cm/m/km，避免 0.0002 m 这种难读刻度。
        function [factor, unit] = calibrationUnit(app)
            s = app.MetersPerUnit;
            if s <= 0
                factor = 1;
                unit = '相对';
            elseif s >= 1000
                factor = 1 / 1000;
                unit = 'km';
            elseif s >= 1
                factor = 1;
                unit = 'm';
            elseif s >= 0.01
                factor = 100;
                unit = 'cm';
            else
                factor = 1000;
                unit = 'mm';
            end
        end

        % 标定后的二维显示：从 16 位矩阵重新着色，并用 MATLAB 自带
        % colorbar 显示真实标定单位，不再使用带相对色标的 vis PNG。
        function showCalibrated2D(app, mode)
            d = app.getDepthMatrix();
            if isempty(d)
                return
            end
            base = app.applyDepthDisplay(d) / 65535;
            [factor, unit] = app.calibrationUnit();
            meters = base * app.MetersPerUnit * factor;
            lim = app.MetersPerUnit * factor;

            view(app.DepthAxes, 2);
            h = imagesc(app.DepthAxes, meters);
            app.bindDepthHitTest(h);
            axis(app.DepthAxes, 'image');
            axis(app.DepthAxes, 'off');
            colormap(app.DepthAxes, app.getDisplayColormap());
            if lim > 0
                clim(app.DepthAxes, [0 lim]);
            end
            colorbar(app.DepthAxes);
            if strcmp(mode, '16 位深度图')
                title(app.DepthAxes, sprintf('深度矩阵 / %s（已标定）', unit));
            else
                title(app.DepthAxes, sprintf('彩色深度图 / %s（已标定）', unit));
            end
            try
                rotate3d(app.DepthAxes, 'off');
            catch
            end
            app.ensureCrosshair();
        end

        % 标定后 3D/点云的第四维颜色改用标定单位；几何仍用归一化深度，
        % 这样曲面形状不被单位换算改变，colorbar 与 2D 视图保持一致。
        function [cdata, clims, unit] = calibratedColorData(app, z)
            if app.MetersPerUnit > 0
                [factor, unit] = app.calibrationUnit();
                cdata = z * app.MetersPerUnit * factor;
                clims = [0 app.MetersPerUnit * factor];
            else
                cdata = z;
                clims = [0 1];
                unit = '相对';
            end
        end

        % 置信度评估：只用相对深度矩阵本身，不依赖外部标签。
        % 指标：0 值比例（天空/无效）、5-95 分位有效对比度、raw 范围。
        function q = assessDepthQuality(app)
            d = double(app.getDepthMatrix());
            if isempty(d)
                q = struct('level', '无', 'score', 0, ...
                    'zero_fraction', 1, 'contrast', 0, 'raw_range', 0, ...
                    'message', '没有深度矩阵');
                return
            end
            zeroFrac = mean(d(:) == 0);
            sample = d(1:max(1, floor(numel(d) / 200000)):end);
            sample = sort(sample(:));
            n = numel(sample);
            lo = sample(max(1, round(0.05 * n)));
            hi = sample(max(1, round(0.95 * n)));
            contrast = (hi - lo) / 65535;
            rawRange = 0;
            if ~isempty(app.RawMin) && ~isempty(app.RawMax)
                rawRange = app.RawMax - app.RawMin;
            end

            if zeroFrac >= 0.85 || contrast < 0.03 || rawRange < 1.5
                level = '低';
                score = 0.25;
            elseif zeroFrac >= 0.60 || contrast < 0.08 || rawRange < 3.0
                level = '中';
                score = 0.55;
            else
                level = '高';
                score = 0.90;
            end
            message = sprintf('无效/天空 %.1f%%，有效对比度 %.2f，raw 范围 %.2f', ...
                zeroFrac * 100, contrast, rawRange);
            q = struct('level', level, 'score', score, ...
                'zero_fraction', zeroFrac, 'contrast', contrast, ...
                'raw_range', rawRange, 'message', message);
        end

        % 把点击和右键菜单从 image 子对象转发到坐标区，否则测量点收不到事件。
        function bindDepthHitTest(app, h)
            % Route clicks on the image itself to the axes measurement
            % callback; otherwise the image intercepts the hit.
            for k = 1:numel(h)
                try
                    h(k).ButtonDownFcn = app.DepthAxes.ButtonDownFcn;
                    h(k).ContextMenu = app.DepthAxes.ContextMenu;
                catch
                end
            end
        end

        % 创建输入/深度两个坐标区的十字线，并关闭命中测试避免挡住点击。
        function createCrosshair(app)
            hold(app.DepthAxes, 'on');
            app.CrosshairDepthX = xline(app.DepthAxes, 1, 'r-.', 'LineWidth', 0.8);
            app.CrosshairDepthY = yline(app.DepthAxes, 1, 'r-.', 'LineWidth', 0.8);
            hold(app.DepthAxes, 'off');

            hold(app.InputAxes, 'on');
            app.CrosshairInputX = xline(app.InputAxes, 1, 'r-.', 'LineWidth', 0.8);
            app.CrosshairInputY = yline(app.InputAxes, 1, 'r-.', 'LineWidth', 0.8);
            hold(app.InputAxes, 'off');

            handles = {app.CrosshairDepthX, app.CrosshairDepthY, ...
                       app.CrosshairInputX, app.CrosshairInputY};
            for k = 1:numel(handles)
                handles{k}.Visible = 'off';
                try
                    handles{k}.HitTest = 'off';
                    handles{k}.PickableParts = 'none';
                catch
                end
            end
        end

        % 按深度坐标更新十字线，并按比例映射到输入图像的显示坐标。
        function updateCrosshair(app, x, y)
            if isempty(app.CrosshairDepthX) || ~isvalid(app.CrosshairDepthX) || ...
                    isempty(app.CrosshairDepthY) || ~isvalid(app.CrosshairDepthY)
                app.createCrosshair();
            end

            app.CrosshairDepthX.Value = x;
            app.CrosshairDepthY.Value = y;
            app.CrosshairDepthX.Visible = 'on';
            app.CrosshairDepthY.Visible = 'on';

            d = app.getDepthMatrix();
            if ~isempty(d) && ~isempty(app.InputSize)
                [h, w] = size(d);
                hi = app.InputSize(1);
                wi = app.InputSize(2);
                xi = (x - 0.5) / w * wi + 0.5;
                yi = (y - 0.5) / h * hi + 0.5;
                app.CrosshairInputX.Value = xi;
                app.CrosshairInputY.Value = yi;
                app.CrosshairInputX.Visible = 'on';
                app.CrosshairInputY.Visible = 'on';
            end
        end

        % 保留十字线句柄，只删除图像/曲面/标注；避免每次切视图都重建 4 个 ConstantLine。
        function clearDepthContent(app)
            handles = {app.CrosshairDepthX, app.CrosshairDepthY, ...
                       app.CrosshairInputX, app.CrosshairInputY};
            kids = app.DepthAxes.Children;
            for k = 1:numel(kids)
                keep = false;
                for j = 1:numel(handles)
                    if ~isempty(handles{j}) && isvalid(handles{j}) && kids(k) == handles{j}
                        keep = true;
                        break
                    end
                end
                if ~keep
                    try
                        delete(kids(k));
                    catch
                    end
                end
            end
            hold(app.DepthAxes, 'on');
        end

        % 首次创建十字线；后续视图切换只做置顶，不重复 xline/yline。
        function ensureCrosshair(app)
            handles = {app.CrosshairDepthX, app.CrosshairDepthY, ...
                       app.CrosshairInputX, app.CrosshairInputY};
            valid = true;
            for k = 1:numel(handles)
                if isempty(handles{k}) || ~isvalid(handles{k})
                    valid = false;
                    break
                end
            end
            if ~valid
                app.createCrosshair();
                return
            end
            hold(app.DepthAxes, 'on');
            try
                uistack([app.CrosshairDepthX app.CrosshairDepthY], 'top');
            catch
            end
            hold(app.DepthAxes, 'off');
        end

        % 隐藏四条十字线但不删除句柄。
        function hideCrosshair(app)
            handles = {app.CrosshairDepthX, app.CrosshairDepthY, ...
                       app.CrosshairInputX, app.CrosshairInputY};
            for k = 1:numel(handles)
                if ~isempty(handles{k}) && isvalid(handles{k})
                    handles{k}.Visible = 'off';
                end
            end
        end

        % 清空所有交互图形：测距、ROI、剖面、3D 拾取、角度、面积、平面和十字线。
        function clearOverlays(app)
            app.clearMeasurement();
            app.clearRoi();
            app.clearProfile();
            app.clearPick3D();
            app.clearAngle();
            app.clearArea();
            app.clearPlane();

            % cla 每次重建坐标区，十字线句柄随旧内容失效；ensureCrosshair
            % 会在下一次绘制时按需重建。
            handles = {app.CrosshairDepthX, app.CrosshairDepthY, ...
                       app.CrosshairInputX, app.CrosshairInputY};
            for k = 1:numel(handles)
                if ~isempty(handles{k}) && isvalid(handles{k})
                    delete(handles{k});
                end
            end
            app.CrosshairDepthX = [];
            app.CrosshairDepthY = [];
            app.CrosshairInputX = [];
            app.CrosshairInputY = [];
        end

        % 删除测距线和文本框；测距点状态由调用者决定是否重置。
        function clearMeasurement(app)
            if ~isempty(app.MeasureLine) && isvalid(app.MeasureLine)
                delete(app.MeasureLine);
            end
            if ~isempty(app.MeasureText) && isvalid(app.MeasureText)
                delete(app.MeasureText);
            end
            app.MeasureLine = [];
            app.MeasureText = [];
        end

        % 鼠标移动回调：只有指针位于深度坐标区时才更新读数和十字线。
        function MouseMove(app, ~)
            if isempty(app.DepthMatrix) || ...
                    any(strcmp(app.ViewDropDown.Value, {'3D 点阵', '点云图'}))
                return
            end

            % 只有鼠标在深度坐标区（或其 image 子对象）上时才更新读数。
            obj = app.UIFigure.CurrentObject;
            isChild = false;
            if ~isempty(obj)
                try
                    isChild = isequal(obj, app.DepthAxes) || ...
                        isequal(obj.Parent, app.DepthAxes);
                catch
                    isChild = false;
                end
            end

            if ~isChild
                app.ReadoutLabel.Text = '读数：—';
                app.hideCrosshair();
                return
            end

            cp = app.DepthAxes.CurrentPoint;
            x = round(cp(1, 1));
            y = round(cp(1, 2));
            [h, w] = size(app.DepthMatrix);

            if x >= 1 && x <= w && y >= 1 && y <= h
                app.updateReadout(x, y);
                app.updateCrosshair(x, y);
            else
                app.ReadoutLabel.Text = '读数：—';
                app.hideCrosshair();
            end
        end

        % 把鼠标位置的 16 位值换算成相对深度并显示。
        function updateReadout(app, x, y)
            d = app.DepthMatrix(y, x);
            if isempty(app.RawMin) || isempty(app.RawMax) || ...
                    ~isfinite(app.RawMin) || ~isfinite(app.RawMax) || ...
                    abs(app.RawMax - app.RawMin) < 1e-9
                raw = double(d) / 65535;
            else
                raw = double(d) / 65535 * (app.RawMax - app.RawMin) + app.RawMin;
            end

            app.ReadoutLabel.Text = sprintf( ...
                'x=%d  y=%d\n16位=%d  相对=%.4f', x, y, d, raw);
        end

        % 坐标区点击回调：按 InteractionMode 分派到测距/ROI/剖面/角度/面积/平面。
        function DepthAxesButtonDown(app, ~)
            if isempty(app.DepthMatrix) || ...
                    any(strcmp(app.ViewDropDown.Value, {'3D 点阵', '点云图'}))
                return
            end

            try
                selectionType = app.UIFigure.SelectionType;
            catch
                selectionType = 'normal';
            end
            if strcmp(selectionType, 'open')
                if strcmp(app.InteractionMode, 'area')
                    app.finishArea();
                else
                    app.ResetViewButtonPushed([]);
                end
                return
            end
            if ~strcmp(selectionType, 'normal')
                return
            end

            cp = app.DepthAxes.CurrentPoint;
            x = round(cp(1, 1));
            y = round(cp(1, 2));
            [h, w] = size(app.DepthMatrix);
            if x < 1 || x > w || y < 1 || y > h
                return
            end

            % 按当前交互模式分派；pick3d 由数据游标回调处理。
            switch app.InteractionMode
                case 'roi'
                    app.handleRoiClick(x, y);
                case 'profile'
                    app.handleProfileClick(x, y);
                case 'angle'
                    app.handleAngleClick(x, y);
                case 'area'
                    app.handleAreaClick(x, y);
                case 'plane'
                    app.handlePlaneClick(x, y);
                case 'pick3d'
                    % 3D picking is handled by the data cursor callback.
                    return
                otherwise
                    app.handleMeasureClick(x, y);
            end
        end

        % 两点测距状态机：第一点记录并画标记，第二点触发 drawMeasurement。
        function handleMeasureClick(app, x, y)
            if isempty(app.MeasurePoints) || size(app.MeasurePoints, 1) >= 2
                app.MeasurePoints = [x, y];
                app.clearMeasurement();

                hold(app.DepthAxes, 'on');
                app.MeasureLine = plot(app.DepthAxes, x, y, 'ro', ...
                    'MarkerFaceColor', 'r', 'MarkerSize', 7, ...
                    'HitTest', 'off', 'PickableParts', 'none');
                hold(app.DepthAxes, 'off');

                app.StatusLabel.Text = sprintf( ...
                    '测量点1：(%d, %d)\n请再点第二个点', x, y);
            else
                app.MeasurePoints(2, :) = [x, y];
                app.drawMeasurement();
            end
        end

        % ROI 两点状态机：第一点画标记，第二点触发矩形统计。
        function handleRoiClick(app, x, y)
            if isempty(app.RoiPoints) || size(app.RoiPoints, 1) >= 2
                app.RoiPoints = [x, y];
                app.clearRoiGraphics();
                hold(app.DepthAxes, 'on');
                app.RoiRect = plot(app.DepthAxes, x, y, 'ys', ...
                    'MarkerFaceColor', 'y', 'MarkerSize', 8, ...
                    'HitTest', 'off', 'PickableParts', 'none');
                hold(app.DepthAxes, 'off');
                app.StatusLabel.Text = sprintf( ...
                    'ROI 左上角：(%d, %d)\n请再点右下角', x, y);
            else
                app.RoiPoints(2, :) = [x, y];
                app.drawRoi();
            end
        end

        % 剖面两点状态机：第一点画起点，第二点触发剖面采样。
        function handleProfileClick(app, x, y)
            if isempty(app.ProfilePoints) || size(app.ProfilePoints, 1) >= 2
                app.ProfilePoints = [x, y];
                app.clearProfileGraphics();
                hold(app.DepthAxes, 'on');
                app.ProfileLine = plot(app.DepthAxes, x, y, 'co', ...
                    'MarkerFaceColor', 'c', 'MarkerSize', 8, ...
                    'HitTest', 'off', 'PickableParts', 'none');
                hold(app.DepthAxes, 'off');
                app.StatusLabel.Text = sprintf( ...
                    '剖面起点：(%d, %d)\n请再点终点', x, y);
            else
                app.ProfilePoints(2, :) = [x, y];
                app.drawProfile();
            end
        end

        % 按矩形裁剪深度，计算分位数/均值/标准差和相对范围，并画黄色矩形。
        function drawRoi(app, showDialog)
            if nargin < 2
                showDialog = true;
            end
            app.clearRoiGraphics();
            pts = round(app.RoiPoints);
            if size(pts, 1) < 2
                return
            end

            d = app.getDepthMatrix();
            [h, w] = size(d);
            x1 = max(1, min(pts(1, 1), pts(2, 1)));
            x2 = min(w, max(pts(1, 1), pts(2, 1)));
            y1 = max(1, min(pts(1, 2), pts(2, 2)));
            y2 = min(h, max(pts(1, 2), pts(2, 2)));
            if x2 <= x1 || y2 <= y1
                app.StatusLabel.Text = 'ROI 太小，请重新选择。';
                return
            end

            roi = d(y1:y2, x1:x2);
            % 统计量都在 16 位原始值上计算，再单独换算相对深度。
            vals = double(roi(:));
            sd = sort(vals);
            pct = @(p) sd(max(1, min(numel(sd), ...
                round(p * numel(sd)))));
            rel = app.toRelative(vals);

            app.LastRoi = struct( ...
                'rect', [x1 y1 x2 - x1 y2 - y1], ...
                'count', numel(vals), ...
                'min', min(vals), 'max', max(vals), ...
                'mean', mean(vals), 'median', median(vals), ...
                'std', std(vals), ...
                'p05', pct(0.05), 'p25', pct(0.25), ...
                'p75', pct(0.75), 'p95', pct(0.95), ...
                'relMin', min(rel), 'relMax', max(rel), ...
                'relMean', mean(rel));

            hold(app.DepthAxes, 'on');
            app.RoiRect = rectangle(app.DepthAxes, ...
                'Position', [x1 y1 x2 - x1 y2 - y1], ...
                'EdgeColor', 'y', 'LineWidth', 1.6, ...
                'HitTest', 'off', 'PickableParts', 'none');
            hold(app.DepthAxes, 'off');

            app.StatusLabel.Text = sprintf( ...
                'ROI %dx%d：min=%d max=%d mean=%.1f median=%.1f', ...
                x2 - x1 + 1, y2 - y1 + 1, ...
                round(min(vals)), round(max(vals)), ...
                mean(vals), median(vals));
            if showDialog
                app.showRoiDialog();
            end
        end

        % 把 0..65535 显示值还原成模型 raw_min/raw_max 下的相对深度。
        function rel = toRelative(app, vals)
            vals = double(vals);
            if isempty(app.RawMin) || isempty(app.RawMax) || ...
                    ~isfinite(app.RawMin) || ~isfinite(app.RawMax) || ...
                    abs(app.RawMax - app.RawMin) < 1e-9
                rel = vals / 65535;
            else
                rel = vals / 65535 * (app.RawMax - app.RawMin) + app.RawMin;
            end
        end

        % 显示 ROI 统计窗口，并支持把统计结果导出为 CSV。
        function showRoiDialog(app)
            if isempty(app.LastRoi)
                return
            end
            s = app.LastRoi;

            dlg = uifigure('Name', 'ROI 统计', ...
                'Position', [420 220 440 420]);
            g = uigridlayout(dlg, [2 2]);
            g.RowHeight = {'1x', 30};
            g.ColumnWidth = {'1x', 90};
            g.Padding = [10 10 10 10];
            g.RowSpacing = 8;

            lines = { ...
                sprintf('矩形：x=%d..%d, y=%d..%d', ...
                    s.rect(1), s.rect(1) + s.rect(3), ...
                    s.rect(2), s.rect(2) + s.rect(4)), ...
                sprintf('像素数：%d', s.count), ...
                sprintf('16 位 min/max：%d / %d', round(s.min), round(s.max)), ...
                sprintf('mean / median：%.2f / %.2f', s.mean, s.median), ...
                sprintf('std：%.2f', s.std), ...
                sprintf('P05/P25/P75/P95：%d / %d / %d / %d', ...
                    round(s.p05), round(s.p25), round(s.p75), round(s.p95)), ...
                sprintf('相对深度 min/max/mean：%.4f / %.4f / %.4f', ...
                    s.relMin, s.relMax, s.relMean)};
            txt = uitextarea(g, 'Editable', 'off');
            txt.Layout.Row = 1;
            txt.Layout.Column = [1 2];
            txt.Value = lines;

            uibutton(g, 'Text', '导出 CSV', ...
                'ButtonPushedFcn', @(~, ~) exportCsv());
            uibutton(g, 'Text', '关闭', ...
                'ButtonPushedFcn', @(~, ~) delete(dlg));

            % 把当前窗口的数据导出为 CSV。
            function exportCsv()
                [file, path] = uiputfile('*.csv', '导出 ROI 统计');
                if isequal(file, 0)
                    return
                end
                T = table(s.rect(1), s.rect(2), s.rect(3), s.rect(4), ...
                    s.count, s.min, s.max, s.mean, s.median, s.std, ...
                    s.p05, s.p25, s.p75, s.p95, ...
                    s.relMin, s.relMax, s.relMean, ...
                    'VariableNames', {'x', 'y', 'w', 'h', 'count', ...
                    'min16', 'max16', 'mean16', 'median16', 'std16', ...
                    'p05', 'p25', 'p75', 'p95', ...
                    'relMin', 'relMax', 'relMean'});
                writetable(T, fullfile(path, file));
                app.StatusLabel.Text = ['ROI 统计已导出：' fullfile(path, file)];
            end
        end

        % 沿两点等距采样深度，保存曲线数据并画剖面线。
        function drawProfile(app, showWindow)
            if nargin < 2
                showWindow = true;
            end
            app.clearProfileGraphics();
            pts = app.ProfilePoints;
            if size(pts, 1) < 2
                return
            end

            d = app.getDepthMatrix();
            [h, w] = size(d);
            x1 = pts(1, 1); y1 = pts(1, 2);
            x2 = pts(2, 1); y2 = pts(2, 2);
            dx = x2 - x1; dy = y2 - y1;
            distPix = hypot(dx, dy);
            n = max(40, round(distPix));
            t = linspace(0, 1, n)';
            xs = x1 + t * dx;
            ys = y1 + t * dy;
            xs = min(max(xs, 1), w);
            ys = min(max(ys, 1), h);
            % 沿线段等距采样；interp2 比逐像素取整更平滑。
            vals = interp2(1:w, 1:h, double(d), xs, ys, 'linear');
            vals = vals(:);
            rel = app.toRelative(vals);
            distance = t * distPix;

            app.LastProfile = struct( ...
                'p1', [x1 y1], 'p2', [x2 y2], ...
                'distance', distance, 'depth16', vals, ...
                'relative', rel, 'distPix', distPix);

            hold(app.DepthAxes, 'on');
            app.ProfileLine = plot(app.DepthAxes, [x1 x2], [y1 y2], ...
                'c-', 'LineWidth', 1.6, ...
                'HitTest', 'off', 'PickableParts', 'none');
            hold(app.DepthAxes, 'off');

            app.StatusLabel.Text = sprintf( ...
                '剖面：%d 个采样点，沿线 %.1f px\n范围 %.4f .. %.4f', ...
                n, distPix, min(rel), max(rel));
            if showWindow
                app.showProfileWindow();
            end
        end

        % 显示距离-相对深度曲线窗口，并支持导出 CSV。
        function showProfileWindow(app)
            if isempty(app.LastProfile)
                return
            end
            s = app.LastProfile;

            fig = uifigure('Name', '深度剖面', ...
                'Position', [260 160 640 430]);
            ax = uiaxes(fig);
            ax.Position = [60 60 540 320];
            plot(ax, s.distance, s.relative, '-', 'LineWidth', 1.5);
            grid(ax, 'on');
            xlabel(ax, '沿线距离 / pixel');
            ylabel(ax, '相对深度');
            title(ax, sprintf('深度剖面（%.1f px）', s.distPix));
            uibutton(fig, 'Text', '导出 CSV', ...
                'Position', [500 15 110 26], ...
                'ButtonPushedFcn', @(~, ~) exportCsv());
            uibutton(fig, 'Text', '导出 PNG', ...
                'Position', [380 15 110 26], ...
                'ButtonPushedFcn', @(~, ~) exportPng());

            % 把当前剖面图导出为 PNG 图片。
            function exportPng()
                [file, path] = uiputfile('*.png', '导出深度剖面图');
                if isequal(file, 0)
                    return
                end
                out = fullfile(path, file);
                app.exportProfilePng(out);
                app.StatusLabel.Text = ['剖面图已导出：' out];
            end

            % 把当前窗口的数据导出为 CSV。
            function exportCsv()
                [file, path] = uiputfile('*.csv', '导出深度剖面');
                if isequal(file, 0)
                    return
                end
                writematrix([s.distance(:), s.depth16(:), s.relative(:)], ...
                    fullfile(path, file));
                app.StatusLabel.Text = ['剖面已导出：' fullfile(path, file)];
            end
        end

        % 把当前剖面曲线另存为独立的 PNG 图片，供报告/文档使用。
        function writeProfilePng(app, filename)
            %WRITEPROFILEPNG Save the last profile as a standalone PNG.
            if isempty(app.LastProfile)
                error('DepthApp:NoProfile', '请先完成一次深度剖面。');
            end
            s = app.LastProfile;
            fig = uifigure('Visible', 'off', 'Position', [100 100 640 430]);
            cleanup = onCleanup(@() delete(fig));
            ax = uiaxes(fig);
            ax.Position = [60 60 540 320];
            plot(ax, s.distance, s.relative, '-', 'LineWidth', 1.5);
            grid(ax, 'on');
            xlabel(ax, '沿线距离 / pixel');
            ylabel(ax, '相对深度');
            title(ax, sprintf('深度剖面（%.1f px）', s.distPix));
            try
                exportgraphics(ax, filename, 'Resolution', 200);
            catch
                exportapp(fig, filename);
            end
        end

        % 把 3D/点云/景深视图切回 16 位二维视图，便于继续做二维交互。
        function switchTo2D(app)
            if any(strcmp(app.ViewDropDown.Value, {'3D 点阵', '点云图', '景深模拟'}))
                app.ViewDropDown.Value = '16 位深度图';
                app.showDepth();
            end
        end

        % 进入 ROI 模式：切回 2D、清空其他标注并提示操作步骤。
        function RoiButtonPushed(app, ~)
            if isempty(app.DepthMatrix)
                uialert(app.UIFigure, '请先完成一次深度推理。', '提示');
                return
            end
            app.switchTo2D();
            app.InteractionMode = 'roi';
            app.clearRoi();
            app.clearMeasurement();
            app.clearProfile();
            app.clearPick3D();
            app.StatusLabel.Text = 'ROI：点击矩形左上角，再点右下角';
        end

        % 进入深度剖面模式：切回 2D、清空其他标注并提示起终点。
        function ProfileButtonPushed(app, ~)
            if isempty(app.DepthMatrix)
                uialert(app.UIFigure, '请先完成一次深度推理。', '提示');
                return
            end
            app.switchTo2D();
            app.InteractionMode = 'profile';
            app.clearProfile();
            app.clearMeasurement();
            app.clearRoi();
            app.clearPick3D();
            app.StatusLabel.Text = '深度剖面：点击起点，再点终点';
        end

        % 进入 3D 拾取模式：切到 3D 曲面并启用数据游标。
        function Pick3DButtonPushed(app, ~)
            if isempty(app.DepthMatrix)
                uialert(app.UIFigure, '请先完成一次深度推理。', '提示');
                return
            end
            app.InteractionMode = 'pick3d';
            app.ViewDropDown.Value = '3D 点阵';
            app.showDepth();
            app.clearPick3D();
            app.StatusLabel.Text = '3D 拾取：在曲面上点两个点';
            try
                dcm = datacursormode(app.UIFigure);
                set(dcm, 'Enable', 'on', ...
                    'UpdateFcn', @(~, event) app.pick3DCallback(event));
                app.DataCursor = dcm;
            catch ME
                app.InteractionMode = 'measure';
                app.StatusLabel.Text = ['3D 拾取不可用：' ME.message];
            end
            try
                rotate3d(app.DepthAxes, 'off');
            catch
            end
        end

        % 清除所有标注并回到测距模式。
        function ClearButtonPushed(app, ~)
            app.InteractionMode = 'measure';
            app.clearOverlays();
            app.clearRoi();
            app.clearProfile();
            app.clearPick3D();
            app.clearAngle();
            app.clearArea();
            app.clearPlane();
            app.StatusLabel.Text = '已清除标注';
        end

        % 键盘快捷键：1–5 切换视图，R 复位，C 清除，Esc 回测距，回车完成面积。
        function KeyPressed(app, event)
            key = lower(event.Key);
            switch key
                case '1'
                    app.showView('彩色深度图');
                case '2'
                    app.showView('16 位深度图');
                case '3'
                    app.showView('3D 点阵');
                case '4'
                    if isempty(app.DofImage)
                        app.StatusLabel.Text = '请先生成景深模拟。';
                    else
                        app.showView('景深模拟');
                    end
                case '5'
                    app.showView('点云图');
                case 'return'
                    if strcmp(app.InteractionMode, 'area')
                        app.finishArea();
                    end
                case 'r'
                    app.ResetViewButtonPushed([]);
                case 'c'
                    app.ClearButtonPushed([]);
                case 'escape'
                    app.InteractionMode = 'measure';
                    app.StatusLabel.Text = '交互模式：测距';
            end
        end

        % 把当前读数写入剪贴板（右键菜单调用）。
        function copyReadout(app)
            try
                clipboard('copy', app.ReadoutLabel.Text);
                app.StatusLabel.Text = '读数已复制到剪贴板。';
            catch ME
                app.StatusLabel.Text = ['复制失败：' ME.message];
            end
        end

        % 把当前深度坐标区导出为 PNG（右键菜单调用）。
        function saveView(app)
            [file, path] = uiputfile({'*.png', 'PNG 图片 (*.png)'}, ...
                '保存当前视图', 'depth_view.png');
            if isequal(file, 0)
                return
            end
            out = fullfile(path, file);
            try
                exportgraphics(app.DepthAxes, out, 'Resolution', 200);
            catch
                exportapp(app.UIFigure, out);
            end
            app.StatusLabel.Text = ['视图已保存：' out];
        end

        % 右键菜单：选择文件夹并逐张执行推理；结果按子目录保存。
        function batchFolder(app)
            folder = uigetdir(pwd, '选择批量图片文件夹');
            if isequal(folder, 0)
                return
            end
            outRoot = fullfile(folder, '_depth_batch');
            app.runBatchFolder(folder, outRoot);
        end

        % 批量队列：逐张调用 runOnFile；不弹低置信度/进度模态框。
        % 返回每张图的 file/ok/elapsed_ms/output 字段，便于后续生成报告。
        function results = runBatchFolder(app, folder, outRoot)
            %RUNBATCHFOLDER Process all common images under a folder.
            if ~isfolder(folder)
                error('DepthApp:NoFolder', '文件夹不存在：%s', folder);
            end
            if nargin < 3 || isempty(outRoot)
                outRoot = fullfile(folder, '_depth_batch');
            end
            if ~isfolder(outRoot)
                mkdir(outRoot);
            end
            exts = {'.jpg', '.jpeg', '.png', '.bmp', '.tif', '.tiff', '.webp'};
            [~, files] = app.listImages(folder, exts);
            results = struct('file', {}, 'ok', {}, 'elapsed_ms', {}, 'output', {});
            for k = 1:numel(files)
                [~, name] = fileparts(files{k});
                outDir = fullfile(outRoot, [name '_depth']);
                try
                    info = app.runOnFile(files{k}, outDir);
                    results(k).file = files{k};
                    results(k).ok = info.ok_count;
                    results(k).elapsed_ms = info.elapsed_ms;
                    results(k).output = outDir;
                catch ME
                    results(k).file = files{k};
                    results(k).ok = 0;
                    results(k).elapsed_ms = NaN;
                    results(k).output = ME.message;
                end
                app.StatusLabel.Text = sprintf('批量：%d/%d，当前 %s', ...
                    k, numel(files), name);
                drawnow limitrate;
            end
            ok = sum([results.ok] > 0);
            app.StatusLabel.Text = sprintf( ...
                '批量完成：%d/%d 成功\n输出：%s', ok, numel(files), outRoot);
        end

        % 右键菜单：导出当前会话为 JSON（不依赖第三方库）。
        function exportReport(app)
            [file, path] = uiputfile({'*.json', '会话报告 (*.json)'}, ...
                '导出会话报告', 'depth_session.json');
            if isequal(file, 0)
                return
            end
            out = fullfile(path, file);
            app.saveSessionReport(out);
        end

        % 将会话状态写成 JSON：输入、深度结果、置信度、ROI/剖面/测距和标定。
        function saveSessionReport(app, filename)
            %SAVESESSIONREPORT Write a portable JSON summary of this session.
            S = struct();
            S.tool = 'DepthApp';
            S.version = '1.1';
            S.created = char(datetime('now', 'TimeZone', 'local', ...
                'Format', 'yyyy-MM-dd''T''HH:mm:ss'));
            S.input_path = app.InputPath;
            S.output_dir = app.OutputDir;
            S.depth_png = app.DepthPath;
            S.vis_png = app.VisPath;
            S.input_warning = app.InputWarning;
            if ~isempty(app.DepthQuality)
                S.quality = app.DepthQuality;
            end
            if ~isempty(app.LastInfo)
                S.inference = struct( ...
                    'ok_count', app.LastInfo.ok_count, ...
                    'total', app.LastInfo.total, ...
                    'elapsed_ms', app.LastInfo.elapsed_ms);
            end
            S.calibration_m_per_unit = app.MetersPerUnit;
            S.roi = app.LastRoi;
            S.profile = app.LastProfile;
            S.measure = app.LastMeasure;
            S.view = app.ViewDropDown.Value;
            txt = jsonencode(S);
            fid = fopen(filename, 'wt', 'n', 'UTF-8');
            if fid < 0
                error('DepthApp:ReportWrite', '无法写入：%s', filename);
            end
            cleanup = onCleanup(@() fclose(fid));
            fwrite(fid, txt, 'char');
            app.StatusLabel.Text = ['会话报告已导出：' filename];
        end

        % 递归列图片；批量入口和报告共用。
        function [n, files] = listImages(~, folder, exts)
            d = dir(folder);
            files = {};
            for k = 1:numel(d)
                if d(k).isdir || strcmp(d(k).name, '.') || strcmp(d(k).name, '..')
                    continue
                end
                [~, ~, ext] = fileparts(d(k).name);
                if any(strcmpi(ext, exts))
                    files{end + 1} = fullfile(folder, d(k).name); %#ok<AGROW>
                end
            end
            n = numel(files);
        end

        % 数据游标回调：把游标位置交给 handle3DPick，并返回游标提示文本。
        function txt = pick3DCallback(app, event)
            pos = event.Position;
            if numel(pos) < 3
                txt = '';
                return
            end
            app.handle3DPick(pos);
            if ~isempty(app.LastPick3D)
                txt = sprintf('P%d (%.0f, %.0f, %.3f)', ...
                    size(app.Pick3DPoints, 1), ...
                    pos(1), pos(2), pos(3) / app.ZScale);
            else
                txt = sprintf('P1 (%.0f, %.0f, %.3f)', ...
                    pos(1), pos(2), pos(3) / app.ZScale);
            end
        end

        % 3D 拾取状态机：把显示 z 除以 ZScale，按针孔模型计算相对 3D 距离。
        function handle3DPick(app, pos)
            if numel(pos) < 3 || isempty(app.DepthMatrix)
                return
            end
            x = pos(1);
            y = pos(2);
            z = pos(3) / app.ZScale;   % undo the display exaggeration
            [h, w] = size(app.DepthMatrix);
            f = max(h, w);
            p = [(x - (w + 1) / 2) * z / f, ...
                 -(y - (h + 1) / 2) * z / f, z];
            if app.MetersPerUnit > 0
                p = p * app.MetersPerUnit;
            end

            if isempty(app.Pick3DPoints) || size(app.Pick3DPoints, 1) >= 2
                app.Pick3DPoints = [x y z];
                app.LastPick3D = [];
                app.clearPick3DGraphics();
                hold(app.DepthAxes, 'on');
                app.Pick3DLine = plot3(app.DepthAxes, x, y, pos(3), ...
                    'ro', 'MarkerFaceColor', 'r', 'MarkerSize', 8);
                hold(app.DepthAxes, 'off');
                app.StatusLabel.Text = sprintf( ...
                    '3D 点1：像素 (%.0f, %.0f)，相对深度 %.3f\n请再点第二个点', ...
                    x, y, z);
            else
                app.Pick3DPoints(2, :) = [x y z];
                x1 = app.Pick3DPoints(1, 1);
                y1 = app.Pick3DPoints(1, 2);
                z1 = app.Pick3DPoints(1, 3);
                p1 = [(x1 - (w + 1) / 2) * z1 / f, ...
                      -(y1 - (h + 1) / 2) * z1 / f, z1];
                if app.MetersPerUnit > 0
                    p1 = p1 * app.MetersPerUnit;
                end
                dist3 = norm(p1 - p);
                if app.MetersPerUnit > 0
                    metric = sprintf('%.4f m', dist3);
                else
                    metric = sprintf('%.4f（相对单位）', dist3);
                end
                hold(app.DepthAxes, 'on');
                app.Pick3DLine(end + 1) = plot3(app.DepthAxes, x, y, pos(3), ...
                    'ro', 'MarkerFaceColor', 'r', 'MarkerSize', 8);
                app.disableHit(app.Pick3DLine(end));
                app.Pick3DLine(end + 1) = plot3(app.DepthAxes, ...
                    [app.Pick3DPoints(1, 1) x], ...
                    [app.Pick3DPoints(1, 2) y], ...
                    [app.Pick3DPoints(1, 3) * app.ZScale pos(3)], ...
                    'r-', 'LineWidth', 1.5);
                app.disableHit(app.Pick3DLine(end));
                app.Pick3DText = text(app.DepthAxes, ...
                    (app.Pick3DPoints(1, 1) + x) / 2, ...
                    (app.Pick3DPoints(1, 2) + y) / 2, ...
                    (app.Pick3DPoints(1, 3) + z) * app.ZScale / 2, ...
                    sprintf('3D 距离\n%s', metric), ...
                    'Color', 'w', 'BackgroundColor', 'k', 'FontSize', 9);
                app.disableHit(app.Pick3DText);
                hold(app.DepthAxes, 'off');
                app.LastPick3D = struct('p1', app.Pick3DPoints(1, :), ...
                    'p2', [x y z], 'dist3D', dist3);
                app.StatusLabel.Text = sprintf( ...
                    '3D 拾取：P1 深度 %.3f，P2 深度 %.3f\n三维距离 %s', ...
                    app.Pick3DPoints(1, 3), z, metric);
            end
        end

        % 测量套件对话框：选择测距/角度/面积/平面模式。
        function MeasureKitButtonPushed(app, ~)
            if isempty(app.DepthMatrix)
                uialert(app.UIFigure, '请先完成一次深度推理。', '提示');
                return
            end

            dlg = uifigure('Name', '测量套件', ...
                'Position', [480 400 360 280]);
            g = uigridlayout(dlg, [5 1]);
            g.RowHeight = {40, 40, 40, 40, 40};
            g.Padding = [12 12 12 12];
            g.RowSpacing = 8;

            names = {'两点测距', '三点角度', '多边形面积', '三点平面'};
            modes = {'measure', 'angle', 'area', 'plane'};
            for k = 1:4
                b = uibutton(g, 'Text', names{k});
                b.Layout.Row = k;
                b.ButtonPushedFcn = ...
                    @(~, ~) chooseMode(modes{k});
            end
            b = uibutton(g, 'Text', '取消');
            b.Layout.Row = 5;
            b.ButtonPushedFcn = @(~, ~) delete(dlg);

            % 关闭测量套件窗口，并把主界面切到指定测量模式。
            function chooseMode(mode)
                app.setInteractionMode(mode);
                delete(dlg);
            end
        end

        % 统一的模式切换：切回 2D、清空旧标注并写出操作提示。
        function setInteractionMode(app, mode)
            if isempty(app.DepthMatrix)
                return
            end
            app.switchTo2D();
            app.InteractionMode = mode;
            app.clearMeasurement();
            app.clearRoi();
            app.clearProfile();
            app.clearPick3D();
            app.clearAngle();
            app.clearArea();
            app.clearPlane();

            switch mode
                case 'angle'
                    app.StatusLabel.Text = '三点角度：先点角的顶点，再点两条边上的点';
                case 'area'
                    app.StatusLabel.Text = '多边形面积：依次点击顶点，双击完成';
                case 'plane'
                    app.StatusLabel.Text = '三点平面：点击三个不共线的点';
                otherwise
                    app.InteractionMode = 'measure';
                    app.StatusLabel.Text = '两点测距：点击起点，再点终点';
            end
        end

        % 三点角度状态机：先选顶点，再选两条边上的点。
        function handleAngleClick(app, x, y)
            if isempty(app.AnglePoints) || size(app.AnglePoints, 1) >= 3
                app.clearAngle();
                app.AnglePoints = [x y];
                app.drawAnglePreview();
                app.StatusLabel.Text = '角度：已选顶点，请点第一条边上的点';
            elseif size(app.AnglePoints, 1) == 1
                app.AnglePoints(2, :) = [x y];
                app.drawAnglePreview();
                app.StatusLabel.Text = '角度：请点第二条边上的点';
            else
                app.AnglePoints(3, :) = [x y];
                app.drawAngle();
            end
        end

        % 角度选点过程中实时显示顶点和两条边。
        function drawAnglePreview(app)
            app.clearAngleGraphics();
            pts = app.AnglePoints;
            if isempty(pts)
                return
            end
            hold(app.DepthAxes, 'on');
            h = plot(app.DepthAxes, pts(:, 1), pts(:, 2), 'yo', ...
                'MarkerFaceColor', 'y', 'MarkerSize', 8);
            app.disableHit(h);
            app.AngleHandles(end + 1) = h;
            if size(pts, 1) >= 2
                h = plot(app.DepthAxes, pts(:, 1), pts(:, 2), 'y-', ...
                    'LineWidth', 1.2);
                app.disableHit(h);
                app.AngleHandles(end + 1) = h;
            end
            hold(app.DepthAxes, 'off');
        end

        % 计算三点夹角（度）并在顶点附近标注。
        function drawAngle(app)
            app.drawAnglePreview();
            pts = app.AnglePoints;
            v1 = pts(1, :) - pts(2, :);
            v2 = pts(3, :) - pts(2, :);
            denom = norm(v1) * norm(v2);
            if denom <= eps
                app.StatusLabel.Text = '角度：点重合，无法计算。';
                return
            end
            ang = acosd(max(-1, min(1, dot(v1, v2) / denom)));
            app.LastAngle = struct('points', pts, 'angle', ang);
            hold(app.DepthAxes, 'on');
            h = text(app.DepthAxes, pts(2, 1) + 8, pts(2, 2) + 8, ...
                sprintf('角度 %.2f°', ang), 'Color', 'w', ...
                'BackgroundColor', 'k', 'FontSize', 9);
            app.disableHit(h);
            app.AngleHandles(end + 1) = h;
            hold(app.DepthAxes, 'off');
            app.StatusLabel.Text = sprintf('三点角度：%.2f°（顶点 P2）', ang);
        end

        % 多边形面积：逐点追加顶点，双击或回车完成。
        function handleAreaClick(app, x, y)
            if isempty(app.AreaPoints) || ~isempty(app.LastArea)
                app.clearArea();
                app.AreaPoints = [x y];
            else
                app.AreaPoints(end + 1, :) = [x y];
            end
            app.drawAreaPreview();
            app.StatusLabel.Text = sprintf( ...
                '多边形面积：已选 %d 个顶点，双击完成', ...
                size(app.AreaPoints, 1));
        end

        % 多边形选点过程中实时显示当前轮廓。
        function drawAreaPreview(app)
            app.clearAreaGraphics();
            pts = app.AreaPoints;
            if isempty(pts)
                return
            end
            hold(app.DepthAxes, 'on');
            h = plot(app.DepthAxes, pts(:, 1), pts(:, 2), 'yo', ...
                'MarkerFaceColor', 'y', 'MarkerSize', 7);
            app.disableHit(h);
            app.AreaHandles(end + 1) = h;
            if size(pts, 1) >= 2
                h = plot(app.DepthAxes, pts(:, 1), pts(:, 2), 'y-', ...
                    'LineWidth', 1.2);
                app.disableHit(h);
                app.AreaHandles(end + 1) = h;
            end
            hold(app.DepthAxes, 'off');
        end

        % 闭合多边形，计算像素面积和 3D 相对面积；标定后换算成 m²。
        function finishArea(app)
            pts = app.AreaPoints;
            if size(pts, 1) >= 2 && isequal(pts(end, :), pts(end - 1, :))
                pts(end, :) = [];
            end
            if size(pts, 1) < 3
                app.StatusLabel.Text = '多边形面积：至少需要 3 个顶点。';
                return
            end
            app.AreaPoints = pts;
            aPx = polyarea(pts(:, 1), pts(:, 2));
            n = size(pts, 1);
            p = zeros(n, 3);
            for k = 1:n
                p(k, :) = app.point3D(pts(k, 1), pts(k, 2));
            end
            a3 = 0;
            for k = 2:n-1
                a3 = a3 + norm(cross(p(k, :) - p(1, :), ...
                    p(k + 1, :) - p(1, :))) / 2;
            end
            app.LastArea = struct('points', pts, 'areaPx', aPx, ...
                'area3D', a3, 'count', n);

            app.clearAreaGraphics();
            hold(app.DepthAxes, 'on');
            h = plot(app.DepthAxes, [pts(:, 1); pts(1, 1)], ...
                [pts(:, 2); pts(1, 2)], 'y-', 'LineWidth', 1.6);
            app.disableHit(h);
            app.AreaHandles(end + 1) = h;
            h = plot(app.DepthAxes, pts(:, 1), pts(:, 2), 'yo', ...
                'MarkerFaceColor', 'y', 'MarkerSize', 7);
            app.disableHit(h);
            app.AreaHandles(end + 1) = h;

            if app.MetersPerUnit > 0
                aM = a3 * app.MetersPerUnit ^ 2;
                txt = sprintf('面积\n%.1f px²\n%.4f m²', aPx, aM);
                msg = sprintf('多边形面积：%.1f px²，%.4f m²（%d 个顶点）', ...
                    aPx, aM, n);
            else
                txt = sprintf('面积\n%.1f px²\n%.4f rel', aPx, a3);
                msg = sprintf('多边形面积：%.1f px²，3D 相对面积 %.4f（%d 个顶点）', ...
                    aPx, a3, n);
            end
            h = text(app.DepthAxes, mean(pts(:, 1)), mean(pts(:, 2)), txt, ...
                'Color', 'w', 'BackgroundColor', 'k', 'FontSize', 9);
            app.disableHit(h);
            app.AreaHandles(end + 1) = h;
            hold(app.DepthAxes, 'off');
            app.StatusLabel.Text = msg;
        end

        % 三点平面状态机：收集三个不共线的点。
        function handlePlaneClick(app, x, y)
            if isempty(app.PlanePoints) || size(app.PlanePoints, 1) >= 3
                app.clearPlane();
                app.PlanePoints = [x y];
                app.drawPlanePreview();
                app.StatusLabel.Text = '三点平面：已选第 1 个点';
            elseif size(app.PlanePoints, 1) == 1
                app.PlanePoints(2, :) = [x y];
                app.drawPlanePreview();
                app.StatusLabel.Text = '三点平面：请点第 3 个点';
            else
                app.PlanePoints(3, :) = [x y];
                app.drawPlane();
            end
        end

        % 平面选点过程中显示已选点和临时平面。
        function drawPlanePreview(app)
            app.clearPlaneGraphics();
            pts = app.PlanePoints;
            if isempty(pts)
                return
            end
            hold(app.DepthAxes, 'on');
            h = plot(app.DepthAxes, pts(:, 1), pts(:, 2), 'yo', ...
                'MarkerFaceColor', 'y', 'MarkerSize', 8);
            app.disableHit(h);
            app.PlaneHandles(end + 1) = h;
            if size(pts, 1) >= 2
                h = plot(app.DepthAxes, pts(:, 1), pts(:, 2), 'y-', ...
                    'LineWidth', 1.2);
                app.disableHit(h);
                app.PlaneHandles(end + 1) = h;
            end
            hold(app.DepthAxes, 'off');
        end

        % 由三点 3D 坐标计算法向量，画半透明平面并标注法向量。
        function drawPlane(app)
            app.drawPlanePreview();
            pts = app.PlanePoints;
            p = zeros(3, 3);
            for k = 1:3
                p(k, :) = app.point3D(pts(k, 1), pts(k, 2));
            end
            nrm = cross(p(2, :) - p(1, :), p(3, :) - p(1, :));
            nrm = nrm / max(norm(nrm), eps);
            app.LastPlane = struct('points', pts, 'normal', nrm, ...
                'unit', 'relative');
            hold(app.DepthAxes, 'on');
            h = patch(app.DepthAxes, pts(:, 1), pts(:, 2), [1 1 0], ...
                'FaceAlpha', 0.15, 'EdgeColor', 'y', 'LineWidth', 1.4);
            app.disableHit(h);
            app.PlaneHandles(end + 1) = h;
            h = text(app.DepthAxes, mean(pts(:, 1)), mean(pts(:, 2)), ...
                sprintf('法向量\n(%.3f, %.3f, %.3f)', nrm), ...
                'Color', 'w', 'BackgroundColor', 'k', 'FontSize', 9);
            app.disableHit(h);
            app.PlaneHandles(end + 1) = h;
            hold(app.DepthAxes, 'off');
            app.StatusLabel.Text = sprintf( ...
                '三点平面法向量：(%0.3f, %0.3f, %0.3f)，相对单位', nrm);
        end

        % 关闭句柄命中测试，避免覆盖层拦截鼠标点击。
        function disableHit(~, h)
            try
                h.HitTest = 'off';
                h.PickableParts = 'none';
            catch
            end
        end

        % 删除角度标注图形。
        function clearAngleGraphics(app)
            app.deleteGraphics(app.AngleHandles);
            app.AngleHandles = gobjects(1, 0);
        end

        % 清空角度状态并删除图形。
        function clearAngle(app)
            app.clearAngleGraphics();
            app.AnglePoints = [];
            app.LastAngle = [];
        end

        % 删除面积标注图形。
        function clearAreaGraphics(app)
            app.deleteGraphics(app.AreaHandles);
            app.AreaHandles = gobjects(1, 0);
        end

        % 清空面积状态并删除图形。
        function clearArea(app)
            app.clearAreaGraphics();
            app.AreaPoints = [];
            app.LastArea = [];
        end

        % 删除平面标注图形。
        function clearPlaneGraphics(app)
            app.deleteGraphics(app.PlaneHandles);
            app.PlaneHandles = gobjects(1, 0);
        end

        % 清空平面状态并删除图形。
        function clearPlane(app)
            app.clearPlaneGraphics();
            app.PlanePoints = [];
            app.LastPlane = [];
        end

        % 安全删除 gobjects 数组中仍有效的对象。
        function deleteGraphics(~, handles)
            for k = 1:numel(handles)
                if ~isempty(handles(k)) && isvalid(handles(k))
                    delete(handles(k));
                end
            end
        end

        % 3D 控制对话框：Z 夸张、点大小、点云着色和视角预设。
        function View3DButtonPushed(app, ~)
            if isempty(app.DepthMatrix)
                uialert(app.UIFigure, '请先完成一次深度推理。', '提示');
                return
            end

            dlg = uifigure('Name', '3D 视图控制', ...
                'Position', [470 300 380 330]);
            g = uigridlayout(dlg, [7 2]);
            g.RowHeight = {30, 30, 30, 30, 30, 30, 30};
            g.ColumnWidth = {80, '1x'};
            g.Padding = [12 12 12 12];
            g.RowSpacing = 6;

            lz = uilabel(g, 'Text', 'Z 夸张');
            lz.Layout.Row = 1;
            lz.Layout.Column = 1;
            zs = uislider(g, 'Limits', [20 300], ...
                'Value', app.ZScale, 'MajorTicks', [20 120 200 300]);
            zs.Layout.Row = 1;
            zs.Layout.Column = 2;

            lp = uilabel(g, 'Text', '点大小');
            lp.Layout.Row = 2;
            lp.Layout.Column = 1;
            ps = uislider(g, 'Limits', [1 10], ...
                'Value', app.CloudPointSize, ...
                'MajorTicks', [1 3 6 10]);
            ps.Layout.Row = 2;
            ps.Layout.Column = 2;

            lc = uilabel(g, 'Text', '点云着色');
            lc.Layout.Row = 3;
            lc.Layout.Column = 1;
            cd = uidropdown(g, 'Items', {'按深度', '按原图'}, ...
                'Value', app.ternary(app.CloudColorOriginal, '按原图', '按深度'));
            cd.Layout.Row = 3;
            cd.Layout.Column = 2;

            iso = uibutton(g, 'Text', '等轴');
            iso.Layout.Row = 4;
            iso.Layout.Column = 1;
            iso.ButtonPushedFcn = @(~, ~) app.apply3DPreset('iso');

            front = uibutton(g, 'Text', '前视');
            front.Layout.Row = 4;
            front.Layout.Column = 2;
            front.ButtonPushedFcn = @(~, ~) app.apply3DPreset('front');

            top = uibutton(g, 'Text', '顶视');
            top.Layout.Row = 5;
            top.Layout.Column = 1;
            top.ButtonPushedFcn = @(~, ~) app.apply3DPreset('top');

            side = uibutton(g, 'Text', '侧视');
            side.Layout.Row = 5;
            side.Layout.Column = 2;
            side.ButtonPushedFcn = @(~, ~) app.apply3DPreset('side');

            apply = uibutton(g, 'Text', '应用');
            apply.Layout.Row = 6;
            apply.Layout.Column = 1;
            apply.ButtonPushedFcn = @(~, ~) doApply();

            closeBtn = uibutton(g, 'Text', '关闭');
            closeBtn.Layout.Row = 6;
            closeBtn.Layout.Column = 2;
            closeBtn.ButtonPushedFcn = @(~, ~) delete(dlg);

            % 读取当前对话框控件并应用设置。
            function doApply()
                app.apply3DSettings(zs.Value, ps.Value, ...
                    strcmp(cd.Value, '按原图'));
            end
        end

        % 应用 3D 设置，并在当前为 3D/点云视图时立即重绘。
        function apply3DSettings(app, zScale, pointSize, useOriginal)
            app.ZScale = max(20, min(300, round(zScale)));
            app.CloudPointSize = max(1, min(10, pointSize));
            app.CloudColorOriginal = logical(useOriginal);
            if any(strcmp(app.ViewDropDown.Value, {'3D 点阵', '点云图'}))
                app.showDepth();
            end
            app.StatusLabel.Text = sprintf( ...
                '3D 设置：Z 夸张 %d，点大小 %.1f，%s', ...
                app.ZScale, app.CloudPointSize, ...
                app.ternary(app.CloudColorOriginal, '原图着色', '深度着色'));
        end

        % 应用等轴/前/顶/侧视角预设。
        function apply3DPreset(app, preset)
            if ~any(strcmp(app.ViewDropDown.Value, {'3D 点阵', '点云图'}))
                app.ViewDropDown.Value = '3D 点阵';
                app.showDepth();
            end
            switch preset
                case 'front'
                    view(app.DepthAxes, 0, 0);
                case 'top'
                    view(app.DepthAxes, 0, 90);
                case 'side'
                    view(app.DepthAxes, 90, 0);
                otherwise
                    view(app.DepthAxes, -37.5, 55);
            end
            grid(app.DepthAxes, 'on');
        end

        % 物体 3D 入口：多选 2–8 张转台照片，调用 reconstructObject。
        function Object3DButtonPushed(app, ~)
            %OBJECT3DBUTTONPUSHED Multi-view object reconstruction entry.
            [names, path] = uigetfile( ...
                {'*.jpg;*.jpeg;*.png;*.bmp;*.tif;*.tiff', '图像文件'}, ...
                '按旋转顺序选择 2–8 张物体照片', 'MultiSelect', 'on');
            if isequal(names, 0)
                return
            end
            if ischar(names)
                names = {names};
            end
            n = numel(names);
            if n < 2 || n > 8
                uialert(app.UIFigure, '请选择 2–8 张照片。', '物体 3D');
                return
            end
            files = cell(1, n);
            for k = 1:n
                files{k} = fullfile(path, names{k});
            end

            [outName, outPath] = uiputfile( ...
                {'*.ply', 'PLY 点云'}, '保存物体点云（可取消）');
            outputBase = '';
            if ~isequal(outName, 0)
                outputBase = fullfile(outPath, outName);
            end

            try
                info = app.reconstructObject(files, 0, 0.85, 0.25, outputBase);
                app.StatusLabel.Text = sprintf( ...
                    '物体 3D 完成：%d 张，%d 个点\n%s', ...
                    n, info.point_count, info.ply);
            catch ME
                uialert(app.UIFigure, ME.message, '物体 3D 失败');
                app.StatusLabel.Text = ['物体 3D 失败：' ME.message];
            end
        end

        % 单视角物体点提取：推理、中心裁剪、深度阈值、反投影，再按给定角度旋转。
        function [pts, rgb] = objectViewPoints(app, file, outDir, ...
                cropFraction, threshold, angleDeg)
            %OBJECTVIEWPOINTS Infer one view and return object points/colors.
            info = app.DepthModel.predictFolder(file, outDir, ...
                'MaxOutput', 768, 'Recursive', false, ...
                'Overwrite', true, 'SaveVis', false, 'Quiet', true);
            if isempty(info.files)
                error('DepthApp:ObjectNoDepth', '未生成深度图：%s', file);
            end
            d = imread(info.files(1).depth_png);
            try
                img = imread(file, 'AutoOrient', true);
            catch
                img = imread(file);
            end
            if size(img, 3) == 1
                img = repmat(img, 1, 1, 3);
            end
            if isa(img, 'uint16')
                img = uint8(double(img) / 257);
            end
            img = imresize(img, [size(d, 1), size(d, 2)]);
            z = double(d) / 65535;
            [h, w] = size(z);

            % 先裁中心区域，再用深度阈值去掉背景。
            x0 = max(1, round((1 - cropFraction) * w / 2) + 1);
            x1 = min(w, round((1 + cropFraction) * w / 2));
            y0 = max(1, round((1 - cropFraction) * h / 2) + 1);
            y1 = min(h, round((1 + cropFraction) * h / 2));
            mask = false(h, w);
            mask(y0:y1, x0:x1) = true;
            mask = mask & z >= threshold;
            if nnz(mask) < 30
                error('DepthApp:ObjectEmpty', ...
                    '前景点太少，请降低阈值或增大裁剪范围：%s', file);
            end

            [Y, X] = meshgrid(1:h, 1:w);
            f = max(h, w);
            cx = (w + 1) / 2;
            cy = (h + 1) / 2;
            zs = z(mask);
            pts = [(X(mask) - cx) .* zs / f, ...
                   -(Y(mask) - cy) .* zs / f, zs];
            rgb = reshape(img, [], 3);
            rgb = double(rgb(mask, :));

            c = median(pts, 1);
            q = pts - c;
            th = deg2rad(angleDeg);
            xr = q(:, 1) * cos(th) + q(:, 3) * sin(th);
            zr = -q(:, 1) * sin(th) + q(:, 3) * cos(th);
            pts = [xr + c(1), q(:, 2) + c(2), zr + c(3)];

            if size(pts, 1) > 25000
                idx = round(linspace(1, size(pts, 1), 25000));
                pts = pts(idx, :);
                rgb = rgb(idx, :);
            end
        end

        % 把物体点云写成带顶点颜色的 ASCII PLY。
        function writeObjectPly(~, P, filename)
            %WRITEOBJECTPLY ASCII PLY with vertex colors.
            fid = fopen(filename, 'w');
            if fid < 0
                error('DepthApp:PlyWrite', '无法写入：%s', filename);
            end
            cleanup = onCleanup(@() fclose(fid));
            c = max(0, min(255, round(P(:, 4:6))));
            fprintf(fid, ['ply\nformat ascii 1.0\n' ...
                'comment DepthApp object reconstruction\n' ...
                'element vertex %d\n' ...
                'property float x\nproperty float y\nproperty float z\n' ...
                'property uchar red\nproperty uchar green\n' ...
                'property uchar blue\nend_header\n'], size(P, 1));
            fprintf(fid, '%.6f %.6f %.6f %d %d %d\n', ...
                [P(:, 1:3), c]');
        end

        % 用 alphaShape/凸包从物体点云生成粗网格 OBJ。
        function writeObjectObj(~, P, filename)
            %WRITEOBJECTOBJ Rough closed mesh from the object point cloud.
            % 先限制网格顶点数，再用 alphaShape/凸包生成三角面。
            V = P(:, 1:3);
            if size(V, 1) > 6000
                idx = round(linspace(1, size(V, 1), 6000));
                V = V(idx, :);
            end
            X = V;
            try
                span = max(V, [], 1) - min(V, [], 1);
                alpha = 0.15 * norm(span);
                shp = alphaShape(V, alpha);
                [T, X] = alphaTriangulation(shp);
                F = freeBoundary(triangulation(T, X));
            catch
                try
                    F = convhull(V(:, 1), V(:, 2), V(:, 3));
                    X = V;
                catch
                    F = zeros(0, 3);
                end
            end

            fid = fopen(filename, 'w');
            if fid < 0
                error('DepthApp:ObjWrite', '无法写入：%s', filename);
            end
            cleanup = onCleanup(@() fclose(fid));
            fprintf(fid, '# DepthApp object mesh (relative units)\n');
            fprintf(fid, 'v %.6f %.6f %.6f\n', X');
            if ~isempty(F)
                fprintf(fid, 'f %d %d %d\n', F');
            end
        end

        % 删除物体重建使用的临时目录树。
        function cleanupObjectTemp(~, folder)
            if isfolder(folder)
                try
                    rmdir(folder, 's');
                catch
                end
            end
        end

        % 三元选择辅助函数。
        function out = ternary(~, cond, a, b)
            if cond
                out = a;
            else
                out = b;
            end
        end

        % 清理类方法：删除对应图形句柄并重置状态，供切换模式/关闭时复用。
        function clearRoiGraphics(app)
            if ~isempty(app.RoiRect) && isvalid(app.RoiRect)
                delete(app.RoiRect);
            end
            app.RoiRect = [];
        end

        % 清空 ROI 状态和矩形图形。
        function clearRoi(app)
            app.clearRoiGraphics();
            app.RoiPoints = [];
            app.LastRoi = [];
        end

        % 删除剖面线图形。
        function clearProfileGraphics(app)
            if ~isempty(app.ProfileLine) && isvalid(app.ProfileLine)
                delete(app.ProfileLine);
            end
            app.ProfileLine = [];
        end

        % 清空剖面数据并删除图形。
        function clearProfile(app)
            app.clearProfileGraphics();
            app.ProfilePoints = [];
            app.LastProfile = [];
        end

        % 删除 3D 拾取的标记、连线和文本。
        function clearPick3DGraphics(app)
            handles = [app.Pick3DLine, app.Pick3DText];
            for k = 1:numel(handles)
                if ~isempty(handles(k)) && isvalid(handles(k))
                    delete(handles(k));
                end
            end
            app.Pick3DLine = gobjects(1, 0);
            app.Pick3DText = gobjects(1, 0);
        end

        % 关闭数据游标并恢复旋转交互。
        function disableDataCursor(app)
            if ~isempty(app.DataCursor) && isvalid(app.DataCursor)
                try
                    set(app.DataCursor, 'Enable', 'off');
                catch
                end
            end
            app.DataCursor = [];
        end

        % 清空 3D 拾取状态和图形。
        function clearPick3D(app)
            app.clearPick3DGraphics();
            app.Pick3DPoints = [];
            app.LastPick3D = [];
            app.disableDataCursor();
        end

        % 窗口关闭回调：交给 delete 统一释放模型和 UI。
        function closeApp(app, ~)
            % CloseRequestFcn entry point.  delete(app) runs the public
            % cleanup method, which also releases the Python estimator.
            delete(app);
        end

        % 景深模拟对话框：对焦/强度滑杆实时预览，应用后切到景深视图。
        function DofButtonPushed(app, ~)
            if isempty(app.DepthMatrix) || isempty(app.InputImage)
                uialert(app.UIFigure, '请先完成一次深度推理。', '提示');
                return
            end

            dlg = uifigure('Name', '景深模拟', ...
                'Position', [320 240 640 480], ...
                'WindowStyle', 'modal');
            g = uigridlayout(dlg, [4 2]);
            g.RowHeight = {26, 26, '1x', 32};
            g.ColumnWidth = {140, '1x'};
            g.Padding = [10 10 10 10];
            g.RowSpacing = 8;

            uilabel(g, 'Text', '对焦位置（0=远，1=近）');
            focus = uislider(g, 'Limits', [0 1], ...
                'Value', app.DofParams(1), ...
                'MajorTicks', [0 0.5 1], 'MinorTicks', []);
            focus.Layout.Row = 1;
            focus.Layout.Column = 2;

            uilabel(g, 'Text', '虚化强度');
            aperture = uislider(g, 'Limits', [0 1], ...
                'Value', app.DofParams(2), ...
                'MajorTicks', [0 0.5 1], 'MinorTicks', []);
            aperture.Layout.Row = 2;
            aperture.Layout.Column = 2;

            ax = uiaxes(g);
            ax.Layout.Row = 3;
            ax.Layout.Column = [1 2];
            ax.XTick = [];
            ax.YTick = [];

            buttons = uigridlayout(g, [1 2]);
            buttons.Layout.Row = 4;
            buttons.Layout.Column = [1 2];
            buttons.ColumnWidth = {'1x', '1x'};
            buttons.Padding = [0 0 0 0];
            applyButton = uibutton(buttons, 'Text', '应用');
            cancelButton = uibutton(buttons, 'Text', '取消');

            % 按当前对焦/强度参数刷新景深预览。
            function updatePreview()
                out = app.makeDof(focus.Value, aperture.Value);
                if isempty(out)
                    return
                end
                image(ax, out);
                axis(ax, 'image');
                axis(ax, 'off');
                title(ax, sprintf('对焦 %.2f / 强度 %.2f', ...
                    focus.Value, aperture.Value));
            end

            % 应用当前景深参数并关闭对话框。
            function applyDof()
                out = app.makeDof(focus.Value, aperture.Value);
                if isempty(out)
                    return
                end
                app.DofImage = out;
                app.DofParams = [focus.Value aperture.Value];
                app.ViewDropDown.Value = '景深模拟';
                app.showDepth();
                app.StatusLabel.Text = sprintf( ...
                    '景深模拟：对焦 %.2f，强度 %.2f', ...
                    focus.Value, aperture.Value);
                delete(dlg);
            end
            focus.ValueChangedFcn = @(~, ~) updatePreview();
            aperture.ValueChangedFcn = @(~, ~) updatePreview();
            applyButton.ButtonPushedFcn = @(~, ~) applyDof();
            cancelButton.ButtonPushedFcn = @(~, ~) delete(dlg);
            updatePreview();
        end

        % 用多级降采样模糊按 CoC 混合生成景深图；不重新调用 Python。
        function out = makeDof(app, focus, aperture)
            out = [];
            if isempty(app.InputImage) || isempty(app.DepthMatrix)
                return
            end

            img = app.InputImage;
            d = app.DepthMatrix;
            if size(img, 1) ~= size(d, 1) || size(img, 2) ~= size(d, 2)
                img = imresize(img, [size(d, 1), size(d, 2)]);
            end

            z = double(d) / 65535;
            coc = abs(z - focus);
            maxCoc = max(coc(:));
            if maxCoc < 1e-9
                maxCoc = 1;
            end
            coc = coc / maxCoc;

            % 4 级模糊栈：0=原图，1/2/4/8 倍降采样再放大。
            levels = 4;
            blurred = cell(1, levels);
            blurred{1} = img;
            for k = 2:levels
                factor = 2 ^ (k - 1);
                small = imresize(img, 1 / factor, 'bicubic');
                blurred{k} = imresize(small, [size(img, 1), size(img, 2)], ...
                    'bicubic');
            end

            q = 1 + min(levels - 1, floor(aperture * coc * (levels - 1) + 0.5));
            out = zeros(size(img), 'like', img);
            for k = 1:levels
                mask = repmat(q == k, [1 1 3]);
                out = out + blurred{k} .* mask;
            end
            out = min(max(out, 0), 1);
        end

        % 3D 导出入口：按扩展名导出 PLY/OBJ/PNG。
        function Export3DButtonPushed(app, ~)
            if isempty(app.DepthMatrix)
                uialert(app.UIFigure, '请先完成一次深度推理。', '提示');
                return
            end

            [file, path] = uiputfile( ...
                {'*.ply', 'PLY 彩色点云 (*.ply)'; ...
                 '*.obj', 'OBJ 网格 (*.obj)'; ...
                 '*.stl', 'STL 三角网格 (*.stl)'; ...
                 '*.png', '3D 视图截图 (*.png)'}, ...
                '导出 3D 模型', 'depth_model.ply');
            if isequal(file, 0)
                return
            end

            out = fullfile(path, file);
            try
                app.export3DToFile(out);
                app.StatusLabel.Text = ['已导出：' out];
            catch ME
                uialert(app.UIFigure, ME.message, '3D 导出失败');
            end
        end

        % 把深度矩阵降采样并反投影成彩色点云；标定后乘米制比例。
        function [X, Y, Z, rgb, h, w] = get3DCloud(app)
            d = app.getDepthMatrix();
            step = max(1, ceil(max(size(d)) / 256));
            d = d(1:step:end, 1:step:end);
            [h, w] = size(d);
            z = double(d) / 65535;
            % 归一化针孔反投影：f=max(h,w)，主点在图像中心。
            [u, v] = meshgrid(1:w, 1:h);
            f = max(h, w);
            cx = (w + 1) / 2;
            cy = (h + 1) / 2;

            X = (u - cx) .* z / f;
            Y = -(v - cy) .* z / f;
            Z = z;

            if app.MetersPerUnit > 0
                X = X * app.MetersPerUnit;
                Y = Y * app.MetersPerUnit;
                Z = Z * app.MetersPerUnit;
            end

            if ~isempty(app.InputImage)
                rgb = imresize(app.InputImage, [h, w]);
                rgb = uint8(255 * min(max(rgb, 0), 1));
            else
                cmap = app.getDisplayColormap();
                rgb = uint8(255 * ind2rgb(uint8(round(z * 255)), cmap));
            end
            rgb = reshape(rgb, [], 3);
            X = X(:);
            Y = Y(:);
            Z = Z(:);
        end

        % 把场景点云写成带 RGB 的 ASCII PLY。
        function writePly(app, filename)
            [X, Y, Z, rgb] = app.get3DCloud();
            fid = fopen(filename, 'w', 'n', 'UTF-8');
            if fid < 0
                error('无法写入文件：%s', filename);
            end
            cleanup = onCleanup(@() fclose(fid));

            fprintf(fid, 'ply\n');
            fprintf(fid, 'format ascii 1.0\n');
            fprintf(fid, 'comment DepthApp point cloud (relative unless calibrated)\n');
            fprintf(fid, 'element vertex %d\n', numel(X));
            fprintf(fid, 'property float x\n');
            fprintf(fid, 'property float y\n');
            fprintf(fid, 'property float z\n');
            fprintf(fid, 'property uchar red\n');
            fprintf(fid, 'property uchar green\n');
            fprintf(fid, 'property uchar blue\n');
            fprintf(fid, 'end_header\n');
            for k = 1:numel(X)
                fprintf(fid, '%.6f %.6f %.6f %d %d %d\n', ...
                    X(k), Y(k), Z(k), rgb(k, 1), rgb(k, 2), rgb(k, 3));
            end
        end

        % 把场景深度写成规则四边形网格 OBJ。
        function writeObj(app, filename)
            [X, Y, Z, ~, h, w] = app.get3DCloud();
            fid = fopen(filename, 'w', 'n', 'UTF-8');
            if fid < 0
                error('无法写入文件：%s', filename);
            end
            cleanup = onCleanup(@() fclose(fid));

            fprintf(fid, '# DepthApp mesh (relative unless calibrated)\n');
            for k = 1:numel(X)
                fprintf(fid, 'v %.6f %.6f %.6f\n', X(k), Y(k), Z(k));
            end
            for i = 1:h - 1
                for j = 1:w - 1
                    i1 = (i - 1) * w + j;
                    i2 = i1 + 1;
                    i3 = i1 + w + 1;
                    i4 = i1 + w;
                    fprintf(fid, 'f %d %d %d %d\n', i1, i2, i3, i4);
                end
            end
        end

        % 把场景深度写成 ASCII STL 三角网格。
        % 2.5D 深度图本身没有背面/侧面信息，默认保持开放曲面；cap=true 时
        % 追加底板和四周边墙，但零深度/退化点仍可能导致少量非流形边。
        function writeStl(app, filename, cap)
            %WRITESTL Write the depth surface as an ASCII STL mesh.
            if nargin < 3
                cap = false;
            end
            [X, Y, Z, ~, h, w] = app.get3DCloud();
            X = reshape(X, h, w);
            Y = reshape(Y, h, w);
            Z = reshape(Z, h, w);
            fid = fopen(filename, 'w', 'n', 'UTF-8');
            if fid < 0
                error('无法写入文件：%s', filename);
            end
            cleanup = onCleanup(@() fclose(fid));

            fprintf(fid, 'solid DepthApp\n');
            for i = 1:h - 1
                for j = 1:w - 1
                    p1 = [X(i, j), Y(i, j), Z(i, j)];
                    p2 = [X(i, j + 1), Y(i, j + 1), Z(i, j + 1)];
                    p3 = [X(i + 1, j + 1), Y(i + 1, j + 1), Z(i + 1, j + 1)];
                    p4 = [X(i + 1, j), Y(i + 1, j), Z(i + 1, j)];
                    writeTriangle(fid, p1, p2, p3);
                    writeTriangle(fid, p1, p3, p4);
                end
            end

            if cap && h > 1 && w > 1
                spanZ = max(Z(:)) - min(Z(:));
                z0 = min(Z(:)) - max(1e-6, spanZ * 0.01);

                % 底板：与上表面同网格，法向朝下。
                for i = 1:h - 1
                    for j = 1:w - 1
                        q1 = [X(i, j), Y(i, j), z0];
                        q2 = [X(i, j + 1), Y(i, j + 1), z0];
                        q3 = [X(i + 1, j + 1), Y(i + 1, j + 1), z0];
                        q4 = [X(i + 1, j), Y(i + 1, j), z0];
                        writeTriangle(fid, q1, q4, q3);
                        writeTriangle(fid, q1, q3, q2);
                    end
                end

                % 四条边墙：把上表面边界和底板边界连接起来。
                for i = 1:h - 1
                    topA = [X(i, 1), Y(i, 1), Z(i, 1)];
                    topB = [X(i + 1, 1), Y(i + 1, 1), Z(i + 1, 1)];
                    botA = [X(i, 1), Y(i, 1), z0];
                    botB = [X(i + 1, 1), Y(i + 1, 1), z0];
                    writeTriangle(fid, topA, botA, botB);
                    writeTriangle(fid, topA, botB, topB);

                    topA = [X(i, w), Y(i, w), Z(i, w)];
                    topB = [X(i + 1, w), Y(i + 1, w), Z(i + 1, w)];
                    botA = [X(i, w), Y(i, w), z0];
                    botB = [X(i + 1, w), Y(i + 1, w), z0];
                    writeTriangle(fid, topA, topB, botB);
                    writeTriangle(fid, topA, botB, botA);
                end

                for j = 1:w - 1
                    topA = [X(1, j), Y(1, j), Z(1, j)];
                    topB = [X(1, j + 1), Y(1, j + 1), Z(1, j + 1)];
                    botA = [X(1, j), Y(1, j), z0];
                    botB = [X(1, j + 1), Y(1, j + 1), z0];
                    writeTriangle(fid, topA, topB, botB);
                    writeTriangle(fid, topA, botB, botA);

                    topA = [X(h, j), Y(h, j), Z(h, j)];
                    topB = [X(h, j + 1), Y(h, j + 1), Z(h, j + 1)];
                    botA = [X(h, j), Y(h, j), z0];
                    botB = [X(h, j + 1), Y(h, j + 1), z0];
                    writeTriangle(fid, topA, botA, botB);
                    writeTriangle(fid, topA, botB, topB);
                end
            end
            fprintf(fid, 'endsolid DepthApp\n');

            % 写入一个带法向量的 STL 三角面；退化面跳过。
            function writeTriangle(fid, a, b, c)
                n = cross(b - a, c - a);
                len = norm(n);
                if len <= eps
                    return
                end
                n = n / len;
                fprintf(fid, '  facet normal %.6e %.6e %.6e\n', n(1), n(2), n(3));
                fprintf(fid, '    outer loop\n');
                fprintf(fid, '      vertex %.6f %.6f %.6f\n', a(1), a(2), a(3));
                fprintf(fid, '      vertex %.6f %.6f %.6f\n', b(1), b(2), b(3));
                fprintf(fid, '      vertex %.6f %.6f %.6f\n', c(1), c(2), c(3));
                fprintf(fid, '    endloop\n');
                fprintf(fid, '  endfacet\n');
            end
        end

        % 测距标定对话框：输入已知米数，调用 applyCalibration。
        function CalibrateButtonPushed(app, ~)
            if isempty(app.LastMeasure) || app.LastMeasure.dist3D <= 0
                uialert(app.UIFigure, '请先用两个点完成一次测距。', '提示');
                return
            end

            dlg = uifigure('Name', '测距标定', 'Position', [420 360 380 170], ...
                'WindowStyle', 'modal');
            dlg.Resize = 'off';
            uilabel(dlg, 'Text', '输入这两点的真实距离（米）：', ...
                'Position', [20 115 340 22]);
            edit = uieditfield(dlg, 'numeric', ...
                'Position', [20 78 120 24], 'Value', 1.0, ...
                'Limits', [0.000001 1e9]);
            uilabel(dlg, 'Text', '米', 'Position', [150 80 40 22]);
            uibutton(dlg, 'Text', '取消', 'Position', [190 20 80 26], ...
                'ButtonPushedFcn', @(~, ~) delete(dlg));
            uibutton(dlg, 'Text', '确定', 'Position', [280 20 80 26], ...
                'ButtonPushedFcn', @(~, ~) doApply());

            % 读取当前对话框控件并应用设置。
            function doApply()
                known = edit.Value;
                delete(dlg);
                try
                    app.applyCalibration(known);
                catch ME
                    uialert(app.UIFigure, ME.message, '标定失败');
                end
            end
        end

        % 把像素 (x,y) 按归一化针孔模型反投影成相对 3D 点。
        function p = point3D(app, x, y)
            [h, w] = size(app.DepthMatrix);
            z = double(app.DepthMatrix(y, x)) / 65535;
            f = max(h, w);
            p = [(x - (w + 1) / 2) * z / f, ...
                 -(y - (h + 1) / 2) * z / f, ...
                 z];
        end

        % 绘制两点测距线/文本，计算像素距离和相对 3D 距离。
        function drawMeasurement(app)
            app.clearMeasurement();

            pts = app.MeasurePoints;
            if size(pts, 1) < 2
                return
            end

            x1 = pts(1, 1);
            y1 = pts(1, 2);
            x2 = pts(2, 1);
            y2 = pts(2, 2);
            d1 = double(app.DepthMatrix(y1, x1));
            d2 = double(app.DepthMatrix(y2, x2));
            p1 = app.point3D(x1, y1);
            p2 = app.point3D(x2, y2);
            dist3 = norm(p1 - p2);
            distPix = hypot(x2 - x1, y2 - y1);

            app.LastMeasure = struct( ...
                'p1', [x1 y1], 'p2', [x2 y2], ...
                'depth1', d1, 'depth2', d2, ...
                'dist3D', dist3, 'distPix', distPix);

            if app.MetersPerUnit > 0
                metric = sprintf('%.4f m', dist3 * app.MetersPerUnit);
            else
                metric = '未标定（相对单位）';
            end

            hold(app.DepthAxes, 'on');
            app.MeasureLine = plot(app.DepthAxes, ...
                [x1 x2], [y1 y2], 'r-o', ...
                'LineWidth', 1.5, 'MarkerFaceColor', 'r', 'MarkerSize', 7);
            app.disableHit(app.MeasureLine);
            info = sprintf('P1=%d\nP2=%d\nΔ16=%d\npx=%.1f\nDrel=%.4f', ...
                round(d1), round(d2), round(abs(d2 - d1)), ...
                distPix, dist3);
            if app.MetersPerUnit > 0
                info = sprintf('%s\nD=%.4f m', ...
                    info, dist3 * app.MetersPerUnit);
            end
            app.MeasureText = text(app.DepthAxes, ...
                (x1 + x2) / 2, (y1 + y2) / 2, info, ...
                'Color', 'w', 'BackgroundColor', 'k', ...
                'FontSize', 9, 'VerticalAlignment', 'bottom');
            app.disableHit(app.MeasureText);
            hold(app.DepthAxes, 'off');

            app.StatusLabel.Text = sprintf( ...
                '测量：P1(%d,%d)=%d，P2(%d,%d)=%d\n像素=%.1f px，3D=%.4f（%s）', ...
                x1, y1, round(d1), x2, y2, round(d2), ...
                distPix, dist3, metric);
        end

    end

    methods (Access = public)
        % 构造 App：创建组件、注册 App，并预加载模型。
        function app = DepthAppFinal
            createComponents(app)
            registerApp(app, app.UIFigure)

            app.startupFcn();

            if nargout == 0
                clear app
            end
        end

        % 公共 API：把最近一次深度剖面导出为 PNG。
        function exportProfilePng(app, filename)
            %EXPORTPROFILEPNG Save the last profile chart as a PNG.
            app.writeProfilePng(filename);
        end

        % 公共 API：切换到指定测量模式。
        function setMeasurementMode(app, mode)
            %SETMEASUREMENTMODE Public test/API entry for the measurement kit.
            app.setInteractionMode(mode);
        end

        % 公共 API：结束多边形面积测量。
        function finishAreaMeasurement(app)
            %FINISHAREAMEASUREMENT Complete the current polygon measurement.
            app.finishArea();
        end

        % 公共 API：应用 Z 夸张、点大小和着色设置。
        function apply3DView(app, zScale, pointSize, useOriginal)
            %APPLY3DVIEW Public test/API entry for the 3D control dialog.
            if nargin < 4
                useOriginal = app.CloudColorOriginal;
            end
            app.apply3DSettings(zScale, pointSize, useOriginal);
        end

        % 公共 API：应用 3D 视角预设。
        function apply3DViewPreset(app, preset)
            %APPLY3DVIEWPRESET Public test/API entry for the 3D presets.
            app.apply3DPreset(preset);
        end

        % 多视角物体重建：逐张推理、合并点云、体素降采样、显示并导出 PLY/OBJ。
        function info = reconstructObject(app, files, angleStep, ...
                cropFraction, threshold, outputBase)
            %RECONSTRUCTOBJECT Rough 2–8 view object reconstruction.
            %   info = app.reconstructObject(files, angleStep, cropFraction,
            %       threshold, outputBase)
            %   angleStep=0 means 360/numel(files).  The result is a relative
            %   (not metric) point cloud; calibration is applied if set.
            if nargin < 3 || isempty(angleStep)
                angleStep = 0;
            end
            if nargin < 4 || isempty(cropFraction)
                cropFraction = 0.85;
            end
            if nargin < 5 || isempty(threshold)
                threshold = 0.25;
            end
            if nargin < 6
                outputBase = '';
            end

            if isstring(files)
                files = cellstr(files);
            elseif ischar(files)
                files = {files};
            end
            n = numel(files);
            if n < 2 || n > 8
                error('DepthApp:ObjectCount', '物体重建需要 2–8 张照片。');
            end
            for k = 1:n
                if ~isfile(files{k})
                    error('DepthApp:ObjectFile', '找不到文件：%s', files{k});
                end
            end
            if angleStep <= 0
                angleStep = 360 / n;
            end
            cropFraction = max(0.3, min(0.99, cropFraction));
            threshold = max(0, min(1, threshold));

            if isempty(app.DepthModel)
                app.loadModel();
            end
            try
                first = imread(files{1}, 'AutoOrient', true);
                cla(app.InputAxes);
                image(app.InputAxes, first);
                axis(app.InputAxes, 'image');
                axis(app.InputAxes, 'off');
                title(app.InputAxes, '输入图像（第 1 张）');
            catch
            end
            % 每张图输出到独立临时目录，结束后由 onCleanup 删除。
            tmpRoot = tempname;
            mkdir(tmpRoot);
            cleanup = onCleanup(@() app.cleanupObjectTemp(tmpRoot));

            % 合并所有视角：前三列 XYZ，后三列 RGB。
            P = zeros(0, 6);
            for k = 1:n
                app.StatusLabel.Text = sprintf( ...
                    '物体 3D：正在处理第 %d/%d 张…', k, n);
                drawnow
                outDir = fullfile(tmpRoot, sprintf('v%02d', k));
                [pts, rgb] = app.objectViewPoints(files{k}, outDir, ...
                    cropFraction, threshold, angleStep * (k - 1));
                P = [P; pts, rgb]; %#ok<AGROW>
            end
            if isempty(P)
                error('DepthApp:ObjectEmpty', '没有可用的物体点。');
            end

            % 体素降采样：控制点数并去掉重复/近重复点。
            span = max(P(:, 1:3), [], 1) - min(P(:, 1:3), [], 1);
            voxel = max(span) / 180;
            if ~isfinite(voxel) || voxel <= 0
                voxel = 1e-3;
            end
            [~, ia] = unique(round(P(:, 1:3) / voxel), 'rows', 'stable');
            P = P(ia, :);
            if app.MetersPerUnit > 0
                P(:, 1:3) = P(:, 1:3) * app.MetersPerUnit;
            end
            app.ObjectCloud = P;

            cla(app.DepthAxes);
            scatter3(app.DepthAxes, P(:, 1), P(:, 2), P(:, 3), ...
                4, P(:, 4:6) / 255, 'filled');
            axis(app.DepthAxes, 'tight');
            daspect(app.DepthAxes, [1 1 1]);
            pbaspect(app.DepthAxes, 'auto');
            view(app.DepthAxes, -37.5, 55);
            grid(app.DepthAxes, 'on');
            colorbar(app.DepthAxes, 'off');
            title(app.DepthAxes, sprintf('物体 3D 重建（%d 点，相对尺度）', ...
                size(P, 1)));

            plyFile = '';
            objFile = '';
            if ~isempty(outputBase)
                [outDir, outName] = fileparts(outputBase);
                if isempty(outDir)
                    outDir = pwd;
                end
                if ~isfolder(outDir)
                    mkdir(outDir);
                end
                plyFile = fullfile(outDir, [outName '.ply']);
                app.writeObjectPly(P, plyFile);
                try
                    objFile = fullfile(outDir, [outName '_hull.obj']);
                    app.writeObjectObj(P, objFile);
                catch
                    objFile = '';
                end
            end

            info = struct('files', {files}, 'angles', angleStep, ...
                'point_count', size(P, 1), 'ply', plyFile, 'obj', objFile);
            app.LastObject = info;
            app.StatusLabel.Text = sprintf( ...
                '物体 3D 完成：%d 张，%d 点，相对尺度', n, size(P, 1));
        end

        % 测试/脚本入口：设置路径、显示输入、执行推理并返回结果。
        function info = runOnFile(app, inputPath, outputDir)            %RUNONFILE Programmatic entry point (also used by tests).
            app.InputPath = char(inputPath);
            app.OutputDir = char(outputDir);
            app.displayInput();
            % 测试/批处理不希望被低置信度模态框打断；GUI 点击仍会提示。
            oldAlert = app.QualityAlertEnabled;
            app.QualityAlertEnabled = false;
            cleanup = onCleanup(@() app.setQualityAlertEnabled(oldAlert));
            oldProgress = app.ShowProgress;
            app.ShowProgress = false;
            cleanupProgress = onCleanup(@() app.setProgressEnabled(oldProgress));
            app.RunButtonPushed([]);
            info = app.LastInfo;
        end

        % 公共 API：批量入口（右键菜单/脚本共用）。
        function results = runBatch(app, folder, outRoot)
            %RUNBATCH Public batch entry point.
            results = app.runBatchFolder(folder, outRoot);
        end

        % 公共 API：会话报告（右键菜单/脚本共用）。
        function saveSession(app, filename)
            %SAVESESSION Public session-report entry point.
            app.saveSessionReport(filename);
        end

        % 恢复/设置低置信度模态提示开关（runOnFile 的 onCleanup 使用）。
        function setQualityAlertEnabled(app, value)
            app.QualityAlertEnabled = logical(value);
        end

        % 恢复/设置进度框开关（runOnFile 的 onCleanup 使用）。
        function setProgressEnabled(app, value)
            app.ShowProgress = logical(value);
        end

        % 按名称切换视图（测试 API）。
        function showView(app, viewName)
            %SHOWVIEW Programmatic view switch (also used by tests).
            app.ViewDropDown.Value = viewName;
            app.showDepth();
            app.setViewStatus();
        end

        % 测试/API：生成景深并切换到景深视图。
        function applyDofEffect(app, focus, aperture)
            %APPLYDOFEFFECT Generate DOF and switch to its view (tests/API).
            out = app.makeDof(focus, aperture);
            if isempty(out)
                error('DepthApp:NoDof', '请先完成一次深度推理。');
            end
            app.DofImage = out;
            app.DofParams = [focus aperture];
            app.ViewDropDown.Value = '景深模拟';
            app.showDepth();
            app.StatusLabel.Text = sprintf( ...
                '景深模拟：对焦 %.2f，强度 %.2f', focus, aperture);
        end

        % 按扩展名分发 3D 导出：PLY/OBJ/STL/PNG。
        function export3DToFile(app, filename)
            %EXPORT3DTOFILE Write PLY/OBJ/STL or a 3D view PNG.
            [~, ~, ext] = fileparts(filename);
            switch lower(ext)
                case '.ply'
                    app.writePly(filename);
                case '.obj'
                    app.writeObj(filename);
                case '.stl'
                    app.writeStl(filename);
                case '.png'
                    app.ViewDropDown.Value = '3D 点阵';
                    app.showDepth();
                    drawnow;
                    try
                        exportgraphics(app.DepthAxes, filename, ...
                            'Resolution', 200);
                    catch
                        exportapp(app.UIFigure, filename);
                    end
                otherwise
                    error('DepthApp:BadExport', '不支持的格式：%s', ext);
            end
            app.StatusLabel.Text = ['已导出：' filename];
        end

        % 用已知距离计算米/相对单位比例，并重绘测距标注。
        function applyCalibration(app, knownMeters)
            %APPLYCALIBRATION Scale relative 3D distances to meters.
            if isempty(app.LastMeasure) || app.LastMeasure.dist3D <= 0
                error('DepthApp:NoMeasure', '请先用两个点完成一次测距。');
            end
            if ~isfinite(knownMeters) || knownMeters <= 0
                error('DepthApp:BadCalibration', '请输入正数距离。');
            end
            app.MetersPerUnit = knownMeters / app.LastMeasure.dist3D;
            [factor, unit] = app.calibrationUnit();
            app.showDepth();
            app.drawMeasurement();
            app.StatusLabel.Text = sprintf( ...
                '测距已标定：1 相对单位 = %.6g %s\n已知 %.4f m / 相对 %.4f', ...
                app.MetersPerUnit * factor, unit, knownMeters, app.LastMeasure.dist3D);
        end

        % 测试/API：用矩形直接执行 ROI 统计。
        function s = applyRoi(app, rect)
            %APPLYROI Programmatic ROI statistics (tests/API).
            app.switchTo2D();
            app.InteractionMode = 'roi';
            x1 = rect(1); y1 = rect(2);
            app.RoiPoints = [x1 y1; x1 + rect(3), y1 + rect(4)];
            app.drawRoi(false);
            s = app.LastRoi;
        end

        % 测试/API：用两点直接执行剖面采样。
        function s = applyProfile(app, p1, p2)
            %APPLYPROFILE Programmatic depth profile (tests/API).
            app.switchTo2D();
            app.InteractionMode = 'profile';
            app.ProfilePoints = [p1; p2];
            app.drawProfile(false);
            s = app.LastProfile;
        end

        % 测试/API：直接向 3D 拾取状态机送入一个点。
        function s = pick3DAt(app, pos)
            %PICK3DAT Programmatic 3D pick (tests/API).
            app.InteractionMode = 'pick3d';
            app.handle3DPick(pos);
            s = app.LastPick3D;
        end

        % 释放 Python 模型并删除 UI；必须为 public 以覆盖 AppBase.delete。
        function delete(app)
            if ~isempty(app.DepthModel)
                try
                    delete(app.DepthModel);
                catch
                end
                app.DepthModel = [];
            end

            if ~isempty(app.UIFigure) && isvalid(app.UIFigure)
                try
                    app.UIFigure.WindowButtonMotionFcn = [];
                    app.UIFigure.CloseRequestFcn = [];
                catch
                end
                delete(app.UIFigure);
            end
        end
    end
end
