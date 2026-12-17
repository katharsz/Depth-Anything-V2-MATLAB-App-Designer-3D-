classdef DepthAppModel < handle
    %DEPTHAPPMODEL UI-independent depth inference and geometry data layer.
    %
    %   This class owns the Python/ONNX session and all depth data.  The
    %   App Designer UI keeps only components, plotting and mouse handling,
    %   and calls these methods.  It does not create figures or axes.
    %
    %   Example:
    %       model = DepthAppModel('DepsDir', 'E:\dshwork\_deps');
    %       info = model.infer('photo.jpg', 'photo_depth', 'MaxOutput', 1024);
    %       d = model.getDepthMatrix();
    %       s = model.roiStats([100 100 200 150]);
    %       close(model);

    properties
        PythonExe = ''
        DepsDir = ''
        Size = 392
        Threads = 0
        Warmup = true
        Estimator = []

        InputPath = ''
        OutputDir = ''
        Info = []
        DepthPath = ''
        VisPath = ''
        DepthMatrix = []
        RawMin = []
        RawMax = []

        InputImage = []
        InputSize = []

        MetersPerUnit = 0
        DofParams = [0.5 0.6]
        LastMeasure = []
        LastRoi = []
        LastProfile = []
    end

    methods
        function obj = DepthAppModel(varargin)
            %DEPTHAPPMODEL Create a model; Python and deps are resolved lazily.
            p = inputParser;
            p.addParameter('PythonExe', '', @(x) ischar(x) || isstring(x));
            p.addParameter('DepsDir', '', @(x) ischar(x) || isstring(x));
            p.addParameter('Size', 392, @(x) isnumeric(x) && isscalar(x) && x > 0);
            p.addParameter('Threads', 0, @(x) isnumeric(x) && isscalar(x) && x >= 0);
            p.addParameter('Warmup', true, @(x) islogical(x) || isnumeric(x));
            p.parse(varargin{:});

            obj.PythonExe = char(p.Results.PythonExe);
            obj.DepsDir = char(p.Results.DepsDir);
            obj.Size = round(p.Results.Size);
            obj.Threads = round(p.Results.Threads);
            obj.Warmup = logical(p.Results.Warmup);
            obj.resolvePaths();
        end

        function load(obj)
            %LOAD Create the persistent ONNX Runtime session once.
            if ~isempty(obj.Estimator)
                return
            end
            obj.resolvePaths();
            if isempty(obj.PythonExe) || ~isfile(obj.PythonExe)
                error('DepthModel:NoPython', ...
                    '找不到 Python：%s', obj.PythonExe);
            end
            if isempty(obj.DepsDir) || ~isfolder(fullfile(obj.DepsDir, 'onnxruntime'))
                error('DepthModel:NoDeps', ...
                    '依赖目录中没有 onnxruntime：%s', obj.DepsDir);
            end
            obj.Estimator = DepthAnythingV2( ...
                'PythonExe', obj.PythonExe, ...
                'DepsDir', obj.DepsDir, ...
                'Size', obj.Size, ...
                'Threads', obj.Threads, ...
                'Warmup', obj.Warmup);
        end

        function info = infer(obj, imagePath, outputDir, varargin)
            %INFER Run one image/folder and cache the 16-bit depth map.
            p = inputParser;
            p.addParameter('MaxOutput', 1024, @(x) isnumeric(x) && isscalar(x) && x >= 0);
            p.addParameter('Recursive', true, @(x) islogical(x) || isnumeric(x));
            p.addParameter('Overwrite', true, @(x) islogical(x) || isnumeric(x));
            p.addParameter('SaveVis', true, @(x) islogical(x) || isnumeric(x));
            p.addParameter('Clip', 0, @(x) isnumeric(x) && isscalar(x));
            p.parse(varargin{:});

            obj.load();
            info = obj.Estimator.predictFolder(imagePath, outputDir, ...
                'MaxOutput', p.Results.MaxOutput, ...
                'Recursive', logical(p.Results.Recursive), ...
                'Overwrite', logical(p.Results.Overwrite), ...
                'SaveVis', logical(p.Results.SaveVis), ...
                'Clip', p.Results.Clip, ...
                'Quiet', true);

            if info.total < 1 || info.ok_count < 1
                msg = '推理失败';
                if isfield(info, 'files') && ~isempty(info.files)
                    msg = info.files(1).error;
                end
                error('DepthModel:InferFailed', '%s', msg);
            end

            f = info.files(1);
            obj.InputPath = char(imagePath);
            obj.OutputDir = char(outputDir);
            obj.Info = info;
            obj.DepthPath = f.depth_png;
            obj.VisPath = f.vis_png;
            obj.DepthMatrix = imread(f.depth_png);
            obj.RawMin = f.raw_min;
            obj.RawMax = f.raw_max;
            obj.MetersPerUnit = 0;
            obj.LastMeasure = [];
            obj.LastRoi = [];
            obj.LastProfile = [];

            try
                [img, map] = imread(obj.InputPath, 'AutoOrient', true);
            catch
                [img, map] = imread(obj.InputPath);
            end
            if ~isempty(map)
                img = ind2rgb(img, map);
            end
            if size(img, 3) == 4
                img = img(:, :, 1:3);
            end
            obj.InputSize = [size(img, 1), size(img, 2)];
            obj.InputImage = DepthAppModel.makeInputPreview(img);
        end

        function d = getDepthMatrix(obj)
            %GETDEPTHMATRIX Lazily read the cached 16-bit PNG.
            if isempty(obj.DepthMatrix)
                if isempty(obj.DepthPath) || ~isfile(obj.DepthPath)
                    error('DepthModel:NoDepth', '尚未执行推理，或深度图不存在。');
                end
                obj.DepthMatrix = imread(obj.DepthPath);
            end
            d = obj.DepthMatrix;
        end

        function rel = toRelative(obj, vals)
            %TORELATIVE Map 0..65535 display values back to raw relative depth.
            vals = double(vals);
            if isempty(obj.RawMin) || isempty(obj.RawMax) || obj.RawMax <= obj.RawMin
                rel = vals / 65535;
            else
                rel = vals / 65535 * (obj.RawMax - obj.RawMin) + obj.RawMin;
            end
        end

        function s = roiStats(obj, rect)
            %ROISTATS Statistics for a pixel rectangle [x y w h].
            d = obj.getDepthMatrix();
            [h, w] = size(d);
            x = max(1, min(w, round(rect(1))));
            y = max(1, min(h, round(rect(2))));
            x2 = max(x, min(w, round(rect(1) + rect(3))));
            y2 = max(y, min(h, round(rect(2) + rect(4))));
            roi = d(y:y2, x:x2);
            vals = double(roi(:));
            vals = sort(vals(:));
            n = numel(vals);
            pick = @(p) vals(max(1, min(n, round(p * n))));
            rel = obj.toRelative(vals);
            s = struct( ...
                'rect', [x y (x2 - x) (y2 - y)], ...
                'count', n, ...
                'min', min(vals), 'max', max(vals), ...
                'mean', mean(vals), 'median', median(vals), ...
                'std', std(vals), ...
                'p05', pick(0.05), 'p25', pick(0.25), ...
                'p75', pick(0.75), 'p95', pick(0.95), ...
                'relMin', min(rel), 'relMax', max(rel), ...
                'relMean', mean(rel));
            obj.LastRoi = s;
        end

        function s = profile(obj, p1, p2)
            %PROFILE Sample depth along a pixel-space line.
            d = obj.getDepthMatrix();
            [h, w] = size(d);
            x1 = p1(1); y1 = p1(2);
            x2 = p2(1); y2 = p2(2);
            dx = x2 - x1; dy = y2 - y1;
            distPix = hypot(dx, dy);
            n = max(40, round(distPix));
            t = linspace(0, 1, n)';
            xs = min(max(x1 + t * dx, 1), w);
            ys = min(max(y1 + t * dy, 1), h);
            vals = interp2(1:w, 1:h, double(d), xs, ys, 'linear');
            vals = vals(:);
            s = struct( ...
                'p1', [x1 y1], 'p2', [x2 y2], ...
                'distance', t * distPix, ...
                'depth16', vals, ...
                'relative', obj.toRelative(vals), ...
                'distPix', distPix);
            obj.LastProfile = s;
        end

        function s = measure(obj, p1, p2)
            %MEASURE Two-point pixel and relative 3D distance.
            q1 = obj.point3D(p1(1), p1(2));
            q2 = obj.point3D(p2(1), p2(2));
            d3 = norm(q2 - q1);
            px = norm(p2 - p1);
            s = struct( ...
                'p1', p1, 'p2', p2, ...
                'depth1', q1(3), 'depth2', q2(3), ...
                'distPix', px, 'dist3D', d3, ...
                'metric', d3 * obj.MetersPerUnit, ...
                'calibrated', obj.MetersPerUnit > 0);
            obj.LastMeasure = s;
        end

        function p = point3D(obj, x, y)
            %POINT3D Back-project a pixel using a normalized pinhole model.
            d = obj.getDepthMatrix();
            [h, w] = size(d);
            x = max(1, min(w, round(x)));
            y = max(1, min(h, round(y)));
            z = double(d(y, x)) / 65535;
            f = max(h, w);
            cx = (w + 1) / 2;
            cy = (h + 1) / 2;
            p = [(x - cx) * z / f, -(y - cy) * z / f, z];
        end

        function scale = applyCalibration(obj, knownMeters, dist3D)
            %APPLYCALIBRATION Set meters per relative unit from a known length.
            if nargin < 3 || isempty(dist3D)
                if isempty(obj.LastMeasure)
                    error('DepthModel:NoMeasure', '请先完成一次两点测距。');
                end
                dist3D = obj.LastMeasure.dist3D;
            end
            if ~isfinite(dist3D) || dist3D <= 0
                error('DepthModel:BadMeasure', '测距长度必须大于 0。');
            end
            obj.MetersPerUnit = double(knownMeters) / dist3D;
            scale = obj.MetersPerUnit;
        end

        function out = makeDof(obj, focus, aperture)
            %MAKEDOF Depth-of-field simulation using a 4-level blur stack.
            d = obj.getDepthMatrix();
            if isempty(obj.InputImage)
                error('DepthModel:NoInput', '尚未加载输入图。');
            end
            img = imresize(obj.InputImage, [size(d, 1), size(d, 2)]);
            z = double(d) / 65535;
            coc = abs(z - focus);
            mx = max(coc(:));
            if mx > 0
                coc = coc / mx;
            end
            levels = 4;
            stack = cell(1, levels);
            stack{1} = img;
            for k = 2:levels
                factor = 2^(k - 1);
                small = imresize(img, 1 / factor, 'bicubic');
                stack{k} = imresize(small, [size(img, 1), size(img, 2)], 'bicubic');
            end
            q = 1 + min(levels - 1, floor(aperture * coc * (levels - 1) + 0.5));
            out = zeros(size(img));
            for k = 1:levels
                mask = (q == k);
                if any(mask(:))
                    for c = 1:3
                        ch = out(:, :, c);
                        layer = stack{k}(:, :, c);
                        ch(mask) = layer(mask);
                        out(:, :, c) = ch;
                    end
                end
            end
            obj.DofParams = [focus aperture];
        end

        function [X, Y, Z, rgb, h, w] = get3DCloud(obj)
            %GET3DCLOUD Downsample the depth map and back-project to a colored cloud.
            d = obj.getDepthMatrix();
            step = max(1, ceil(max(size(d)) / 256));
            d = d(1:step:end, 1:step:end);
            [h, w] = size(d);
            [u, v] = meshgrid(1:w, 1:h);
            z = double(d) / 65535;
            f = max(h, w);
            X = (u - (w + 1) / 2) .* z / f;
            Y = -(v - (h + 1) / 2) .* z / f;
            Z = z;
            if obj.MetersPerUnit > 0
                X = X * obj.MetersPerUnit;
                Y = Y * obj.MetersPerUnit;
                Z = Z * obj.MetersPerUnit;
            end
            rgb = obj.cloudColors(d, h, w);
            X = X(:); Y = Y(:); Z = Z(:); rgb = reshape(rgb, [], 3);
        end

        function writePly(obj, filename)
            %WRITEPLY Write the scene cloud as an ASCII PLY.
            [X, Y, Z, rgb] = obj.get3DCloud();
            fid = fopen(filename, 'w');
            if fid < 0
                error('DepthModel:File', '无法写入：%s', filename);
            end
            cleanup = onCleanup(@() fclose(fid));
            fprintf(fid, 'ply\nformat ascii 1.0\n');
            fprintf(fid, 'comment DepthAppModel scene cloud\n');
            fprintf(fid, 'element vertex %d\n', numel(X));
            fprintf(fid, 'property float x\nproperty float y\nproperty float z\n');
            fprintf(fid, 'property uchar red\nproperty uchar green\nproperty uchar blue\n');
            fprintf(fid, 'end_header\n');
            fprintf(fid, '%.6f %.6f %.6f %d %d %d\n', ...
                [X, Y, Z, double(rgb)]');
        end

        function writeObj(obj, filename)
            %WRITEOBJ Write the scene depth as a quad mesh OBJ.
            [X, Y, Z, ~, h, w] = obj.get3DCloud();
            fid = fopen(filename, 'w');
            if fid < 0
                error('DepthModel:File', '无法写入：%s', filename);
            end
            cleanup = onCleanup(@() fclose(fid));
            fprintf(fid, '# DepthAppModel scene mesh\n');
            fprintf(fid, 'v %.6f %.6f %.6f\n', [X, Y, Z]');
            for y = 1:h - 1
                for x = 1:w - 1
                    i1 = (y - 1) * w + x;
                    i2 = i1 + 1;
                    i3 = i1 + w + 1;
                    i4 = i1 + w;
                    fprintf(fid, 'f %d %d %d %d\n', i1, i2, i3, i4);
                end
            end
        end

        function writeStl(obj, filename)
            %WRITESTL Write the scene as an ASCII triangular STL mesh.
            [X, Y, Z, ~, h, w] = obj.get3DCloud();
            X = reshape(X, h, w);
            Y = reshape(Y, h, w);
            Z = reshape(Z, h, w);
            fid = fopen(filename, 'w');
            if fid < 0
                error('DepthModel:File', '无法写入：%s', filename);
            end
            cleanup = onCleanup(@() fclose(fid));
            fprintf(fid, 'solid DepthModel\n');
            for y = 1:h - 1
                for x = 1:w - 1
                    p1 = [X(y, x), Y(y, x), Z(y, x)];
                    p2 = [X(y, x + 1), Y(y, x + 1), Z(y, x + 1)];
                    p3 = [X(y + 1, x + 1), Y(y + 1, x + 1), Z(y + 1, x + 1)];
                    p4 = [X(y + 1, x), Y(y + 1, x), Z(y + 1, x)];
                    DepthAppModel.writeFacet(fid, p1, p2, p3);
                    DepthAppModel.writeFacet(fid, p1, p3, p4);
                end
            end
            fprintf(fid, 'endsolid DepthModel\n');
        end

        function info = reconstructObject(obj, files, angleStep, cropFraction, threshold, outputBase)
            %RECONSTRUCTOBJECT Merge 2..8 turntable views into a rough object cloud.
            files = DepthAppModel.asCellstr(files);
            n = numel(files);
            if n < 2 || n > 8
                error('DepthModel:ViewCount', '需要 2 到 8 张图片，当前 %d 张。', n);
            end
            if nargin < 3 || isempty(angleStep) || angleStep == 0
                angleStep = 360 / n;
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
            cropFraction = min(0.99, max(0.3, cropFraction));
            threshold = min(1, max(0, threshold));
            obj.load();

            tmpRoot = tempname;
            mkdir(tmpRoot);
            cleanup = onCleanup(@() DepthAppModel.cleanupFolder(tmpRoot));
            P = zeros(0, 6);

            for k = 1:n
                file = files{k};
                outDir = fullfile(tmpRoot, sprintf('v%02d', k));
                infoK = obj.Estimator.predictFolder(file, outDir, ...
                    'MaxOutput', 768, 'Recursive', false, ...
                    'Overwrite', true, 'SaveVis', false, 'Quiet', true);
                if infoK.total < 1 || infoK.ok_count < 1
                    error('DepthModel:InferFailed', '第 %d 张推理失败。', k);
                end
                d = imread(infoK.files(1).depth_png);
                [img, map] = imread(file, 'AutoOrient', true);
                if ~isempty(map)
                    img = ind2rgb(img, map);
                end
                if size(img, 3) == 1
                    img = repmat(img, 1, 1, 3);
                end
                if size(img, 3) > 3
                    img = img(:, :, 1:3);
                end
                img = imresize(img, [size(d, 1), size(d, 2)]);
                [pts, rgb] = obj.objectViewPoints(d, img, cropFraction, threshold, (k - 1) * angleStep);
                P = [P; pts, rgb]; %#ok<AGROW>
            end

            if isempty(P)
                error('DepthModel:EmptyCloud', '没有生成有效的物体点。');
            end
            span = max(P(:, 1:3), [], 1) - min(P(:, 1:3), [], 1);
            voxel = max(span) / 180;
            if voxel > 0
                [~, ia] = unique(round(P(:, 1:3) / voxel), 'rows', 'stable');
                P = P(ia, :);
            end
            if obj.MetersPerUnit > 0
                P(:, 1:3) = P(:, 1:3) * obj.MetersPerUnit;
            end

            info = struct('files', {files}, 'angles', (0:n-1) * angleStep, ...
                'point_count', size(P, 1), 'ply', '', 'obj', '', 'cloud', P);
            if ~isempty(outputBase)
                info.ply = [outputBase '.ply'];
                obj.writeObjectPly(P, info.ply);
                try
                    info.obj = [outputBase '_hull.obj'];
                    obj.writeObjectObj(P, info.obj);
                catch
                    info.obj = '';
                end
            end
        end

        function delete(obj)
            %DELETE Release the Python session.
            if ~isempty(obj.Estimator)
                try
                    delete(obj.Estimator);
                catch
                end
                obj.Estimator = [];
            end
        end
    end

    methods (Access = private)
        function resolvePaths(obj)
            root = fileparts(which('DepthAnythingV2'));
            if isempty(root)
                root = pwd;
            end
            autoDeps = '';
            if isempty(obj.PythonExe) || isempty(obj.DepsDir)
                try
                    if exist('find_depth_python', 'file') == 2
                        [autoExe, ~, ~, autoDeps] = find_depth_python(root);
                        if isempty(obj.PythonExe)
                            obj.PythonExe = autoExe;
                        end
                    end
                catch
                end
            end
            if isempty(obj.DepsDir)
                if ~isempty(autoDeps) && isfolder(fullfile(autoDeps, 'onnxruntime'))
                    obj.DepsDir = autoDeps;
                else
                    candidate = fullfile(root, 'deps');
                    if isfolder(fullfile(candidate, 'onnxruntime'))
                        obj.DepsDir = candidate;
                    else
                        envDeps = getenv('DEPTH_PYTHONPATH');
                        if ~isempty(envDeps) && isfolder(fullfile(envDeps, 'onnxruntime'))
                            obj.DepsDir = envDeps;
                        elseif isfolder(fullfile(root, '..', 'deps', 'onnxruntime'))
                            obj.DepsDir = fullfile(root, '..', 'deps');
                        elseif isfolder('E:\dshwork\_deps\onnxruntime')
                            obj.DepsDir = 'E:\dshwork\_deps';
                        end
                    end
                end
            end
            if isempty(obj.PythonExe)
                obj.PythonExe = getenv('DEPTH_PYTHON');
            end
            if isempty(obj.PythonExe)
                try
                    pe = pyenv;
                    if strlength(pe.Executable) > 0
                        obj.PythonExe = char(pe.Executable);
                    end
                catch
                end
            end
        end

        function rgb = cloudColors(obj, d, h, w)
            if ~isempty(obj.InputImage)
                rgb = imresize(obj.InputImage, [h, w]);
            else
                z = double(d) / 65535;
                cmap = turbo(256);
                idx = max(1, min(256, round(z * 255) + 1));
                rgb = ind2rgb(idx, cmap);
            end
            rgb = DepthAppModel.toUint8(rgb);
        end

        function [pts, rgb] = objectViewPoints(~, d, img, cropFraction, threshold, angleDeg)
            [h, w] = size(d);
            x0 = max(1, round((1 - cropFraction) * w / 2) + 1);
            x1 = min(w, round((1 + cropFraction) * w / 2));
            y0 = max(1, round((1 - cropFraction) * h / 2) + 1);
            y1 = min(h, round((1 + cropFraction) * h / 2));
            dc = double(d(y0:y1, x0:x1)) / 65535;
            [X, Y] = meshgrid(1:size(dc, 2), 1:size(dc, 1));
            X = X + x0 - 1;
            Y = Y + y0 - 1;
            mask = dc >= threshold;
            if nnz(mask) < 30
                error('DepthModel:EmptyView', '前景点太少，请降低阈值或检查图片。');
            end
            f = max(h, w);
            cx = (w + 1) / 2;
            cy = (h + 1) / 2;
            pts = [(X(mask) - cx) .* dc(mask) / f, ...
                   -(Y(mask) - cy) .* dc(mask) / f, ...
                   dc(mask)];
            c = imresize(img, [h, w]);
            rgb = reshape(c, [], 3);
            rgb = rgb(sub2ind([h, w], Y(mask), X(mask)), :);
            if size(pts, 1) > 25000
                idx = round(linspace(1, size(pts, 1), 25000));
                pts = pts(idx, :);
                rgb = rgb(idx, :);
            end
            ctr = median(pts(:, 1:3), 1);
            pts = pts - ctr;
            a = deg2rad(angleDeg);
            R = [cos(a) 0 sin(a); 0 1 0; -sin(a) 0 cos(a)];
            pts = pts * R';
            pts = pts + ctr;
            rgb = DepthAppModel.toUint8(rgb);
        end

        function writeObjectPly(~, P, filename)
            fid = fopen(filename, 'w');
            if fid < 0
                error('DepthModel:File', '无法写入：%s', filename);
            end
            cleanup = onCleanup(@() fclose(fid));
            fprintf(fid, 'ply\nformat ascii 1.0\n');
            fprintf(fid, 'comment DepthAppModel object cloud\n');
            fprintf(fid, 'element vertex %d\n', size(P, 1));
            fprintf(fid, 'property float x\nproperty float y\nproperty float z\n');
            fprintf(fid, 'property uchar red\nproperty uchar green\nproperty uchar blue\n');
            fprintf(fid, 'end_header\n');
            fprintf(fid, '%.6f %.6f %.6f %d %d %d\n', P');
        end

        function writeObjectObj(~, P, filename)
            V = P(:, 1:3);
            span = max(V, [], 1) - min(V, [], 1);
            if size(V, 1) > 6000
                idx = round(linspace(1, size(V, 1), 6000));
                V = V(idx, :);
            end
            try
                shp = alphaShape(V, 0.15 * norm(span));
                [tri, ~] = alphaTriangulation(shp);
                tri = freeBoundary(triangulation(tri, V));
            catch
                try
                    tri = convhull(V(:, 1), V(:, 2), V(:, 3));
                catch
                    tri = [];
                end
            end
            fid = fopen(filename, 'w');
            if fid < 0
                error('DepthModel:File', '无法写入：%s', filename);
            end
            cleanup = onCleanup(@() fclose(fid));
            fprintf(fid, '# DepthAppModel object mesh\n');
            fprintf(fid, 'v %.6f %.6f %.6f\n', V');
            if ~isempty(tri)
                fprintf(fid, 'f %d %d %d\n', tri');
            end
        end
    end

    methods (Static, Access = private)
        function out = toUint8(x)
            %TOUINT8 Convert normalized double or integer data to uint8.
            if isa(x, 'uint8')
                out = x;
            elseif isinteger(x)
                out = uint8(x);
            else
                out = uint8(round(min(max(double(x), 0), 1) * 255));
            end
        end

        function out = makeInputPreview(img)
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

        function writeFacet(fid, p1, p2, p3)
            %WRITEFACET Write one STL facet and its normal.
            n = cross(p2 - p1, p3 - p1);
            len = norm(n);
            if len < 1e-12
                return;
            end
            n = n / len;
            fprintf(fid, '  facet normal %.6f %.6f %.6f\n', n);
            fprintf(fid, '    outer loop\n');
            fprintf(fid, '      vertex %.6f %.6f %.6f\n', p1);
            fprintf(fid, '      vertex %.6f %.6f %.6f\n', p2);
            fprintf(fid, '      vertex %.6f %.6f %.6f\n', p3);
            fprintf(fid, '    endloop\n');
            fprintf(fid, '  endfacet\n');
        end

        function files = asCellstr(files)
            if ischar(files) || isstring(files)
                files = cellstr(files);
            elseif iscell(files)
                files = cellfun(@char, files, 'UniformOutput', false);
            else
                error('DepthModel:BadFiles', 'files 必须是路径、字符串数组或 cellstr。');
            end
        end

        function cleanupFolder(folder)
            if isfolder(folder)
                try
                    rmdir(folder, 's');
                catch
                end
            end
        end
    end
end
