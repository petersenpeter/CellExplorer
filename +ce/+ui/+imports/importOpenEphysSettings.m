function session = importOpenEphysSettings(file1,session,varargin)
[session,plots] = ce.io.openephys.importSettings(file1,session,varargin{:});
for index=1:numel(plots), ce.plotting.plotOpenEphysSites(plots{index}); end
end
