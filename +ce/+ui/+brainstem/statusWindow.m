function status = statusWindow(name)
%STATUSWINDOW Small progress window for the steps of a BrainSTEM synchronization.
%   status = ce.ui.brainstem.statusWindow(name)
%   status.show(text)   show the window with this line, or update it
%   status.hide()       remove the window; the next show starts over
%
% The number of requests a synchronization needs is not known in advance, so the
% bar moves a little with every step rather than toward a fixed total. The window
% is information only: closing it stops nothing, and a display problem never
% stops a synchronization. It is removed before any question or review is shown.
window = []; steps = 0;
status = struct('show',@show,'hide',@hide);

    function show(text)
        try
            steps = steps + 1;
            fraction = 1 - 0.88^steps;
            if isempty(window) || ~isgraphics(window)
                window = waitbar(fraction,text,'Name',name,'Tag','ceBrainstemStatus');
                % Names of sessions and records are shown as they are, not as TeX
                set(findall(window,'Type','text'),'Interpreter','none');
            else
                waitbar(fraction,window,text);
            end
            set(window,'UserData',text);
            drawnow nocallbacks
        catch
            % Never in the way of the synchronization itself
        end
    end

    function hide()
        try
            if ~isempty(window) && isgraphics(window), delete(window); end
        catch
        end
        window = []; steps = 0;
    end
end
