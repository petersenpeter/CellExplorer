function result = push(source,varargin)
%PUSH Send session metadata to BrainSTEM (one way). Dry run by default.
%   result = ce.integrations.brainstem.push(source,Name,Value)
% The session is the source: BrainSTEM records are created or updated from it and
% the session only receives the BrainSTEM identities. Fields changed only in
% BrainSTEM are left alone. See ce.integrations.brainstem.sync for source and options.
result = ce.integrations.brainstem.sync(source,varargin{:},'direction','push');
end
