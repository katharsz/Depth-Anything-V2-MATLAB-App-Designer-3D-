function [ok, version, bits, majorMinor] = depth_python_probe(exe)
%DEPTH_PYTHON_PROBE Run a Python executable and return its version and bits.
%
%   [ok, version, bits, majorMinor] = depth_python_probe(exe)
%   Runs exe once with a tiny inline script.  ok is true only for a
%   runnable 64-bit CPython 3.x interpreter.  version is e.g. '3.10.11',
%   bits is 64, majorMinor is e.g. '3.10'.
ok = false;
version = '';
bits = 0;
majorMinor = '';
if nargin < 1 || isempty(exe)
    return;
end
exe = char(exe);
if ~isfile(exe)
    return;
end
try
    cmd = sprintf(['"%s" -c "import sys, struct; ' ...
        'print(''.''.join(map(str, sys.version_info[:3])) + '' '' + ' ...
        'str(struct.calcsize(''P'') * 8))" 2>nul'], exe);
    [status, out] = system(cmd);
    if status ~= 0
        return;
    end
    lines = splitlines(strtrim(char(out)));
    if isempty(lines)
        return;
    end
    parts = strsplit(strtrim(lines{1}));
    if numel(parts) < 2
        return;
    end
    version = parts{1};
    bits = str2double(parts{2});
    v = strsplit(version, '.');
    if numel(v) >= 2
        majorMinor = [v{1} '.' v{2}];
    end
    ok = (bits == 64) && ~isempty(majorMinor);
catch
    ok = false;
end
end
