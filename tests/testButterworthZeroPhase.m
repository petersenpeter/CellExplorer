function tests=testButterworthZeroPhase
tests=functiontests(localfunctions);
end
function testEquivalentTransferFunction(t)
time=(0:3999)'/1000; x=sin(2*pi*8*time)+.3*sin(2*pi*100*time);
for spec={{.2,'low'},{.2,'high'},{[.05 .3],'bandpass'}}
    s=spec{1}; [b,a]=butter(3,s{1},s{2}); expected=filtfilt(b,a,x);
    actual=ce.processing.butterworthZeroPhase(x,3,s{1},s{2});
    % Same steady-state response; SOS filtfilt initializes each section at
    % the endpoints, so do not claim equivalence of finite-window transients.
    verifyEqual(t,actual(501:end-500),expected(501:end-500),'AbsTol',1e-10);
end
end
function testThetaAtRawSamplingRates(t)
for sr=[10000 20000 30000]
    time=(0:sr*4-1)'/sr; x=sin(2*pi*8*time)+sin(2*pi*100*time);
    actual=ce.processing.butterworthZeroPhase(x,3,[4 12]/(sr/2),'bandpass');
    verifyTrue(t,all(isfinite(actual))); verifyLessThan(t,max(abs(actual)),1.5);
    middle=time>1 & time<3;
    verifyLessThan(t,sqrt(mean((actual(middle)-sin(2*pi*8*time(middle))).^2)),.03);
end
end
