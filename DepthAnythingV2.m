classdef DepthAnythingV2 < handle
    %DEPTHANYTHINGV2 Persistent MATLAB wrapper for depth_infer_embedded.py.
    %
    %   The Python module contains the quantized Depth Anything V2 Small ONNX
    %   model inline, so no external .onnx file is needed.  Create one object
    %   in App Designer's startupFcn and reuse it; the ONNX session stays
    %   loaded between calls.
    %
    %   Example:
    %       dm = DepthAnythingV2('Size', 392, 'Threads', 0);
    %       info = dm.predictFolder(inputPath, outputFolder, ...
    %                               'MaxOutput', 1024);
    %       imshow(imread(info.files(1).vis_png));
    %
    %   Requirements:
    %       * A 64-bit Python supported by the running MATLAB release
    %         (3.8 for R2020b, 3.10 for R2022a+, etc.) with onnxruntime,
    %         numpy and Pillow installed.
    %       * The dependencies can live in the version-specific deps folder
    %         next to this file, or in the folder passed as DepsDir.
    %       * Pass PythonExe/DepsDir (as DepthAppFinal does) to select a
    %         specific interpreter version.

    properties (SetAccess = private)
        Estimator = []
        Module = []
        PythonExe = ''
        DepsDir = ''
        Size = 392
        Threads = 0
    end

    methods
        function obj = DepthAnythingV2(varargin)
            root = fileparts(mfilename('fullpath'));

            p = inputParser;
            p.addParameter('PythonExe', '', @(x) ischar(x) || isstring(x));
            p.addParameter('DepsDir', fullfile(root, 'deps'), ...
                @(x) ischar(x) || isstring(x));
            p.addParameter('Size', 392, ...
                @(x) isnumeric(x) && isscalar(x) && x > 0);
            p.addParameter('Threads', 0, ...
                @(x) isnumeric(x) && isscalar(x) && x >= 0);
            p.addParameter('Warmup', true, ...
                @(x) islogical(x) || (isnumeric(x) && isscalar(x)));
            p.addParameter('ExecutionMode', 'OutOfProcess', ...
                @(x) ischar(x) || isstring(x));
            p.parse(varargin{:});
            r = p.Results;

            obj.Size = double(r.Size);
            obj.Threads = double(r.Threads);
            obj.PythonExe = obj.resolvePython(r.PythonExe);
            obj.DepsDir = char(r.DepsDir);
            if any(strcmp('DepsDir', p.UsingDefaults))
                % Choose the dependency folder matching the resolved
                % interpreter (deps for 3.8, deps310 for 3.10, ...).
                try
                    [pyOk, ~, ~, pyMM] = depth_python_probe(obj.PythonExe);
                    if pyOk
                        [~, ~, ~, autoDeps] = find_depth_python(root, pyMM);
                        if ~isempty(autoDeps)
                            obj.DepsDir = autoDeps;
                        end
                    end
                catch
                end
            end

            obj.startPython(char(r.ExecutionMode));
            try
                obj.Module = py.importlib.import_module('depth_infer_embedded');
            catch ME
                error('DepthAnythingV2:ImportFailed', ...
                    ['Could not import depth_infer_embedded. Install ' ...
                     'onnxruntime, numpy and Pillow into %s (see ' ...
                     'setup_depth_python.m) or set DEPTH_PYTHONPATH. ' ...
                     'Python said: %s'], obj.DepsDir, ME.message);
            end
            try
                obj.Estimator = obj.Module.DepthEstimator( ...
                    py.None, int32(obj.Size), int32(obj.Threads), logical(r.Warmup));
            catch ME
                error('DepthAnythingV2:SessionFailed', ...
                    'Could not create the ONNX Runtime session: %s', ME.message);
            end
        end

        function info = predictFolder(obj, inputPath, outputDir, varargin)
            %PREDICTFOLDER Run inference on one image or a whole folder.
            %   info = predictFolder(dm, inputPath, outputDir, ...)
            %   returns the JSON summary decoded into a MATLAB struct.
            if isempty(obj.Estimator)
                error('DepthAnythingV2:NotReady', ...
                    'The Python estimator is not available; create a new object.');
            end
            p = inputParser;
            p.addParameter('MaxOutput', 1024, ...
                @(x) isnumeric(x) && isscalar(x) && x >= 0);
            p.addParameter('Recursive', true, ...
                @(x) islogical(x) || (isnumeric(x) && isscalar(x)));
            p.addParameter('Overwrite', true, ...
                @(x) islogical(x) || (isnumeric(x) && isscalar(x)));
            p.addParameter('SaveVis', true, ...
                @(x) islogical(x) || (isnumeric(x) && isscalar(x)));
            p.addParameter('Clip', 0, ...
                @(x) isnumeric(x) && isscalar(x) && x >= 0 && x < 50);
            p.addParameter('Quiet', true, ...
                @(x) islogical(x) || (isnumeric(x) && isscalar(x)));
            p.parse(varargin{:});
            r = p.Results;

            js = obj.Estimator.process_folder_json( ...
                char(inputPath), char(outputDir), ...
                logical(r.Recursive), logical(r.Overwrite), ...
                logical(r.SaveVis), double(r.Clip), ...
                int32(r.MaxOutput), logical(r.Quiet));
            info = jsondecode(char(js));
            if isfield(info, 'ok') && ~info.ok
                msg = 'Depth inference failed.';
                if isfield(info, 'error') && ~isempty(info.error)
                    msg = info.error;
                end
                error('DepthAnythingV2:InferenceFailed', '%s', msg);
            end
        end

        function info = predict(obj, inputPath, outputDir, varargin)
            %PREDICT Alias for predictFolder.
            info = obj.predictFolder(inputPath, outputDir, varargin{:});
        end

        function delete(obj)
            if ~isempty(obj.Estimator)
                try
                    obj.Estimator.close();
                catch
                    % The Python process may already be gone.
                end
                obj.Estimator = [];
            end
        end
    end

    methods (Access = private)
        function exe = resolvePython(obj, requested) %#ok<INUSD>
            exe = char(requested);
            if ~isempty(exe)
                return;
            end
            exe = getenv('DEPTH_PYTHON');
            if ~isempty(exe)
                return;
            end
            try
                if exist('find_depth_python', 'file') == 2
                    here = fileparts(mfilename('fullpath'));
                    [exe, ~] = find_depth_python(here);
                    if ~isempty(exe)
                        return;
                    end
                end
            catch
            end
            try
                pe = pyenv;
                if strlength(pe.Executable) > 0
                    exe = char(pe.Executable);
                    return;
                end
            catch
                % pyenv may not be initialized yet.
            end
            error('DepthAnythingV2:NoPython', ...
                ['Python was not found. Run setup_python.bat, set DEPTH_PYTHON ' ...
                 'to python.exe, or pass ''PythonExe'', path\to\python.exe.']);
        end

        function startPython(obj, executionMode)
            if ~isfile(obj.PythonExe)
                error('DepthAnythingV2:NoPython', ...
                    'Python executable not found: %s', obj.PythonExe);
            end

            % Validate architecture and MATLAB compatibility before handing
            % the interpreter to MATLAB's Python interface.
            [pyOk, pyVer, pyBits, pyMM] = depth_python_probe(obj.PythonExe);
            if pyOk
                [pyCompatible, pyAllowed, matlabRelease] = ...
                    depth_python_compatible(pyMM);
            else
                pyCompatible = false;
                pyAllowed = {};
                matlabRelease = version('-release');
            end
            if ~pyOk || ~pyCompatible
                if ~pyOk
                    detail = sprintf('检测输出：%s（%d 位）', pyVer, pyBits);
                else
                    detail = sprintf('检测到 Python %s（%d 位）', pyVer, pyBits);
                end
                allowedText = strjoin(pyAllowed, ' / ');
                if isempty(allowedText)
                    allowedText = '无（该 MATLAB 版本不支持本应用的 Python 版本）';
                end
                error('DepthAnythingV2:PythonArchitecture', ...
                    ['Python 解释器不适用于当前 MATLAB %s。\n' ...
                     '需要 64 位 Python：%s\nPython：%s\n%s'], ...
                    matlabRelease, allowedText, obj.PythonExe, detail);
            end

            % Make both the module folder and the dependency folder importable.
            root = fileparts(mfilename('fullpath'));
            parts = {root};
            if isfolder(obj.DepsDir)
                parts{end + 1} = obj.DepsDir;
            else
                envDeps = getenv('DEPTH_PYTHONPATH');
                if ~isempty(envDeps)
                    parts{end + 1} = envDeps;
                end
            end
            oldPath = getenv('PYTHONPATH');
            if ~isempty(oldPath)
                parts{end + 1} = oldPath;
            end
            setenv('PYTHONPATH', strjoin(parts, pathsep));
            setenv('PYTHONIOENCODING', 'utf-8');

            pe = pyenv;
            if pe.Status == "Loaded" && strlength(pe.Executable) > 0 && ...
                    ~strcmpi(char(pe.Executable), obj.PythonExe)
                error('DepthAnythingV2:WrongPython', ...
                    ['MATLAB already loaded a different Python (%s). ' ...
                     'Restart MATLAB, then create DepthAnythingV2 with %s.'], ...
                    char(pe.Executable), obj.PythonExe);
            end
            if pe.Status ~= "Loaded"
                try
                    pyenv('Version', obj.PythonExe, 'ExecutionMode', executionMode);
                catch ME
                    % Older MATLAB releases do not accept ExecutionMode.
                    try
                        pyenv('Version', obj.PythonExe);
                    catch ME2
                        error('DepthAnythingV2:PythonStartFailed', ...
                            ['MATLAB 无法使用所选 Python 解释器。\n' ...
                             'Python：%s\n\nMATLAB 报错：%s'], ...
                            obj.PythonExe, ME2.message);
                    end
                end
            end

            % PYTHONPATH only affects a Python process that has not started
            % yet.  If MATLAB already loaded Python earlier (for example a
            % previous failed attempt), update its sys.path in-process too.
            try
                pyPath = py.sys.path;
                for k = 1:numel(parts)
                    item = char(parts{k});
                    if isempty(item)
                        continue;
                    end
                    if ~any(strcmp(cell(pyPath), item))
                        pyPath.append(item);
                    end
                end
            catch pathErr
                warning('DepthAnythingV2:PathUpdate', ...
                    'Could not update Python sys.path: %s', pathErr.message);
            end
        end

    end
end
