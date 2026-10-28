function z = xmltools( arg, out_file, varargin)
% XMLTOOLS - tools for managing xml data sets
%      - if arg is a string : arg is an XML file to convert into MATLAB struct
%      - if arg is a variable : it is a MATLAB struct to write into XML, to stdout if out_file is not given
% use :
%  z = xmltools('filename.xml'); read an xml file and store it into z
%  xmltools(z,'filename.xml'); write z into the file
%  xmltools(z,'get','tag-name'); returns only subset of z child which name is tag-name
%  xmltools(z,'get-attrib', 'attrib-name')
%  xmltools(z,'get','tag-name', 'attribs'|'value'|'child');
%
% project 'File parsing'
% title    'XML parsing'
% author  'Charles-Albert Lehalle'
% mailto  'charles.lehalle@miriadtech.com'
% version '2.5'
% date    'mar2003--sept2003'
% Compatibility entry point. Implementation: ce.io.neurosuite.xmlTools.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = arg; end
if nargin >= 2, ceArgs{end+1} = out_file; end
ceArgs = [ceArgs, varargin];
if nargout == 0
    ce.io.neurosuite.xmlTools(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.io.neurosuite.xmlTools(ceArgs{:});
    if nargout >= 1, z = ceOutputs{1}; end
end
end
