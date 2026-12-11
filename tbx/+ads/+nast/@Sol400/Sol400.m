classdef Sol400 < ads.nast.BaseSol
    %SOL400 Nonlinear static (implicit nonlinear) solution in MSC Nastran
    %   Writes a SOL 400 deck with a single SUBCASE / STEP for a
    %   nonlinear static solution. Loads come from the fe model in 
    %   the same way as ads.nast.Sol101 - the Forces and Moments on the
    %   ads.fe.Component are combined with a GRAV card through a single LOAD
    %   card - so an existing Sol101 model can be run through Sol400 without
    %   modification.

    properties
        % generic parameters
        Name = 'sol400';

        % case control ANALYSIS keyword for the STEP
        Analysis = "NLSTATIC";
        % if true PARAM,LGDISP,1 is written (large displacement / rotation)
        LargeDisp logical = true;

        % NLPARM - nonlinear iteration strategy. Any property left as NaN /
        % empty is not written and takes its Nastran default.
        NINC = 10;              % number of load increments
        MaxIter = 25;           % max iterations per increment
        KMethod = "PFNT";       % stiffness update method
        KStep = 1;              % iterations between stiffness updates
        Conv = "PW";            % convergence criteria
        IntOut = "YES";         % output every converged increment
        EPSU = [];              % displacement error tolerance
        EPSP = 1e-3;            % load error tolerance
        EPSW = 1e-5;            % work error tolerance
        MaxBisect = [];         % max bisections (writes the 3rd NLPARM line)

        % IDs
        NLParm_ID = 1;
        SPC_ID = 2;
        Grav_ID = 3;
        Load_ID = 4;

        % escape hatches
        ExtraCards = mni.printing.cards.BaseCard.empty;
        ExtraCaseControl = [];
    end

    methods
        function ids = UpdateID(obj,ids)
            obj.NLParm_ID = ids.SID;
            obj.SPC_ID = ids.SID + 1;
            obj.Grav_ID = ids.SID + 2;
            obj.Load_ID = ids.SID + 3;
            ids.SID = ids.SID + 4;
            ids.EID = ids.EID + 1;
        end
        function card = NLParmCard(obj)
            %NLPARMCARD build the NLPARM card from the solution properties
            card = mni.printing.cards.NLPARM(obj.NLParm_ID,...
                NINC=obj.NINC,KMETHOD=obj.KMethod,KSTEP=obj.KStep,...
                MAXITER=obj.MaxIter,CONV=obj.Conv,INTOUT=obj.IntOut,...
                EPSU=obj.EPSU,EPSP=obj.EPSP,EPSW=obj.EPSW,MAXBIS=obj.MaxBisect);
        end
    end
end
