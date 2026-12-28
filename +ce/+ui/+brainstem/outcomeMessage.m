function message = outcomeMessage(result)
%OUTCOMEMESSAGE One-line account of an applied BrainSTEM synchronization.
copied = nnz(ismember({result.items.action},{'pull','merge'}));
parts = {};
if ~isempty(result.written), parts{end+1} = sprintf('%d BrainSTEM record(s) written',numel(result.written)); end
if copied > 0, parts{end+1} = sprintf('%d session field(s) updated from BrainSTEM',copied); end
if isempty(parts)
    if result.changed, parts = {'link to the BrainSTEM session stored'}; else, parts = {'nothing to change'}; end
end
message = ['BrainSTEM: ',strjoin(parts,', '),'.'];
end
