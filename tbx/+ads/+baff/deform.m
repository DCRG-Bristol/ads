function info = deform(jig,fe,res,opts)
%DEFORM write the nodal deformation onto a baff model
%   ads.baff.deform(jig,fe,res) rewrites the beam and aero stations of every
%   element captured by ads.baff.jigStations so that the baff model describes
%   the deformed geometry. Re-run ads.baff.baff2fe on the model to
%   regenerate the grids, beam elements, LE/TE nodes, CAERO1 panels, splines
%   and the W2GJ initial-downwash matrix for the deformed shape.
%
%   Inputs:
%       jig - struct array from ads.baff.jigStations (holds handles to the
%             live baff elements plus their undeformed station geometry)
%       fe  - the flattened ads.fe.Component.
%       res - scalar struct with fields GID,X,Y,Z,RX,RY,RZ, i.e. the output of
%             mni.result.hdf5.read_displacements / Sol400.ExtractResults
%
%   Everything is computed from the jig geometry, never from the model's
%   current state, so deform can be called repeatedly with different (e.g.
%   relaxed) deformation fields without drifting.
%
%   Note: bending, sweep and dihedral come from the nodal positions only, so
%   they are independent of Nastran's rotation output convention. Only the
%   section twist uses the output rotations - use RotationMode to cross check.
%
%   See also ads.baff.jigStations, ads.nast.StaticAero400
arguments
    jig struct
    fe ads.fe.Component
    res struct
    % how the output rotations RX/RY/RZ are interpreted
    opts.RotationMode string {mustBeMember(opts.RotationMode,["vector","linear"])} = "vector";
    % scale factor on the deformation (1 = as computed, 0 = jig shape)
    opts.Scale double = 1;
end
if ~isscalar(res)
    error('ADS:deform',['res must be a scalar struct - pass a single result ',...
        'set (e.g. Sol400.ExtractResults returns the last increment)']);
end

tags = [fe.Points.Tag];
info = struct('Name',{},'RootDisp',{},'TipDisp',{},'TipTwistDeg',{});

for i = 1:length(jig)
    s = jig(i);
    el = s.Element;
    Nn = numel(s.Etas);

    % --- find this element's beam nodes -------------------------------------
    pts = fe.Points(tags == s.Name);
    if numel(pts) < Nn
        error('ADS:deform',['Found %.0f points tagged "%s" but the element ',...
            'discretises into %.0f nodes'],numel(pts),s.Name,Nn);
    end
    pts = pts(1:Nn);   % beam2fe creates the beam nodes first, in ascending eta
    gid = [pts.ID];
    [found,loc] = ismember(gid,res.GID);
    if ~all(found)
        error('ADS:deform','No result found for %.0f grid(s) of element "%s"',...
            nnz(~found),s.Name);
    end
    A_in = pts(1).InputCoordSys.getAglobal();
    A_out = pts(1).OutputCoordSys.getAglobal();

    % --- deformation in the element's own frame -----------------------------
    u = A_in' * A_out * gather(res,loc,["X","Y","Z"]) * opts.Scale;
    th = A_in' * A_out * gather(res,loc,["RX","RY","RZ"]) * opts.Scale;
    X = s.X0 + u;
    R = rotationMatrices(th,opts.RotationMode);

    % --- beam stations ------------------------------------------------------
    Ns = numel(s.StationEta);
    Xs = X(:,s.StationIdx);
    dL = (s.StationEta(2:end)-s.StationEta(1:end-1)) * s.EtaLength;
    EtaDir = s.EtaDir;
    EtaDir(:,1:Ns-1) = (Xs(:,2:end)-Xs(:,1:end-1))./repmat(dL,3,1);
    % the last column is only used when extrapolating past the tip
    EtaDir(:,Ns) = R(:,:,s.StationIdx(Ns)) * s.EtaDir(:,Ns);
    StationDir = s.StationDir;
    for j = 1:Ns
        StationDir(:,j) = R(:,:,s.StationIdx(j)) * s.StationDir(:,j);
    end
    el.Stations.EtaDir = EtaDir;
    el.Stations.StationDir = StationDir;

    % --- aero stations ------------------------------------------------------
    if s.IsWing
        thA = interpRotation(s.Etas,th,s.AeroEta);
        RA = rotationMatrices(thA,opts.RotationMode);
        Na = numel(s.AeroEta);
        aStationDir = zeros(3,Na);
        for k = 1:Na
            aStationDir(:,k) = RA(:,:,k) * s.AeroStationDirEff(:,k);
        end
        el.AeroStations.EtaDir = EtaDir(:,beamSegment(s.StationEta,s.AeroEta));
        el.AeroStations.StationDir = aStationDir;
        % the jig twist is already baked into AeroStationDirEff
        el.AeroStations.Twist = zeros(1,Na);
    end

    % --- diagnostics --------------------------------------------------------
    t = s.EtaDir(:,end)./norm(s.EtaDir(:,end));
    if s.IsWing
        c0 = s.AeroStationDirEff(:,end);
        c1 = aStationDir(:,end);
        twist = atan2d(dot(cross(c0,c1),t),dot(c0,c1));
    else
        twist = 0;
    end
    uGlobal = A_in * u;
    info(i).Name = s.Name;
    info(i).RootDisp = uGlobal(:,1);
    info(i).TipDisp = uGlobal(:,end);
    info(i).TipTwistDeg = twist;
end
end

function v = gather(res,loc,fields)
%GATHER pull three result fields into a 3xN array, whatever their orientation
v = zeros(3,numel(loc));
for i = 1:3
    col = res.(fields(i));
    v(i,:) = reshape(double(col(loc)),1,[]);
end
end

function R = rotationMatrices(th,mode)
%ROTATIONMATRICES 3x3xN rotation matrices from a set of rotation vectors
N = size(th,2);
R = repmat(eye(3),1,1,N);
for i = 1:N
    switch mode
        case "vector"
            % treat (RX,RY,RZ) as a rotation vector (axis * angle in radians)
            R(:,:,i) = dcrg.geom.Rodrigues(th(:,i),norm(th(:,i)));
        case "linear"
            % small angle - useful for cross checking against a linear solution
            R(:,:,i) = eye(3) + dcrg.geom.Wedge(th(:,i));
    end
end
end

function thA = interpRotation(etas,th,etaQuery)
%INTERPROTATION linearly interpolate rotation vectors onto new etas
if isscalar(etas)
    thA = repmat(th,1,numel(etaQuery));
else
    thA = interp1(etas,th',etaQuery,'linear','extrap')';
    thA = reshape(thA,3,numel(etaQuery));
end
end

function seg = beamSegment(stationEta,etaQuery)
%BEAMSEGMENT index of the beam station segment containing each query eta
seg = discretize(min(max(etaQuery,stationEta(1)),stationEta(end)),stationEta);
seg(isnan(seg)) = numel(stationEta)-1;
seg = min(seg,numel(stationEta)-1);
end
