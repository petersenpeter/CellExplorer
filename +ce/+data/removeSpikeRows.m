function spikes = removeSpikeRows(UIDsToRemove,spikes)
    % Function to remove cells from the structure. toRemove is the INDEX of the UID in spikes.UID
    % Functionaloty taken from Buzcode but altered to include all fields.

    fields2clean = fieldnames(spikes);
    for i = 1:numel(fields2clean)
        if (iscell(spikes.(fields2clean{i})) || isnumeric(spikes.(fields2clean{i}))) && numel(spikes.(fields2clean{i})) == spikes.numcells
            % Cleaning only cell array- and numeric fields
            spikes.(fields2clean{i})(UIDsToRemove) = [];
        end
    end
    if ~isfield(spikes,'numcells_orig')
        spikes.numcells_orig = spikes.numcells;
    end
    spikes.numcells = sum(~UIDsToRemove);
end
