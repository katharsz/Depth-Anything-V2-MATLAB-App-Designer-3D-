function [exe, source, version, deps] = find_depth_python(root, requested)
%FIND_DEPTH_PYTHON Locate a usable 64-bit Python interpreter.
%
%   [exe, source, version, deps] = find_depth_python(root, requested)
%
%   requested is a supported major.minor string such as '3.8' or '3.10'.
%   Pass '' or omit it to automatically choose a version compatible with
%   the running MATLAB release (preferring bundled 3.8.10 for R2020b-R2022b,
%   3.10.11 for R2023a-R2024a, and 3.12.8 for R2024b and newer).
%
%   Search order for an explicit version:
%     1. DEPTH_PYTHON / DEPTH_PYTHON_310 / DEPTH_PYTHON_3_10
%     2. python_path.txt / python_path_310.txt / python_path_3_10.txt
%     3. Version-specific bundled runtime folders
%     4. MATLAB's pyenv
%     5. `py -3.10 -c "import sys; print(sys.executable)"`
%     6. `where python`
%     7. Common per-user / system Python install folders
%
%   Every candidate is executed once and must be 64-bit and match the
%   requested major.minor.  deps is the matching dependency folder when
%   onnxruntime is present there, otherwise ''.

if nargin < 1 || isempty(root)
    root = pwd;
end
if nargin < 2 || isempty(requested)
    requested = '';
end
requested = strtrim(char(requested));
if strcmpi(requested, 'auto')
    requested = '';
end

exe = '';
source = '';
version = '';
deps = '';
versions = depth_python_versions();

if isempty(requested)
    % If MATLAB already loaded a compatible Python, keep using it.
    try
        pe = pyenv;
        if strcmp(pe.Status, 'Loaded') && strlength(pe.Executable) > 0
            [ok, ver, ~, mm] = depth_python_probe(char(pe.Executable));
            [compatible, ~] = depth_python_compatible(mm);
            if ok && compatible && any(strcmp(mm, versions))
                exe = char(pe.Executable);
                source = 'MATLAB pyenv';
                version = ver;
            end
        end
    catch
    end
    if isempty(exe)
        order = preferredOrder(versions);
        for k = 1:numel(order)
            [cand, src, ver] = searchVersion(root, order{k});
            if ~isempty(cand)
                exe = cand;
                source = src;
                version = ver;
                break;
            end
        end
    end
else
    if ~any(strcmp(requested, versions))
        return;
    end
    [exe, source, version] = searchVersion(root, requested);
end

if ~isempty(exe)
    [ok, ~, ~, mm] = depth_python_probe(exe);
    if ok
        deps = resolveDeps(root, mm);
    end
end
end

% -------------------------------------------------------------------------
function order = preferredOrder(versions)
[~, allowed] = depth_python_compatible('');
release = version('-release');
numericRelease = str2double(release(1:min(4, numel(release))));
if isfinite(numericRelease) && numericRelease >= 2025 || ...
        strcmp(release, '2024b')
    pref = {'3.12', '3.10', '3.11', '3.9', '3.8'};
elseif isfinite(numericRelease) && numericRelease >= 2023
    pref = {'3.10', '3.11', '3.9', '3.8'};
else
    pref = {'3.8', '3.9', '3.10', '3.11', '3.12'};
end
keep = false(size(pref));
for k = 1:numel(pref)
    keep(k) = any(strcmp(pref{k}, allowed)) && any(strcmp(pref{k}, versions));
end
order = pref(keep);
end

% -------------------------------------------------------------------------
function [exe, source, version] = searchVersion(root, mm)
exe = '';
source = '';
version = '';
digits = strrep(mm, '.', '');
underscored = strrep(mm, '.', '_');
cands = {};
labels = {};

envNames = {'DEPTH_PYTHON', ['DEPTH_PYTHON_' digits], ['DEPTH_PYTHON_' underscored]};
for k = 1:numel(envNames)
    value = strtrim(getenv(envNames{k}));
    if ~isempty(value)
        [cands, labels] = pushCandidate(cands, labels, value, envNames{k});
    end
end

pathFiles = { ...
    fullfile(root, 'python_path.txt'), ...
    fullfile(root, ['python_path_' digits '.txt']), ...
    fullfile(root, ['python_path_' underscored '.txt'])};
for k = 1:numel(pathFiles)
    if isfile(pathFiles{k})
        try
            value = firstLine(fileread(pathFiles{k}));
            [cands, labels] = pushCandidate(cands, labels, value, ...
                ['python_path_' digits '.txt']);
        catch
        end
    end
end

if strcmp(mm, '3.8')
    local = { ...
        fullfile(root, 'runtime', 'python.exe'), ...
        fullfile(root, 'runtime38', 'python.exe'), ...
        fullfile(root, 'runtime_38', 'python.exe')};
