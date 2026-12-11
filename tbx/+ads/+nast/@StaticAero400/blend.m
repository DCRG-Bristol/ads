function [res,dPos,dRot] = blend(obj,resNew,resPrev)
%BLEND relax the shape update and measure the fixed point residual
%   res  - the (relaxed) deformation field to write back into baff
%   dPos - largest change in nodal position since the last iteration [length]
%   dRot - largest change in nodal rotation since the last iteration [rad]
%
%   The residual is measured on the unrelaxed update, so the convergence test
%   is independent of the relaxation factor.
if isempty(resPrev)
    res = resNew;
    dPos = inf;
    dRot = inf;
    return
end
if ~isequal(resNew.GID,resPrev.GID)
    error('ADS:StaticAero400',['The grid ordering of the SOL 400 results ',...
        'changed between iterations - cannot relax the shape update'])
end

dPos = max(vecnorm([resNew.X-resPrev.X,resNew.Y-resPrev.Y,resNew.Z-resPrev.Z],2,2));
dRot = max(vecnorm([resNew.RX-resPrev.RX,resNew.RY-resPrev.RY,resNew.RZ-resPrev.RZ],2,2));

res = resNew;
w = obj.Relaxation;
for f = ["X","Y","Z","RX","RY","RZ"]
    res.(f) = resPrev.(f) + w*(resNew.(f)-resPrev.(f));
end
end
