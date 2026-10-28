function session = determineProbeSpacing(session)
% Loads verticalSpacing and layout from session struct
%     VerticalSpacing = session.extracellular.chanCoords.verticalSpacing;
%     layout = session.extracellular.chanCoords.layout;
% else
% If no probesVerticalSpacing or probesLayout is given, it will try to load the information from the database
% Compatibility entry point. Implementation: ce.data.determineProbeSpacing.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = session; end
if nargout == 0
    ce.data.determineProbeSpacing(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.data.determineProbeSpacing(ceArgs{:});
    if nargout >= 1, session = ceOutputs{1}; end
end
end