else
    local = { ...
        fullfile(root, ['runtime' digits], 'python.exe'), ...
        fullfile(root, ['runtime_' digits], 'python.exe'), ...
        fullfile(root, 'runtime', mm, 'python.exe'), ...
        fullfile(root, 'runtimes', mm, 'python.exe'), ...
        fullfile(root, 'versions', ['py' digits], 'python.exe'), ...
        fullfile(root, 'versions', mm, 'python.exe'), ...
        fullfile(root, 'python', ['Python' digits], 'python.exe')};
end
local{end + 1} = fullfile(root, 'python', 'python.exe');
local{end + 1} = fullfile(root, 'python_runtime', 'python.exe');
for k = 1:numel(local)
    [cands, labels] = pushCandidate(cands, labels, local{k}, 'app folder');
end

try
    pe = pyenv;
    if strlength(pe.Executable) > 0
        [cands, labels] = pushCandidate(cands, labels, ...
            char(pe.Executable), 'MATLAB pyenv');
    end
catch
end

[status, out] = system(sprintf( ...
    'py -%s -c "import sys; print(sys.executable)" 2>nul', mm));
if status == 0
    [cands, labels] = pushCandidate(cands, labels, firstLine(out), ...
        ['py -' mm]);
end

[status, out] = system('where python 2>nul');
if status == 0
    lines = splitlines(char(out));
    for k = 1:numel(lines)
        [cands, labels] = pushCandidate(cands, labels, lines{k}, 'PATH');
    end
end

common = { ...
    fullfile(getenv('LOCALAPPDATA'), 'Programs', 'Python', ...
        ['Python' digits], 'python.exe'), ...
    fullfile(getenv('ProgramFiles'), ['Python' digits], 'python.exe'), ...
    fullfile(getenv('ProgramFiles(x86)'), ['Python' digits], 'python.exe'), ...
    ['C:\Python' digits '\python.exe'], ...
    fullfile(root, ['python' digits], 'python.exe')};
for k = 1:numel(common)
    [cands, labels] = pushCandidate(cands, labels, common{k}, ...
        'common install');
end

for k = 1:numel(cands)
    cand = cands{k};
    if isempty(cand) || ~isfile(cand)
        continue;
    end
    if ~endsWith(lower(cand), '.exe') && ~endsWith(lower(cand), 'python')
        continue;
    end
    [ok, ver, bits, candMM] = depth_python_probe(cand);
    if ok && bits == 64 && strcmp(candMM, mm)
        exe = cand;
        source = labels{k};
        version = ver;
        return;
    end
end
end

% -------------------------------------------------------------------------
function [cands, labels] = pushCandidate(cands, labels, cand, label)
cand = strtrim(char(cand));
if isempty(cand)
    return;
end
if numel(cand) >= 2 && cand(1) == '"' && cand(end) == '"'
    cand = cand(2:end - 1);
end
if isfolder(cand)
    cand = fullfile(cand, 'python.exe');
end
cands{end + 1} = cand;
labels{end + 1} = label;
end

% -------------------------------------------------------------------------
function deps = resolveDeps(root, mm)
deps = '';
digits = strrep(mm, '.', '');
underscored = strrep(mm, '.', '_');
if strcmp(mm, '3.8')
    envNames = {'DEPTH_PYTHON_DEPS_38', 'DEPTH_PYTHONPATH_38', ...
        'DEPTH_PYTHON_DEPS_3_8', 'DEPTH_PYTHONPATH_3_8', ...
        'DEPTH_PYTHONPATH'};
    local = { ...
        fullfile(root, 'deps'), ...
        fullfile(root, 'deps38'), ...
        fullfile(root, 'deps', '3.8'), ...
        fullfile(root, '..', 'deps')};
else
    envNames = {['DEPTH_PYTHON_DEPS_' digits], ...
        ['DEPTH_PYTHONPATH_' digits], ...
        ['DEPTH_PYTHON_DEPS_' underscored], ...
        ['DEPTH_PYTHONPATH_' underscored]};
    local = { ...
        fullfile(root, ['deps' digits]), ...
        fullfile(root, ['deps_' digits]), ...
        fullfile(root, 'deps', mm), ...
        fullfile(root, 'deps', ['py' digits])};
end
for k = 1:numel(envNames)
    value = strtrim(getenv(envNames{k}));
    if ~isempty(value) && isfolder(fullfile(value, 'onnxruntime'))
        deps = value;
        return;
    end
end
for k = 1:numel(local)
    if isfolder(fullfile(local{k}, 'onnxruntime'))
        deps = local{k};
        return;
    end
end
end

% -------------------------------------------------------------------------
function line = firstLine(text)
lines = splitlines(char(text));
line = '';
for k = 1:numel(lines)
    if ~isempty(strtrim(lines{k}))
        line = strtrim(lines{k});
        return;
    end
end
end
