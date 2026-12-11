function [loads,resultant] = ExtractLoads(obj,BinFolder)
%EXTRACTLOADS reads the applied load vector (OLOAD) at the structural grids
% The trim solution splines the aerodynamic loads onto the structure and adds
% them to the applied load vector, so OLOAD is the set of equivalent point
% loads acting on the FE model. Requires
%   sol.Outputs(end+1) = ads.nast.OutRequest('OLOAD');
% before the deck was built.
%
% Outputs:
%   loads.GID  (N,1) grid IDs
%   loads.F    (N,3) forces  in the basic coordinate system
%   loads.M    (N,3) moments in the basic coordinate system
%   resultant.F (1,3) summed force
%   resultant.M (1,3) summed moment about the basic origin (requires the
%       grid positions, so only the moment carried by the load vector itself
%       is included here - see ads.nast.StaticAero400/applyLoads for the
%       position-weighted check)
arguments
    obj
    BinFolder
end

h5_file = mni.result.hdf5(fullfile(BinFolder,'bin',[char(obj.Name),'.h5']));
res = h5_file.read_applied_load;
if numel(res) > 1
    Log.warn(sprintf('%.0f load result sets found in %s.h5, using the first',...
        numel(res),obj.Name));
end
res = res(1);

loads = struct();
loads.GID = double(res.GID(:));
loads.F = double([res.X(:),res.Y(:),res.Z(:)]);
loads.M = double([res.RX(:),res.RY(:),res.RZ(:)]);

resultant = struct();
resultant.F = sum(loads.F,1);
resultant.M = sum(loads.M,1);
end
