function plotIntanAnalog(data,processing)
%PLOTINTANANALOG Render the legacy processed-analog summary.
figure;
if strcmp(processing,'wheel_position')
    subplot(2,1,1); plot(data.timestamps,data.position,'.k');
    ylabel('Position (rad)'), title('Running wheel'), axis tight
    subplot(2,1,2); plot(data.timestamps,data.velocity);
    ylabel('Velocity (cm/s)'), xlabel('Time (s)'), axis tight
else
    if ismember(processing,{'accelerometer','thermocouple','thermistor_10000','thermistor_18010','thermistor_20210'})
        plot(data.timestamps,data.data,'-k');
        if strcmp(processing,'accelerometer'), ylabel('Accelerometer'); else, ylabel('Temperature'); end
    else
        plot(data.timestamps,data.data); ylabel('Voltage');
    end
    xlabel('Time (s)'), axis tight
end
end
