function PCA_features = importNeurosuiteFeatures(spikes,session,timeRestriction)
PCA_features = ce.io.neurosuite.readFeatures(spikes,session,timeRestriction);
ce.plotting.plotNeurosuiteFeatures(PCA_features);
end
