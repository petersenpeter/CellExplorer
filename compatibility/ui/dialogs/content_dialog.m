function content = content_dialog(content)
% This generates a dialog that presents a variable set of inputs to functions.
    % Please see content_dialog_example for an example of how to use this function.
    %
    % Input:
    %    content: a struct with fields:
    %       .title: dialog title
    %       .columns: 1 or 2 columns of fields
    %       .field_names: name of the variables/fields
    %       .field_title: Titles shown above the fields
    %       .field_tooltip: tooltip for field
    %       .field_style: popupmenu, edit, checkbox, radiobutton, togglebutton, listbox
    %       .field_default: default values
    %       .format: char, numeric, logical (boolean)
    %       .field_options: options for popupmenus
    %       .field_required: field required?
    %       .continue: how the dialog was closed
    %
    % Output:
    %   content.output : cell-arraay field with values
    %
    % Part of CellExplorer
    % by Peter Petersen
% Compatibility entry point. Implementation: ce.ui.dialogs.editContent.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = content; end
if nargout == 0
    ce.ui.dialogs.editContent(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.ui.dialogs.editContent(ceArgs{:});
    if nargout >= 1, content = ceOutputs{1}; end
end
end
