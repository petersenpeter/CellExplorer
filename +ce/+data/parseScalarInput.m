function value=parseScalarInput(text,field,minimum,maximum,integer)
%PARSESCALARINPUT Validate a single finite UI number before changing state.
value=ce.data.parseNumericText(text,field);
if ~isscalar(value) || value<minimum || value>maximum || (integer && value~=fix(value))
    error('ce:data:InvalidScalarInput','%s: enter a finite %snumber in [%g, %g].',field,integerText(integer),minimum,maximum);
end
end
function text=integerText(integer)
text=''; if integer, text='integer '; end
end
