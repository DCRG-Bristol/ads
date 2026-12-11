classdef FeModelTest < matlab.unittest.TestCase
    % Known-answer tests for the ads.fe model classes (mass and BDF export).
    % Everything here is calculated by hand and needs no Nastran.

    properties(Constant)
        Rho = 2810; % density of ads.fe.Material.Aluminium
    end

    methods(Test)
        function barMassTest(testCase)
            % 1 m long 0.1 x 0.2 m bar: V = 0.1*0.2*1 = 0.02 m^3
            m = ads.fe.Material.Aluminium;
            p = [ads.fe.Point([0;0;0]),ads.fe.Point([1;0;0])];
            beam = ads.fe.Beam.Bar(p(1),p(2),0.1,0.2,m);
            testCase.verifyEqual(beam.GetMass(),0.02*testCase.Rho,'RelTol',1e-12);
        end
        function taperedBeamMassTest(testCase)
            % linear taper in area from 0.01 to 0.04 over 2 m
            % V = h/3*(A1 + A2 + sqrt(A1*A2)) = 2/3*(0.01 + 0.04 + 0.02) = 0.07/1.5
            m = ads.fe.Material.Aluminium;
            p = [ads.fe.Point([0;0;0]),ads.fe.Point([2;0;0])];
            sts = [ads.fe.BeamStation(p(1),A=0.01,Mat=m);ads.fe.BeamStation(p(2),A=0.04,Mat=m)];
            beam = ads.fe.Beam(sts);
            testCase.verifyEqual(beam.GetMass(),2/3*0.07*testCase.Rho,'RelTol',1e-12);
        end
        function pointMassTest(testCase)
            p = ads.fe.Point([0;0;0]);
            masses = [ads.fe.Mass(5,p),ads.fe.Mass(3,p)];
            testCase.verifyEqual(masses.GetMass(),[5,3]);
            % no masses at all weigh nothing (was 1 kg)
            testCase.verifyEqual(sum(ads.fe.Mass.empty.GetMass()),0);
        end
        function componentMassTest(testCase)
            % the mass of a component is its beams + point masses + sub components.
            m = ads.fe.Material.Aluminium;
            p = [ads.fe.Point([0;0;0]),ads.fe.Point([1;0;0])];
            beamMass = 0.1*0.1*1*testCase.Rho;
            newBar = @() ads.fe.Beam.Bar(p(1),p(2),0.1,0.1,m);

            c = ads.fe.Component();
            c.Beams = newBar();
            testCase.verifyEqual(c.GetMass(),beamMass,'RelTol',1e-12,'a component with no point masses');
            c.Masses = ads.fe.Mass(5,p(1));
            testCase.verifyEqual(c.GetMass(),beamMass+5,'RelTol',1e-12,'a component with one point mass');
            c.Masses(2) = ads.fe.Mass(3,p(2));
            testCase.verifyEqual(c.GetMass(),beamMass+8,'RelTol',1e-12,'a component with two point masses');

            parent = ads.fe.Component();
            parent.Components = c;
            parent.Masses = ads.fe.Mass(2,p(1));
            testCase.verifyEqual(parent.GetMass(),beamMass+10,'RelTol',1e-12,'sub components are included');
        end
        function exportBdfTest(testCase)
            % 3 points, 2 bars, 1 material, 1 constraint -> one card each
            c = testCase.twoBarComponent();
            c.Constraints = ads.fe.Constraint(c.Points(1),123456);
            c.UpdateIDs();
            txt = testCase.exportToText(c);
            testCase.verifyEqual(testCase.countCards(txt,"GRID"),3);
            testCase.verifyEqual(testCase.countCards(txt,"CBEAM"),2);
            testCase.verifyEqual(testCase.countCards(txt,"PBEAM"),2);
            testCase.verifyEqual(testCase.countCards(txt,"MAT1"),1);
            testCase.verifyEqual(testCase.countCards(txt,"SPC1"),1);
            % ids are handed out in order from the defaults in ads.fe.IDs
            testCase.verifyEqual([c.Points.ID],[1001,1002,1003]);
            testCase.verifyEqual([c.Beams.ID],[10001,10002]);
            testCase.verifyEqual([c.Beams.PID],[101,102]);
            testCase.verifyEqual(c.Materials.ID,1);
        end
        function exportCbarTest(testCase)
            % a CBAR/PBAR bar (with a G0 point) next to a CBEAM/PBEAM beam
            c = testCase.twoBarComponent();
            c.Beams(1).ExportType = "CBAR";
            c.Beams(1).G0 = c.Points(3);
            c.UpdateIDs();
            txt = testCase.exportToText(c);
            testCase.verifyEqual(testCase.countCards(txt,"CBAR"),1);
            testCase.verifyEqual(testCase.countCards(txt,"PBAR"),1);
            testCase.verifyEqual(testCase.countCards(txt,"CBEAM"),1);
            testCase.verifyEqual(testCase.countCards(txt,"PBEAM"),1);
        end
        function exportLongFormatPerBeamTest(testCase)
            % each beam uses its own ExportLongFormat (short cards are 'PBEAM ', long ones 'PBEAM*')
            c = testCase.twoBarComponent();
            c.Beams(1).ExportLongFormat = false;
            c.Beams(2).ExportLongFormat = true;
            c.UpdateIDs();
            txt = testCase.exportToText(c);
            testCase.verifyEqual(numel(regexp(txt,"(^|\n)PBEAM ",'match')),1);
            testCase.verifyEqual(numel(regexp(txt,"(^|\n)PBEAM\*",'match')),1);
        end
    end

    methods(Access=private)
        function c = twoBarComponent(~)
            m = ads.fe.Material.Aluminium;
            p = [ads.fe.Point([0;0;0]),ads.fe.Point([1;0;0]),ads.fe.Point([2;0;0])];
            c = ads.fe.Component();
            c.Points = p';
            c.Beams = [ads.fe.Beam.Bar(p(1),p(2),0.1,0.1,m);ads.fe.Beam.Bar(p(2),p(3),0.1,0.1,m)];
            c.Materials = m;
        end
        function txt = exportToText(testCase,c)
            file = [tempname,'.bdf'];
            testCase.addTeardown(@() delete(file));
            c.Export(file);
            txt = string(fileread(file));
        end
        function n = countCards(~,txt,card)
            % cards start in column one, either 'CARD ' (free/short) or 'CARD*' (long)
            n = numel(regexp(txt,"(^|\n)"+card+"[\* ,]",'match'));
        end
    end
end
