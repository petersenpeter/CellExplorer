function result = pull(source,varargin)
%PULL Copy metadata from BrainSTEM into a session (one way). Dry run by default.
%   result = ce.integrations.brainstem.pull(source,Name,Value)
% BrainSTEM is the source: fields that differ take the BrainSTEM value, fields
% changed only in the session are left alone, and nothing is sent.
% See ce.integrations.brainstem.sync for source and options.
result = ce.integrations.brainstem.sync(source,varargin{:},'direction','pull');
end
