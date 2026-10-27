function draft=importSessionCoordinates(draft,file,kilosort)
%IMPORTSESSIONCOORDINATES Read a coordinate candidate without mutating the caller.
    loaded=load(file);
    if kilosort
        channels=loaded.chanMap(:); n=draft.extracellular.nChannels;
        if ~isnumeric(channels) || any(~isfinite(channels) | channels<1 | channels>n | channels~=fix(channels)) || ...
                numel(unique(channels))~=numel(channels) || numel(loaded.xcoords)~=numel(channels) || numel(loaded.ycoords)~=numel(channels)
            error('ce:data:InvalidChannelMap','chanMap must contain unique 1-based physical channels with matching x/y coordinates.');
        end
        draft.extracellular.chanCoords.x=nan(n,1); draft.extracellular.chanCoords.y=nan(n,1);
        draft.extracellular.chanCoords.x(channels)=loaded.xcoords(:);
        draft.extracellular.chanCoords.y(channels)=loaded.ycoords(:);
        draft.extracellular.chanCoords.source=file;
    else
        draft.extracellular.chanCoords=loaded.chanCoords;
    end
end

