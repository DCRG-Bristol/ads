function [BinFolder] = build(obj,feModel,BinFolder)
arguments
    obj
    feModel ads.fe.Component
    BinFolder string = '';
end
% update solution properties and boundary condition
obj.UpdateBCs();
obj.ExtractIDs(feModel);

% create Folder Structure
BinFolder = ads.nast.create_tmp_bin(BinFolder);
% work with the full path so BinFolder can be relative or absolute
[~,folderInfo] = fileattrib(BinFolder);
fullBinFolder = folderInfo.Name;

% export model to BDF
modelFile = string(fullfile(fullBinFolder,'Source','Model','model.bdf'));
feModel.Export(modelFile);

% create main BDF file
bdfFile = fullfile(fullBinFolder,'Source',[obj.Name,'.bdf']);
obj.write_main_bdf(bdfFile,[modelFile],feModel);
end
