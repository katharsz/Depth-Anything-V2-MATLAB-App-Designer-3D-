function versions = depth_python_versions()
%DEPTH_PYTHON_VERSIONS Python major.minor versions handled by DepthApp.
%
%   The app ships 64-bit Python 3.8.10 (for MATLAB R2020b) and Python
%   3.10.11 (for R2022a and newer).  Other entries can be found on the
%   machine or installed with setup_python.bat <version>.
versions = {'3.8', '3.9', '3.10', '3.11', '3.12'};
end
