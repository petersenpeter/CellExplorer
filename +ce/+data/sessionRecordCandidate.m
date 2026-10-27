function candidate=sessionRecordCandidate(kind,original,values,context)
%SESSIONRECORDCANDIDATE Validated editor records; no UI or file side effects.
% Dialogs supply all displayed fields; table edits supply just the changed field.
% Unspecified/custom fields survive. Empty optional values explicitly clear them.
if nargin<4, context=struct; end
switch kind
    case 'epoch'
        text={'name','behavioralParadigm','environment','manipulation','stimulus','stimuli','notes'};
        required={'name'}; numeric={'startTime','stopTime'}; integer=[false false]; positive=[false false];
    case 'tracking'
        text={'filenames','equipment','type','notes'}; required={'filenames'};
        numeric={'framerate','epoch'}; integer=[false true]; positive=[true true];
    case 'sorting'
        text={'method','format','relativePath','spikeSorter','notes'}; required={'method','format'};
        numeric={}; integer=[]; positive=[];
    case 'timeSeries'
        text={'fileName','precision','equipment'}; required={};
        numeric={'nChannels','sr','nSamples','leastSignificantBit'};
        integer=[true false true false]; positive=[true true false false];
    otherwise
        error('ce:data:SessionRecordKind','Unknown session record kind: %s.',kind);
end
candidate=original;
for key=fieldnames(values)'
    name=key{1}; value=values.(name);
    index=find(strcmp(numeric,name),1);
    if ismember(name,text)
        if isstring(value) && isscalar(value), value=char(value); end
        if ~ischar(value) || (~isempty(value) && ~isrow(value))
            error('ce:data:SessionRecordText','%s: enter a single text value.',name);
        end
        if ismember(name,required) && isempty(strtrim(value))
            error('ce:data:SessionRecordRequired','%s is required.',name);
        end
        if strcmp(name,'precision') && ~isempty(value)
            ce.io.binaryPrecision(value);
        end
    elseif ~isempty(index)
        if ischar(value) || isstring(value), value=ce.data.parseNumericText(value,name,true); end
        if ~isnumeric(value) || ~isreal(value) || (~isempty(value) && ...
                (~isscalar(value) || ~isfinite(value) || value<0 || ...
                (positive(index) && value==0) || (integer(index) && value~=fix(value))))
            error('ce:data:SessionRecordNumber','%s: enter a finite scalar in the valid range, or leave empty.',name);
        end
        if strcmp(name,'epoch') && ~isempty(value) && value>context.nEpochs
            error('ce:data:SessionRecordEpoch','Select an existing epoch or leave it unassigned.');
        end
    elseif strcmp(kind,'sorting') && strcmp(name,'channels')
        assignment=ce.data.channelAssignmentCandidate(struct,struct('channels',value),context.nChannels,0);
        value=assignment.channels;
    elseif strcmp(kind,'sorting') && ismember(name,{'cellMetrics','manuallyCurated'})
        if ~(isnumeric(value) || islogical(value)) || ~isreal(value) || ~isscalar(value) || ~ismember(value,[0 1])
            error('ce:data:SessionRecordBoolean','%s must be true or false.',name);
        end
    else
        error('ce:data:SessionRecordField','Unsupported %s field: %s.',kind,name);
    end
    candidate.(name)=value;
end
if strcmp(kind,'epoch') && any(isfield(values,{'startTime','stopTime'})) && ...
        all(isfield(candidate,{'startTime','stopTime'})) && ...
        ~isempty(candidate.startTime) && ~isempty(candidate.stopTime)
    a=candidate.startTime; b=candidate.stopTime;
    if ~isnumeric(a) || ~isnumeric(b) || ~isreal(a) || ~isreal(b) || ...
            ~isscalar(a) || ~isscalar(b) || ~isfinite(a) || ~isfinite(b) || a<0 || b<=a
        error('ce:data:SessionRecordInterval','Epoch times must satisfy 0 <= startTime < stopTime.');
    end
end
end
