function [res_disp] = ExtractResults(obj,BinFolder,opts)
%EXTRACTRESULTS reads the nodal displacements from a completed SOL 400 run
% With INTOUT = 'YES' Nastran writes one result at convergence,
% so read_displacements returns a struct array. By default only the last
% (fully loaded) increment is returned; set AllIncrements to true to get the
% whole load path.
arguments
    obj
    BinFolder
    opts.AllIncrements logical = false;
end

h5_file = mni.result.hdf5(fullfile(BinFolder,'bin',[char(obj.Name),'.h5']));
res_disp = h5_file.read_displacements;
if ~opts.AllIncrements
    res_disp = res_disp(end);
end
end
