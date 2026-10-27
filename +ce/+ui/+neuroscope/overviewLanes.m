function lanes=overviewLanes(events,states,stateColormap)
%OVERVIEWLANES Describe already-loaded annotations without changing their data.
% Events is a struct of visible datasets; states is the selected state dataset.
if nargin<3, stateColormap=@lines; end
lanes=struct('Name',{},'Intervals',{},'Targets',{},'Color',{});
for key=fieldnames(events)'
    name=key{1}; value=events.(name);
    if ~isstruct(value) || ~isscalar(value), continue; end
    intervals=zeros(0,2); targets=zeros(0,1);
    if isfield(value,'timestamps'), intervals=asIntervals(value.timestamps); end
    for field={'time','peaks'}
        if isfield(value,field{1}) && numericVector(value.(field{1}))
            targets=double(value.(field{1})(:)); break
        end
    end
    if isempty(intervals), intervals=[targets targets]; end
    if numel(targets)~=size(intervals,1), targets=intervals(:,1); end
    append(['Events: ',name],intervals,targets,[.12 .4 .72]);
    added=zeros(0,2);
    if isfield(value,'added'), added=asIntervals(value.added(:)); end
    if isfield(value,'added_intervals'), added=[added;asIntervals(value.added_intervals)]; end
    append(['Added: ',name],added,added(:,1),[.05 .6 .5]);
    if isfield(value,'flagged') && numericVector(value.flagged)
        indices=double(value.flagged(:));
        indices=unique(indices(isfinite(indices) & indices>=1 & indices<=size(intervals,1) & indices==fix(indices)));
        append(['Flags: ',name],intervals(indices,:),targets(indices),[.75 .15 .5]);
    end
end
if isstruct(states) && isscalar(states)
    if isfield(states,'ints'), states=states.ints; end
    if isstruct(states) && isscalar(states)
        allNames=fieldnames(states);
        names=setdiff(allNames,{'idx','processinginfo','detectorinfo'},'stable');
        colors=feval(stateColormap,numel(allNames));
        [~,colorIndex]=ismember(names,allNames);
        for k=1:numel(names)
            values=states.(names{k});
            % State durations must be explicit. Do not invent intervals from idx.
            if isnumeric(values) && isreal(values) && ismatrix(values) && size(values,2)==2
                append(['State: ',names{k}],double(values),double(values(:,1)),colors(colorIndex(k),:));
            end
        end
    end
end
    function append(name,intervals,targets,color)
        if isempty(intervals), return; end
        lanes(end+1)=struct('Name',name,'Intervals',intervals,'Targets',targets,'Color',color);
    end
end

function result=asIntervals(values)
result=zeros(0,2);
if ~isnumeric(values) || ~isreal(values) || ~ismatrix(values) || isempty(values), return; end
if size(values,2)==2
    result=double(values);
elseif isvector(values)
    result=double([values(:) values(:)]);
end
end

function yes=numericVector(value)
yes=isnumeric(value) && isreal(value) && (isvector(value) || isempty(value));
end
