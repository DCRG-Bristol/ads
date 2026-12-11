function BinFolder = create_tmp_bin(BinFolder)
arguments
    BinFolder string = '';
end
% Make the folder structure for an analysis: <BinFolder>/bin, <BinFolder>/Source and <BinFolder>/Source/Model.
%   - with no name a new, unused 'bin_xxx' folder is made.
%   - with a name that folder is (re)created, replacing any existing folder of that name, so scripts
%     can use a fixed name and each run starts clean. Choose a different name to keep earlier results.
% create a random string of 3 characters
if strcmp(BinFolder,'') 
    % make sure only valid charcters in random string
    vals = [48:57,65:90,97:122];
    % keep generating folders until it doesn't already exist
    while true
        idx = char(vals(randi([1 length(vals)],1,3)));
        BinFolder = ['bin_',idx];
        % create directory
        if ~isfolder(BinFolder)
            break
        end
    end
else
    if isfolder(BinFolder)
        rmdir(BinFolder,'s');
    end
end
% make the folder
mkdir(BinFolder)
mkdir(fullfile(BinFolder,'bin'))
mkdir(fullfile(BinFolder,'Source'))
mkdir(fullfile(BinFolder,'Source','Model'))
end

