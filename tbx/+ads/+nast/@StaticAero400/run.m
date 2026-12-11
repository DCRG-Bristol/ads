function run(obj,opts)
%RUN the SOL 144 / SOL 400 static aeroelastic iteration
%   Populates obj.History, obj.Converged, obj.Disp where obj.Model
%   holds the converged deformed geometry.
arguments
    obj
    opts.NumAttempts double = 1;
    opts.StopOnFatal logical = true;
    opts.cmdLineArgs struct = struct.empty;
end
runArgs = {'NumAttempts',opts.NumAttempts,'StopOnFatal',opts.StopOnFatal,...
    'cmdLineArgs',opts.cmdLineArgs};

%% validate
if isempty(obj.Model)
    error('ADS:StaticAero400','No baff model set')
end
if ~isscalar(obj.AeroSol) || ~isscalar(obj.StructSol)
    error('ADS:StaticAero400','AeroSol and StructSol must each be a single solution object')
end
if obj.Relaxation <= 0 || obj.Relaxation > 1
    error('ADS:StaticAero400','Relaxation must be in the range (0,1]')
end
if obj.RigidAero && obj.AeroStiffnessScale < 1
    error('ADS:StaticAero400','AeroStiffnessScale must be >= 1')
end

%% working folder
if obj.BinFolder == ""
    base = string(ads.nast.create_tmp_bin(''));
    % create_tmp_bin also makes bin/ and Source/, which are not used at this
    % level - each solution gets its own subfolder
    for sub = ["bin","Source"]
        if isfolder(fullfile(base,sub))
            rmdir(fullfile(base,sub),'s');
        end
    end
    obj.BinFolder = base;
elseif ~isfolder(obj.BinFolder)
    mkdir(obj.BinFolder);
end

%% capture the jig geometry before anything is deformed
obj.Jig = ads.baff.jigStations(obj.Model,obj.BaffOpts);

%% structural (SOL 400) model - built once, from the jig geometry
feS = ads.baff.baff2fe(obj.Model,obj.BaffOpts);
feS = feS.Flatten;
feS.AeroSurfaces = ads.fe.AeroSurface.empty;
feS.ControlSurfaces = ads.fe.ControlSurface.empty;
feS.AeroSettings = ads.fe.AeroSettings.empty;
obj.FeStruct = feS;
obj.ensureLoadElements();
IDs = feS.UpdateIDs();
obj.StructSol.UpdateID(IDs);

%% aero solution - make sure the applied load vector is written out
if isempty(obj.AeroSol.Outputs) || ~any([obj.AeroSol.Outputs.Type] == "OLOAD")
    oload = ads.nast.OutRequest('OLOAD');
    oload.WriteToF06 = false;   % only ever read back out of the .h5
    obj.AeroSol.Outputs(end+1) = oload;
end
if obj.AeroSol.LoadFactor ~= obj.AeroLoadFactor
    Log.trace(sprintf(['StaticAero400: setting the SOL 144 load factor to %g ',...
        '(gravity is applied by the SOL 400 run)'],obj.AeroLoadFactor));
    obj.AeroSol.LoadFactor = obj.AeroLoadFactor;
end

%% iterate
refLen = obj.refLength();
resPrev = struct([]);
obj.History = struct([]);
obj.Converged = false;

for k = 1:obj.MaxIter
    Log.trace(sprintf('StaticAero400: iteration %.0f of %.0f',k,obj.MaxIter));

    % --- aerodynamic loads on the CURRENT shape --------------------------
    feA = obj.buildAeroModel();
    obj.FeAero = feA;
    fA = obj.iterFolder(k,'aero');
    obj.AeroSol.build(feA,fA);
    obj.AeroSol.run(fA,runArgs{:});
    [loads,resultant] = obj.AeroSol.ExtractLoads(fA);
    aeroDisp = obj.AeroSol.ExtractResults(fA);
    aeroFlex = max(vecnorm([aeroDisp(1).X,aeroDisp(1).Y,aeroDisp(1).Z],2,2))/refLen;
    if obj.RigidAero && aeroFlex > 1e-3
        Log.warn(sprintf(['StaticAero400: the SOL 144 model deflected %.2g of ',...
            'the reference length despite RigidAero - increase ',...
            'AeroStiffnessScale or the loads will double count flexibility'],aeroFlex));
    end

    % --- nonlinear structural response, always from the jig shape --------
    unmatched = obj.applyLoads(loads);
    fS = obj.iterFolder(k,'struct');
    obj.StructSol.build(feS,fS);
    obj.StructSol.run(fS,runArgs{:});
    resNew = obj.StructSol.ExtractResults(fS);

    % --- relax and write the shape back into baff -----------------------
    [res,dPos,dRot] = obj.blend(resNew,resPrev);
    def = ads.baff.deform(obj.Jig,feS,res,RotationMode=obj.RotationMode);
    resPrev = res;
    obj.Disp = res;

    % --- record ---------------------------------------------------------
    h = struct();
    h.Iteration = k;
    h.Lift = resultant.F(3);
    h.LoadResultant = resultant;
    h.UnmatchedLoad = unmatched;
    h.AeroFlexibility = aeroFlex;
    h.TipDisp = [def.TipDisp];
    h.TipTwistDeg = [def.TipTwistDeg];
    h.dPos = dPos/refLen;
    h.dTwistDeg = rad2deg(dRot);
    if k == 1
        obj.History = h;
    else
        obj.History(k) = h;
    end
    Log.trace(sprintf(['  Fz = %.4g, tip disp = %.4g, tip twist = %.3f deg, ',...
        'dPos = %.2g, dTwist = %.2g deg'],h.Lift,norm(def(1).TipDisp),...
        def(1).TipTwistDeg,h.dPos,h.dTwistDeg));

    if h.dPos < obj.TolPos && h.dTwistDeg < obj.TolTwist
        obj.Converged = true;
        Log.trace(sprintf('StaticAero400: converged after %.0f iterations',k));
        break
    end
end

if ~obj.Converged
    Log.warn(sprintf(['StaticAero400: not converged in %.0f iterations ',...
        '(dPos = %.2g, dTwist = %.2g deg). Try more iterations or ',...
        'Relaxation < 1'],obj.MaxIter,obj.History(end).dPos,obj.History(end).dTwistDeg));
end
end
