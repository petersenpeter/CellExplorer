function candidate=channelAssignmentCandidate(original,values,nChannels,nGroups)
%CHANNELASSIGNMENTCANDIDATE Parse channel/region assignments without side effects.
% Blank fields clear assignments; physical IDs and their entered order survive.
validateattributes(nChannels,{'numeric'},{'real','finite','scalar','integer','positive'});
validateattributes(nGroups,{'numeric'},{'real','finite','scalar','integer','nonnegative'});
candidate=original;
names={'channels','electrodeGroups'}; labels={'Channels','Electrode groups'};
bounds=[nChannels nGroups];
for k=1:2
    name=names{k}; if ~isfield(values,name), continue; end
    value=values.(name);
    % Multiline edit controls return either cellstr or a padded char matrix.
    if iscellstr(value), value=strjoin(value(:)',' '); end %#ok<ISCLSTR>
    if ischar(value) && size(value,1)>1, value=strjoin(cellstr(value)',' '); end
    if ischar(value) || isstring(value)
        value=ce.data.parseNumericText(value,labels{k},true);
    end
    if ~isnumeric(value) || ~isreal(value) || (~isempty(value) && ~isvector(value)) || ...
            any(~isfinite(value(:)) | value(:)<1 | value(:)>bounds(k) | value(:)~=fix(value(:))) || ...
            numel(unique(value))~=numel(value)
        error('ce:data:ChannelAssignment','%s: enter unique integer indices between 1 and %g.',labels{k},bounds(k));
    end
    candidate.(name)=reshape(value,1,[]);
end
end
