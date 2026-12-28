function tests = testGenerateChanCoords
%TESTGENERATECHANCOORDS Channel coordinates from the probe of a session, without files.
% A probe chosen from the BrainSTEM catalog has every field, empty where BrainSTEM
% has no value, and can name a layout that is not drawn.
tests = functiontests(localfunctions);
end

function setup(t)
t.TestData.warning = warning('off','generateChanCoords:layout');
end

function teardown(t)
warning(t.TestData.warning);
end

function testWhatTheProbeDoesNotSayIsTheDefault(t)
session = twoShanks(struct('probe','A','layout','linear','shankSpacing',[],'verticalSpacing',[]));
coords = quiet(session);
verifyEqual(t,{coords.layout,coords.shankSpacing,coords.verticalSpacing},{'linear',200,20});
verifyEqual(t,coords.x,[0 0 0 200 200 200]'); verifyTrue(t,all(isfinite(coords.y)));
% What it does say is used, as a number or as text.
coords = quiet(twoShanks(struct('probe','A','layout','Linear','shankSpacing',250,'verticalSpacing','9.3')));
verifyEqual(t,{coords.layout,coords.shankSpacing,coords.verticalSpacing},{'linear',250,9.3});
% A probe that says nothing but its name
coords = quiet(twoShanks(struct('probe','A')));
verifyEqual(t,{coords.layout,coords.shankSpacing,coords.verticalSpacing},{'poly2',200,20});
end

function testALayoutThatIsNotDrawnGivesTheDefaultLayoutWithAWarning(t)
session = twoShanks(struct('probe','T','layout','tetrode','shankSpacing',[],'verticalSpacing',[]));
warning('on','generateChanCoords:layout');
coords = verifyWarning(t,@() quiet(session),'generateChanCoords:layout');
verifyEqual(t,coords.layout,'poly2'); verifySize(t,coords.x,[6 1]);
end

function testEveryProbeOfTheCatalogGivesCoordinates(t)
root = fileparts(fileparts(mfilename('fullpath')));
stored = load(fullfile(root,'+ce','+brainstem','catalogSnapshot.mat'),'catalog');
probes = stored.catalog.probes;
verifyGreaterThan(t,numel(probes),100);
failed = {};
for index = 1:numel(probes)
    try
        coords = quiet(twoShanks(probes{index}));
        assert(isequal(size(coords.x),[6 1]) && isequal(size(coords.y),[6 1]) && all(isfinite([coords.x;coords.y])));
    catch exception
        failed{end+1} = sprintf('%s: %s',probes{index}.probe,exception.message); %#ok<AGROW>
    end
end
verifyEmpty(t,failed);
end

% ---------------------------------------------------------------------------

function session = twoShanks(probe)
session.extracellular = struct('nElectrodeGroups',2,'electrodeGroups',struct('channels',{{[1 2 3],[4 5 6]}}));
session.animal.probeImplants = {probe};
end

function coords = quiet(session)
[~,coords] = evalc('generateChanCoords(session)');
end
