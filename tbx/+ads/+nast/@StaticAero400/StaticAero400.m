classdef StaticAero400 < handle
    %STATICAERO400 Geometrically nonlinear static aeroelastic solution
    %   Couples a SOL 144 trim solution (aerodynamic loads) to a SOL 400
    %   nonlinear static solution (structural response) by iterating on the
    %   wing geometry:
    %
    %     1. build a SOL 144 deck from the current baff geometry and run it
    %     2. recover the splined aerodynamic loads at the structural grids
    %        (OLOAD) and apply them to the structural model at the jig shape
    %     3. run SOL 400 to get the nonlinear deformed shape
    %     4. write that shape back into the baff model, and regenerate the
    %        geometry, aero panels, splines and W2GJ downwash for the next
    %        SOL 144 deck
    %
    %   The structural model is built once from the undeformed (jig) shape
    %   and only its applied loads change, so the iteration is a fixed point
    %   on the load distribution and the deformation does not accumulate.
    %
    %   Because the shape already has the nonlinear flexibility, the SOL 144 model
    %   is made rigid (RigidAero) - otherwise its own linear flexibility
    %   would double count the deformation. 
    %
    %   Example:
    %       aero = ads.nast.Sol144();
    %       aero.set_trim_locked(18,1.225,0);
    %       aero.ANGLEA.Value = deg2rad(3);
    %       str = ads.nast.Sol400();
    %       str.LoadFactor = 0;
    %       loop = ads.nast.StaticAero400(model,AeroSol=aero,StructSol=str);
    %       loop.run();
    %       loop.plotHistory();
    %
    %   See also ads.nast.Sol144, ads.nast.Sol400, ads.baff.deform

    properties
        Model baff.Model = baff.Model.empty;
        BaffOpts ads.baff.BaffOpts = ads.baff.BaffOpts();

        % solutions - configure before calling run()
        AeroSol ads.nast.Sol144 = ads.nast.Sol144.empty;
        StructSol ads.nast.Sol400 = ads.nast.Sol400.empty;

        AeroSetupFcn = [];
        % optional extra setup of the aero panels, e.g.
        %   @(fe) fe.AeroSurfaces.SetPanelNumbers(4,1,'Chord')
        PanelSetupFcn = [];

        % --- rigidisation of the aero model ---------------------------------
        RigidAero logical = true;
        AeroStiffnessScale double = 1e4;
        AeroLoadFactor double = 0;

        % --- iteration control ----------------------------------------------
        MaxIter double = 15;
        % 1 = no relaxation, < 1 damps the shape update
        Relaxation double = 1;
        % max change in nodal position between iterations, normalised by the
        % longest element's EtaLength
        TolPos double = 1e-4;
        % max change in nodal rotation between iterations [deg]
        TolTwist double = 0.01;
        % how Nastran's output rotations are interpreted by ads.baff.deform
        RotationMode string {mustBeMember(RotationMode,["vector","linear"])} = "vector";

        % --- book keeping ---------------------------------------------------
        BinFolder string = "";
        KeepIterations logical = false;
        LumpToIndependent logical = false;

        % --- results (populated by run) -------------------------------------
        History struct = struct([]);
        Converged logical = false;
        Jig struct = struct([]);
        FeStruct ads.fe.Component = ads.fe.Component.empty;
        FeAero ads.fe.Component = ads.fe.Component.empty;
        Disp struct = struct([]);
        % the FORCE / MOMENT elements this class owns on FeStruct, one per
        % grid, in the same order as FeStruct.Points
        AeroForces (1,:) ads.fe.Force = ads.fe.Force.empty;
        AeroMoments (1,:) ads.fe.Moment = ads.fe.Moment.empty;
    end

    methods
        function obj = StaticAero400(model,opts)
            arguments
                model baff.Model
                opts.?ads.nast.StaticAero400
            end
            obj.Model = model;
            for prop = string(fieldnames(opts))'
                obj.(prop) = opts.(prop);
            end
            % construct the solutions here (not as property defaults) so that
            % each StaticAero400 owns its own handle objects
            if isempty(obj.AeroSol)
                obj.AeroSol = ads.nast.Sol144();
            end
            if isempty(obj.StructSol)
                obj.StructSol = ads.nast.Sol400();
            end
        end

        function f = iterFolder(obj,k,which)
            %ITERFOLDER working folder for one solution of one iteration
            if obj.KeepIterations
                f = string(fullfile(obj.BinFolder,sprintf('iter%02.0f_%s',k,which)));
            else
                f = string(fullfile(obj.BinFolder,which));
            end
        end

        function len = refLength(obj)
            %REFLENGTH reference length used to normalise the position tolerance
            len = max([obj.Jig.EtaLength]);
        end
    end

    methods(Static)
        function defaultAeroSetup(fe)
            %DEFAULTAEROSETUP minimal AERO/AEROS setup for a half model
            if isempty(fe.AeroSurfaces)
                error('ADS:StaticAero400','The aero model contains no aero surfaces')
            end
            span = 0;
            area = sum([fe.AeroSurfaces.Area]);
            chords = [];
            for i = 1:length(fe.AeroSurfaces)
                span = span + vecnorm(fe.AeroSurfaces(i).Points(:,2)-fe.AeroSurfaces(i).Points(:,1));
                chords = [chords,fe.AeroSurfaces(i).Chords(:)']; %#ok<AGROW>
            end
            refC = mean(chords);
            fe.CoordSys(end+1) = ads.fe.CoordSys(Origin=[0;0;0],A=eye(3));
            fe.AeroSettings(1) = ads.fe.AeroSettings(refC,1.225,2*span,2*area,...
                ACSID=fe.CoordSys(end),SymXZ=true);
            for i = 1:length(fe.AeroSurfaces)
                fe.AeroSurfaces(i).AeroCoordSys = fe.CoordSys(end);
            end
        end
    end
end
