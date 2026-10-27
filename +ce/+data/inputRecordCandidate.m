function candidate=inputRecordCandidate(original,values,session)
%INPUTRECORDCANDIDATE Validate input channels against their own stream, not ephys.
candidate=original;
for field={'inputType','equipment','description'}
    key=field{1}; if ~isfield(values,key), continue; end
    value=values.(key); if isstring(value) && isscalar(value), value=char(value); end
    assert(ischar(value) && (isempty(value) || isrow(value)), ...
        'ce:data:InputText','%s must be text.',key);
    candidate.(key)=value;
end
if isfield(values,'channels')
    value=values.channels;
else
    value=[]; if isfield(candidate,'channels'), value=candidate.channels; end
end
bound=flintmax;
if isfield(candidate,'inputType')
    type=candidate.inputType;
    if strcmp(type,'dat') && isfield(session,'extracellular') && isfield(session.extracellular,'nChannels')
        bound=session.extracellular.nChannels;
    elseif isfield(session,'timeSeries') && isfield(session.timeSeries,type) && isfield(session.timeSeries.(type),'nChannels') && ~isempty(session.timeSeries.(type).nChannels)
        bound=session.timeSeries.(type).nChannels;
    end
end
assignment=ce.data.channelAssignmentCandidate(struct,struct('channels',value),bound,0);
candidate.channels=assignment.channels;
end
