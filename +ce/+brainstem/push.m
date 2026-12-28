function result = push(source,varargin)
%PUSH Send session metadata to BrainSTEM (one way). Dry run by default.
%   result = ce.brainstem.push(source,Name,Value)
% The session is the source: BrainSTEM records are created or updated from it and
% the session only receives the BrainSTEM identities. Fields changed only in
% BrainSTEM are left alone. See ce.brainstem.sync for source and options.
result = ce.brainstem.sync(source,varargin{:},'direction','push');
end
