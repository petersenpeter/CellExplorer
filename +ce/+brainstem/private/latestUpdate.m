function [stamp,seconds] = latestUpdate(records)
%LATESTUPDATE The latest updated_at among BrainSTEM records.
% records is a cell array of records; an entry that is not a record ([], for one
% BrainSTEM does not have) is passed over. stamp is that time as BrainSTEM wrote
% it, '' when no record has one; seconds is its value (see instantOf), NaN then.
stamp = ''; seconds = NaN;
for index = 1:numel(records)
    value = textValue(records{index},'updated_at');
    moment = instantOf(value);
    if ~isnan(moment) && ~(moment <= seconds), stamp = value; seconds = moment; end
end
end
