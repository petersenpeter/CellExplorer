function plotNeurosuiteFeatures(data)
isolationDistance=data.isolationDistance; lRatio=data.lRatio;
figure, subplot(2,1,1)
histogram(isolationDistance,[2:2:100]),xlabel('Isolation distance'), ylabel('Count'), hold on, gridxy(25)
subplot(2,1,2)
histogram(lRatio,[0:0.2:5]),xlabel('L ratio'), ylabel('Count'), hold on, gridxy(0.5)
