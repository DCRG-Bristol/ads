%% Example of a geometrically nonlinear static aeroelastic solution
% Couples a SOL 144 trim solution (aerodynamic loads) to a SOL 400 nonlinear
% static solution (structural response) with ads.nast.StaticAero400.
%
% Each iteration:
%   1. a SOL 144 deck is built from the deformed baff geometry, so
%      the aero panels, splines and W2GJ downwash all follow the shape
%   2. the splined aero loads at the structural grids (OLOAD) are recovered
%   3. those loads are applied on the jig shape and SOL 400 is re-run
%   4. the nonlinearly deformed shape is written back into the baff model
%
% The SOL 144 model is made rigid, so as not to not double count the 
% flexibility - see the RigidAero / AeroStiffnessScale properties.

%% Create the baff model
fclose all;
clear all

model = UniformBaffWing(BarChordwisePos=0.15,IncludeTipMass=false,IncludeMasses=false);
wing = model.Wing(1);

%% Flight condition
U = 30;         % velocity [m/s]
rho = 1.225;    % density [kg/m^3]
aoa = 4;        % angle of attack [deg]

%% Configure the two solutions
% SOL 144 - locked trim at a fixed angle of attack
aeroSol = ads.nast.Sol144();
aeroSol.set_trim_locked(U,rho,0);
aeroSol.ANGLEA.Value = deg2rad(aoa);

% SOL 400 - nonlinear static, no gravity for this wind tunnel style case
structSol = ads.nast.Sol400();
structSol.g = 0;
structSol.NINC = 10;
structSol.LargeDisp = true;

%% Build and run the coupled loop
opts = ads.baff.BaffOpts();
opts.SplitBeamsAtChildren = false;

loop = ads.nast.StaticAero400(model,...
    BaffOpts = opts,...
    AeroSol = aeroSol,...
    StructSol = structSol,...
    PanelSetupFcn = @(fe) fe.AeroSurfaces.SetPanelNumbers(4,1,'Chord'),...
    RigidAero = true,...
    AeroStiffnessScale = 1e4,...
    MaxIter = 12,...
    Relaxation = 1,...
    BinFolder = "ex_uw_coupled");

Log.setLevel("Trace");
[aeroSol.Outputs.WriteToF06] = deal(false);
[structSol.Outputs.WriteToF06] = deal(false);
loop.run();

%% Convergence history
loop.plotHistory();

fprintf('\nConverged: %d after %.0f iterations\n',loop.Converged,numel(loop.History));
fprintf('Tip deflection : %8.5f m\n',loop.History(end).TipDisp(3,1));
fprintf('Tip twist      : %8.3f deg\n',loop.History(end).TipTwistDeg(1));
fprintf('Applied Fz     : %8.4g N\n',loop.History(end).Lift);

%% Jig vs converged geometry
zeroRes = loop.Disp;
for fn = ["X","Y","Z","RX","RY","RZ"]
    zeroRes.(fn) = zeros(size(zeroRes.(fn)));
end
ads.baff.deform(loop.Jig,loop.FeStruct,zeroRes);
feJig = ads.baff.baff2fe(loop.Model,loop.BaffOpts);
feJig = feJig.Flatten;
% put the converged shape back
ads.baff.deform(loop.Jig,loop.FeStruct,loop.Disp);
feDef = ads.baff.baff2fe(loop.Model,loop.BaffOpts);
feDef = feDef.Flatten;

% wing2fe lays the points out as nStation beam nodes followed by LE/TE pairs
nStation = numel(wing.Stations.Eta);
lines = struct('beam',{},'le',{},'te',{});
for k = 1:2
    if k == 1
        p = feJig.Points([feJig.Points.Tag] == wing.Name);
    else
        p = feDef.Points([feDef.Points.Tag] == wing.Name);
    end
    lines(k).beam = [p(1:nStation).GlobalPos];
    lines(k).le = [p(nStation + (1:2:2*nStation)).GlobalPos];
    lines(k).te = [p(nStation + (2:2:2*nStation)).GlobalPos];
end
jigL = lines(1);
defL = lines(2);

f = figure(20);
clf
tiledlayout(2,1)

nexttile
hold on
plot3(jigL.le(1,:),jigL.le(2,:),jigL.le(3,:),'--','Color',[.6 .6 .6],'DisplayName','jig LE')
plot3(jigL.te(1,:),jigL.te(2,:),jigL.te(3,:),'--','Color',[.6 .6 .6],'DisplayName','jig TE')
plot3(jigL.beam(1,:),jigL.beam(2,:),jigL.beam(3,:),'--k','DisplayName','jig beam')
plot3(defL.le(1,:),defL.le(2,:),defL.le(3,:),'-','LineWidth',1.2,'DisplayName','converged LE')
plot3(defL.te(1,:),defL.te(2,:),defL.te(3,:),'-','LineWidth',1.2,'DisplayName','converged TE')
plot3(defL.beam(1,:),defL.beam(2,:),defL.beam(3,:),'-k','LineWidth',1.2,'DisplayName','converged beam')
xlabel('X'); ylabel('Y'); zlabel('Z');
axis equal; grid on; legend('Location','best')
view(3)

nexttile
% spanwise deflection of the converged solution
wingPts = loop.FeStruct.Points([loop.FeStruct.Points.Tag] == wing.Name);
[~,idx] = ismember([wingPts(1:nStation).ID],loop.Disp.GID);
yyaxis left
plot(wing.Stations.Eta,loop.Disp.Z(idx),'o-')
ylabel('Deflection [m]')
yyaxis right
plot(wing.Stations.Eta,rad2deg(loop.Disp.RY(idx)),'s-')
ylabel('Section rotation about Y [deg]')
xlabel('normalised spanwise position')
grid on

%% load the final Nastran model and plot the deformation
f = figure(21);
clf;
BinFolder = loop.iterFolder(numel(loop.History),'struct');
res = loop.Disp;
nas_model = mni.import_matran(fullfile(char(BinFolder),'Source','sol400.bdf'),'LogFcn',@(a,b,c)fprintf(''));
nas_model.draw(f);
[~,i] = ismember(nas_model.GRID.GID,res.GID);
nas_model.GRID.Deformation = [res.X(i),res.Y(i),res.Z(i)]';
nas_model.update()
ax = gca;
ax.Clipping = false;
axis equal
