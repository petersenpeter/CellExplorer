function [summary,file]=recordingSummaryCache(directory,identity,summary)
%RECORDINGSUMMARYCACHE Load or atomically replace a derived personal cache.
file=fullfile(directory,[ce.pipeline.fingerprint(identity),'.mat']);
if nargin<3
    summary=[]; if ~isfile(file), return; end
    stored=load(file,'summary','digest');
    assert(isfield(stored,'summary') && isfield(stored,'digest') && ...
        isstruct(stored.summary) && isscalar(stored.summary) && ...
        all(isfield(stored.summary,{'identity','levels','invalidCount'})) && ...
        isequal(stored.summary.identity,identity) && ...
        strcmp(stored.digest,ce.pipeline.fingerprint(stored.summary)), ...
        'ce:overview:InvalidCache','Summary cache is invalid; use Rebuild.');
    summary=stored.summary;
    checkSource(identity);
else
    assert(isequal(summary.identity,identity),'ce:overview:InvalidCache','Summary identity mismatch.');
    checkSource(identity);
    if ~isfolder(directory), [ok,message]=mkdir(directory); assert(ok,'ce:overview:CacheDirectory','%s',message); end
    ce.io.writeMat(file,struct('summary',summary,'digest',ce.pipeline.fingerprint(summary)));
end
end

function checkSource(id)
assert(isequal(id,ce.io.recordingSummaryIdentity(id.file,id.channels,id.precision,id.sr,id.gain)), ...
    'ce:overview:SourceChanged','Recording changed; rebuild its summary.');
end
