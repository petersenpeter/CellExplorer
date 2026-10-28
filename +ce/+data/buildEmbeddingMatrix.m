function X = buildEmbeddingMatrix(cell_metrics,selectedFields)
%BUILDEMBEDDINGMATRIX Assemble selected metric rows in the legacy order.
% Scalar fields precede dotted struct fields; columns are session-local cell rows.
        regularFields = find(~contains(selectedFields,'.'));
        X = cell2mat(cellfun(@(X) cell_metrics.(X),selectedFields(regularFields),'UniformOutput',false));

        structFields = find(contains(selectedFields,'.'));
        if ~isempty(structFields)
            for i = 1:length(structFields)
                newStr = split(selectedFields{structFields(i)},'.');
                X = [X;cell_metrics.(newStr{1}).(newStr{2})];
            end
        end

end
