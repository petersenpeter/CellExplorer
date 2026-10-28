function optitrack = importOptitrack(varargin)
[optitrack,context] = ce.io.readOptitrack(varargin{:});
parameters=context.parameters; session=context.session; basepath=context.basepath;
basename=context.basename; dataName=context.dataName;
position3D=[optitrack.position.x;optitrack.position.y;optitrack.position.z]'; animal_speed=optitrack.speed;
% Saving data
if parameters.saveMat
    ce.io.saveStruct(optitrack,'behavior','dataName',dataName,'session',session,'basepath',basepath,'basename',basename);
end

% Plotting
if parameters.plotFig
    fig1 = figure;
    subplot(1,2,1)
    % plot3(position3D(:,1),position3D(:,2),position3D(:,3)), title('Position'), xlabel('X (cm)'), ylabel('Y (cm)'), zlabel('Z (cm)'),axis tight, view(2), hold on
    plot3(position3D(:,1),position3D(:,2),position3D(:,3)), title('Position'), xlabel('X (cm)'), ylabel('Y (cm)'), zlabel('Z (cm)'),axis tight, hold on
    subplot(1,2,2)
    plot3(position3D(:,1),position3D(:,2),animal_speed), hold on
    xlabel('X (cm)'), ylabel('Y (cm)'),zlabel('Speed (cm/s)'), axis tight

    % Saving a summary figure for all cells
    if parameters.saveFig
        timestamp = datestr(now, '_dd-mm-yyyy_HH.MM.SS');
        ce.plotting.saveFigure(fig1,basepath,[basename, '.',dataName,'.behavior' timestamp])
        disp(['loadOptitrack: Summary figure saved to ', fullfile(basepath, 'SummaryFigures', [basename, '.', dataName, '.behavior', timestamp]),'.png'])
    end
end
