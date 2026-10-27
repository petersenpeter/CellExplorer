function validateStagePatch(patch,outputs,previous)
%VALIDATESTAGEPATCH A stage may only replace its declared scientific outputs.
% Empty containers are permitted only when merging them cannot erase data.
visit(patch,'');
    function visit(value,prefix)
        if ~isempty(prefix) && any(strcmp(outputs,prefix)), return; end
        if isstruct(value) && isscalar(value)
            fields=fieldnames(value);
            if isempty(fields) && ~isempty(prefix)
                old=ce.pipeline.outputSnapshot(previous,{prefix});
                if old.present && ~(isstruct(old.value) && isscalar(old.value))
                    error('ce:pipeline:UndeclaredOutput','Stage would erase undeclared field %s.',prefix);
                end
            end
            for k=1:numel(fields)
                name=fields{k}; path=name;
                if ~isempty(prefix), path=[prefix,'.',name]; end
                visit(value.(name),path);
            end
        else
            error('ce:pipeline:UndeclaredOutput','Stage returned undeclared output %s.',prefix);
        end
    end
end
