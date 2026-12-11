function fe = buildAeroModel(obj)
%BUILDAEROMODEL build the SOL 144 fe model from the current baff geometry
%   The model is regenerated from scratch every iteration so that the grids,
%   beam elements, LE / TE nodes, CAERO1 panels, splines and the W2GJ initial
%   downwash all follow the deformed geometry.
fe = ads.baff.baff2fe(obj.Model,obj.BaffOpts);
fe = fe.Flatten;

% optional panel refinement
if ~isempty(obj.PanelSetupFcn)
    obj.PanelSetupFcn(fe);
end

% aero coordinate system / reference quantities
if isempty(obj.AeroSetupFcn)
    ads.nast.StaticAero400.defaultAeroSetup(fe);
else
    obj.AeroSetupFcn(fe);
end

% Evaluate the solution on the rigid structure - otherwise its own linear
% flexiblity double counts the deformation.
if obj.RigidAero
    for i = 1:length(fe.Materials)
        if isfinite(fe.Materials(i).E)
            fe.Materials(i).E = fe.Materials(i).E * obj.AeroStiffnessScale;
            fe.Materials(i).G = fe.Materials(i).G * obj.AeroStiffnessScale;
        end
    end
    for i = 1:length(fe.Hinges)
        fe.Hinges(i).K = fe.Hinges(i).K * obj.AeroStiffnessScale;
    end
end

IDs = fe.UpdateIDs();
obj.AeroSol.UpdateID(IDs);
end
