function write_case_control(obj,fid)
%WRITE_CASE_CONTROL write the case control decks for a SOL 400
%nonlinear static solution
mni.printing.bdf.writeHeading(fid,'Executive Control');
mni.printing.bdf.writeColumnDelimiter(fid,'8');
println(fid,'NASTRAN NLINES=999999');
println(fid,'ECHO=NONE');
println(fid,'SOL 400');
println(fid,'TIME 10000');
println(fid,'CEND');

mni.printing.bdf.writeHeading(fid,'Case Control')
println(fid,'ECHO=NONE');
obj.writeGroundCheck(fid);

% a SOL 400 analysis must live inside a SUBCASE / STEP pair
println(fid,'SUBCASE 1');
println(fid,'  STEP 1');
fprintf(fid,'    ANALYSIS = %s\n',upper(obj.Analysis));
fprintf(fid,'    NLPARM = %.0f\n',obj.NLParm_ID);
fprintf(fid,'    SPC = %.0f\n',obj.SPC_ID);
fprintf(fid,'    LOAD = %.0f\n',obj.Load_ID);

% write output requests
obj.Outputs.WriteToFile(fid);

% extra case control lines
if ~isempty(obj.ExtraCaseControl)
    for i = 1:length(obj.ExtraCaseControl)
        println(fid,obj.ExtraCaseControl(i));
    end
end
end
