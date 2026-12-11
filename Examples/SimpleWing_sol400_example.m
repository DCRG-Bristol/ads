%% Example Exicution of a SOL400 (nonlinear static) solution in MSC Nastran
% model is of a cantilever wing and utilises the
% baff file format to generate the model.
%
% A small tip load is applied in the first instance so the SOL 400 deformation 
% can be checked against that of an analytic linear cantilever. 

%% Create the FeModel
fclose all;
clear all
% get baff model from private function
model = UniformBaffWing(IncludeTipMass=false,IncludeMasses=false);
wing = model.Wing(1);

% properties needed for the analytic comparison. A vertical (z) tip load bends
% the beam about its local y axis.
L = wing.EtaLength;
E = wing.Stations.Mat(1).E;
I = wing.Stations.I(2,2,1);

% apply a point force at the wingtip
TipLoad = 5;                            % [N] small - stays in the linear regime
force = baff.Point(eta=1,Name="TipLoad",Force=[0;0;TipLoad]);
wing.add(force);
model = model.Rebuild;

%convert to an FE Model without aero panels 
opts = ads.baff.BaffOpts();
opts.GenerateAeroPanels = false;
fe = ads.baff.baff2fe(model,opts);

% plot the model
f = figure(1);
clf;
hold on
fe.draw();
ax = gca;
ax.Clipping = false;
ax.ZAxis.Direction = "reverse";
axis equal

%% Setup the 400 Analysis with Nastran

%flatten the FE model and update the element ID numbers
fe = fe.Flatten;
IDs = fe.UpdateIDs();

% grab the handles we need afterwards. Every fe element is tagged with the name
% of the baff element that made it, and beam2fe creates the beam nodes first in
% ascending eta.
wingPoints = fe.Points([fe.Points.Tag] == wing.Name);
tipID = wingPoints(numel(wing.Stations.Eta)).ID;        % outboard beam node
tipForce = fe.Forces([fe.Forces.Tag] == force.Name);    % the applied tip load

% create the 'sol' object and update the IDs
sol = ads.nast.Sol400();
sol.g = 0;                  % disable gravity
sol.NINC = 10;              % 10 load increments
sol.LargeDisp = true;       % PARAM,LGDISP,1
sol.UpdateID(IDs);

% run Nastran
Log.setLevel("Trace") % see all messages
[sol.Outputs.WriteToF06] = deal(false); % minimise output in F06 file
BinFolder = sol.build(fe,'ex_uw_sol400');
sol.run(BinFolder);

% read the final (fully loaded) increment
res = sol.ExtractResults(BinFolder);

%% load Nastran model and plot the deformation
f = figure(2);
clf;
nas_model = mni.import_matran(fullfile(char(BinFolder),'Source','sol400.bdf'),'LogFcn',@(a,b,c)fprintf(''));
nas_model.draw(f);
[~,i] = ismember(nas_model.GRID.GID,res.GID);
nas_model.GRID.Deformation = [res.X(i),res.Y(i),res.Z(i)]';
nas_model.update()
ax = gca;
ax.Clipping = false;
axis equal

%% show the nonlinear behaviour
% sweep the tip load and compare against the linear prediction - the nonlinear
% solution should stiffen as the tip rotates out of the load direction
loads = TipLoad*[1,4,8,12,16];
tipZ = zeros(size(loads));
for i = 1:length(loads)
    tipForce.F = [0;0;loads(i)];
    BinFolder = sol.build(fe,'ex_uw_sol400');
    sol.run(BinFolder);
    r = sol.ExtractResults(BinFolder);
    tipZ(i) = r.Z(r.GID == tipID);
end

f = figure(3);
clf;
hold on
plot(loads,tipZ,'o-','DisplayName','SOL 400')
plot(loads,loads*L^3/(3*E*I),'--','DisplayName','linear')
xlabel('Tip load [N]')
ylabel('Tip deflection [m]')
grid on
legend('Location','northwest')
