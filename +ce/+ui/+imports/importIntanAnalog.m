function data_out = importIntanAnalog(varargin)
%IMPORTINTANANALOG Preserve the legacy plotting/saving workflow around pure IO.
[data_out,context] = ce.io.intan.readAnalog(varargin{:});
ce.plotting.plotIntanAnalog(data_out,context.processing);
if context.parameters.saveMat
    ce.io.saveStruct(data_out,context.containerType,'session',context.session,'dataName',context.dataName);
end
if context.plotOn
    figure; plot(data_out.timestamps,data_out.data), axis tight
    xlabel('Time'), ylabel(context.dataName)
end
end
