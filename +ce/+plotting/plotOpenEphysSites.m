function plotOpenEphysSites(item)
chanCoords=item.chanCoords; session=item.session; file1=item.file;
if item.version==1
        figure
        plot(chanCoords.x,chanCoords.y,'.k'), hold on
        site_cmap = hot(session.extracellular.nElectrodeGroups);
        for j = 1:session.extracellular.nElectrodeGroups
            x = session.extracellular.chanCoords.x(session.extracellular.electrodeGroups.channels{j});
            y = session.extracellular.chanCoords.y(session.extracellular.electrodeGroups.channels{j});
            plot(x,y,'s',MarkerFaceColor=site_cmap(j,:))
        end
        xlabel('X position (µm)'), ylabel('Y position (µm)'), title('Neuropixel site selection', file1)
        axis equal
else
        figure
        plot(chanCoords.x,chanCoords.y,'.k'), hold on
        site_cmap = hot(session.extracellular.nElectrodeGroups);
        for j = 1:session.extracellular.nElectrodeGroups
            x = session.extracellular.chanCoords.x(session.extracellular.electrodeGroups.channels{j});
            y = session.extracellular.chanCoords.y(session.extracellular.electrodeGroups.channels{j});
            plot(x,y,'s',MarkerFaceColor=site_cmap(j,:))
        end
        xlabel('X position (µm)'), ylabel('Y position (µm)'), title(['Neuropixel site selection: ', file1]) % Fixed title to show filename
        axis equal
end
end
