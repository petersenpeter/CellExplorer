function changes=neuroscopeDraftChanges(data,saved)
%NEUROSCOPEDRAFTCHANGES Compare scientific drafts only at save/transition boundaries.
changes=struct('session',false,'events',{{}},'metrics',false);
if isfield(data,'session')
    changes.session=~isfield(saved,'session') || ~isequaln(metadata(data.session),metadata(saved.session));
end
if isfield(data,'events')
    for name=fieldnames(data.events)'
        key=name{1};
        if ~isfield(saved,'events') || ~isfield(saved.events,key) || ...
                ~isequaln(eventData(data.events.(key)),eventData(saved.events.(key)))
            changes.events{end+1}=key;
        end
    end
end
if isfield(data,'cell_metrics')
    changes.metrics=~isfield(saved,'cell_metrics') || ~isequaln(data.cell_metrics,saved.cell_metrics);
end
end
function value=metadata(value)
if isfield(value,'neuroScope2'), value=rmfield(value,'neuroScope2'); end
end
function value=eventData(value)
for key={'flagged','added','added_intervals'}
    if isfield(value,key{1}) && isempty(value.(key{1})), value=rmfield(value,key{1}); end
end
end
