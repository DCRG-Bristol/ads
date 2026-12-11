function jig = jigStations(model,baffOpts)
%JIGSTATIONS capture the undeformed ("jig") station geometry of a baff model
%   Goes through the model tree for every baff.Beam (which includes baff.Wing),
%   and records the geometry that ads.baff.deform needs.
%   Call once before any deformation is applied.
%
%   The returned struct array holds a handle to each live baff element, so
%   ads.baff.deform(jig,...) can mutate the model without being handed it
%   again.
%
%   See also ads.baff.deform, ads.baff.baff2fe
arguments
    model baff.Model
    baffOpts ads.baff.BaffOpts = ads.baff.BaffOpts();
end

% collect every beam-like element in the tree, in the same order baff2fe
% walks it
els = baff.Element.empty;
for i = 1:length(model.Orphans)
    els = [els,collect(model.Orphans(i))]; %#ok<AGROW>
end
if isempty(els)
    error('ADS:jigStations','No baff.Beam elements found in the model')
end
names = arrayfun(@(x)string(x.Name),els);
if numel(unique(names)) ~= numel(names)
    dupes = unique(names(arrayfun(@(n)nnz(names==n)>1,names)));
    error('ADS:jigStations',['baff element names must be unique - the FE Tag ',...
        'is used to map results back onto each element. Duplicates: %s'],...
        strjoin(dupes,", "))
end

jig = struct('Element',{},'Name',{},'EtaLength',{},'IsWing',{},...
    'Etas',{},'X0',{},'StationEta',{},'StationIdx',{},'EtaDir',{},'StationDir',{},...
    'AeroEta',{},'AeroEtaDir',{},'AeroStationDirEff',{},'AeroTwist',{});

for i = 1:length(els)
    el = els(i);
    s = struct();
    s.Element = el;
    s.Name = string(el.Name);
    s.EtaLength = el.EtaLength;
    s.IsWing = isa(el,'baff.Wing');

    % FE node discretisation - must use the same private helper baff2fe uses
    s.Etas = GetDiscreteEta(el,baffOpts);
    s.X0 = el.GetPos(s.Etas);

    % beam stations and where they sit in the node list
    s.StationEta = el.Stations.Eta;
    s.StationIdx = etaIndex(s.Etas,s.StationEta,s.Name);
    s.EtaDir = el.Stations.EtaDir;
    s.StationDir = el.Stations.StationDir;

    % aero stations (chord direction with the jig twist already baked in)
    if s.IsWing
        s.AeroEta = el.AeroStations.Eta;
        s.AeroEtaDir = el.AeroStations.EtaDir;
        le = el.AeroStations.GetPos(s.AeroEta,0);
        te = el.AeroStations.GetPos(s.AeroEta,1);
        chord = te - le;                                  % LE -> TE
        % with Twist = 0 baff.station.Aero.GetPos puts the LE along
        % +StationDir, so the effective station direction is TE -> LE
        s.AeroStationDirEff = -chord./vecnorm(chord);
        s.AeroTwist = el.AeroStations.Twist;
    else
        s.AeroEta = [];
        s.AeroEtaDir = [];
        s.AeroStationDirEff = [];
        s.AeroTwist = [];
    end
    % keep the field order identical to the template so the struct array
    % assignment below always succeeds
    jig(i) = orderfields(s,fieldnames(jig));
end
end

function els = collect(el)
%COLLECT depth first walk picking out beam-like elements
els = baff.Element.empty;
if isa(el,'baff.Beam')
    els(end+1) = el;
end
for i = 1:length(el.Children)
    els = [els,collect(el.Children(i))]; %#ok<AGROW>
end
end

function idx = etaIndex(etas,targets,name)
%ETAINDEX index of each target eta within the discretised eta list
idx = zeros(1,numel(targets));
for i = 1:numel(targets)
    [d,j] = min(abs(etas-targets(i)));
    if d > 1e-9
        error('ADS:jigStations',['Station eta %g of element "%s" does not ',...
            'coincide with an FE node - cannot map the deformation back'],...
            targets(i),name);
    end
    idx(i) = j;
end
end
