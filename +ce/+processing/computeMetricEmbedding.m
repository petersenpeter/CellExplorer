function tSNE_metrics = computeMetricEmbedding(X,preferences,subset,cellCount,progress)
%COMPUTEMETRICEMBEDDING Run the legacy tSNE, UMAP or PCA calculation without UI.
% subset contains positional rows, not UIDs. Formulas and RNG use are unchanged.
if nargin < 5, progress = @(fraction,message) []; end
        X(isnan(X) | isinf(X)) = 0;
        if preferences.filter == 1
            X1 = nan(cellCount,2);
            X = X(:,subset);
        end

        switch preferences.algorithm
            case 'tSNE'
                if strcmp(preferences.InitialY,'PCA space')
                    progress(0.1,'Calculating PCA init space...')
                    initPCA = pca(X,'NumComponents',2);
                    progress(0.2,'Calculating tSNE space...')
                    tSNE_metrics.plot = tsne(X','Standardize',preferences.standardize,'Distance',preferences.dDistanceMetric,'Exaggeration',preferences.exaggeration,'NumPCAComponents',preferences.NumPCAComponents,'Perplexity',preferences.Perplexity,'InitialY',initPCA,'LearnRate',preferences.LearnRate);
                else
                    progress(0.1,'Calculating tSNE space...')
                    tSNE_metrics.plot = tsne(X','Standardize',preferences.standardize,'Distance',preferences.dDistanceMetric,'Exaggeration',preferences.exaggeration,'NumPCAComponents',min(size(X,1),preferences.NumPCAComponents),'Perplexity',min(size(X,2),preferences.Perplexity),'LearnRate',preferences.LearnRate);
                end

            case 'UMAP'
                progress(0.1,'Calculating UMAP space...')
                tSNE_metrics.plot = run_umap(X','verbose','none','metric',preferences.dDistanceMetric,'n_neighbors',preferences.n_neighbors,'min_dist',preferences.min_dist); %
            case 'PCA'
                progress(0.1,'Calculating PCA space...')
                tSNE_metrics.plot = pca(X,'NumComponents',2); % ,'metric',tSNE_preferences.dDistanceMetric
        end
        tSNE_metrics.preferences = preferences;

        if preferences.filter == 1
            X1(subset,:) = tSNE_metrics.plot;
            tSNE_metrics.plot = X1;
        end

        if size(tSNE_metrics.plot,2)==1
            tSNE_metrics.plot = [tSNE_metrics.plot,tSNE_metrics.plot];
        end

end
