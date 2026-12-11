classdef NastranTest < matlab.unittest.TestCase
    % Tests for the ads.nast helpers and the solution classes that do not need Nastran itself.

    methods(TestMethodSetup)
        function useFakeNastranExe(testCase)
            % getExe asks the user for the executable when it is not set, so give it a fake one.
            % The user's real preference (if any) is put back afterwards.
            group = 'ADS_Nastran'; name = 'nastran_exe';
            if ispref(group,name)
                old = getpref(group,name);
                testCase.addTeardown(@() setpref(group,name,old));
            else
                testCase.addTeardown(@() rmpref(group,name));
            end
            setpref(group,name,'"C:\fake\nastran.exe"');
        end
    end

    methods(Test)
        function invDofTest(testCase)
            % ads.nast.inv_dof returns the degrees of freedom (1-6) that are NOT in the input
            testCase.verifyEqual(ads.nast.inv_dof(35),1246);
            testCase.verifyEqual(ads.nast.inv_dof(1),23456);
            testCase.verifyEqual(ads.nast.inv_dof(246),135);
            testCase.verifyEqual(ads.nast.inv_dof([]),123456);
            testCase.verifyEmpty(ads.nast.inv_dof(123456));
        end
        function buildCommandTest(testCase)
            cmd = ads.nast.buildCommand('model.bdf');
            testCase.verifyTrue(startsWith(cmd,'"C:\fake\nastran.exe" model.bdf'));
            testCase.verifySubstring(cmd,' out=');
            testCase.verifySubstring(cmd,' news=no');
            testCase.verifySubstring(cmd,' notify=no');
            testCase.verifySubstring(cmd,' old=no');
            testCase.verifyFalse(contains(cmd,'NUL'));
        end
        function buildCommandArgumentsTest(testCase)
            % user arguments replace the defaults, and numbers are written out as numbers
            cmd = ads.nast.buildCommand('model.bdf',cmdLineArgs=struct('old','yes','mem',2.5));
            testCase.verifySubstring(cmd,' old=yes');
            testCase.verifyFalse(contains(cmd,' old=no'));
            testCase.verifySubstring(cmd,' mem=2.5');
            % silent runs throw the output away
            cmd = ads.nast.buildCommand('model.bdf',Silent=true);
            testCase.verifyTrue(endsWith(cmd,'1>NUL 2>NUL'));
        end
        function licenseTimeoutTest(testCase)
            group = 'ADS_Nastran'; name = 'license_timeout';
            if ispref(group,name)
                old = getpref(group,name);
                testCase.addTeardown(@() setpref(group,name,old));
            else
                testCase.addTeardown(@() ads.nast.licenseTimeout([]));
            end
            ads.nast.licenseTimeout([]);
            testCase.verifyEqual(ads.nast.licenseTimeout(),0.5); % default
            testCase.verifyEqual(ads.nast.licenseTimeout(2),2);  % set
            testCase.verifyEqual(ads.nast.licenseTimeout(),2);   % persists
            testCase.verifyEqual(ads.nast.licenseTimeout([]),0.5); % cleared
        end
        function createTmpBinTest(testCase)
            testCase.applyFixture(matlab.unittest.fixtures.CurrentFolderFixture( ...
                testCase.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder));
            % a named folder gets the standard sub folders
            ads.nast.create_tmp_bin('myrun');
            for sub = {'bin','Source',fullfile('Source','Model')}
                testCase.verifyTrue(isfolder(fullfile('myrun',sub{1})),sub{1});
            end
            % with no name a new bin_xxx folder is made each time
            a = ads.nast.create_tmp_bin();
            b = ads.nast.create_tmp_bin();
            testCase.verifyTrue(startsWith(a,'bin_'));
            testCase.verifyNotEqual(a,b);
            testCase.verifyTrue(isfolder(fullfile(a,'Source','Model')));
        end
        function updateBCsTest(testCase)
            fe = ads.fe.Component();
            fe.Points = ads.fe.Point([0;0;0]);
            sol = ads.nast.Sol144();
            sol.CoM = ads.fe.Constraint(fe.Points,123456);
            % locked: everything fixed, nothing supported
            sol.isFree = false;
            sol.UpdateBCs();
            testCase.verifyEqual(sol.CoM.ComponentNumbers,123456);
            testCase.verifyEmpty(sol.CoM.SupportNumbers);
            % free in the given DoFs: the rest are fixed and those are supported
            sol.isFree = true;
            sol.DoFs = 35;
            sol.UpdateBCs();
            testCase.verifyEqual(sol.CoM.ComponentNumbers,1246);
            testCase.verifyEqual(sol.CoM.SupportNumbers,35);
        end
        function trimSettingsTest(testCase)
            sol = ads.nast.Sol144();
            sol.set_trim_locked(18,1.225,0.1);
            testCase.verifyEqual([sol.V,sol.rho,sol.Mach],[18,1.225,0.1]);
            testCase.verifyEqual(sol.ANGLEA.Value,0);
            testCase.verifyEmpty(sol.DoFs);
            % two solutions do not share trim parameters
            other = ads.nast.Sol144();
            sol.ANGLEA.Value = 0.5;
            testCase.verifyEqual(other.ANGLEA.Value,0);
        end
        function gustCardsTest(testCase)
            % 1-cos gust of amplitude 1 m/s and frequency 2 Hz at 100 m/s
            gust = ads.nast.gust.OneMC(1,10,2);
            gust.UpdateID(ads.fe.IDs);
            % ids: TLOAD 1 and 2 (the second is the +1), DLOAD 1+4, GUST 1+5
            testCase.verifyEqual([gust.TLOAD_id,gust.DLOAD_id,gust.GUST_id,gust.TABLED1_id],[1,5,6,1]);
            file = [tempname,'.bdf'];
            testCase.addTeardown(@() delete(file));
            fid = fopen(file,'w');
            gust.write_bdf(fid,7,100,3); % DAREA 7, V = 100 m/s, third subcase
            fclose(fid);
            txt = string(fileread(file));
            testCase.verifySubstring(txt,"$ Gust Subcase 3 Properties");
            % each TLOAD2 lasts one period (0.5 s); the GUST amplitude is the gust velocity / V = 0.01
            testCase.verifyTrue(contains(txt,regexpPattern("TLOAD2\s+1\s+7\s+0\.\s+\.5\s+0\.")));
            testCase.verifyTrue(contains(txt,regexpPattern("TLOAD2\s+2\s+7\s+0\.\s+\.5\s+2\.")));
            testCase.verifyTrue(contains(txt,regexpPattern("GUST\s+6\s+5\s+\.01\s+0\.\s+100\.")));
        end
        function updateIDTest(testCase)
            sol = ads.nast.Sol144();
            ids = sol.UpdateID(ads.fe.IDs);
            testCase.verifyEqual([sol.EigR_ID,sol.Trim_ID,sol.SPC_ID,sol.Grav_ID,sol.Load_ID],1:5);
            testCase.verifyEqual(ids.SID,6);
        end
    end
end
