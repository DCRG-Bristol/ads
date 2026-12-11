function ensureLoadElements(obj)
%ENSURELOADELEMENTS add one FORCE and one MOMENT per grid to the SOL 400 model
%   The aerodynamic loads are splined onto every grid in the spline set, which
%   includes the LE / TE nodes. Sol400 adds every Force and Moment into a single
%   LOAD card.
fe = obj.FeStruct;
n = numel(fe.Points);
obj.AeroForces = ads.fe.Force.empty;
obj.AeroMoments = ads.fe.Moment.empty;
for i = 1:n
    f = ads.fe.Force([0;0;0],fe.Points(i));
    m = ads.fe.Moment([0;0;0],fe.Points(i));
    f.Tag = "AeroLoad";
    m.Tag = "AeroLoad";
    obj.AeroForces(i) = f;
    obj.AeroMoments(i) = m;
    fe.Forces(end+1) = f;
    fe.Moments(end+1) = m;
end
end
