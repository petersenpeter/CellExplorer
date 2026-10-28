function tests = testMigrationContracts
tests = functiontests(localfunctions);
end

function testCanonicalMetricsAndBothCompatibilityLayers(testCase)
values = [1 2 4];
verifyEqual(testCase,ce.metrics.computeGini(values),calc_gini(values));
verifyEqual(testCase,ce.metrics.computeGini(values),ce.metrics.calc_gini(values));
verifyEqual(testCase,ce.metrics.spatial.computeSplitterDegree([1 0],[0 1]),1);
times = {[0 .01 .03 .07],[0 .02 .06]};
expected = calc_logISIs(times,'showFigures',false);
verifyEqual(testCase,ce.metrics.computeLogIsi(times,'showFigures',false),expected);
verifyEqual(testCase,ce.metrics.calc_logISIs(times,'showFigures',false),expected);
verifyEqual(testCase,nargin('generateMetricsList'),3);
verifyEqual(testCase,nargout('generateMetricsList'),2);
verifyEqual(testCase,nargin('IsolationDistance'),3);
verifyEqual(testCase,nargout('L_Ratio'),3);
end

function testChannelQueriesPreservePhysicalIndices(testCase)
session.extracellular.electrodeGroups.channels = {[4 1],[7 3]};
session.channelTags.Bad = struct('channels',[7 2],'electrodeGroups',1);
verifyEqual(testCase,ce.data.getBadChannels(session),[1 2 4 7]);
verifyEqual(testCase,get_bad_channels(session),[1 2 4 7]);
verifyEqual(testCase,ce.data.getChannelsWithTag(session,'Bad'),[1 2 4 7]);
verifyEmpty(testCase,ce.data.getChannelsWithTag(session,'absent'));
verifyEmpty(testCase,ce.data.getBadChannels(struct()));
end

function testSpikeIndicesRetainTimeAndUnitOrder(testCase)
times = {[.4;.8],[.1;.4;.9]};
expected = [.1 2;.4 1;.4 2;.8 1;.9 2];
verifyEqual(testCase,ce.processing.buildSpikeIndices(times),expected);
verifyEqual(testCase,generateSpinDices(times),expected);
end

function testMetricListOptionalArgumentAndLabels(testCase)
metrics = struct('cellID',[1 2],'UID',[9 7],'firingRate',[3 4],'labels',{{'a','b'}});
[names,indices] = ce.data.listMetrics(metrics,'double');
verifyEqual(testCase,names,{'UID';'cellID';'firingRate'});
verifyEmpty(testCase,indices);
[legacyNames,legacyIndices] = generateMetricsList(metrics,'double',{'firingRate'});
[names,indices] = ce.data.listMetrics(metrics,'double',{'firingRate'});
verifyEqual(testCase,names,legacyNames);
verifyEqual(testCase,indices,legacyIndices);
verifyEqual(testCase,names{1},'firingRate');
verifyEqual(testCase,ce.data.getMetricLabels({'firingRate'}),metrics_labels({'firingRate'}));
end

function testSingleAndBatchQualityContractsStayDistinct(testCase)
% Single-cluster variant uses supplied squared distances and retains its
% majority-cluster median behavior. The batch variant returns zero in that case.
features = [0;1;2;3;10;20];
members = 1:4;
distances = [0;1;2;3;25;100];
verifyEqual(testCase,ce.metrics.quality.computeIsolationDistance(features,members,distances),62.5);
verifyEqual(testCase,IsolationDistance(features,members,distances),62.5);
[batch,accepted] = ce.metrics.quality.computeIsolationDistances(features,[1;1;1;1;2;2],1);
verifyEqual(testCase,batch,0);
verifyFalse(testCase,accepted);
[a,b] = calc_IsolationDistance(features,[1;1;1;1;2;2],1);
[c,d] = IsolationDistance_calc(features,[1;1;1;1;2;2],1);
verifyEqual(testCase,{a,b},{batch,accepted});
verifyEqual(testCase,{c,d},{batch,accepted});
[l,ratio,df] = ce.metrics.quality.computeLRatio(features,1:2,distances);
verifyEqual(testCase,df,1);
verifyEqual(testCase,ratio,l/2);
[oldL,oldRatio,oldDf] = L_Ratio(features,1:2,distances);
verifyEqual(testCase,[l ratio df],[oldL oldRatio oldDf]);
end

function testStageFingerprintsNameCanonicalImplementations(testCase)
definition = ce.pipeline.stageDefinition('other_metrics');
verifyTrue(testCase,ismember('ce.metrics.computeGini',definition.dependencies));
verifyFalse(testCase,ismember('ce.metrics.calc_gini',definition.dependencies));
definition = ce.pipeline.stageDefinition('waveform_shape');
verifyTrue(testCase,ismember('ce.metrics.computeWaveformMetrics',definition.dependencies));
verifyTrue(testCase,ismember('ce.data.getBadChannels',definition.dependencies));
end
