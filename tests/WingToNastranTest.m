classdef WingToNastranTest < matlab.unittest.TestCase
    % Converts a baff wing to an FE model and writes Nastran decks for it. The wing is a 10 m span
    % uniform wing with two control surfaces, so every count below can be checked by hand.
    %   wing stations   : 11 (eta 0, 0.1, ... 1)           -> 11 beam nodes and 10 beams
    %   leading/trailing: 2 extra points per station       -> 33 points in total
    %   aero panels     : breaks at the control surface ends (0, 0.2, 0.4, 0.5, 0.8, 1) -> 5 panels
    %   control surfaces: 'a' on eta 0.2-0.4 (20% chord) and 'b' on eta 0.5-0.8 (30% chord)

    properties
        Fe
    end

    methods(TestMethodSetup)
        function makeModel(testCase)
            wing = baff.Wing.UniformWing(10,0.05,0.1,baff.Material.Aluminium,1,0.4,"NStations",11);
            wing.ControlSurfaces = [baff.ControlSurface('a',[0.2 0.4],[0.2 0.2]), ...
                baff.ControlSurface('b',[0.5 0.8],[0.3 0.3])];
            model = baff.Model();
            model.AddElement(wing);
            opts = ads.baff.BaffOpts();
            opts.SplitBeamsAtChildren = false;
            testCase.Fe = ads.baff.baff2fe(model,opts);
        end
    end

    methods(Test)
        function sizeAndMassTest(testCase)
            fe = testCase.Fe;
            testCase.verifyEqual(numel(fe.Points),33);
            testCase.verifyEqual(numel(fe.Beams),10);
            testCase.verifyEqual(numel(fe.AeroSurfaces),5);
            testCase.verifyEqual(numel(fe.ControlSurfaces),2);
            % 10 m long, 0.05 x 0.1 m section of aluminium (2810 kg/m^3)
            testCase.verifyEqual(fe.GetMass(),10*0.05*0.1*2810,'RelTol',1e-9);
        end
        function controlSurfaceHingeTest(testCase)
            % each control surface has its own hinge line at (1 - control surface chord fraction)
            panels = testCase.Fe.AeroSurfaces;
            testCase.verifyEmpty(panels(1).ControlSurface);
            testCase.verifyEqual(panels(2).ControlSurface.Name,"a");
            testCase.verifyEqual(panels(2).HingeEta,0.8,'AbsTol',1e-12);
            testCase.verifyEmpty(panels(3).ControlSurface);
            testCase.verifyEqual(panels(4).ControlSurface.Name,"b");
            testCase.verifyEqual(panels(4).HingeEta,0.7,'AbsTol',1e-12);
            testCase.verifyEmpty(panels(5).ControlSurface);
        end
        function separateControlSurfaceSplinesTest(testCase)
            % with a spline of its own for each control surface, the trailing edge points of every
            % control surface (not just the last) are taken off the main wing panels
            wing = baff.Wing.UniformWing(10,0.05,0.1,baff.Material.Aluminium,1,0.4,"NStations",11);
            wing.ControlSurfaces = [baff.ControlSurface('a',[0.2 0.4],[0.2 0.2]), ...
                baff.ControlSurface('b',[0.5 0.8],[0.3 0.3])];
            opts = ads.baff.BaffOpts();
            opts.SplitBeamsAtChildren = false;
            opts.SeperateSplineForControlSurfaces = true;
            fe = ads.baff.element2fe(wing,opts);
            testCase.verifyEqual(numel(fe.Hinges),2);
            % trailing edge points of the stations in the surface + the two extra points at its ends
            testCase.verifyEqual(numel(fe.ControlSurfaces(1).StructuralPoints),3+2);
            testCase.verifyEqual(numel(fe.ControlSurfaces(2).StructuralPoints),4+2);
            for k = 1:2
                tePoints = fe.ControlSurfaces(k).StructuralPoints(1:(2+k));
                for panel = fe.AeroSurfaces'
                    testCase.verifyFalse(any(ismember(tePoints,panel.StructuralPoints)));
                end
            end
        end
        function sol144DeckTest(testCase)
            folder = testCase.buildSol144(fullfile(testCase.tempFolder(),'run1'));
            main = string(fileread(fullfile(folder,'Source','sol144.bdf')));
            testCase.verifySubstring(main,"SOL 144");
            testCase.verifySubstring(main,"TRIM");
            model = string(fileread(fullfile(folder,'Source','Model','model.bdf')));
            expected = struct('GRID',33,'CBEAM',10,'PBEAM',10,'MAT1',1,'CAERO1',5,'PAERO1',1,'AESURF',2,'SPC1',1);
            for card = string(fieldnames(expected))'
                n = numel(regexp(model,"(^|\n)"+card+"[\* ,]",'match'));
                testCase.verifyEqual(n,expected.(card),"number of "+card+" cards");
            end
        end
        function relativeAndAbsoluteBinFolderTest(testCase)
            % the folder given to build can be relative to the current folder or a full path
            root = testCase.tempFolder();
            testCase.applyFixture(matlab.unittest.fixtures.CurrentFolderFixture(root));
            testCase.buildSol144('relative_run');
            testCase.verifyTrue(isfile(fullfile(root,'relative_run','Source','sol144.bdf')));
            testCase.buildSol144(fullfile(root,'absolute_run'));
            testCase.verifyTrue(isfile(fullfile(root,'absolute_run','Source','sol144.bdf')));
            testCase.verifyTrue(isfile(fullfile(root,'absolute_run','Source','Model','model.bdf')));
        end
    end

    methods(Access=private)
        function folder = tempFolder(testCase)
            folder = testCase.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
        end
        function folder = buildSol144(testCase,folder)
            fe = testCase.Fe;
            fe.CoordSys(end+1) = ads.fe.CoordSys(Origin=[0;0;0],A=eye(3));
            fe.AeroSettings(1) = ads.fe.AeroSettings(0.12,1,2,2*0.12,ACSID=fe.CoordSys(end),SymXZ=true);
            for i = 1:length(fe.AeroSurfaces)
                fe.AeroSurfaces(i).AeroCoordSys = fe.CoordSys(end);
            end
            fe.Constraints = ads.fe.Constraint(fe.Points(1),123456);
            ids = fe.UpdateIDs();
            sol = ads.nast.Sol144();
            sol.set_trim_locked(18,1.225,0);
            sol.UpdateID(ids);
            folder = sol.build(fe,folder);
        end
    end
end
