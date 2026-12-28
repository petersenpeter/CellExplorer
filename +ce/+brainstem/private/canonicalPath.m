function file = canonicalPath(file)
%CANONICALPATH Absolute path without links or relative parts.
% Java does not follow MATLAB's current folder, so the path is made absolute first.
file = char(file);
if ~java.io.File(file).isAbsolute, file = fullfile(pwd,file); end
file = char(java.io.File(file).getCanonicalPath);
end
