function [values,hash]=readViewerPreferences(file,legacy,defaults,keys)
%READVIEWERPREFERENCES Personal settings override legacy session hints.
% Only known, well-shaped settings are accepted. Legacy metadata is not changed.
values=defaults; hash=''; source=legacy;
if isfile(file)
    hash=ce.pipeline.fileFingerprint(file); loaded=load(file,'preferences');
    ce.curation.verifyFileRevision(file,hash);
    if ~isfield(loaded,'preferences') || ~isstruct(loaded.preferences) || ~isscalar(loaded.preferences)
        error('ce:ui:InvalidPreferences','Viewer preferences must be a scalar structure.');
    end
    source=loaded.preferences;
end
if ~isstruct(source) || ~isscalar(source), return; end
for field=keys
    key=field{1}; if ~isfield(source,key) || ~isfield(defaults,key), continue; end
    value=source.(key); reference=defaults.(key);
    valid=false;
    if isnumeric(reference) || islogical(reference)
        valid=(isnumeric(value) || islogical(value)) && isreal(value) && ...
            isequal(size(value),size(reference)) && all(isfinite(value(:)));
        if valid && islogical(reference), valid=all(ismember(value(:),[0 1])); value=logical(value); end
    elseif ischar(reference)
        valid=ischar(value) && isrow(value) && isvarname(value) && exist(value,'file')~=0;
    end
    if valid
        switch key
            case 'windowDuration', valid=value>=.001 && value<=100;
            case 't0', valid=value>=0;
            case 'scalingFactor', valid=value>0;
            case 'plotStyle', valid=ismember(value,1:6);
            case 'greyScaleTraces', valid=ismember(value,1:4);
            case {'colors','background','textBackground','primaryColor'}, valid=all(value(:)>=0 & value(:)<=1);
        end
    end
    if valid, values.(key)=value; end
end
end
