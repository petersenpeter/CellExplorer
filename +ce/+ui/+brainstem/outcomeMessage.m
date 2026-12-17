function message = outcomeMessage(result)
%OUTCOMEMESSAGE One-line account of an applied BrainSTEM synchronization.
copied = nnz(strcmp({result.items.action},'pull'));
parts = {};
if ~isempty(result.written), parts{end+1} = sprintf('%d BrainSTEM record(s) written',numel(result.written)); end
if copied > 0, parts{end+1} = sprintf('%d field(s) copied to the session',copied); end
if isempty(parts)
    if result.changed, parts = {'link to the BrainSTEM session stored'}; else, parts = {'nothing to change'}; end
end
message = ['BrainSTEM: ',strjoin(parts,', '),'.'];
end
