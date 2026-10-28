function drops_pos = ce_raincloud_plot(X, varargin)
% ---------------------------- INPUT ----------------------------
    %
    % X - vector of data to be plotted, required.
    %
    % --------------------- OPTIONAL ARGUMENTS ----------------------
    %
    % color             - color vector for rainclouds (default gray, i.e. = [.5 .5 .5])
    % band_width        - band_width of smoothing kernel (default = 1)
    % density_type      - choice of density algo ('ks' or 'rath'). Default = 'ks'
    % box_on            - logical to turn box plots on/off (default = 0)
    % box_dodge         - logical to turn on/off box plot dodging (default = 0)
    % box_dodge_amount  - mutiplicative value to increase dodge amount (default = 0)
    % alpha             - scalar positive value to increase cloud alpha (defalut = 1)
    % dot_dodge_amount  - scalar value to increase dot dodge amounts (defalut =0.6)
    % box_col_match     - logical to set it so that boxes match the colour of clouds (default = 0)
    % line_width        - scalar value to set global line width (default = 2)
    % lwr_bnd           - mutiplicative value to increase spacing at bottom of plot(default = 1)
    % bxcl              - color of box outline
    % bxfacecl          - color of box face
    %
    % ---------------------------- OUTPUT ----------------------------
    % h - figure handle to change more stuff
    % u - parameter from kernel density estimate
    %
    % ------------------------ EXAMPLE USAGE -------------------------
    %
    % h = raincloud('X', myData, 'box_on', 1, 'color', [0.5 0.5 0.5])

    %% check all the inputs and if they do not exist then revert to default settings
    % input parsing settings
% Compatibility entry point. Implementation: ce.plotting.plotRaincloud.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = X; end
ceArgs = [ceArgs, varargin];
if nargout == 0
    ce.plotting.plotRaincloud(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.plotting.plotRaincloud(ceArgs{:});
    if nargout >= 1, drops_pos = ceOutputs{1}; end
end
end
