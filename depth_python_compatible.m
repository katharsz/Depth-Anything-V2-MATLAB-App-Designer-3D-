function [tf, allowed, release] = depth_python_compatible(majorMinor)
%DEPTH_PYTHON_COMPATIBLE Check a Python version against this MATLAB release.
%
%   [tf, allowed, release] = depth_python_compatible('3.10')
%   Returns whether majorMinor is supported by MATLAB's Python interface
%   in the running release, plus the supported minor versions and the
%   release name.  Values are intentionally conservative for older
%   releases.  The table is based on MathWorks' Python compatibility list.
release = version('-release');
switch release
    case {'2017b', '2018a', '2018b', '2019a', '2019b'}
        allowed = {};
    case {'2020a', '2020b', '2021a'}
        allowed = {'3.8'};
    case {'2021b'}
        allowed = {'3.8', '3.9'};
    case {'2022a', '2022b'}
        allowed = {'3.8', '3.9', '3.10'};
    case {'2023a'}
        allowed = {'3.8', '3.9', '3.10', '3.11'};
    case {'2023b', '2024a'}
        allowed = {'3.9', '3.10', '3.11'};
    case {'2024b'}
        allowed = {'3.9', '3.10', '3.11', '3.12'};
    case {'2025a', '2025b'}
        allowed = {'3.10', '3.11', '3.12', '3.13'};
    case {'2026a', '2026b'}
        allowed = {'3.10', '3.11', '3.12', '3.13', '3.14'};
    otherwise
        allowed = depth_python_versions();
end
if nargin < 1 || isempty(majorMinor)
    tf = false;
    return;
end
tf = any(strcmp(char(majorMinor), allowed));
end
