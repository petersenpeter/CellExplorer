function trackGoogleAnalytics(appName,appVersion,varargin)

% Compatibility entry point. Implementation: ce.integrations.trackUsage.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = appName; end
if nargin >= 2, ceArgs{end+1} = appVersion; end
ceArgs = [ceArgs, varargin];
ce.integrations.trackUsage(ceArgs{:});
end
