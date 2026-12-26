function minutes = serverPause(url,outcome)
%SERVERPAUSE Leave a BrainSTEM server alone for ten minutes after it could not be reached.
% The client waits 30 s for a server that does not answer. Without this, every
% unattended call of a processing run would wait that long again.
%
%   minutes = serverPause(url)     minutes left before url is tried again; 0 when it may be asked
%   serverPause(url,exception)     note a failed request, when it failed to reach the server
%                                  (refused, unknown host, timed out). A server that answered
%                                  with an error is not paused.
%   serverPause(url,[])            note that the server answered
persistent failures
if isempty(failures), failures = containers.Map('KeyType','char','ValueType','double'); end
minutes = 0; url = char(url);
if nargin > 1
    if isempty(outcome)
        if failures.isKey(url), failures.remove(url); end
    elseif ~isempty(regexpi(outcome.message, ...
            'error connecting to|could not access server|could not connect|timed out|not responding|could not resolve|unknown host','once'))
        failures(url) = now; %#ok<TNOW1>
    end
    return
end
if failures.isKey(url)
    minutes = 10 - (now - failures(url))*24*60; %#ok<TNOW1>
    if minutes <= 0, minutes = 0; failures.remove(url); end
end
end
