function f = plotHistory(obj,f)
%PLOTHISTORY plot the convergence of the static aeroelastic iteration
arguments
    obj
    f = figure;
end
if isempty(obj.History)
    error('ADS:StaticAero400','No history to plot - call run() first')
end
its = [obj.History.Iteration];
tipZ = arrayfun(@(h)h.TipDisp(3,1),obj.History);
twist = arrayfun(@(h)h.TipTwistDeg(1),obj.History);
lift = [obj.History.Lift];
dPos = [obj.History.dPos];
dTwist = [obj.History.dTwistDeg];

clf(f);
tiledlayout(f,2,2);

nexttile
plot(its,tipZ,'o-')
xlabel('Iteration'); ylabel('Tip deflection [m]'); grid on

nexttile
plot(its,twist,'o-')
xlabel('Iteration'); ylabel('Tip twist [deg]'); grid on

nexttile
plot(its,lift,'o-')
xlabel('Iteration'); ylabel('Applied F_z [N]'); grid on

nexttile
% the first iteration has no previous shape to compare against
k = isfinite(dPos) & isfinite(dTwist);
semilogy(its(k),max(dPos(k),eps),'o-','DisplayName','\Deltapos / L')
hold on
semilogy(its(k),max(dTwist(k),eps),'s-','DisplayName','\Deltarot [deg]')
yline(obj.TolPos,'--','DisplayName','TolPos');
yline(obj.TolTwist,':','DisplayName','TolTwist');
xlabel('Iteration'); ylabel('Change between iterations'); grid on
legend('Location','northeast')
end
