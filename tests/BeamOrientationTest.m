classdef BeamOrientationTest < matlab.unittest.TestCase
    % The orientation vector of a CBEAM (ads.fe.Beam.yDir) is in the global axes, so it has to be
    % rotated by every parent above the element, however deep the element is in the baff model.

    methods(Test)
        function nestedBeamsTest(testCase)
            % beam -> beam -> wing, each rotated about a different axis. The orientation vector of a
            % beam / wing is its local y axis, so the global one is (product of every A) * [0;1;0].
            mat = baff.Material.Aluminium;
            b1 = baff.Beam.Bar(10,0.1,0.1,mat); b1.Name = "b1"; b1.A = dcrg.rotzd(20);
            b2 = baff.Beam.Bar(5,0.1,0.1,mat);  b2.Name = "b2"; b2.A = dcrg.rotxd(10); b2.Eta = 1;
            w3 = baff.Wing.UniformWing(10,0.05,0.1,mat,1,0.4,"NStations",3); w3.Name = "w3";
            w3.A = dcrg.rotyd(15); w3.Eta = 1;
            b1.add(b2);
            b2.add(w3);
            fe = ads.baff.element2fe(b1,testCase.options());
            y = [0;1;0];
            testCase.verifyEqual(testCase.beamOf(fe,"b1").yDir,dcrg.rotzd(20)*y,'AbsTol',1e-9);
            testCase.verifyEqual(testCase.beamOf(fe,"b2").yDir,dcrg.rotzd(20)*dcrg.rotxd(10)*y,'AbsTol',1e-9);
            testCase.verifyEqual(testCase.beamOf(fe,"w3").yDir, ...
                dcrg.rotzd(20)*dcrg.rotxd(10)*dcrg.rotyd(15)*y,'AbsTol',1e-9);
        end
        function bluffBodyOrientationTest(testCase)
            % a body lies along its local x, so the orientation vector must not be along x
            mat = baff.Material.Aluminium;
            for angle = [0,90,30]
                fus = baff.BluffBody.Cylinder(10,2,"NStations",3,"Material",mat);
                fus.Name = "fus";
                fus.A = dcrg.rotzd(angle);
                fe = ads.baff.element2fe(fus,testCase.options());
                for beam = fe.Beams'
                    axis = beam.Stations(2).Point.GlobalPos - beam.Stations(1).Point.GlobalPos;
                    testCase.verifyEqual(dot(axis/norm(axis),beam.yDir/norm(beam.yDir)),0,'AbsTol',1e-9, ...
                        sprintf('body rotated by %g degrees',angle));
                end
            end
        end
    end

    methods(Access=private)
        function opts = options(~)
            opts = ads.baff.BaffOpts();
            opts.SplitBeamsAtChildren = false;
            opts.GenerateAeroPanels = false;
        end
        function beam = beamOf(~,fe,name)
            % first beam of the component called name, searching the component tree
            queue = {fe};
            while ~isempty(queue)
                c = queue{1};
                queue(1) = [];
                if string(c.Name) == name && ~isempty(c.Beams)
                    beam = c.Beams(1);
                    return
                end
                queue = [queue,num2cell(c.Components')]; %#ok<AGROW>
            end
            error('No component with beams called %s',name);
        end
    end
end
