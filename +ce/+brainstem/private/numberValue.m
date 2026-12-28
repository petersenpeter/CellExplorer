function value = numberValue(container,name)
%NUMBERVALUE Field as one finite real double; [] when absent or not such a number.
value = [];
if ~isstruct(container) || ~isscalar(container) || ~isfield(container,name), return; end
raw = container.(name);
if (isnumeric(raw) || islogical(raw)) && isscalar(raw) && isreal(raw) && isfinite(double(raw))
    value = double(raw);
end
end
