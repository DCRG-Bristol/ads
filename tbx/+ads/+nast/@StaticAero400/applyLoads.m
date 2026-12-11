function unmatched = applyLoads(obj,loads)
%APPLYLOADS put the recovered aerodynamic loads onto the SOL 400 model
%   loads is the struct returned by ads.nast.Sol144/ExtractLoads, with F and M
%   in the basic coordinate system. Loads are matched to grids by ID.
fe = obj.FeStruct;
gid = [fe.Points.ID];
n = numel(gid);

F = zeros(3,n);   % basic frame
M = zeros(3,n);

[found,loc] = ismember(loads.GID,gid);
F(:,loc(found)) = loads.F(found,:)';
M(:,loc(found)) = loads.M(found,:)';

unmatched = struct('N',nnz(~found),'F',sum(loads.F(~found,:),1),...
    'M',sum(loads.M(~found,:),1));
if unmatched.N > 0 && norm(unmatched.F) > 1e-9
    Log.warn(sprintf(['StaticAero400: %.0f grid(s) in the aero load set are ',...
        'not in the structural model - dropping a resultant of %.4g'],...
        unmatched.N,norm(unmatched.F)));
end

% optionally move loads off rigid-element dependent nodes
if obj.LumpToIndependent
    [F,M] = lumpToIndependent(fe,F,M);
end

% write into the load elements, rotating into each grid's input frame because
% that is the CID ads.fe.Force / ads.fe.Moment print on the card
for i = 1:n
    A = fe.Points(i).InputCoordSys.getAglobal();
    obj.AeroForces(i).F = A' * F(:,i);
    obj.AeroMoments(i).M = A' * M(:,i);
end
end

function [F,M] = lumpToIndependent(fe,F,M)
%LUMPTOINDEPENDENT statically transfer loads from dependent to independent nodes
if isempty(fe.RigidBars)
    return
end
pts = fe.Points;
X = zeros(3,numel(pts));
for i = 1:numel(pts)
    X(:,i) = pts(i).GlobalPos;
end
indep = [];
dep = [];
for i = 1:numel(fe.RigidBars)
    p = find(pts == fe.RigidBars(i).Point1,1);
    d = find(pts == fe.RigidBars(i).Point2,1);
    if isempty(p) || isempty(d)
        continue    % a rigid bar referencing a point outside this component
    end
    indep(end+1) = p; %#ok<AGROW>
    dep(end+1) = d;   %#ok<AGROW>
end

for sweep = 1:max(numel(dep),1)
    moved = false;
    for i = 1:numel(dep)
        d = dep(i);
        if all(F(:,d) == 0) && all(M(:,d) == 0)
            continue
        end
        p = indep(i);
        r = X(:,d) - X(:,p);
        M(:,p) = M(:,p) + M(:,d) + cross(r,F(:,d));
        F(:,p) = F(:,p) + F(:,d);
        F(:,d) = 0;
        M(:,d) = 0;
        moved = true;
    end
    if ~moved
        break
    end
end
end
